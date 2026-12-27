#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reads the artwork source from the record in this repository instead of a Git checkout.

The editions come from Swift-Graphics-Design at pinned commits. That repository is replaced and does
not change any more, so Tools/RecordedSource keeps what the importers and the audit need from it:

- index.json: for each commit and path the Git blob ID and byte count, and for every image under
  Assets/ its SHA-256, media type, pixel size and whether it has an embedded ICC profile
- files/: unchanged copies of the catalogs, qualification records, calendar JSON and licenses

The images are not kept twice. The shipped ones are read from Sources/<Target>/Media. `read` checks
the Git blob ID of every file it returns, so a file that differs from the source is refused.
Images that were never imported are known by their record only.

    python3 Tools/recorded_source.py --record <Swift-Graphics-Design checkout>

writes the record again from Git objects. It is only needed to verify the record itself.
"""
import argparse
import hashlib
import json
import pathlib
import posixpath
import shutil
import struct
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
RECORD = ROOT / "Tools/RecordedSource"
INDEX = RECORD / "index.json"
INDEX_SHA256 = "14c41588f2f4604bb282435668ef42bd70d1ac353a12cf6b2d3a6af72fdd6374"
MAIN_COMMIT = "f37d13760d7980f4716add0dc89656b4e5244676"
IMAGES = (".jpg", ".jpeg", ".png", ".webp")

_index = None


class SourceError(SystemExit):
    pass


def blob_id(data: bytes) -> str:
    return hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()


def tree(commit: str) -> dict:
    """Every recorded path at a commit: {"blob", "bytes"} and the measurements of an image."""
    global _index
    if _index is None:
        data = INDEX.read_bytes()
        if hashlib.sha256(data).hexdigest() != INDEX_SHA256:
            raise SourceError(f"{INDEX} is not the record that Tools/recorded_source.py names")
        _index = json.loads(data)["commits"]
    if commit not in _index:
        raise SourceError(f"commit {commit} is not recorded")
    return _index[commit]


def editions() -> list:
    return json.loads((ROOT / "Tools/editions.json").read_text())["editions"]


def locations(path: str) -> list:
    """Where the bytes of a source path can be in this repository."""
    found = [RECORD / "files" / path]
    for entry in editions():
        base = entry["source"] + "/"
        if path.startswith(base):
            found.append(ROOT / "Sources" / entry["target"] / "Media" / path[len(base):])
    return found


def read(commit: str, path: str) -> bytes:
    """The file as it was at the commit; its Git blob ID proves it."""
    entry = tree(commit).get(path)
    if entry is None:
        raise FileNotFoundError(f"{path} does not exist at {commit[:7]}")
    present = [p for p in locations(path) if p.is_file()]
    if not present:
        raise SourceError(f"{path}: no copy in this repository")
    for location in present:
        data = location.read_bytes()
        if blob_id(data) != entry["blob"]:
            raise SourceError(f"{location.relative_to(ROOT)} differs from {path} at {commit[:7]}")
    return data


def names(commit: str, folder: str) -> list:
    """The names of the files directly in a folder."""
    prefix = folder.rstrip("/") + "/"
    return sorted(p[len(prefix):] for p in tree(commit) if p.startswith(prefix) and "/" not in p[len(prefix):])


def image_header(data: bytes):
    """Media type, pixel size and whether an ICC profile is embedded, for JPEG and PNG."""
    if data[:2] == b"\xff\xd8":
        i, icc, size = 2, False, None
        while i + 4 <= len(data) and data[i] == 0xFF:
            marker = data[i + 1]
            if marker in (0xD9, 0xDA):
                break
            length = struct.unpack(">H", data[i + 2:i + 4])[0]
            body = data[i + 4:i + 2 + length]
            if marker == 0xE2 and body.startswith(b"ICC_PROFILE\x00"):
                icc = True
            if marker in (0xC0, 0xC1, 0xC2) and size is None:
                h, w = struct.unpack(">HH", body[1:5])
                size = (w, h)
            i += 2 + length
        return ("image/jpeg", size, icc)
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        w, h = struct.unpack(">II", data[16:24])
        icc, i = False, 8
        while i + 8 <= len(data):
            length = struct.unpack(">I", data[i:i + 4])[0]
            kind = data[i + 4:i + 8]
            if kind == b"iCCP":
                icc = True
            if kind in (b"IDAT", b"IEND"):
                break
            i += 12 + length
        return ("image/png", (w, h), icc)
    return (None, None, False)


def kept(path: str) -> bool:
    if not path.startswith("Assets/"):
        return False
    name = posixpath.basename(path)
    return (name in ("catalog.json", "qualification.json") or "LICENSE" in name.upper()
            or path.startswith("Assets/CalendarArt/") and name.endswith(".json"))


def record(source: str) -> None:
    def git(*args):
        return subprocess.check_output(["git", "-C", source, *args])

    scopes = {MAIN_COMMIT: ["Assets", "Design", "Production"]}
    for entry in editions():
        if entry["commit"] != MAIN_COMMIT:
            scopes.setdefault(entry["commit"], []).append(entry["source"])
    if (RECORD / "files").exists():
        shutil.rmtree(RECORD / "files")
    commits = {}
    for commit, paths in scopes.items():
        commits[commit] = {}
        for line in git("ls-tree", "-r", "-l", commit, "--", *paths).decode().splitlines():
            meta, path = line.split("\t", 1)
            _, _, blob, size = meta.split()
            entry = {"blob": blob, "bytes": int(size)}
            if path.startswith("Assets/") and path.endswith(IMAGES):
                data = git("cat-file", "blob", blob)
                media, pixels, icc = image_header(data)
                entry.update(sha256=hashlib.sha256(data).hexdigest(), mediaType=media, px=pixels, icc=icc)
            commits[commit][path] = entry
            if kept(path):
                target = RECORD / "files" / path
                data = git("cat-file", "blob", blob)
                if target.exists() and target.read_bytes() != data:
                    raise SourceError(f"{path} differs between the recorded commits")
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)
    lines = []
    for commit, entries in commits.items():
        body = ",\n".join(f"  {json.dumps(p)}: {json.dumps(e)}" for p, e in sorted(entries.items()))
        lines.append(f" {json.dumps(commit)}: {{\n{body}\n }}")
    text = ('{"repository": "https://github.com/ThorFuchs/Swift-Graphics-Design",\n"commits": {\n'
            + ",\n".join(lines) + "\n}}\n")
    INDEX.write_text(text)
    print(f"{sum(map(len, commits.values()))} paths, index SHA-256 {hashlib.sha256(text.encode()).hexdigest()}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--record", required=True, metavar="CHECKOUT")
    record(parser.parse_args().record)

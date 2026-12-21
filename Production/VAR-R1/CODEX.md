# Kickoff for VAR-R1 wave 1 (pilot)

Start from the branch that carries Production/VAR-R1 in ThorFuchs/Swift-Illustrations. Read the
repository instructions, Production/VAR-R1/README.md, variants.json and jobs.json.

Produce the 12 `portrait-2x3` pictures of Gentle Wildlife with ImageGen, one render per job,
using the job's prompt and attaching only the job's reference banner. Compose each picture for
the portrait; never crop, extend or outpaint the banner. Start with February (red squirrel),
April (blue tit) and August (field hamster), check them, then continue with the other nine.

Generate at the largest size ImageGen offers for 2:3. Upscale each accepted master to at least
1600 × 2400 (enlarge only, no repainting), then encode the upscaled master as JPEG quality 92,
4:4:4, with an embedded sRGB ICC profile, at the job's `outputPath`. Do not commit PNG masters;
record the verbatim prompt, the reference digest, the generated master's SHA-256 and size, and
the upscaler, its version, the factor and the upscaled master's SHA-256 in
`Production/VAR-R1/records/gentle-wildlife-portrait-2x3.json`. Run
`python3 Tools/check_variant_delivery.py Production/VAR-R1/jobs.json` (print target) until it
passes, and look at every warning. Measure a focal point per picture.

Return a draft PR with the pictures, the record and the check report. Do not write the 1.1.0
manifest and do not change any 1.0.0 file. If ImageGen is unavailable, checkpoint the finished
job IDs and stop.

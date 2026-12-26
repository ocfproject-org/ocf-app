# Quick Play ambience

These stereo backgrounds are synthesized from scratch. They are not field
recordings and contain no third-party samples. They are distributed under
the repository's Apache-2.0 license.

| Asset | Loop duration | Approximate size | Peak level |
| --- | --- | --- | --- |
| rain.flac | 12 seconds | 1.20 MB | −15.4 dBFS |
| ocean-surf.flac | 20 seconds | 1.65 MB | −13.0 dBFS |

Both are 48 kHz stereo FLAC with 16-bit sample containers and 12 effective
bits. Their generated contours are circular, so looping doesn't require
inserting silence or a separate fade. The app's listening volume and
background layer level still control the output.

Run from the repository root:

```sh
python3 tool/generate-quickplay-ambience.py
python3 tool/generate-quickplay-ambience.py --check
```

The generator needs Python 3.9+ and the `flac` CLI. It validates decoded
sample identity, FLAC stream metadata, headroom, stereo correlation, DC,
seam continuity, and size. The seed, synthesis, and encoding recipe are
in the script. Encoder versions may emit different FLAC bytes; the
verification compares decoded samples, not encoder metadata.

## Optional field recordings

The original synthetic identifiers and bytes above remain unchanged.
Additional field recordings are independent versioned choices:
[credits](FIELD_RECORDINGS.md), [exact provenance](field-recordings.json).
The app exposes the credits under Settings → Licenses.

# Field recordings — credits

These optional field recordings are separate from the original, synthetic
rain and ocean loops. Each original was dedicated to the public domain using
CC0 1.0 Universal. License: https://creativecommons.org/publicdomain/zero/1.0/

- Rain Loop 1 — richwise. Source: https://freesound.org/people/richwise/sounds/584945/
- Ambiance_Ocean_Praia_dos_Moinhos_Loop_Stereo_02 — Nox_Sound. Source: https://freesound.org/people/Nox_Sound/sounds/829627/
- sea loop.wav — PospecStudio. Source: https://freesound.org/people/PospecStudio/sounds/621786/

OCF prepared 48 kHz FLAC derivatives (lossless encoding of 16-bit PCM). Rain and ocean
retain their original stereo channels; Sea remains genuine mono, presented
through both channels in stereo playback. The sea recording uses a 100 ms
complementary raised-cosine overlap to repair its original discontinuity.
All three use one fixed gain per recording (not per channel). Loudness was
bounded by the existing mixer's peak reserve, not by compression or AGC.
No change to the main audio's stereo balance.

| Recording | Duration | LUFS-I | True peak | Asset bytes |
| --- | ---: | ---: | ---: | ---: |
| Rain | 72.761 s | −32.4 | −12.7 dBTP | 7,593,583 |
| Ocean | 58.000 s | −29.9 | −12.7 dBTP | 5,729,255 |
| Sea | 49.735 s | −32.4 | −12.7 dBTP | 2,126,890 |

Total added asset bytes: 15,449,728 before packaging. These recordings are
quieter than the legacy loops (synthetic rain −21.3 LUFS-I and synthetic ocean
−25.7 LUFS-I), because the field recordings contain more transient peaks.
The available background gain controls still apply.

Exact original and derivative SHA-256 hashes, sample metadata, transformations,
loudness, peak, and seam measurements: field-recordings.json in the source
repository. Reproduction requires the identified source WAVs and
tool/prepare-field-recordings.py. No network access is used by the tool.

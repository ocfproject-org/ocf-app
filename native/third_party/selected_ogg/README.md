# Optional local-only selected Ogg decoder source inventory

The component directories are exact source subsets. Separate security
files are pinned upstream backports; original source and notices stay exact. The surrounding OCF
CMake target is Apache-2.0; each component retains its original upstream
COPYING (BSD terms, and Opus's patent notice). See source-lock.json for SHA-256
of every included upstream source file and the original release archives.

| Component | Version | Original archive SHA-256 |
|---|---|---|
| libogg | [1.3.6](https://downloads.xiph.org/releases/ogg/libogg-1.3.6.tar.xz) | 5c8253428e181840cd20d41f3ca16557a9cc04bad4a3d04cce84808677fa1061 |
| libvorbis | [1.3.7](https://downloads.xiph.org/releases/vorbis/libvorbis-1.3.7.tar.xz) | b33cc4934322bcbf6efcbacf49e3ca01aadbea4114ec9589d1b1e9d20f72954b |
| libopus | [1.6.1](https://downloads.xiph.org/releases/opus/opus-1.6.1.tar.gz) | 6ffcb593207be92584df15b32466ed64bbec99109f007c82205f0194572411a1 |
| opusfile | [0.12](https://downloads.xiph.org/releases/opus/opusfile-0.12.tar.gz) | 118d8601c12dd6a44f52423e68ca9083cc9f2bfe72da7a8c1acb22a80ae3550b |

The original release tarballs were verified against upstream published SHA-256s
before extraction. Build only the listed local codec libraries, not upstream
applications, network or HTTP URL support, model enhancements or tests. OCF
does not download these components at runtime and there are no executable
binary blobs in this directory. Source inventory verification is offline:

    python3 native/third_party/selected_ogg/verify_sources.py

Native ordinary builds default OFF. Explicit smoke configuration uses
-DOCF_SELECTED_OGG_CODECS=ON -DOCF_TEST_SELECTED_AUDIO=ON. This qualification
does not change the managed WAV/FLAC/MP3 schema or official Focus content.

For any future dependency update, preserve upstream notices, verify original
archive hashes against the official Xiph/Opus release pages, review exact
file changes and security impact, re-run native and package qualification,
and deliberately update the source-lock hash inventory.

## Security hold

The source-only proof is **not** safe-package admission. The qualification
CMake gate requires OCF_TEST_SELECTED_AUDIO; even an explicit ordinary
package opt-in fails. Upstream opusfile CVE-2022-47021 is addressed by exact
commit 0a4cd796df5b030cb866f3f4a5e41a4b92caddf5 (allocation failure propagation).
Vorbis unbounded codebook stack allocation (xiph/vorbis#134) is addressed
by exact upstream commit 28965ede851bb9c1ce5cc0ed733fdf4ebd3d4241. Original
release files are retained. The security manifest pins each official patch
and resulting compiled translation unit; the offline verifier independently
replays them. These backports are necessary but not sufficient for release.
Outstanding ordinary decode codebook-dimension issue #124 and further
resource/hostile-input checks remain. The lapped-seek CVE-2026-137079 is not
called by this importer (seeks use normalized WAV), but is still recorded.
No package enablement until all applicable decoder security gates are
resolved with actual platform and package proof.

### Local preliminary qualification, not package admission

The bounded Vorbis header prefix preflight rejects zero or excessive codebook
dimensions and entry counts before synthesis, amid other resource bounds. It
does not replace the complete upstream decoder. A valid synthetic mono
Vorbis fixture under strict GCC ASan/UBSan also exposed signed left-shift
undefined behavior in the codeword table construction. The qualification build
now deterministically generates and hashes a separate translation unit with an
unsigned codeword index before that shift; the exact upstream archive and
security-backport files remain unchanged and independently replayable.

On isolated Linux, strict ASan and UBSan passed the mono/stereo synthetic
Vorbis/Opus decode, excerpt, Unicode, malformed-header, truncation, chained
stream, multichannel, source-retention and in-flight cancellation checks. This
does not establish fuzz coverage, physical platform safety, or permission to
enable the codec in a normal package. The standalone-only CMake hold remains.

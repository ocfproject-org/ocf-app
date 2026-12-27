# Selected compressed audio (M4A / OGG)

The file picker, direct Quick Play source and background, Library import,
excerpt source, and every custom audio selector using Library import share the
same local preparation path. Recording your own narration still produces the
existing managed PCM WAV. Official Focus media is not changed.

| Platform | M4A | OGG |
| --- | --- | --- |
| Linux (Ubuntu/Pop!_OS 24.04 DEB) | AAC, ALAC via the system FFmpeg packages | Vorbis, Opus |
| macOS / iOS | AudioToolbox AAC and ALAC, subject to the OS decoder | Not offered |
| Android | AAC, other compatible source variants including ALAC only if a suitable device decoder exists | Vorbis, Opus, subject to device decoder |
| Windows | Media Foundation AAC, ALAC only if the installed OS media source/decoder supports its subtype | Not offered |

M4A and OGG are containers, not codecs. DRM-protected, malformed,
unsupported encoding, unusual channel layouts (>2 channels), multiple audio
tracks, and unavailable codecs are not silently converted to a different
channel count. On Windows N editions, missing Media Foundation does not stop
ordinary playback. OGG isn't part of the vendored miniaudio build: an optional
Vorbis integration requires another audited dependency. Ordinary Apple/Windows
builds still have this optional decoder disabled pending qualification.

Selected M4A/OGG is decoded locally and streamed to an app-owned float PCM
WAV at the decoded sample rate, preserving mono/stereo and the distinct stereo
channels. Float PCM retains up to 24-bit PCM precision, and Apple/Linux ALAC
decoding retains compatible source PCM precision. Lossy AAC, Vorbis and Opus
are not restored to pre-compression quality. Codec delay/padding is handled
according to the source decoder; the app measures and seeks the resulting PCM,
not a guessed duration in the container filename. WAV can need more disk
space than the compressed input. A bounded RIFF file is limited to below
4 GiB; the input limit is 4 GiB. The original selected document is read-only. Desktop imports briefly snapshot the compressed file so validation and decoding inspect identical private bytes; that snapshot is deleted after decoding. The common preflight checks bounded MP4 atom lengths, a single audio track, and self-contained data references before invoking the OS reader; Ogg requires one complete logical stream with checksummed pages and its end marker.

Managed audio continues to use the existing WAV/FLAC/MP3 content-addressed
schema: a successfully decoded WAV retains the original display title and
selected role, with the hash computed from the durable WAV bytes. Existing
backups and session exports do not acquire a new format. Direct Quick Play uses
an app-private temporary WAV lease, never a managed Library item. Closing or
replacing it removes the lease. An explicit favorite-style save may copy the already-decoded lease bytes into the Library without re-decoding the original display filename. Decode and inspection failure remove incomplete
outputs; startup recovery cleans abandoned private transient files without
touching the original source or existing Library. Canceling the system picker
starts no decode. If the user leaves Quick Play during preparation, the lease
is discarded when preparation completes.

No codec is downloaded, installed or invoked over a network by the app.
Android links the OS NDK media library, Apple links existing AudioToolbox,
and Windows resolves optional system Media Foundation functions only for this
import. Linux invokes fixed `/usr/bin/ffmpeg` and `/usr/bin/ffprobe` executables
from the distribution package, with explicit arguments and file-only protocol
permissions, no shell or external MPEG-4 data references. Linux DEBs declare
`ffmpeg` as a dependency; when building from source install it using your
distribution package manager. FFmpeg is a separate system program, not bundled
or linked into OCF; its distribution supplies its own license and source
notices. See [FFmpeg legal information](https://ffmpeg.org/legal.html),
[Apple AudioToolbox](https://developer.apple.com/documentation/audiotoolbox/extended-audio-file-services),
[Android supported media formats](https://developer.android.com/media/platform/supported-formats),
and [Windows Media Foundation supported formats](https://learn.microsoft.com/en-us/windows/win32/medfound/supported-media-formats-in-media-foundation).

## Source-only portable Ogg qualification (Apple and Windows)

Ordinary iOS, macOS and Windows packages **cannot** enable this capability
while the decoder security review is open: CMake permits only standalone
qualification test builds. The two pinned upstream security backports and
remaining issues are documented in the source inventory.
The explicitly opted-in native build uses pinned local Xiph libogg 1.3.6,
libvorbis 1.3.7, libopus 1.6.1 and opusfile 0.12 sources. The source-lock
verifier checks the exact upstream release digests and included files.
See [selected Ogg source inventory](../native/third_party/selected_ogg/README.md).
All four upstream notices are included unchanged; Opus also provides its
patent notice in COPYING. This documents upstream terms, not an assurance
about third-party patent claims.

The qualification backend accepts one complete local Ogg stream, mono or
stereo Vorbis (native rate) or Opus (48 kHz). No URL decoder, HTTP, DNS,
downloading, optional neural-model code, service, plugin, or extra OS
installation is used. It validates CRC, sequence, codec header, duration,
EOS and input bounds before decoding; cancellation checks run in scans,
read/seek callbacks and output writing. Existing private input snapshots,
progress, WAV capacity, dedup, role and reuse path remain unchanged.
The native capability symbol gates the exact Apple/Windows picker and Dart
intake; older or non-qualified binaries fail closed.

Native smoke qualification is not proof of the app picker, physical device
behavior or release package. The no-secret hosted matrix requires both
codecs on iOS simulator, macOS and Windows with distinct stereo correlation,
native mono rate, Unicode paths, cancellation, source preservation and
malformed/unsupported inputs. Activation requires separate actual native
and package/UI evidence for each target. Android/Linux existing import
backends and tvOS remain unchanged.

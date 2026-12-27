# macOS ProjectM CGL feasibility

Standalone macOS GL4 core offscreen renderer using exact existing ProjectM
and evaluator revisions. Unlike the iOS probe, the core engine is a shared
library here; inspect the dynamic dependency and both architecture slices
before considering a product package. The only upstream change preserves
the caller framebuffer across internal ProjectM rendering passes. The
existing upstream desktop GL path stays otherwise unchanged.

Twelve real frame checks use an existing OCF-authored MilkDrop shader and
ephemeral synthetic stereo PCM. Uniform, black or static output, rejected
preset, missing context or GL error fails. No product flag, assets, signing,
release, personal system or binary distribution. Build on available approved
macOS hosted runner after the iOS proof finishes, not concurrently by default.

Product path: reuse the existing Flutter Apple texture registry/channel
contract with a serialized native CGL worker and CVPixelBuffer transfer,
bounded frame lifetime across draw thread, stop/join before engine teardown,
pack cache verification of all 552 presets and 67 textures, exact existing
consent/lifecycle/sources and native playback PCM/measurement. Universal
build, dynamic-library loading, runtime replacement/relink path, corresponding
source and dependency notices require explicit Apple channel licensing and
signing review before any distribution. Physical Intel and Apple Silicon
runtime and installed-app checks remain independent.

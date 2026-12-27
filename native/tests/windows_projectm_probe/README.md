# Windows ProjectM native feasibility

This separate no-secret renderer proof uses the exact currently packaged
ProjectM 4.1.8 revision and evaluator, upstream's pinned vcpkg baseline
(its vcpkg-configuration.json), the pinned GLEW port and actual Windows
WGL OpenGL 3.3 core context. It fails closed when the runner supports only
legacy GDI OpenGL 1.1. No fake visuals, unpinned DLL, driver installation,
secret, signing or binary upload. Twelve real rendered frame hashes from an
existing OCF-authored MilkDrop preset and ephemeral synthetic stereo PCM
must be nonuniform and change at least four times.

A hosted pass does not verify physical GPU support or the installed app.
If the hosted runner cannot create a modern context, record the actual driver
and GL version. Evaluate a separately pinned ANGLE D3D11/WARP GLES path
without changing Windows machine drivers or relying on an arbitrary Mesa DLL.

Future actual ordinary app integration should reuse existing Dart viewer,
disclosure, gallery/rotation and PCM/measurement adapters. Use an owned
Windows worker with independent GL context and bounded Flutter
PixelBufferTexture transfer, close/join before Flutter controller destruction
and fail closed on missing native capability. Match complete 552/67 upstream
cache verification, original motion and all five sources, including actual
measurement; test corrupted pack, texture references, failed preset rollback,
fullscreen, pause/resume/seek, close/reopen and playback invariance. Verify
package renderer dependency/ABI/license and both portable and Setup installed
lanes independently, no in-place installer modification. This is not a
product capability or listing claim.

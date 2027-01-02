# Windows ProjectM ANGLE/D3D11 WARP feasibility

The independent WGL proof #569 compiled/linked successfully but the actual
Windows hosted runner lacked WGL_ARB_create_context (no real modern WGL
rendering). This separate experiment tries the existing GLES shader path
on ANGLE's real software D3D11 WARP device, not a simulated visual or a
downloaded arbitrary OpenGL driver.

The vcpkg baseline is exactly the one declared by pinned ProjectM, and its
ANGLE port selects Chromium 7258, port revision 2, google/angle commit
d9fc4a372074b1079c193c422fc4a180e79b6636 and validated archive/third-party
build inputs. Build only Release in a private test workspace. A checked
upstream patch enables the Windows GLES build with that EGL/GLES implementation;
no actual product changes, flags, user data, signers, installer or binary upload.
Require real D3D11 WARP renderer identification and changing nonuniform frame
hashes on an existing OCF-authored MilkDrop preset, with synthetic stereo PCM.

An actual proof pass is not product parity. Real ordinary app channel and
texture lifecycle, complete original catalog plus textures/fallback and
cache integrity, native PCM analysis, all controls, licensing, package and
installed portable/Setup paths on Windows remain required. Hardware ANGLE
and any WARP fallback policy need separate performance/power/compatibility
validation; no silent visualizer downgrade.

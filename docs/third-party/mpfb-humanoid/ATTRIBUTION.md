# OCF satin meditation humanoid (prototype derivative)

Source: MakeHuman Plugin for Blender (MPFB) core asset data, commit
`30c159e4632ce72a6c0c6ec9650987cf432608cc`.
Official pinned repository:
https://github.com/makehumancommunity/mpfb2/tree/30c159e4632ce72a6c0c6ec9650987cf432608cc

The project's [license](https://github.com/makehumancommunity/mpfb2/blob/30c159e4632ce72a6c0c6ec9650987cf432608cc/LICENSE.md)
explicitly places bundled graphical assets (base mesh, rigs and poses, mesh data, clothes) under
[CC0 1.0 Universal](https://github.com/makehumancommunity/mpfb2/blob/30c159e4632ce72a6c0c6ec9650987cf432608cc/LICENSE.ASSETS.md).
See both retained upstream license files in this folder. No MPFB program/addon source code or third-party assets were used.
Source OBJ includes an explicit CC0 release notice and copyright acknowledgement for Data Collection AB, Joel Palmius and Jonas Hauquier.
Weights JSON independently marks its license CC0. The source files are:

- [Base geometry](https://github.com/makehumancommunity/mpfb2/blob/30c159e4632ce72a6c0c6ec9650987cf432608cc/src/mpfb/data/3dobjs/base.obj)
- [Game rig](https://github.com/makehumancommunity/mpfb2/blob/30c159e4632ce72a6c0c6ec9650987cf432608cc/src/mpfb/data/rigs/standard/rig.game_engine.json)
- [Game rig weights](https://github.com/makehumancommunity/mpfb2/blob/30c159e4632ce72a6c0c6ec9650987cf432608cc/src/mpfb/data/rigs/standard/weights.game_engine.json)

Derived geometry uses an original deterministic pose retargeter, the fitted full-coverage tights surface,
only covered-overlapping head/hand body sections and helper eyes. The underlying un-clothed torso,
genital helper, hair and other source surfaces are not included in any derivative mesh. The model
material is a neutral opaque satin. Pose preparation uses Blender 5.2.6 LTS and the built-in
preserve-volume armature deformation, subdivision, and bounded decimation, all CPU only.
Names/colors for chakra landmarks are artistic visualization points, not anatomical or medical claims.

Three self-contained GLB files include named `chakra.*`, `rebal.*` and `bodymap.*` anchors
(no external texture or image dependency); glTF +Y is up. `receipt.json` specifies exact OCF
body-local coordinates (+X right, +Y front, +Z up; supine rotates around +X 90 degrees),
surface-position and internal seed for every chakra, direction, return point, bounds, checksums
and vertex/triangle budgets. `humanoid_*.mesh.zlib` and corresponding base64 strings implement
the renderer's uint32 vertex/triangle counts, int16 positions scaled by 16000, int8 normals
scaled by 127, uint16 indexed oriented triangles, zlib compression. `mpfb_humanoid_model.dart`
is an **unintegrated** adapter for the current EnergyHumanoidModel standing/seated interface.
A distinct supine mesh/anchors are also supplied, but current app contract rotates standing mesh.
No source repository was modified. Actual user-device admission remains to be tested.

Reproduction: fetch only the three pinned official CC0 asset paths above; retain both license files.
Run `blender -b -t 1 --factory-startup --python-exit-code 1 --python make_pose.py`, then
`python3 validate_assets.py` and `python3 export_adapter.py`. The model scratch folder contains only
authorized public graphical asset files, derivative source/assets and verification evidence.
Original procedural pose/render source produced for the OCF project; the derived CC0 asset
provenance must remain alongside any redistributed model file.

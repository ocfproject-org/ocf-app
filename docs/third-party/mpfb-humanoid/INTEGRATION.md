# Admitted source assets and pose-space contract

The bundled `lib/mpfb_humanoid_mesh_data.dart` is **byte-for-byte** the
verified generated compressed mesh source, SHA-256
`f851b75a69aa9d0dbeab745ce872ebf77d21a625b806504979e305b049201440`.
The three distinct CC0-derivative mesh payloads are 12,810 (standing),
12,812 (seated), and 12,810 (supine) vertices, each 25,412 triangles.
No textures, raw upstream source meshes, upstream program/addon code or
unclothed torso/pelvis helper are included in app source. The complete
upstream reference, credits, source and derived hashes, exact posed
geometry/anchor/GLB receipt, license files, deterministic prepare/validate/
export scripts and original lane receipt are adjacent. `SHA256SUMS` lists
all files in the original verified asset-generation bundle; some of its
files (the public upstream base mesh/rig/weights, raw derivates/GLBs and
Blender stills) are intentionally not duplicated in the App source. Fetch
the pinned public source files in `ATTRIBUTION.md` only if regenerating.
The original lane's adapter was a handoff for the earlier two-pose contract;
the integrated `lib/mpfb_humanoid_model.dart` reads the exact receipt into
the revised three-pose model contract.

The detailed renderer uses the actual three distinct rigged/posed meshes with
a neutral, gently luminous satin shading. The dedicated supine model's
stored vertices, normals, seven surface anchors, seven internal seeds, five
REBAL anchors (crown, heart, left/right sole, return center) in the receipt and
20 body-map points are in its pre-posed world coordinates. The runtime
inverse rotation converts the mesh and included anchor endpoints to
body-local x-right, y-front, z-headward; the same projection applies a
single supine transform. Distinct lying/arms/leg posture is preserved, not
a rotated standing stand-in. The body-map provides the low-power stick
skeleton without requiring mesh decode. The central circulation follows
the exact feet-return and internal symbolic root-through-third-eye seed
coordinates, terminating at the crown surface; exterior flow starts at
the crown and returns at the exact pose-specific foot position. These are
artistic locations, not physiological or anatomical evidence.

The generated model data are redistributed under CC0 1.0; app renderer
code remains under the existing App license. Reproduction scripts are
original project code; the upstream license text is retained as required
provenance, not copied functionality. The actual Labs appearance controls
include localized model credit referencing the pinned upstream commit.
The old original procedural model remains an independent reviewed
fallback/reference implementation. No package identity, updater route,
ordinary app permission or locale admission changes are implied here.

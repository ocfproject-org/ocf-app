import json,base64,hashlib
from pathlib import Path
P=Path(__file__).resolve().parent
d=json.loads((P/'receipt.json').read_text())
out=['// Generated from the three validated MPFB CC0 derived meshes. See ATTRIBUTION.md.\n']
for pose in ['standing','seated','supine']:
 s=(P/f'humanoid_{pose}.mesh.b64').read_text().strip()
 out.append(f'const mpfb{pose.capitalize()}HumanoidMesh =\n'+ '\n'.join('  '+repr(s[i:i+100]) for i in range(0,len(s),100))+';\n')
(P/'mpfb_humanoid_mesh_data.dart').write_text('\n'.join(out))
def point(p):return 'EnergyPoint('+', '.join(f'{float(x):.7f}' for x in p)+')'
centers=['root','sacral','solarPlexus','heart','throat','thirdEye','crown'];poses=d['poses']
lo=[min(poses[p]['bounds_min'][i] for p in ('standing','seated')) for i in range(3)];hi=[max(poses[p]['bounds_max'][i] for p in ('standing','seated')) for i in range(3)]
s="""// MPFB CC0 derived assets; see ATTRIBUTION.md and receipt.json.
// Drop into a reviewed copy of lib/ after checking current renderer model contract.
// The currently supplied model contract uses the standing model rotated as supine.
// A distinct supine mesh and anchor map are also supplied for the next contract revision.
import 'visual_energy_scene.dart';
import 'mpfb_humanoid_mesh_data.dart';

const mpfbEnergyHumanoid = EnergyHumanoidModel(
  id: 'mpfb-satin-meditation-v1',
  standingMesh: mpfbStandingHumanoidMesh,
  seatedMesh: mpfbSeatedHumanoidMesh,
"""
for pose in ('standing','seated'):
 s+=f'  {pose}Anchors: [\n'+''.join('    '+point(poses[pose]['anchors'][k]['position'])+',\n' for k in centers)+'  ],\n'
 s+=f"  {pose}Feet: "+point(poses[pose]['anchors']['rebal']['return_center'])+',\n'
s+='  lowerBound: '+point(lo)+',\n  upperBound: '+point(hi)+',\n);\n'
s+='\nconst mpfbSupineAnchors = [\n'+''.join('  '+point(poses['supine']['anchors'][k]['position'])+',\n' for k in centers)+'];\n'
s+='const mpfbSupineFeet = '+point(poses['supine']['anchors']['rebal']['return_center'])+';\n'
(P/'mpfb_humanoid_model.dart').write_text(s)

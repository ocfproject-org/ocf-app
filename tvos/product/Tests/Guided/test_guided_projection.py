# SPDX-License-Identifier: Apache-2.0
"""Held exact-data projection tests; no native runtime or audio claims."""
import contextlib
import importlib.util
import io
import json
import plistlib
import re
from pathlib import Path
import tempfile
import struct
import unittest
from unittest import mock

ROOT=Path(__file__).resolve().parents[4]
MODULE=ROOT/'tvos/product/project_guided_native.py'
spec=importlib.util.spec_from_file_location('projection',MODULE)
p=importlib.util.module_from_spec(spec);spec.loader.exec_module(p)

class Projection(unittest.TestCase):
    def test_source_distance_fixed_order_restores_reviewed_supine_bound(self):
        # Exact farthest reviewed supine vertex and energy-ball center; the
        # host math.dist result changed by one ULP between 3.9 and 3.12.
        point=tuple(float.fromhex(x) for x in ('0x1.d528580000000p-1','0x1.9b75260000000p-3','-0x1.f1877e0000000p-3'))
        center=tuple(float.fromhex(x) for x in ('-0x1.f2a9d627bf61bp-7','0x1.dc8a7a41e57dap-4','0x0.0p+0'))
        with mock.patch.object(p.math,'dist',side_effect=AssertionError('host norm forbidden')):
            self.assertEqual(p.source_distance(point,center).hex(),'0x1.eecc8fe27e16dp-1')
            self.assertEqual(p.source_distance(point,point),0.0)
            self.assertEqual(p.source_distance((0,3,4),(0,0,0)),5.0)

    def test_exact_projection_is_deterministic_and_complete(self):
        with tempfile.TemporaryDirectory() as directory:
            out=Path(directory)/'payload'; other=Path(directory)/'repeat'
            with contextlib.redirect_stdout(io.StringIO()) as witness:
                p.project(ROOT,out);p.project(ROOT,other)
            expected={'Manifest.json','seated.bin','standing.bin','supine.bin','box.bin','tokens.bin','EnergyBar.bin','PreparationSeated.webp','PreparationSupine.webp','PersonalBox.bin','BoxNoise.rgba','PathsNoise.rgba','Paths-Falls.metal','Paths-Sea.metal','Paths-Coast.js','Paths-SeaGrid.bin','Paths-SeaIndex.bin','Paths-Woods.metal','Paths-WoodsAtlas.json'} | {f'Systems-{pose}-{mode}.json' for pose in p.GLB for mode in p.SYSTEMS} | {f'Cosmos-{name}.{suffix}' for name in p.COSMOS_SEEDS for suffix in ('webp','bin')} | {f'Paths-{name}-{i}.bin' for name in ('cave','passage','falls','forest','meadow') for i in range(3)}
            self.assertEqual({f.name for f in out.iterdir()},expected)
            self.assertEqual({f.name:p.sha(f.read_bytes()) for f in out.iterdir()}, {f.name:p.sha(f.read_bytes()) for f in other.iterdir()})
            self.assertEqual(p.sha((out/'Manifest.json').read_bytes()),'5ee534e6f045cd56f44d8ae655f6b3a78c8fb5d3b126fdd221755720a3483022')
            # Verify actual projected Metal entry declarations against the
            # native renderer's lookups, not a substitute shader or compiler.
            manual=(ROOT/'tvos/product/TVGuidedManual.swift').read_text()
            for family in ('Falls','Sea','Woods'):
                renderer=manual.split('private final class TVGuided'+family+'Renderer',1)[1].split('private struct TVGuided'+family+'Surface',1)[0]
                shader=(out/f'Paths-{family}.metal').read_text()
                entries=re.findall(r'\b(vertex|fragment)\s+\w+\s+(\w+)\s*\(',shader)
                self.assertNotIn('quad',{name for _,name in entries})
                self.assertEqual(len(entries),len(set(entries)))
                if family=='Falls':
                    lookups=re.findall(r'makeFunction\(name:"([^"]+)"\)',renderer)
                    self.assertEqual(set(lookups),{name for _,name in entries})
                    self.assertEqual(lookups,['fallsQuad','fallsBackdrop','fallsVertex','fallsOpaque'])
                else:
                    pairs=re.findall(r'\("('+family.lower()+r'\w+)","('+family.lower()+r'\w+)"\)',renderer)
                    self.assertEqual(len(pairs),4)
                    self.assertEqual(set(entries),{(role,name) for vertex,fragment in pairs for role,name in (('vertex',vertex),('fragment',fragment))})
            fingerprints={f.name:{'bytes':f.stat().st_size,'sha':p.sha(f.read_bytes())} for f in out.iterdir()}
            receipts=[json.loads(line) for line in witness.getvalue().splitlines()]
            self.assertEqual(len(receipts),2)
            for receipt in receipts:
                self.assertEqual(receipt['members'],fingerprints)
                self.assertEqual(len(receipt['members']),55)
                self.assertEqual(receipt['manifestSha'],fingerprints['Manifest.json']['sha'])
                self.assertEqual((receipt['records'],receipt['phaseCount']),(60,1161))
            m=json.loads((out/'Manifest.json').read_bytes())
            self.assertEqual({k:v['sphereBound'].hex() for k,v in m['poses'].items()},{'seated':(0.6238925333505536).hex(),'standing':(0.9149806373515476).hex(),'supine':'0x1.eecc8fe27e16dp-1'})
            self.assertEqual(len(m['cueRecords']),60)
            self.assertEqual(m['sourceHashes']['lib/energy_ball_cycle.dart'],'2387ed863352172e14b6d6c6145dd7e8c76a8694cd5326e0971d805fdef84835')
            personal=m['personalBox']
            self.assertEqual(personal['bufferSha'],'9d6d8cd2a64744c4701ce31694fab3f4874e12796fa243777f5a66bead5e5745')
            self.assertEqual(p.sha((out/'PersonalBox.bin').read_bytes()),personal['bufferSha'])
            self.assertEqual(p.sha((out/'BoxNoise.rgba').read_bytes()),personal['noise']['sha'])
            self.assertEqual([v['id'] for v in personal['groups']],['coin','card','stone','tag','cube','chat','list','wall','ember','night'])
            self.assertEqual([sum(part['indices']['count']//3 for part in v['meshes']) for v in personal['groups']],[831,448,896,98,448,210,448,448,210,896])
            self.assertEqual((personal['legacyCount'],personal['trayCapacity'],personal['personalCapacity']),(12,13,12))
            fixtures=personal['contract']['fixtures']
            self.assertEqual(personal['contract']['importSHA'],'62f3c68a1dd2dffb4151ca8064b279266dd9b5d961f9673408e95843b9653edb')
            self.assertEqual(fixtures[0]['expected']['chosen'],[12,13])
            self.assertEqual(fixtures[1]['expected']['chosen'],[13])
            self.assertEqual(fixtures[1]['expected']['ids'][12],'expectations')
            self.assertIsNone(fixtures[2]['expected']);self.assertIsNone(fixtures[3]['expected'])
            self.assertEqual(fixtures[4]['expected']['shape'],'future-template')
            self.assertEqual(len(m['visualAudio']),18)
            self.assertEqual(sum(x['origin']=='official' and x['role']=='signalBed' for x in m['visualAudio']),17)
            self.assertEqual([x['sha'] for x in m['visualAudio'] if x['origin']=='bundledRain'],['df1e6d350dd101459c99c73d18f8e1d2b3d36ca3e993f75d30ed725490c0dd4e'])
            self.assertEqual({x['role'] for x in m['visualAudio']},{'signalBed','ambience'})
            self.assertTrue({r['assetSha'] for r in m['cueRecords']}.isdisjoint({r['sha'] for r in m['visualAudio']}))
            ring=m['relaxationRing']
            self.assertEqual(ring['settleSHA'],'c0a50f1b3a316a4e49a77b6377c5817502cea35bd688eb29d3d35d7a7f2117c9')
            self.assertEqual(ring['resonateSHA'],'f6814fbe20a6cd8b3782250dce4e7cb6070d7cb95231b93b2b1744fec20fc4d5')
            self.assertEqual(ring['thresholdSHA'],'8e6126acbf221026d41f09b080519c5fc645fa2c9116dd3462e406e3110f24df')
            self.assertEqual(ring['source'],'e6ab991f6f7e77339f2645d4cd07ebf8e4290fce')
            self.assertEqual(ring['recoveredSource'],'0efa7a698eb68bc7c48fa24be1044db1a5a9fa8e')
            self.assertEqual(ring['originalFixtureSHA'],'d86f689fc4de9a53339c3ba014ffab300a9d888f9b18c2d4639eebc4463dc993')
            self.assertEqual(m['currentRegularSource'],'e6ab991f6f7e77339f2645d4cd07ebf8e4290fce')
            self.assertEqual(ring['original'],'ef10646b1c5ca598677c5988609e955d74872234')
            self.assertEqual(ring['originalMotionSHA'],'c34abd4688e4973a494c7e86b9bacdc2b3f40012e0c5cb18f20573b026860298')
            self.assertEqual(p.sha((out/'PreparationSupine.webp').read_bytes()),ring['plate']['sha'])
            self.assertEqual(len(ring['trace']),36)
            self.assertEqual(sum(len(v['waveHeights'])==5 for v in ring['trace']),32)
            self.assertEqual(sum(v['phase']=='relax-overview' and not v['waveDepths'] and v['spiralSparks']==0 for v in ring['trace']),4)
            self.assertEqual(ring['depths']['relax-jaw-neck'],138)
            known=next(r for r in m['cueRecords'] if r['assetId']=='asset-6f093329c04d5da66924438f083d7fe68ef4a1496ae0125c7e58e2a176426e7e')
            self.assertEqual(next(c['phase'] for c in known['cues'] if c['startMs']<=255000<c['endMs']),'relax-jaw-neck')
            self.assertEqual(sum(c['scene']=='relaxation' for r in m['cueRecords'] for c in r['cues']),780)
            self.assertEqual(m['source'],'ba04111c766a362b9075165db6119d0afa85c87f')
            self.assertEqual(m['previousSource'],'20f97a09b816f167647a574cba9b3d7e72f18d5f')
            self.assertTrue(all(len(row)==5 and all(row) for row in m['paths']['copy'].values()))
            self.assertEqual(m['paths']['copy']['red'][0],'Red')
            self.assertEqual(m['paths']['copy']['red'][4],'红色')
            self.assertEqual(len(m['paths']['guide']['steps']),6)
            self.assertEqual(set(m['paths']['guide']['scenes']),{'surf','beach','forest','meadow','cave','passage','falls','aurora'})
            self.assertEqual(m['woods']['sourceSHA'],'a1d59a131ebb6b34b6c1bc29d74915f6a440ad1a8598f80b1f5a67ad6d4ea4b0')
            self.assertEqual(p.sha((out/'Paths-Woods.metal').read_bytes()),m['woods']['shader']['sha'])
            self.assertEqual(p.sha((out/'Paths-WoodsAtlas.json').read_bytes()),m['woods']['atlas']['sha'])
            self.assertEqual(m['woods']['atlas']['operations'],87743)
            self.assertEqual({k:[x['vertices'] for x in v] for k,v in m['woods']['scenes'].items()},{'forest':[77184,173088,148224],'meadow':[75714,38880,169920]})
            for layers in m['woods']['scenes'].values():
                for layer in layers:
                    self.assertEqual(p.sha((out/layer['file']).read_bytes()),layer['sha'])
                    self.assertEqual(layer['bytes'],layer['vertices']*32)
                    self.assertEqual(len(layer['offsets']),49)
            self.assertEqual(m['sea']['sourceSHA'],'7d2c8b30c096b25f470cb7db1d3662568105c8e5bafe76d0f9320333c6b90971')
            self.assertEqual((m['sea']['vertices'],m['sea']['indices']),(32319,191760))
            for name,row in m['sea']['files'].items():self.assertEqual(p.sha((out/name).read_bytes()),row['sha'])
            self.assertEqual(m['sea']['samples']['0']['floraSHA'],'2494d27bb1399c1e3881bd7733efa9c542774d4a19d3584d54692da4000af85a')
            self.assertEqual(m['sea']['samples']['137']['shadeSHA'],'437a2bff66d250449036b3de1490668e30cba1c68610a91bc36c71e46d7c1c9b')
            self.assertEqual(m['falls']['sourceSHA'],'560027cca9cfcc995d0c216004df077e86a2c554be6e179bf6c990342c3e5e6d')
            self.assertEqual(p.sha((out/'Paths-Falls.metal').read_bytes()),m['falls']['shader']['sha'])
            self.assertEqual({k:[x['vertices'] for x in v] for k,v in m['falls']['scenes'].items()},{'cave':[196608,6912,720],'passage':[211620,6912,720],'falls':[174720,6912,720]})
            for layers in m['falls']['scenes'].values():
                for layer in layers:
                    self.assertEqual(p.sha((out/layer['file']).read_bytes()),layer['sha'])
                    self.assertEqual(layer['bytes'],layer['vertices']*48)
            self.assertEqual({k:v['seed'] for k,v in m['cosmos'].items()},p.COSMOS_SEEDS)
            self.assertEqual({k:v['geometry']['sha'] for k,v in m['cosmos'].items()},{'stars':'42272b3d360a5aff25a90d37ce9c5143d168ee4b79828e1d2f2a21a9675c9f9a','nebula':'fa917e184ec0af33a42c8d298fd6f9ca0038ac4449551f57b4e00b6813cdcd75','lightTunnel':'5b1d7c59cdd314dd02a896e8903c5c44cb2f94423d8e065b2a45599b5976fe42'})
            for name,row in m['cosmos'].items():
                self.assertEqual(p.sha((out/f'Cosmos-{name}.webp').read_bytes()),row['plate']['sha'])
                self.assertEqual(p.sha((out/f'Cosmos-{name}.bin').read_bytes()),row['geometry']['sha'])
                self.assertEqual(row['geometry']['bytes'],32904)
            self.assertEqual(p.sha((out/'PathsNoise.rgba').read_bytes()),m['paths']['noise']['sha'])
            self.assertEqual(m['paths']['noise']['bytes'],512*512*4)
            self.assertEqual(m['paths']['skyKernelSHA'],'b57f658598111c748e6636cecb132232ef02c5f44852337314ec80191600879e')
            self.assertEqual(set(m['paths']['unsupportedScenes']),set())
            self.assertEqual(m['paths']['guide']['defaults']['21'],'aurora')
            self.assertEqual(p.sha((out/'PreparationSeated.webp').read_bytes()),m['preparationPlate']['sha'])
            self.assertEqual(sum(c['scene'] in ('focusTen','resonantTuning') for r in m['cueRecords'] for c in r['cues']),122)
            self.assertEqual({(c['scene'],c['phase']) for r in m['cueRecords'] for c in r['cues'] if c['scene'] in ('focusTen','resonantTuning')},{('focusTen','entry'),('focusTen','hold'),('resonantTuning','tuning'),('resonantTuning','hold')})
            self.assertEqual(len(m['box']['box']['groups']),12)
            self.assertEqual(len(m['box']['tokens']['groups']),13)
            self.assertEqual(len(m['modules']['systems']),15)
            self.assertEqual(len(m['modules']['barRecords']),12)
            self.assertEqual(m['modules']['barBytes'],12*2401*108)
            for name,row in m['modules']['systems'].items(): self.assertEqual(p.sha((out/name).read_bytes()),row['sha'])
            self.assertEqual(p.sha((out/'EnergyBar.bin').read_bytes()),m['modules']['barSha'])
            self.assertEqual(len(m['modules']['barMesh']['pos'])//3,880)
            self.assertEqual(len(m['modules']['barMesh']['indices'])//3,1680)
            self.assertEqual([c['id'] for c in m['modules']['barLesson']['cues']][6:11],['orange','yellow','green','blue','red'])
            samples=(out/'EnergyBar.bin').read_bytes()
            def frame(record,t):
                r=m['modules']['barRecords'][record];return struct.unpack_from('<27f',samples,r['offset']+round(t*30)*r['stride'])
            for t,color in [(24,'orange'),(29,'yellow'),(34,'green'),(39,'blue'),(44,'red')]:
                cue=next(c for c in m['modules']['barLesson']['cues'] if c['id']==color)
                expected_rgb=[int(cue['color'][i:i+2],16)/255 for i in (1,3,5)]
                for actual,expected in zip(frame('seated:right:motion',t)[14:17],expected_rgb): self.assertAlmostEqual(actual,expected,places=5)
            for t in [28,33,38,43,48]:
                for actual,expected in zip(frame('seated:right:motion',t)[14:17],[.8,.92,1]): self.assertAlmostEqual(actual,expected,places=5)
            self.assertGreater(frame('standing:left:motion',64)[19],.9)
            self.assertEqual(frame('standing:left:still',64)[23],0)
            self.assertNotEqual(frame('seated:left:motion',20)[:3],frame('seated:right:motion',20)[:3])
            self.assertEqual(set(m['box']['labels']),{'en-US','es','pt-BR','fr','zh-Hans'})
            for key in ['box','tokens']: self.assertEqual(p.sha((out/(key+'.bin')).read_bytes()),m['box'][key]['bufferSha'])
            self.assertEqual(sum(len(r['cues']) for r in m['cueRecords']),1161)
            for pose,n in m['poses'].items():
                self.assertEqual(p.sha((out/(pose+'.bin')).read_bytes()),n['bufferSha'])
                self.assertEqual(len(n['meshes']),4)
                self.assertEqual(len(n['points']),63)
                self.assertEqual(n['frame']['loopSeconds'],12)
            self.assertEqual([sum(v['indices']['count']//3 for v in m['poses'][pose]['meshes']) for pose in ('seated','standing','supine')],[92112,93864,93936])
    def test_remote_reachable_original_ring_fixture_equivalence(self):
        original=p.subprocess.run
        def no_historical_object(*args,**kwargs):
            if args and 'cat-file' in args[0] and p.ORIGINAL_RING_SOURCE+':lib/preparation_art.dart' in args[0]:return mock.Mock(returncode=1)
            return original(*args,**kwargs)
        with mock.patch.object(p.subprocess,'run',side_effect=no_historical_object):
            plate,ring=p.project_relaxation_ring(ROOT)
        self.assertEqual(ring['source'],'e6ab991f6f7e77339f2645d4cd07ebf8e4290fce')
        self.assertEqual(ring['originalFixtureSHA'],'d86f689fc4de9a53339c3ba014ffab300a9d888f9b18c2d4639eebc4463dc993')
        self.assertEqual(len(ring['trace']),36)
        self.assertEqual(p.sha(plate),ring['plate']['sha'])

    def test_wrong_identity_never_projects(self):
        raw=p.read_pin(ROOT,'lib/reviewed_preparation_cues.dart')
        catalog=json.loads((ROOT/'tvos/product/Resources/Recordings.json').read_bytes())
        for field,bad in [('sha256','0'*64),('id','asset-'+'0'*64),('manifestSHA256','f'*64),('duration',1.0)]:
            with self.subTest(field=field):
                changed=json.loads(json.dumps(catalog));changed['recordings'][0][field]=bad
                with self.assertRaises(ValueError): p.cues(raw,changed)
    def test_stages_only_unsigned_development_identity(self):
        path=ROOT/'tvos/product/stage_guided_development_payload.py'
        spec=importlib.util.spec_from_file_location('stage_payload',path)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        with tempfile.TemporaryDirectory() as directory:
            out=Path(directory)/'payload'; app=Path(directory)/'OCFTVProduct.app'
            with contextlib.redirect_stdout(io.StringIO()): p.project(ROOT,out)
            app.mkdir(); (app/'Info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier':'org.ocfproject.ocf'}))
            with self.assertRaisesRegex(ValueError,'identity'): m.stage(out,app)
            (app/'Info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier':'org.ocfproject.ocf.tvos.development'})); (app/'_CodeSignature').mkdir()
            with self.assertRaisesRegex(ValueError,'unsigned'): m.stage(out,app)
            (app/'_CodeSignature').rmdir()
            plate=out/'PreparationSeated.webp'; original=plate.read_bytes();plate.write_bytes(original[:-1]+bytes([original[-1]^1]))
            with self.assertRaisesRegex(ValueError,'preparation plate mismatch'): m.stage(out,app)
            plate.write_bytes(original)
            supine=out/'PreparationSupine.webp'; original=supine.read_bytes();supine.write_bytes(original[:-1]+bytes([original[-1]^1]))
            with self.assertRaisesRegex(ValueError,'Relaxation ring plate mismatch'): m.stage(out,app)
            supine.write_bytes(original)
            personal=out/'PersonalBox.bin';original=personal.read_bytes();personal.write_bytes(original[:-1]+bytes([original[-1]^1]))
            with self.assertRaisesRegex(ValueError,'Personal box source geometry mismatch'):m.stage(out,app)
            personal.write_bytes(original)
            noise=out/'PathsNoise.rgba'; original=noise.read_bytes();noise.write_bytes(original[:-1]+bytes([original[-1]^1]))
            with self.assertRaisesRegex(ValueError,'Paths noise mismatch'): m.stage(out,app)
            noise.write_bytes(original)
            field=out/'Cosmos-stars.bin';original=field.read_bytes();field.write_bytes(original[:-1]+bytes([original[-1]^1]))
            with self.assertRaisesRegex(ValueError,'Cosmos source mismatch'): m.stage(out,app)
            field.write_bytes(original)
            shader=out/'Paths-Falls.metal'; original=shader.read_bytes();shader.write_bytes(original+b' ' )
            with self.assertRaisesRegex(ValueError,'Falls shader mismatch'): m.stage(out,app)
            shader.write_bytes(original)
            script=out/'Paths-Coast.js';original=script.read_bytes();script.write_bytes(original+b' ')
            with self.assertRaisesRegex(ValueError,'Sea source mismatch'): m.stage(out,app)
            script.write_bytes(original)
            atlas=out/'Paths-WoodsAtlas.json';original=atlas.read_bytes();atlas.write_bytes(original+b' ')
            with self.assertRaisesRegex(ValueError,'Woods source mismatch'): m.stage(out,app)
            atlas.write_bytes(original)
            with contextlib.redirect_stdout(io.StringIO()): m.stage(out,app)
            self.assertEqual({f.name:p.sha(f.read_bytes()) for f in out.iterdir()}, {f.name:p.sha(f.read_bytes()) for f in (app/'GuidedNative').iterdir()})
            with self.assertRaisesRegex(ValueError,'refuse replacing'): m.stage(out,app)

    def test_mutated_pose_rejected_before_decoding(self):
        with self.assertRaisesRegex(ValueError,'pose hash'): p.project_mesh(b'fake','seated',[0,0,0])

if __name__=='__main__': unittest.main()

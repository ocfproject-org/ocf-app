# SPDX-License-Identifier: Apache-2.0
"""Offline tests for fail-closed staged driver selectors, not runtime proof."""
import hashlib,importlib.util,io,json,os,shlex,struct,subprocess,sys,unittest,tempfile
import xml.etree.ElementTree as ET
from PIL import Image, ImageDraw
import contextlib,shutil
from unittest import mock
from pathlib import Path
P=Path(__file__).resolve().parents[1];sys.path.insert(0,str(P))
spec=importlib.util.spec_from_file_location('migration_qa',P/'guided-android-migration-qa.py');M=importlib.util.module_from_spec(spec);spec.loader.exec_module(M)

# Offline evidence contract fixture only. It is not generated or used by the
# hosted native driver and may never be presented as actual migration proof.
import guided_android_migration_fixture as F


def fake_staged_evidence(root):
    inputs=root/'inputs';evidence=root/'evidence';inputs.mkdir(mode=0o700);evidence.mkdir(mode=0o700)
    r=F.fixture(inputs/'fixtures')
    shutil.copyfile(inputs/'fixtures'/'fixture-receipt.json',evidence/'fixture-receipt.json')
    def put(path,value):path.write_text(json.dumps(value)+'\n')
    progress={'scope':M.STAGED_SCOPE,'completed':'staged-one-scene-pass','details':{'audio_scene':M.SCENE,'full_22_slots_and_box':'NOT TESTED','actual_native_archive_union':True,'old_labs_guided_choices_unchanged':True}}
    put(evidence/'progress.json',progress)
    pairs={M.LABS_PACKAGE:'10209',M.RECEIVER_PACKAGE:'10210'};put(evidence/'installed-pair.json',pairs);put(evidence/'both-packages-preserved.json',pairs)
    hashes=[]
    for pair,pkg,version,code in [('labs',M.LABS_PACKAGE,'0.1.0-labs.30',5030),('ordinary',M.RECEIVER_PACKAGE,'0.1.0-alpha.990022',992022)]:
        raw=('test-only '+pair+' signed input').encode();digest=hashlib.sha256(raw).hexdigest();(inputs/(pair+'-qa.apk')).write_bytes(raw);hashes.append(digest+'  '+pair+'-qa.apk\n')
        put(evidence/(pair+'-installed-base-readback.json'),{'package':pkg,'version':version,'version_code':code,'primary_abi':'x86_64','guest_abi':'x86_64','uid':pairs[pkg],**M.verify_base_bytes(len(raw),digest,raw)})
    (inputs/'signed-pair.sha256').write_text(''.join(hashes))
    def files(path):
        raw=path.read_bytes();n=struct.unpack_from('<I',raw,8)[0];index=F.read_json(raw[12:12+n]);cursor=12+n;result={}
        for row in index['files']:
            result[row['path']]=raw[cursor:cursor+row['bytes']];cursor+=row['bytes']
        return result
    src=inputs/'fixtures'/'labs-seed.ocfbackup';dst=inputs/'fixtures'/'ordinary-collision-seed.ocfbackup'
    union=files(src)|files(dst);union['personal-accepted-takes.json']=F.js({'schemaVersion':1,'takes':r['destination_after_takes']})
    for phase,raw in [('labs-export',src.read_bytes()),('ordinary-before',dst.read_bytes()),('ordinary-post',F.archive(union))]:
        path=inputs/(phase+'.ocfbackup');path.write_bytes(raw);put(evidence/(phase+'-audit.json'),F.audit_backup(path,r,phase))
    prefs={'format':'ocf-guided-preferences','version':1,'preferences':{M.SCENE:{'schema':2,**r['selected_keys'],'bedGain':.42,'narrationGain':.81,'ambienceGain':.34,'masterGain':.72}}}
    for name in ('labs-guided','ordinary-guided','ordinary-cold','labs-post'):put(inputs/(name+'.json'),prefs)
    names={'labs-seed-review':M.LABS_PACKAGE,'labs-seed-restore':M.LABS_PACKAGE,'labs-export-saved':M.LABS_PACKAGE,'labs-guided-saved':M.LABS_PACKAGE,
           'ordinary-collision-seed-review':M.RECEIVER_PACKAGE,'ordinary-collision-seed-restore':M.RECEIVER_PACKAGE,'ordinary-before-saved':M.RECEIVER_PACKAGE,
           'missing-media-first':M.RECEIVER_PACKAGE,'labs-export-review':M.RECEIVER_PACKAGE,'labs-export-restore':M.RECEIVER_PACKAGE,'ordinary-post-saved':M.RECEIVER_PACKAGE,
           're-review-eligible':M.RECEIVER_PACKAGE,'reviewed-preferences-applied':M.RECEIVER_PACKAGE,'ordinary-guided-saved':M.RECEIVER_PACKAGE,
           'restored-detailed-native':M.RECEIVER_PACKAGE,'restored-audio-playing':M.RECEIVER_PACKAGE,'restored-audio-paused-seek':M.RECEIVER_PACKAGE,
           'ordinary-cold-saved':M.RECEIVER_PACKAGE,'labs-post-saved':M.LABS_PACKAGE}
    im=Image.new('RGB',(128,128),'#220000');ImageDraw.Draw(im).rectangle((0,0,63,127),fill='#0099ff');buf=io.BytesIO();im.save(buf,format='PNG');png=buf.getvalue()
    for name,pkg in names.items():
        xml=ET.Element('hierarchy');node=ET.SubElement(xml,'node',{'package':pkg,'class':'android.view.View','bounds':'[0,0][128,128]','enabled':'true'})
        if name=='restored-detailed-native':ET.SubElement(node,'node',{'package':pkg,'class':'android.webkit.WebView','bounds':'[0,0][128,128]','enabled':'true'})
        if name in ('restored-audio-playing','restored-audio-paused-seek'):ET.SubElement(node,'node',{'package':pkg,'class':'android.widget.SeekBar','bounds':'[65,20][75,45]','enabled':'true','text':'55%, 165.0 s'})
        if name in ('missing-media-first','re-review-eligible'):
            eligible=name=='re-review-eligible';ET.SubElement(node,'node',{'package':pkg,'class':'android.widget.CheckBox','bounds':'[10,10][100,100]','enabled':str(eligible).lower(),'checked':str(eligible).lower(),'text':M.ROW+'\n'+('New preference' if eligible else M.MISSING)})
        (evidence/(name+'.xml')).write_bytes(ET.tostring(xml,encoding='utf-8',xml_declaration=True));(evidence/(name+'.png')).write_bytes(png)
    return inputs,evidence

def node(pkg,cls,text,b='[10,10][100,100]',**kw):return {'package':pkg,'class':cls,'text':text,'enabled':'true','bounds':b,'_web':False,'_parent':'[0,0][200,100]','_role':None,'_role_bounds':'',**kw}
class MigrationGuardTests(unittest.TestCase):
    def test_system_pixel_launcher_anr_exact_close_only(self):
        title=node('android','android.widget.TextView',"Pixel Launcher isn't responding",**{'resource-id':'android:id/alertTitle'})
        close=node('android','android.widget.Button','Close app',**{'resource-id':'android:id/aerr_close'})
        wait=node('android','android.widget.Button','Wait',**{'resource-id':'android:id/aerr_wait'})
        self.assertIs(M.launcher_anr([title,close,wait]),close)
        self.assertIsNone(M.launcher_anr([dict(title,text="OCF Labs isn't responding"),close,wait]))
        self.assertIsNone(M.launcher_anr([dict(title,package=M.LABS_PACKAGE),close,wait]))
        for rows in ([title,wait],[title,dict(close,package=M.LABS_PACKAGE)],[title,close,dict(close)]):
            with self.assertRaises(AssertionError):M.launcher_anr(rows)
    def test_exact_installed_launcher_component_only(self):
        pkg=M.LABS_PACKAGE;self.assertEqual(M.launcher_component(('priority=0\n'+pkg+'/.MainActivity\n').encode(),pkg),pkg+'/.MainActivity')
        for raw in (b'No activity found',b'foreign/.Activity',b'android/.Settings',b''):
            with self.assertRaises(AssertionError):M.launcher_component(raw,pkg)
    def test_direct_start_recovers_only_one_system_launcher_anr(self):
        qa=M.QA.__new__(M.QA);qa.own=mock.Mock();qa.point=mock.Mock();qa.find=mock.Mock();qa.wait=mock.Mock(side_effect=[('system-launcher-anr',{'bounds':'[1,1][2,2]'}),('app',{})]);qa.shell=mock.Mock(side_effect=[b'',(M.LABS_PACKAGE+'/.MainActivity\n').encode(),b'Status: ok',b'Status: ok']);qa.launch(M.LABS_PACKAGE,cold=True)
        self.assertEqual(qa.point.call_count,1);self.assertEqual(qa.shell.call_count,4);self.assertTrue(all('monkey' not in call.args for call in qa.shell.call_args_list));qa.find.assert_called_once_with('Play')
    def test_document_exact_title_never_thumbnail_or_wrong_package(self):
        name='labs-seed.ocfbackup';good=node('com.google.android.documentsui','android.widget.TextView',name)
        preview=node('com.google.android.documentsui','android.widget.FrameLayout','Preview the file '+name)
        offscreen=node('com.google.android.documentsui','android.widget.TextView',name,'[0,0][0,0]')
        wrong=node(M.LABS_PACKAGE,'android.widget.TextView',name)
        self.assertIs(M.document([good,preview,wrong,offscreen],name),good)
        with self.assertRaises(AssertionError):M.document([preview,wrong,offscreen],name)
        with self.assertRaises(AssertionError):M.document([good,dict(good)],name)
    def test_review_exact_disabled_missing_checked_new_not_wrong_scene(self):
        pkg=M.RECEIVER_PACKAGE; missing=node(pkg,'android.widget.CheckBox',M.ROW+'\n'+M.MISSING,enabled='false',checked='false')
        self.assertIs(M.review_row([missing],pkg,M.MISSING,False),missing)
        for wrong in [dict(missing,enabled='true'),dict(missing,checked='true'),dict(missing,text='Energy Bar Tool · Audio choices\n'+M.MISSING),dict(missing,package=M.LABS_PACKAGE)]:
            with self.assertRaises(AssertionError):M.review_row([wrong],pkg,M.MISSING,False)
        new=node(pkg,'android.widget.CheckBox',M.ROW+'\nNew preference',checked='true')
        self.assertIs(M.review_row([new],pkg,'New preference',True),new)
    def test_real_role_scoped_library_button(self):
        pkg=M.LABS_PACKAGE;head=M.HEADINGS[0];h=node(pkg,'android.view.View',head,'[10,10][180,85]')
        correct=node(pkg,'android.widget.Button','Library','[20,30][80,60]',_role=head,_role_bounds=h['bounds'])
        wrong=node(pkg,'android.widget.Button','Library','[20,30][80,60]',_role=M.HEADINGS[1],_role_bounds=h['bounds'])
        self.assertIs(M.role_library([h,correct,wrong],pkg,head),correct)
        self.assertIsNone(M.role_library([h,wrong],pkg,head))
        with self.assertRaises(AssertionError):M.role_library([h,correct,dict(correct)],pkg,head)
    def test_native_continuous_level_value_first_and_full_track(self):
        pkg=M.LABS_PACKAGE
        row={'package':pkg,'_web':False,'class':'android.widget.SeekBar','enabled':'true','content-desc':'65 percent, Focus bed level','bounds':'[32,192][868,288]','_parent':'[32,192][868,288]','_viewport':'[0,160][900,1552]'}
        pattern=M.level_pattern('Focus bed level')
        self.assertEqual(M.level_slider_geometry([row],pkg,pattern,.42),(561,240,391,.65))
        label_first=row|{'content-desc':'Focus bed level, 65 percent'}
        self.assertEqual(M.level_slider_geometry([label_first],pkg,pattern,.42),(561,240,391,.65))
        for wrong in (row|{'content-desc':'65 percent, Narration volume'},row|{'content-desc':'65 percent'},row|{'content-desc':'101 percent, Focus bed level'},row|{'_web':True},row|{'enabled':'false'},row|{'package':M.RECEIVER_PACKAGE},row|{'bounds':'[32,192][130,288]','_parent':'[32,192][130,288]'}):
            with self.assertRaises(AssertionError):M.level_slider_geometry([wrong],pkg,pattern,.42)
        with self.assertRaises(AssertionError):M.level_slider_geometry([row,row],pkg,pattern,.42)
    def test_clipped_native_level_track_must_scroll_fully_visible(self):
        pkg=M.LABS_PACKAGE
        row={'package':pkg,'_web':False,'class':'android.widget.SeekBar','enabled':'true','content-desc':'24 percent, Background volume','bounds':'[32,1506][868,1552]','_parent':'[32,1506][868,1552]','_viewport':'[0,160][900,1552]'}
        pattern=M.level_pattern('Background volume')
        self.assertFalse(M.level_visible([row],pkg,pattern))
        with self.assertRaises(AssertionError):M.level_slider_geometry([row],pkg,pattern,.34)
        visible=row|{'bounds':'[32,1080][868,1176]','_parent':'[32,1080][868,1176]'}
        self.assertTrue(M.level_visible([visible],pkg,pattern))
        self.assertEqual(M.level_slider_geometry([visible],pkg,pattern,.34),(258,1128,332,.24))
    def test_slider_requires_real_native_role_and_geometry(self):
        pkg=M.RECEIVER_PACKAGE; good=node(pkg,'android.widget.SeekBar','50%, 150.0 s','[90,20][110,60]')
        pattern=r'(\d+)%,\s*\d+(?:\.\d+)?\s*s'
        self.assertEqual(M.slider_geometry([good],pkg,pattern,.55),(100,40,109,.5));self.assertEqual(M.actual_audio_seconds([good],pkg),150)
        for wrong in [dict(good,_web=True),dict(good,bounds='[0,0][0,0]'),dict(good,text='20%, 60.0 s'),dict(good,package=M.LABS_PACKAGE)]:
            with self.assertRaises(AssertionError):M.slider_geometry([wrong],pkg,pattern,.55)
    def test_staged_scope_rejects_wrong_raw_role_and_gain(self):
        r={'selected_keys':{'bed':'b','narration':'n','ambience':'a'}}; item={'schema':2,**r['selected_keys'],'bedGain':.42,'narrationGain':.81,'ambienceGain':.34,'masterGain':.72}
        M.audit_scene({M.SCENE:item},r)
        for src in [{M.SCENE:dict(item,narration='wrong')},{M.SCENE:dict(item,masterGain=1)},{M.SCENE:item,'audio.energyBar':item}]:
            with self.assertRaises(AssertionError):M.audit_scene(src,r)
    def test_single_monolithic_installed_base_path(self):
        pkg=M.LABS_PACKAGE;path=f'/data/app/~~Abc_123==/{pkg}-xY_z-456==/base.apk'
        self.assertEqual(M.single_base_apk(('package:'+path+'\r\n').encode(),pkg),path)
        for bad in ('package:'+path+'\npackage:/data/app/other/split.apk\n','package:'+path.replace(pkg,M.RECEIVER_PACKAGE),'package:'+path.replace('/base.apk','/split.apk'),'package:/data/data/'+pkg+'/base.apk','package:/data/app/../'+pkg+'-x/base.apk',''):
            with self.assertRaises(AssertionError):M.single_base_apk(bad.encode(),pkg)

    def test_installed_package_version_abi_uid_identity(self):
        pkg=M.LABS_PACKAGE;version='0.1.0-labs.30';code='5030'
        dump=f'  Package [{pkg}] (deadbeef):\n    versionCode={code} minSdk=24 targetSdk=36\n    versionName={version}\n    primaryCpuAbi=x86_64\n    secondaryCpuAbi=null\n'
        uid=f'package:{pkg} uid:10209\r\n'.encode();actual=M.installed_package_identity(dump,uid,pkg,version,code,'x86_64')
        self.assertEqual(actual,{'package':pkg,'version':version,'version_code':5030,'primary_abi':'x86_64','guest_abi':'x86_64','uid':'10209'})
        for bad in (dump.replace(pkg,M.RECEIVER_PACKAGE),dump.replace('primaryCpuAbi=x86_64','primaryCpuAbi=arm64-v8a'),dump.replace('secondaryCpuAbi=null','secondaryCpuAbi=arm64-v8a'),dump.replace('versionCode=5030','versionCode=5031'),dump.replace(version,'0.1.0-labs.31')):
            with self.assertRaises(AssertionError):M.installed_package_identity(bad,uid,pkg,version,code,'x86_64')
        with self.assertRaises(AssertionError):M.installed_package_identity(dump,uid.replace(pkg.encode(),M.RECEIVER_PACKAGE.encode()),pkg,version,code,'x86_64')
        with self.assertRaises(AssertionError):M.installed_package_identity(dump,uid,pkg,version,code,'arm64-v8a')

    def test_exact_readback_hash_size_and_bounded_input(self):
        raw=b'synthetic signed QA input only';h=hashlib.sha256(raw).hexdigest();r=M.verify_base_bytes(len(raw),h,raw)
        self.assertEqual(r,{'base_apk_count':1,'signed_input_sha256':h,'installed_base_sha256':h,'readback_bytes':len(raw),'match':True})
        for size,digest,data in [(len(raw),h,raw[:-1]),(len(raw),h,raw+b'x'),(len(raw),h,b'x'+raw[1:]),(len(raw),'0'*64,raw),(M.MAX_QA_APK_BYTES+1,h,b'')]:
            with self.assertRaises(AssertionError):M.verify_base_bytes(size,digest,data)
        driver=(P/'guided-android-migration-qa.py').read_text();self.assertIn("self.adb('exec-out','head','-c',str(expected_size+1),base,timeout=180)",driver)
        self.assertIn('pairs==self.installed',driver);self.assertNotIn('write_bytes(raw);del raw',driver)

    def test_tv_guard_exact_reviewed_blob_set_not_path_only(self):
        runner=(P/'run-android-migration-hosted-qa.sh').read_text()
        expected={'packaging/tests/test_tv_disposable_recon.py':'b1bd3c40200a7c8b5b99c0bec53bd37ac684d30d','packaging/tv_disposable_dpad_qa.py':'9a2c96a0d80b06dfc8c8bbcf9851c4f3cb7c3fec','packaging/tv_disposable_recon.py':'947beef98fd20542e48f2b00728b38c5997202e6'}
        for path,blob in expected.items():self.assertIn(path+') verify_tv_blob "$path" '+blob,runner)
        self.assertIn('100644 blob $blob',runner);self.assertIn('tv_changed == 0 || $tv_changed == 3',runner)
        self.assertNotIn('packaging/**',runner);self.assertNotIn('packaging/tests/**',runner)

    def test_dropped_runner_identity_and_all_capsets(self):
        status='CapInh:\t0000000000000000\nCapPrm:\t0\nCapEff:\t0\nCapBnd:\t0\nCapAmb:\t0\nNoNewPrivs:\t1\n'
        M.dropped_identity(1234,1234,1234,1234,[],status,1234,1234)
        for bad in (status.replace('CapBnd:\t0','CapBnd:\t1'),status.replace('NoNewPrivs:\t1','NoNewPrivs:\t0'),status.replace('CapAmb:\t0\n','')):
            with self.assertRaises(AssertionError):M.dropped_identity(1234,1234,1234,1234,[],bad,1234,1234)
        for uid,gid,euid,egid,groups in [(0,1234,0,1234,[]),(1234,1234,0,1234,[]),(1234,1234,1234,0,[]),(1234,1234,1234,1234,[27])]:
            with self.assertRaises(AssertionError):M.dropped_identity(uid,gid,euid,egid,groups,status,1234,1234)

    def test_namespace_helper_actual_shell_payloads_parse_without_privileged_execution(self):
        helper=(P/'guided-hosted-isolated-netns.sh').read_text()
        # Intercept the outer sudo command in a disposable copy. No actual
        # sudo, unshare, KVM, root or device operation in this unit test.
        with tempfile.TemporaryDirectory() as d:
            folder=Path(d);capture=folder/'capture.py';capture.write_text('import json,sys;print(json.dumps(sys.argv[1:]))')
            fake=helper.replace('/usr/bin/sudo -n',f'/usr/bin/python3 {capture} -n',1)
            start=fake.index('uid=$(/usr/bin/id -u)');end=fake.index('\n[[ $uid',start)
            fake=fake[:start]+"uid=1234; gid=1234; host_ns=net:[12345]"+fake[end:]
            fake=fake.replace('[[ -c /dev/kvm && -r /dev/kvm && -w /dev/kvm ]] || { echo', 'true || { echo',1)
            script=folder/'helper.sh';script.write_text(fake)
            env={**os.environ,'GITHUB_ACTIONS':'true','RUNNER_TEMP':d}
            outer=subprocess.run(['/bin/bash',str(script),'--preflight'],env=env,check=True,capture_output=True,text=True,timeout=5)
            argv=json.loads(outer.stdout);self.assertIn('/usr/bin/unshare',argv);self.assertIn('--net',argv);self.assertNotIn('--user',argv)
            root_code=argv[argv.index('-c')+1];subprocess.run(['/bin/bash','-n','-c',root_code],check=True)
            words=shlex.split(root_code[root_code.index('exec /usr/bin/setpriv'):]);drop_code=words[words.index('-c')+1]
            subprocess.run(['/bin/bash','-n','-c',drop_code],check=True)
            self.assertIn('/usr/sbin/ip link set lo up',root_code);self.assertNotIn('exec /bin/bash --noprofile --norc -s',root_code.split('exec /usr/bin/setpriv')[0])
            for flag in ('--clear-groups','--bounding-set=-all','--inh-caps=-all','--ambient-caps=-all','--no-new-privs'):
                self.assertIn(flag,words)
            for text in ('NoNewPrivs','Cap(Inh|Prm|Eff|Bnd|Amb)','ip -4 route show default','ip -6 route show default','exec /bin/bash --noprofile --norc -s'):
                self.assertIn(text,drop_code)
            # Failure of namespace creation is held; no fallback or workload.
            capture.write_text('raise SystemExit(17)')
            denied=subprocess.run(['/bin/bash',str(script),'--preflight'],env=env,capture_output=True,text=True,timeout=5)
            self.assertNotEqual(denied.returncode,0);self.assertIn('Held: private network namespace creation',denied.stdout)

    def test_job_token_only_four_metadata_steps_no_permission_expansion_or_native_inheritance(self):
        workflow=(P.parent/'.github/workflows/guided-android-migration-qualification.yml').read_text()
        self.assertIn('permissions:\n  contents: read\n',workflow);self.assertNotIn('pull-requests: write',workflow);self.assertNotIn('secrets.',workflow)
        # Explicit step env only. No top/job-level PR token or build/guest env.
        blocks=workflow.split('      - name: ');token=[b for b in blocks if 'OCF_HELD_PR_READ_TOKEN:' in b]
        self.assertEqual(len(token),4);self.assertEqual(workflow.count('${{ github.token }}'),4)
        for b in token:
            self.assertIn('OCF_HELD_PR_READ_TOKEN: ${{ github.token }}',b);self.assertIn('--use-job-pr-read-token',b)
            self.assertNotIn('run-android-migration-hosted-qa.sh',b);self.assertNotIn('sdkmanager',b);self.assertNotIn('sudo ',b)
        for phase in ('build','guest'):
            b=next(b for b in blocks if 'run-android-migration-hosted-qa.sh --'+phase in b)
            self.assertNotIn('OCF_HELD_PR_READ_TOKEN',b);self.assertIn(f'steps.{phase}_live.outputs.live_source',b);self.assertIn(f'steps.{phase}_live.outputs.live_verified_epoch',b)
        self.assertIn('Always remove disposable build and signed QA inputs',workflow)
        runner=(P/'run-android-migration-hosted-qa.sh').read_text()
        self.assertIn('--check-migration-phase-proof "$mode"',runner);self.assertNotIn('--use-job-pr-read-token',runner)
        self.assertIn('build-ready.txt',runner);self.assertIn('signed-pair.sha256',runner);self.assertIn('sha256sum --strict -c signed-pair.sha256',runner)
        self.assertIn('rm -f -- "$key"; unset pass',runner);self.assertIn('cleanup_inputs EXIT',runner)
        # Exercise only the exact simple shell credential guard in a copied
        # fragment, without running any native or privileged script.
        guard=next(line for line in runner.splitlines() if 'credential unexpectedly inherited' in line)
        for name in ('OCF_HELD_PR_READ_TOKEN','GITHUB_TOKEN','GH_TOKEN'):
            env={k:v for k,v in os.environ.items() if k not in ('OCF_HELD_PR_READ_TOKEN','GITHUB_TOKEN','GH_TOKEN')}
            allowed=subprocess.run(['/bin/bash','-c',guard],env=env,capture_output=True,text=True,timeout=5);self.assertEqual(allowed.returncode,0)
            denied=subprocess.run(['/bin/bash','-c',guard],env=env|{name:'synthetic_test_value'},capture_output=True,text=True,timeout=5);self.assertNotEqual(denied.returncode,0);self.assertNotIn('synthetic_test_value',denied.stdout+denied.stderr)

    def test_workflow_and_script_declare_held_scope(self):
        root=P.parent; workflow=(root/'.github/workflows/guided-android-migration-qualification.yml').read_text(); runner=(P/'run-android-migration-hosted-qa.sh').read_text()
        for token in ('types: [edited]','contents: read','persist-credentials: false','--route-lane android-migration','--expect-platform android-migration','ocfproject-org/ocf-app-labs','e087e8bd49fe42efd0a73740ace7cf31abdb8ba2','guided-migration-evidence'):
            self.assertIn(token,workflow)
        for token in ('workflow_dispatch:','pull_request_target:','secrets.'):
            self.assertNotIn(token,workflow)
        for token in ('guided-hosted-isolated-netns.sh" --run','-accel on','--one-device OCF_MIGRATION_NO_PHYSICAL_USB_DEVICE','rm -f -- "$key"','git -C "$root" merge-base --is-ancestor'):
            self.assertIn(token,runner)
        self.assertNotIn('-no-accel',runner);self.assertNotIn('release upload',runner)
        self.assertIn('guided-hosted-isolated-netns.sh --preflight',workflow)
        self.assertIn('guided-migration-preflight-evidence',workflow)
        helper=(P/'guided-hosted-isolated-netns.sh').read_text()
        for forbidden in ('--map-root-user','sysctl','apparmor','--preserve-env'):
            self.assertNotIn(forbidden,helper)
    def test_guest_file_launch_prevents_silent_stdin_script_truncation(self):
        # Benign reproduction only: no helper, sudo, namespace, ADB or guest.
        program='echo START\ncat >/dev/null\necho REQUIRED_FINAL_WITNESS\n'
        old=subprocess.run(['/bin/bash','--noprofile','--norc','-s'],input=program,text=True,capture_output=True,timeout=5)
        self.assertEqual(old.returncode,0);self.assertEqual(old.stdout.strip(),'START')
        runner=(P/'run-android-migration-hosted-qa.sh').read_text()
        launcher=runner.split("<<'LAUNCHER'\n",1)[1].split('\nLAUNCHER',1)[0]
        self.assertEqual(launcher,'exec /bin/bash --noprofile --norc "$2/guest-program.sh" "$1" "$2" "$3" </dev/null')
        self.assertIn('(set -o noclobber; cat > "$guest_program")',runner);self.assertIn('! -L $guest_program && -O $guest_program',runner)
        self.assertGreater(runner.index('--verify-evidence'),runner.index('\nLAUNCHER\n'))
        with tempfile.TemporaryDirectory() as d:
            directory=Path(d);(directory/'guest-program.sh').write_text(program)
            new=subprocess.run(['/bin/bash','--noprofile','--norc','-s','--',d,d,d],input=launcher+'\n',text=True,capture_output=True,timeout=5)
            self.assertEqual(new.returncode,0);self.assertEqual(new.stdout.strip().splitlines(),['START','REQUIRED_FINAL_WITNESS'])

    def test_parent_requires_terminal_actual_staged_evidence_and_writes_bounded_receipt(self):
        with tempfile.TemporaryDirectory() as d:
            inputs,evidence=fake_staged_evidence(Path(d))
            result=M.staged_receipt(inputs,evidence,M.RECEIVER_SOURCE)
            self.assertEqual(result['completed'],'staged-one-scene-pass');self.assertEqual(result['details']['full_22_slots_and_box'],'NOT TESTED');self.assertEqual(len(result['ui_witnesses']),19);self.assertEqual(len(result['installed_readbacks']),2);self.assertIs(result['full_migration_or_release_admission'],False)
            # Exercise the same standalone token-free CLI used by the parent
            # runner, with only synthetic offline fixtures and no device.
            env={**os.environ,'OCF_MIGRATION_RECEIVER_SOURCE':M.RECEIVER_SOURCE,'PYTHONDONTWRITEBYTECODE':'1'}
            command=['/usr/bin/python3',str(P/'guided-android-migration-qa.py'),'--verify-evidence',str(inputs),str(evidence),M.RECEIVER_SOURCE]
            cli=subprocess.run(command,env=env,capture_output=True,text=True,timeout=10)
            self.assertEqual(cli.returncode,0,cli.stderr);self.assertEqual(json.loads((evidence/M.WITNESS_NAME).read_text()),result);self.assertLess((evidence/M.WITNESS_NAME).stat().st_size,32*1024)
            self.assertNotEqual(subprocess.run(command,env=env,capture_output=True,text=True,timeout=10).returncode,0)

    def test_parent_gate_rejects_missing_corrupt_foreign_and_false_green_receipts(self):
        with tempfile.TemporaryDirectory() as d:
            inputs,evidence=fake_staged_evidence(Path(d))
            def reject(path,changed):
                original=path.read_bytes();path.unlink()
                try:
                    if changed is not None:path.write_bytes(changed)
                    with self.assertRaises(Exception):M.staged_receipt(inputs,evidence,M.RECEIVER_SOURCE)
                    self.assertFalse((evidence/M.WITNESS_NAME).exists())
                finally:
                    if path.exists():path.unlink()
                    path.write_bytes(original)
            progress=evidence/'progress.json';correct=json.loads(progress.read_text())
            reject(progress,None);reject(progress,b'{broken');reject(progress,json.dumps(correct|{'completed':'side-by-side-installed'}).encode());reject(progress,json.dumps(correct|{'details':correct['details']|{'full_22_slots_and_box':'TESTED'}}).encode());reject(progress,json.dumps(correct|{'details':correct['details']|{'actual_native_archive_union':1}}).encode())
            witness=evidence/'labs-installed-base-readback.json';got=json.loads(witness.read_text());reject(witness,json.dumps(got|{'installed_base_sha256':'0'*64}).encode());reject(inputs/'labs-qa.apk',b'changed')
            reject(evidence/'both-packages-preserved.json',json.dumps({M.LABS_PACKAGE:'10209',M.RECEIVER_PACKAGE:'10209'}).encode());reject(evidence/'ordinary-post-audit.json',None);reject(inputs/'ordinary-post.ocfbackup',b'wrong backup')
            reject(inputs/'ordinary-cold.json',b'{"format":"ocf-guided-preferences","version":1,"preferences":{}}')
            reject(evidence/'missing-media-first.xml',b'<?xml version="1.0"?><hierarchy><node package="foreign" bounds="[0,0][50,50]"/></hierarchy>');reject(evidence/'restored-detailed-native.png',b'not a png')
            fixture=evidence/'fixture-receipt.json';r=json.loads(fixture.read_text());reject(fixture,json.dumps(r|{'receiver_revision':'a'*40}).encode())
            (evidence/'failure.json').write_text('{}')
            with self.assertRaises(SystemExit) as caught:M.verify_evidence_cli(inputs,evidence,M.RECEIVER_SOURCE)
            self.assertEqual(str(caught.exception),'Held: mandatory staged runtime witness absent or invalid');self.assertFalse((evidence/M.WITNESS_NAME).exists());(evidence/'failure.json').unlink()
            original=progress.read_bytes();progress.unlink();(inputs/'prior-progress.json').write_bytes(original);progress.symlink_to(inputs/'prior-progress.json')
            with self.assertRaises(Exception):M.staged_receipt(inputs,evidence,M.RECEIVER_SOURCE)
            progress.unlink();progress.write_bytes(original)
            with self.assertRaises(Exception):M.staged_receipt(inputs,evidence,'a'*40)
            self.assertEqual(M.staged_receipt(inputs,evidence,M.RECEIVER_SOURCE)['completed'],'staged-one-scene-pass')
    def test_document_picker_waits_for_fresh_expected_root_after_transient_empty_dump(self):
        # Exact isolated driver with only own/shell/adb mocked, no actual device.
        # First empty dump models the observed transition in hosted run 52612912895.
        def xml(pkg,text,cls='android.widget.TextView'):
            top=ET.Element('hierarchy');ET.SubElement(top,'node',{'package':pkg,'class':cls,'text':text,'enabled':'true','bounds':'[1,1][100,100]'})
            return ET.tostring(top,encoding='utf-8',xml_declaration=True)
        with tempfile.TemporaryDirectory() as d:
            q=object.__new__(M.QA);q.e=Path(d);q.package=M.LABS_PACKAGE
            q.own=mock.Mock();q.shell=mock.Mock(return_value=b'')
            picker='com.google.android.documentsui';old=xml(M.LABS_PACKAGE,'App backup and restore');root=xml(picker,'Show roots','android.widget.ImageButton');downloads=xml(picker,'Downloads')
            q.adb=mock.Mock(side_effect=[b'',old,root,downloads,downloads]);q.point=mock.Mock()
            with mock.patch.object(M.time,'sleep'):
                q.download_root()
            self.assertEqual(q.point.call_count,2)
            self.assertEqual([M.label(call.args[0]) for call in q.point.call_args_list],['Show roots','Downloads'])
            self.assertEqual(q.own.call_count,5)
            self.assertEqual((q.e/'last-ui.xml').read_bytes(),downloads)

    def test_persistent_invalid_or_foreign_picker_capture_never_taps(self):
        def xml(pkg,text):
            top=ET.Element('hierarchy');ET.SubElement(top,'node',{'package':pkg,'class':'android.widget.TextView','text':text,'enabled':'true','bounds':'[1,1][100,100]'})
            return ET.tostring(top,encoding='utf-8',xml_declaration=True)
        stale=xml('com.google.android.documentsui','Downloads')
        for raw in (b'',b'<?xml version="1.0"?><hierarchy><node',xml(M.LABS_PACKAGE,'Downloads'),xml('foreign.package','Show roots')):
            with self.subTest(raw=raw[:40]),tempfile.TemporaryDirectory() as d:
                q=object.__new__(M.QA);q.e=Path(d);q.package=M.LABS_PACKAGE;q.own=mock.Mock();q.shell=mock.Mock(return_value=b'');q.adb=mock.Mock(return_value=raw);q.point=mock.Mock()
                (q.e/'last-ui.xml').write_bytes(stale)
                with mock.patch.object(M.time,'sleep'),self.assertRaisesRegex(AssertionError,'Bounded fresh UI readiness failed'):
                    q.download_root()
                self.assertEqual(q.own.call_count,5);self.assertEqual(q.adb.call_count,5);q.point.assert_not_called()
                if raw in (b'',b'<?xml version="1.0"?><hierarchy><node'):
                    self.assertEqual((q.e/'last-ui.xml').read_bytes(),stale)
                else:self.assertEqual((q.e/'last-ui.xml').read_bytes(),raw)

    def test_picker_capture_command_failure_retries_capture_only_and_already_downloads_never_taps(self):
        top=ET.Element('hierarchy');ET.SubElement(top,'node',{'package':'com.android.documentsui','class':'android.widget.TextView','text':'Downloads','enabled':'true','bounds':'[1,1][100,100]'})
        down=ET.tostring(top,encoding='utf-8',xml_declaration=True)
        with tempfile.TemporaryDirectory() as d:
            q=object.__new__(M.QA);q.e=Path(d);q.package=M.RECEIVER_PACKAGE;q.own=mock.Mock();q.point=mock.Mock()
            q.shell=mock.Mock(side_effect=[b'',subprocess.SubprocessError('temporary dump'),b'',b'',b'',b'']);q.adb=mock.Mock(return_value=down)
            with mock.patch.object(M.time,'sleep'):q.download_root()
            self.assertEqual(q.own.call_count,3);self.assertEqual(q.adb.call_count,2);q.point.assert_not_called()

    def test_identity_failure_is_never_retried_as_a_ui_capture_and_foreign_scroll_never_swipes(self):
        with tempfile.TemporaryDirectory() as d:
            q=object.__new__(M.QA);q.e=Path(d);q.package=M.LABS_PACKAGE;q.own=mock.Mock(side_effect=AssertionError('wrong disposable guest'));q.shell=mock.Mock();q.adb=mock.Mock();q.point=mock.Mock()
            with self.assertRaisesRegex(AssertionError,'wrong disposable guest'):q.download_root()
            q.own.assert_called_once();q.shell.assert_not_called();q.adb.assert_not_called();q.point.assert_not_called()
            top=ET.Element('hierarchy');ET.SubElement(top,'node',{'package':'foreign.package','class':'android.widget.TextView','text':'Wrong page','enabled':'true','bounds':'[1,1][100,100]'})
            q.own=mock.Mock();q.shell=mock.Mock(return_value=b'');q.adb=mock.Mock(return_value=ET.tostring(top,encoding='utf-8',xml_declaration=True));q.swipe=mock.Mock()
            with mock.patch.object(M.time,'sleep'),self.assertRaisesRegex(AssertionError,'Bounded fresh UI readiness failed'):
                q.scroll_find('Target')
            self.assertEqual(q.own.call_count,5);q.swipe.assert_not_called()

if __name__=='__main__':unittest.main()

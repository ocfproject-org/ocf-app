import re
# SPDX-License-Identifier: Apache-2.0
"""Offline full-scope plan/selector/source guard tests, not runtime proof."""
import copy,importlib.util,json,sys,tempfile,unittest
from pathlib import Path
from unittest import mock
P=Path(__file__).resolve().parents[1];sys.path.insert(0,str(P))
import guided_android_full_migration_plan as F
from guided_android_migration_fixture import SLOTS,audit_preferences
spec=importlib.util.spec_from_file_location('full_qa',P/'guided-android-full-migration-qa.py');D=importlib.util.module_from_spec(spec);spec.loader.exec_module(D)

# Synthetic in-memory test objects only; never pushed to app or used as the
# actual source/receiver export. Actual witness must create every UI slot.
def synthetic_wire():
    r={'selected_keys':{'bed':'b','narration':'n','ambience':'a'}};src={'energyBall':{'color':'lilac','size':'open'},'conversionBox':{'style':'stoneCoffer','material':'metal'},'rebal':{'direction':'leftToRight'},'centers':{'mode':'progressive'},'stillwater':{'pose':'standing'},'paths':{'schema':'ocf-paths-private-v1','map':{'last':'free','duration':300,'views':{'free':{'id':'forest'}},'pins':{'prep':{'id':'forest'}}},'off':['focus.10'],'foreground':{'part.energy-ball':'forest'}},'motion.box':{'schema':1,'reduce':True},'motion.trip':{'schema':1,'reduce':True}}
    for scene,(minutes,loop) in F.PACE.items():src['pacing.'+scene]={'schema':1,'seconds':minutes*60,'loop':loop}
    for scene,targets in F.AUDIO.items():src['audio.'+scene]={'schema':2,**r['selected_keys'],**dict(zip(F.GAINS,targets)),'durationSeconds':targets[4]*60}
    pre={'energyBall':{'color':'white','size':'close'}};return src,pre,r

def node(text,cls='android.view.View',pkg=None,enabled=True,checked=None,b='[10,10][190,80]',web=False,parent='[0,0][200,100]'):
    n={'package':pkg or D.RECEIVER_PACKAGE,'class':cls,'content-desc':text,'bounds':b,'enabled':str(enabled).lower(),'clickable':'true','_web':web,'_parent':parent}
    if checked is not None:n['checked']=str(checked).lower()
    return n

class FullWitnessTests(unittest.TestCase):
    def test_exact_22_unique_rows_and_nine_distinct_pacing_plans(self):
        self.assertEqual(len(SLOTS),22);self.assertEqual(len({F.row_label(x) for x in SLOTS}),22);self.assertEqual(len(F.PACE),9);self.assertEqual(len(set(F.PACE.values())),9);self.assertEqual(len(F.AUDIO),5)
        self.assertEqual(F.row_label('audio.conversionBox3D'),'Detailed conversion box · Audio choices');self.assertEqual(F.row_label('motion.box'),'Energy Conversion Box · Motion')
    def test_actual_source_plan_rejects_missing_wrong_role_scene_duration_or_paths(self):
        src,pre,r=synthetic_wire();self.assertTrue(F.audit_source(src,r)['actual_source_plan_verified']);self.assertEqual(set(src),SLOTS)
        for bad in (dict(src,**{'audio.paths':dict(src['audio.paths'],bed='wrong')}),dict(src,**{'audio.focusFlight':dict(src['audio.focusFlight'],durationSeconds=999)}),dict(src,**{'pacing.cueExample':{'schema':1,'seconds':600,'loop':True}}),dict(src,**{'motion.box':{'schema':1,'reduce':False}}),dict(src,**{'paths':dict(src['paths'],foreground={})}),dict(src,**{'audio.energyBar':dict(src['audio.energyBar'],masterGain=1)})):
            with self.assertRaises(AssertionError):F.audit_source(bad,r)
        missing=dict(src);del missing['pacing.rebal']
        with self.assertRaises(AssertionError):F.audit_source(missing,r)
    def test_review_missing_cancel_existing_retry_exact_counts(self):
        src,pre,r=synthetic_wire();first=F.audit_destination_pre(src,pre);self.assertEqual(sum(x['state']==F.MISSING for x in first.values()),5);self.assertEqual(sum(x['state']==F.NEW for x in first.values()),16);self.assertEqual(first['energyBall']['state'],F.EXISTING)
        ready=F.expected_review(src,pre,True);self.assertEqual(sum(x['state']==F.NEW for x in ready.values()),21);self.assertEqual(sum(x['state']==F.MISSING for x in ready.values()),0)
        before=dict(pre,**{'pacing.energyBall':src['pacing.energyBall']});review=F.expected_review(src,before,True);self.assertEqual(review['pacing.energyBall']['state'],F.IDENTICAL);self.assertEqual(sum(x['state']==F.NEW for x in review.values()),20)
        for bad in (dict(pre,**{'audio.paths':src['audio.paths']}),{'energyBall':src['energyBall']}):
            with self.assertRaises(AssertionError):F.expected_review(src,bad,False)
    def test_exact_wire_union_cold_and_old_source_audit_is_not_prefilled_app_data(self):
        src,pre,r=synthetic_wire();after=src|pre
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);paths=[]
            for i,obj in enumerate((src,pre,after,after,src)):
                p=root/f'{i}.json';p.write_text(json.dumps({'format':'ocf-guided-preferences','version':1,'preferences':obj}));paths.append(p)
            self.assertTrue(audit_preferences(r,*paths)['verified'])
            paths[3].write_text(json.dumps({'format':'ocf-guided-preferences','version':1,'preferences':src}))
            with self.assertRaises(ValueError):audit_preferences(r,*paths)
    def test_full_review_selector_exact_state_enabled_checked_role(self):
        src,pre,_=synthetic_wire();exp=F.expected_review(src,pre,False)['audio.paths'];good=node(exp['label']+'\n'+exp['state'],'android.widget.CheckBox',enabled=False,checked=False)
        self.assertIs(D.review_node([good],D.RECEIVER_PACKAGE,exp),good)
        for bad in [dict(good,checked='true'),dict(good,enabled='true'),dict(good,package=D.LABS_PACKAGE),dict(good,**{'content-desc':'Paths · Appearance / scene\n'+exp['state']}),dict(good,bounds='[0,0][0,0]')]:
            with self.assertRaises(AssertionError):D.review_node([bad],D.RECEIVER_PACKAGE,exp)
    def test_full_ownership_retries_only_exact_read_only_service_timeout(self):
        timeout={'operation':'shell-fixed-probe','category':'timeout','returncode':None,'safe_phrases':[],'stdout_bytes':0,'stderr_bytes':0}
        q=object.__new__(D.FullQA)
        with mock.patch.object(D.time,'sleep'):
            with mock.patch.object(D.M.QA,'own',side_effect=[D.CommandFailure(timeout),None]) as check:
                D.FullQA.own(q)
                self.assertEqual(check.call_count,2)
            with mock.patch.object(D.M.QA,'own',side_effect=[D.CommandFailure(timeout),D.CommandFailure(timeout)]) as check:
                with self.assertRaises(D.CommandFailure):D.FullQA.own(q)
                self.assertEqual(check.call_count,2)
            for error in (AssertionError('Wrong guest'),D.CommandFailure(dict(timeout,operation='shell-getprop')),D.CommandFailure(dict(timeout,category='device-offline')),D.CommandFailure(dict(timeout,stdout_bytes=1)),D.CommandFailure(dict(timeout,safe_phrases=['device offline']))):
                with mock.patch.object(D.M.QA,'own',side_effect=error) as check:
                    with self.assertRaises(type(error)):D.FullQA.own(q)
                    self.assertEqual(check.call_count,1)
    def test_exact_launcher_resolution_retry_is_read_only_and_reowns_guest(self):
        timeout={'operation':'shell-cmd','category':'timeout','returncode':None,'safe_phrases':[],'stdout_bytes':0,'stderr_bytes':0}
        q=object.__new__(D.FullQA);q.package=D.LABS_PACKAGE
        args=('cmd','package','resolve-activity','--brief','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-p',q.package)
        with mock.patch.object(q,'own') as own,mock.patch.object(D.M.QA,'shell',side_effect=[D.CommandFailure(timeout),b'valid']) as call:
            self.assertEqual(q.shell(*args),b'valid');self.assertEqual(call.call_count,2);own.assert_called_once()
        with mock.patch.object(q,'own',side_effect=AssertionError('wrong guest')),mock.patch.object(D.M.QA,'shell',side_effect=D.CommandFailure(timeout)) as call:
            with self.assertRaises(AssertionError):q.shell(*args)
            self.assertEqual(call.call_count,1)
        with mock.patch.object(q,'own') as own,mock.patch.object(D.M.QA,'shell',side_effect=D.CommandFailure(timeout)) as call:
            with self.assertRaises(D.CommandFailure):q.shell(*args)
            self.assertEqual(call.call_count,2);own.assert_called_once()
        for wrong in (('am','force-stop',q.package),args[:-1]+(D.RECEIVER_PACKAGE,),('cmd','package','list','packages')):
            with mock.patch.object(q,'own') as own,mock.patch.object(D.M.QA,'shell',side_effect=D.CommandFailure(timeout)) as call:
                with self.assertRaises(D.CommandFailure):q.shell(*wrong)
                own.assert_not_called();self.assertEqual(call.call_count,1)
        for error in (dict(timeout,stdout_bytes=1),dict(timeout,safe_phrases=['device offline']),dict(timeout,category='device-offline')):
            with mock.patch.object(q,'own') as own,mock.patch.object(D.M.QA,'shell',side_effect=D.CommandFailure(error)) as call:
                with self.assertRaises(D.CommandFailure):q.shell(*args)
                own.assert_not_called();self.assertEqual(call.call_count,1)
    def test_full_fresh_retries_a_complete_read_only_dump_timeout(self):
        class Witness(D.FullQA):
            def nodes(self):
                self.calls+=1
                if self.calls==1:
                    self.now+=35
                    raise D.M.FreshUiUnavailable('transient read-only dump timeout')
                return ['fresh']
        q=object.__new__(Witness);q.calls=0;q.now=0
        with mock.patch.object(D.M.time,'monotonic',side_effect=lambda:q.now), mock.patch.object(D.M.time,'sleep',side_effect=lambda wait:setattr(q,'now',q.now+wait)):
            self.assertEqual(q.fresh(lambda rows:rows),['fresh'])
        self.assertEqual(q.calls,2)
        # A failed ownership check is not a transient accessibility observation.
        with mock.patch.object(q,'nodes',side_effect=AssertionError('wrong disposable guest')):
            with self.assertRaisesRegex(AssertionError,'wrong disposable guest'):q.fresh(lambda rows:rows)

    def test_detailed_pacing_scrolls_native_transport_and_rejects_ambiguity(self):
        pace=node('Practice pacing · 15:00',cls='android.widget.Button',b='[10,1460][300,1520]')
        body=node('', 'android.widget.ScrollView',b='[0,875][900,1552]');body['scrollable']='true'
        class Witness(D.FullQA):
            def fresh_rows(self):return self.rows.pop(0)
            def swipe(self,down=True,rows=None):self.swipes.append((down,rows))
        q=object.__new__(Witness);q.package=D.RECEIVER_PACKAGE;q.rows=[[body],[pace]];q.swipes=[]
        self.assertIs(q.find_pacing(),pace);self.assertEqual(q.swipes,[(True,[body])])
        q.rows=[[pace,dict(pace)]];q.swipes=[]
        with self.assertRaises(AssertionError):q.find_pacing()
        self.assertEqual(q.swipes,[])
        q.rows=[[body] for _ in range(25)];q.swipes=[]
        with mock.patch.object(D.time,'sleep'):
            with self.assertRaises(AssertionError):q.find_pacing()
        self.assertEqual(len(q.swipes),12)
        # Actual Focus 15→21 fixed header; no vertical viewport at any point.
        q.rows=[[],[node('Focus 15 → 21','android.view.View')],[pace]];q.swipes=[]
        with mock.patch.object(D.time,'sleep'):
            self.assertIs(q.find_pacing(),pace)
        self.assertEqual(q.swipes,[])
        q.rows=[[] for _ in range(25)];q.swipes=[]
        with mock.patch.object(D.time,'sleep'):
            with self.assertRaises(AssertionError):q.find_pacing()
        self.assertEqual(q.swipes,[])

    def test_real_pacing_level_duration_selector_positive_nonweb_only(self):
        pace=node('Practice pacing · 15:00');self.assertIs(D.pacing_node([pace],D.RECEIVER_PACKAGE),pace)
        lvl=node('Focus bed level, 42 percent','android.widget.SeekBar');self.assertEqual(D.level_value([lvl],D.RECEIVER_PACKAGE,'Focus bed level'),42)
        duration=node('7%, 5 min','android.widget.SeekBar');self.assertEqual(D.duration_value([duration],D.RECEIVER_PACKAGE),5)
        for bad in [dict(lvl,_web=True),dict(lvl,package=D.LABS_PACKAGE),dict(lvl,enabled='false')]:
            with self.assertRaises(AssertionError):D.level_value([bad],D.RECEIVER_PACKAGE,'Focus bed level')
    def test_scene_actual_audio_clock_never_paths_visual_or_wrong_duration(self):
        e=node('12.1 / 300 s · synthetic lesson phase');self.assertEqual(D.native_audio_clock([e],D.RECEIVER_PACKAGE,'energyBar',300),(12.1,300.0))
        audio=node('0:04 / 6:00');visual=node('0:10 / 30:00');self.assertEqual(D.native_audio_clock([audio,visual],D.RECEIVER_PACKAGE,'focusFlight',360),(4,360))
        with self.assertRaises(AssertionError):D.native_audio_clock([visual],D.RECEIVER_PACKAGE,'focusFlight',360)
        with self.assertRaises(AssertionError):D.native_audio_clock([audio,dict(audio)],D.RECEIVER_PACKAGE,'focusFlight',360)
        with self.assertRaises(AssertionError):D.native_audio_clock([visual],D.RECEIVER_PACKAGE,'paths',360)
        with self.assertRaises(AssertionError):D.native_audio_clock([e,node('Audio unavailable.')],D.RECEIVER_PACKAGE,'energyBar',300)
    def test_seek_exact_actual_audio_role_and_measured_track(self):
        a=node('50%, 150.0 s','android.widget.SeekBar',b='[90,20][110,60]');visual=node('50%, 2:30','android.widget.SeekBar',b='[90,20][110,60]')
        self.assertEqual(D.audio_seek([a,visual],D.RECEIVER_PACKAGE,'energyBar',150,300),(100,40,109,.5))
        for rows in ([visual],[a,dict(a)],[dict(a,_web=True)]):
            with self.assertRaises(AssertionError):D.audio_seek(rows,D.RECEIVER_PACKAGE,'energyBar',150,300)
        with self.assertRaises(AssertionError):D.audio_seek([a],D.RECEIVER_PACKAGE,'paths',150,300)
    def test_source_contract_actual_controls_and_no_paths_audio_seek_substitution(self):
        root=P.parent;lib=root/'lib';read=lambda name:(lib/name).read_text()
        ball=read('visual_practice_labs.dart');modules=read('visual_practice_modules.dart');centers=read('visual_practice_centers.dart');pace=read('visual_guided_pacing.dart');audio=read('energy_bar_audio.dart');energy=read('energy_bar_labs.dart');light=read('light_box_labs.dart');paths=read('paths_labs.dart');pcopy=read('paths_copy.dart');pf=read('paths_foreground.dart');model=read('paths_model.dart');transfer=read('guided_preference_transfer_page.dart')
        for token in ('Lilac','White','Close','Open','Save appearance','part.energy-ball'):self.assertIn(token,ball)
        for token in ('Stone coffer','Metal','Left to right','Detailed 3D style'):self.assertIn(token,modules)
        for token in ('All seven (timed or manual)','Try timed visual cues','GuidedPracticeScene.cueExample'):self.assertIn(token,centers)
        for token in ('Practice pacing','Repeat visual cycle','Custom minutes','GuidedPracticeScene'):self.assertIn(token,pace)
        for token in ('Focus sound bed','Optional narration','Optional background ambience','Save audio choices','Audio duration (minutes)','Live audio mix','Individual audio levels','setVisualPracticeGain'):self.assertIn(token,audio)
        for token in ('Play lesson with audio','Resume / replay','energy-bar-guided-position','lesson.duration'):self.assertIn(token,energy)
        for token in ('Play optional audio','Pause audio','Resume / replay audio','practiceClock(_audioElapsed)','Reduce motion'):self.assertIn(token,light)
        for token in ('Background assignments','Sunlit forest','Pin one view across all six preparation steps','Choose audio','Start audio','Pause audio','Resume audio','Stop audio'):self.assertIn(token,pcopy)
        self.assertIn("'off': offSlots.toList()",model);self.assertIn("'foreground': foreground",model);self.assertIn('setForeground(widget.slot, decision)',pf)
        # The native Paths audio controls contain state buttons, not elapsed or
        # seek. Its separate visual slider is identified as paths-seek.
        section=paths[paths.index('Widget _audioControls()'):paths.index('void dispose()',paths.index('Widget _audioControls()'))]
        self.assertIn("t('audioSettings')",section);self.assertIn("'startAudio'",section);self.assertNotIn('Slider(',section);self.assertIn("Key('paths-seek')",paths)
        for token in ('Existing preference kept','Audio missing or has another role','New preference','Add selected new preferences','New preferences imported:'):self.assertIn(token,transfer)
        html=(root/'android/app/src/stillwater/assets/stillwater/index.html').read_text();self.assertIn('<button data-p="standing">Standing</button>',html)

    def test_mandatory_full_runtime_receipt_refuses_absent_terminal_evidence(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td);inputs=root/'inputs';evidence=root/'evidence';inputs.mkdir();evidence.mkdir()
            with self.assertRaises((AssertionError,ValueError,OSError)):
                D.full_receipt(inputs,evidence,'a'*40)
            self.assertFalse((evidence/'full-runtime-witness.json').exists())

    def test_custom_pacing_native_numeric_field_is_bound_to_exact_dialog(self):
        # Exact bounds from the real missing-label native Android hierarchy.
        title=node('Practice pacing',b='[128,412][772,476]')
        choices=[node(f'{v} min','android.widget.Button',b=b) for v,b in zip((5,10,15,20,30),('[193,628][332,724]','[344,628][539,724]','[551,628][707,724]','[193,724][349,820]','[361,724][516,820]'))]
        field=node('','android.widget.EditText',b='[128,820][772,932]');field.update(text='10',focusable='true')
        repeat=node('Repeat visual cycle','android.widget.Switch',b='[128,932][772,1044]')
        cancel=node('Cancel','android.widget.Button',b='[488,1092][623,1188]')
        ok=node('OK','android.widget.Button',b='[639,1092][772,1188]')
        rows=[title,*choices,field,repeat,cancel,ok]
        self.assertIs(D.custom_pacing_field(rows,D.RECEIVER_PACKAGE),field)
        edited=dict(field,text='7');self.assertEqual(D.custom_pacing_field([edited if n is field else n for n in rows],D.RECEIVER_PACKAGE)['text'],'7')
        self.assertTrue(D.custom_pacing_value([title,dict(edited,focused='true')],D.RECEIVER_PACKAGE,7))
        self.assertFalse(D.custom_pacing_value([title,dict(field,focused='true')],D.RECEIVER_PACKAGE,7))
        with self.assertRaises(AssertionError):D.custom_pacing_value([dict(edited,focused='true')],D.RECEIVER_PACKAGE,7)
        with self.assertRaises(AssertionError):D.custom_pacing_value([title,dict(edited,focused='true'),dict(field)],D.RECEIVER_PACKAGE,7)
        for bad in (dict(field,package=D.LABS_PACKAGE),dict(field,bounds='[20,20][100,100]'),dict(field,enabled='false'),dict(field,focusable='false'),dict(field,text='foo'),dict(field,_web=True),dict(field,**{'content-desc':'Search'})):
            with self.assertRaises(AssertionError):D.custom_pacing_field([bad if n is field else n for n in rows],D.RECEIVER_PACKAGE)
        for bad in ([n for n in rows if n is ok],rows+[dict(field)], [n for n in rows if n is title]):
            with self.assertRaises(AssertionError):D.custom_pacing_field(bad,D.RECEIVER_PACKAGE)
    def test_custom_pacing_replaces_observed_focused_digits_not_appends(self):
        title=node('Practice pacing',b='[128,148][772,212]')
        field=node('','android.widget.EditText',b='[128,556][772,668]');field.update(text='10',focusable='true',focused='true')
        self.assertTrue(D.custom_pacing_value([title,dict(field,text='')],D.RECEIVER_PACKAGE,''))
        self.assertFalse(D.custom_pacing_value([title,dict(field,text='',focused='false')],D.RECEIVER_PACKAGE,''))
        class Witness:
            package=D.RECEIVER_PACKAGE
            def __init__(self):self.calls=[];self.wait_count=0
            def wait(self,predicate):
                self.wait_count+=1
                if self.wait_count==1:return field
                row=dict(field,text={2:'10',3:'',4:'7'}[self.wait_count])
                assert predicate([title,row])
                return True
            def point(self,item):self.calls.append(('point',item))
            def shell(self,*args):self.calls.append(args)
        q=Witness();D.FullQA.replace_custom_pacing(q,7)
        self.assertEqual(q.calls,[('point',field),('input','keyevent','KEYCODE_MOVE_END'),('input','keyevent','KEYCODE_DEL','KEYCODE_DEL'),('input','text','7')])
        self.assertEqual(q.wait_count,4)
        self.assertFalse(D.custom_pacing_value([title,dict(field,text='107')],D.RECEIVER_PACKAGE,7))
        for rows in ([dict(field,text='',package=D.LABS_PACKAGE),title],[title,dict(field,text=''),dict(field,text='')]):
            with self.assertRaises(AssertionError):D.custom_pacing_value(rows,D.RECEIVER_PACKAGE,'')

    def test_pacing_retries_only_verified_unchanged_control_and_stops_on_dialog(self):
        button=node('Practice pacing · 10:00','android.widget.Button',b='[612,56][708,152]')
        title=node('Practice pacing',b='[100,200][700,300]')
        class Witness:
            package=D.RECEIVER_PACKAGE
            def __init__(self,rows):self.rows=iter(rows);self.taps=[]
            def fresh_rows(self):return next(self.rows)
            def find_pacing(self):return button
            def point(self,n):self.taps.append(n)
        with mock.patch.object(D.time,'sleep'):
            q=Witness([[button],[button],[button],[title]])
            D.FullQA.open_pacing(q)
            self.assertEqual(q.taps,[button,button])
            q=Witness([[button],[title]])
            D.FullQA.open_pacing(q)
            self.assertEqual(q.taps,[button])
            q=Witness([[title]])
            D.FullQA.open_pacing(q)
            self.assertEqual(q.taps,[])
            for bad in (dict(button,package=D.LABS_PACKAGE),dict(button,bounds='[612,56][700,152]'),dict(button,enabled='false'),dict(button,_web=True)):
                q=Witness([[button],[bad],[bad],[bad]])
                with self.assertRaises(AssertionError):D.FullQA.open_pacing(q)
                self.assertEqual(q.taps,[button])
            q=Witness([[button],[button,dict(button)]])
            with self.assertRaises(AssertionError):D.FullQA.open_pacing(q)
            self.assertEqual(q.taps,[button])
    def test_centers_saved_confirmation_is_searched_in_real_scroll_list(self):
        class Witness:
            calls=[]
            def scroll_find(self,text):self.calls.append(('scroll_find',text));return text
            def point(self,item):self.calls.append(('tap',item))
            def reset_scroll(self):self.calls.append(('reset',None))
            def find(self,text,timeout=90):self.calls.append(('find',text));return text
        q=Witness();q.calls=[];D.FullQA.save_appearance(q)
        self.assertEqual(q.calls,[('scroll_find','Save appearance'),('tap','Save appearance'),('reset',None),('scroll_find','Appearance saved on this device.')])
        q.calls=[];D.FullQA.save_appearance(q,True)
        self.assertEqual(q.calls,[('scroll_find','Save appearance'),('tap','Save appearance'),('find','Appearance saved')])
        source=(P.parent/'lib/visual_practice_centers.dart').read_text()
        self.assertIn('? base.saved',source);self.assertIn('child: Text(base.save)',source)

    def test_scroll_uses_actual_rebal_list_not_fixed_bottom_transport(self):
        body=node('', 'android.widget.ScrollView',b='[0,160][900,1292]');body['scrollable']='true'
        other=node('', 'android.widget.ScrollView',pkg=D.LABS_PACKAGE,b='[0,0][900,1600]');other['scrollable']='true'
        transport=node('Start circulation','android.widget.Button',b='[248,1456][548,1552]')
        self.assertEqual(D.viewport_swipe([body,other,transport],D.RECEIVER_PACKAGE),(450,1066,450,443))
        self.assertEqual(D.viewport_swipe([body],D.RECEIVER_PACKAGE,False),(450,443,450,1066))
        for rows in ([transport],[other],[dict(body,enabled='false')],[dict(body,_web=True)],[body,dict(body)]):
            with self.assertRaises(AssertionError):D.viewport_swipe(rows,D.RECEIVER_PACKAGE)

    def test_compact_audio_settings_requires_complete_native_roles_and_no_scroll(self):
        pkg=D.LABS_PACKAGE
        title=node('Lesson audio settings',pkg=pkg,b='[144,76][574,132]')
        back=node('Back','android.widget.Button',pkg=pkg,b='[8,56][104,152]')
        volume=node('40 percent, Volume','android.widget.SeekBar',pkg=pkg,b='[32,352][868,448]')
        save=node('Save audio choices','android.widget.Button',pkg=pkg,b='[32,1168][868,1264]')
        rows=[title,back,volume,save]
        for role,y in zip(D.M.HEADINGS,(608,784,960)):
            section=node(role+'\nNone (no audio)',pkg=pkg,b=f'[32,{y}][868,{y+176}]')
            library=node('Library','android.widget.Button',pkg=pkg,b=f'[32,{y+80}][252,{y+176}]')
            library.update(_role=role,_role_bounds=section['bounds']);rows.extend((section,library))
        for n in rows:n.setdefault('_role',None);n.setdefault('_role_bounds','')
        self.assertTrue(D.compact_audio_settings(rows,pkg))
        for missing in (title,back,volume,save,rows[-1]):
            self.assertFalse(D.compact_audio_settings([n for n in rows if n is not missing],pkg))
        self.assertFalse(D.compact_audio_settings(rows,D.RECEIVER_PACKAGE))
        self.assertFalse(D.compact_audio_settings(rows+[dict(title)],pkg))
        viewport=node('', 'android.widget.ScrollView',pkg=pkg,b='[0,160][900,1552]');viewport['scrollable']='true'
        self.assertFalse(D.compact_audio_settings(rows+[viewport],pkg))
        class Witness:
            package=pkg
            def __init__(self,items):self.items=iter(items);self.moves=[]
            def fresh_rows(self):return next(self.items)
            def swipe(self,down,r):self.moves.append((down,r))
        q=Witness([rows]);D.FullQA.reset_scroll(q);self.assertEqual(q.moves,[])
        q=Witness([rows+[viewport],rows]);D.FullQA.reset_scroll(q);self.assertEqual(q.moves,[(False,rows+[viewport])])

    def test_latest_level_semantics_and_file_backed_program(self):
        self.assertIsNotNone(re.fullmatch(D.level_pattern('Background volume'),'34 percent, Background volume'))
        self.assertIsNotNone(re.fullmatch(D.level_pattern('Background volume'),'Background volume, 34 percent'))
        runner=(P/'run-android-full-migration-hosted-qa.sh').read_text()
        self.assertIn('guest-program.sh',runner)
        self.assertIn('</dev/null',runner)
        self.assertIn('guided-android-full-migration-qa.py" --verify-evidence',runner)
        self.assertIn('M.level_visible',(P/'guided-android-full-migration-qa.py').read_text())

    def test_full_witness_only_admits_exact_shared_launcher_test_change(self):
        runner=(P/'run-android-full-migration-hosted-qa.sh').read_text()
        self.assertIn('|packaging/guided-android-migration-qa.py|packaging/tests/test_guided_android_migration_qa.py|',runner)
        self.assertIn('$source:packaging/guided-android-migration-qa.py") == 4d69bff083ac49d74b5d86248c1262e00c7d2852',runner)
        self.assertIn('$source:packaging/tests/test_guided_android_migration_qa.py") == 0cf950b53b2ce9ea33b4807366f64edb8c81a9d3',runner)
        self.assertIn("*) echo 'Held: product or unrelated file differs",runner)
        self.assertIn('git -C "$root" merge-base --is-ancestor "$base" "$source"',runner)

    def test_separate_exclusive_current_source_and_no_box_or_old_userns(self):
        workflow=(P.parent/'.github/workflows/guided-android-full-migration-qualification.yml').read_text();runner=(P/'run-android-full-migration-hosted-qa.sh').read_text();driver=(P/'guided-android-full-migration-qa.py').read_text()
        for t in ('android-migration-full:','--expect-platform android-migration-full','ocf-guided-native-host-serial','persist-credentials: false','guided-hosted-isolated-netns.sh --preflight'):
            self.assertIn(t,workflow)
        for t in ('workflow_dispatch:','pull_request_target:','secrets.','--map-root-user'):
            self.assertNotIn(t,workflow)
        self.assertEqual(workflow.count('OCF_HELD_PR_READ_TOKEN: ${{ github.token }}'),4)
        self.assertEqual(workflow.count('OCF_HELD_LIVE_PLATFORM:'),2)
        self.assertIn('--migration-live-phase build',workflow);self.assertIn('--migration-live-phase guest',workflow)
        self.assertIn('--build "$SOURCE"',workflow);self.assertIn('--guest "$SOURCE"',workflow)
        self.assertIn('kvm_snapshot before-provision',workflow);self.assertIn('kvm_snapshot after-provision',workflow)
        self.assertLess(workflow.index('sudo apt-get install'),workflow.index('sudo chmod a+rw /dev/kvm'))
        self.assertIn('kvm_snapshot after-existing-permission-step',workflow)
        self.assertIn('--check-migration-phase-proof "$mode"',runner)
        self.assertIn('Lane=android-migration-full',runner);self.assertIn('signed-pair.sha256',runner)
        self.assertIn('credential unexpectedly inherited',runner);self.assertIn('44c1de29e870832e87d13637b13bc97449d2361a',runner)
        self.assertNotIn('--use-job-pr-read-token',runner)
        self.assertIn('base=cbab113ecfbaae64ed3e528cdee5f1c0e0a00e11',runner);self.assertIn('bafda0d0f35ae2c841bb07abb52933a64fa3f660',runner);self.assertNotIn('-no-accel',runner)
        for t in ('actual-cancelled-review-destination-preserved','actual-native-media-and-take-collision-union','actual-full22-import-union','actual-cold-restored-','both-packages-preserved','self.live_mix','assert cold==expected','Paths independent visual clock is NOT audio elapsed'):
            self.assertIn(t,driver)
        self.assertNotIn('run-as',driver)
if __name__=='__main__':unittest.main()

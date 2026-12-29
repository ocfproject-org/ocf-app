#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Credential-free disposable hosted Android UI proof; never real device/recording proof."""
import io
import json
import os
import re
import struct
import subprocess
import sys
import time
import wave
import xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image, ImageChops, ImageStat
from guided_android_qa_storage import checked_run, wait_external_storage, push_verified_fixture
from guided_android_qa_home import actual_home, close_launcher_anr
from guided_android_qa_phase import visible_phases, phase_scroll_gesture
from guided_android_qa_install import arguments, install_play

QA = arguments(sys.argv[1:])
APK, EVIDENCE = QA.artifact, QA.evidence
assert os.environ.get('GITHUB_ACTIONS') == 'true', 'Hosted disposable runner only'
assert EVIDENCE.parent == Path(os.environ['RUNNER_TEMP'])
assert EVIDENCE.name == 'guided-evidence'
assert os.environ.get('ANDROID_ADB_SERVER_PORT') == '5049'
ADB = [str(Path(os.environ['ANDROID_HOME']) / 'platform-tools/adb'), '-P', '5049']
SERIAL = 'emulator-5568'
PACKAGE = QA.package


def run(args, timeout=45):
    return checked_run(args, timeout, EVIDENCE)


def adb(*args, timeout=45):
    return run(ADB + ['-s', SERIAL, *args], timeout)


def shell(*args, timeout=45):
    return adb('shell', *args, timeout=timeout)


def own(timeout=10):
    deadline=time.monotonic()+timeout
    def remaining():
        left=deadline-time.monotonic()
        if left<=0: raise TimeoutError('Owned AVD identity check deadline expired')
        return left
    rows = run(ADB + ['devices'],timeout=remaining()).decode().splitlines()[1:]
    assert [r.split()[:2] for r in rows if r.strip()] == [[SERIAL, 'device']], 'Expected only the owned online AVD'
    assert adb('emu', 'avd', 'name',timeout=remaining()).decode().splitlines()[0] == 'ocf_guided_ordinary_qa'
    assert shell('getprop', 'sys.boot_completed',timeout=remaining()).strip() == b'1'


def nodes():
    path = '/sdcard/ocf-guided-qa.xml'
    shell('rm', '-f', path)
    shell('uiautomator', 'dump', path, timeout=35)
    data = adb('exec-out', 'cat', path)
    assert data.startswith(b'<?xml'), data[:100]
    (EVIDENCE / 'last-ui.xml').write_bytes(data)
    return hierarchy(data)


def hierarchy(data):
    """Retain actual native WebView ancestry and Flutter semantic parent bounds."""
    out = []
    def visit(node, in_web=False, parent_bounds='', source_heading=None, source_bounds=''):
        a = dict(node.attrib)
        web = in_web or a.get('class') == 'android.webkit.WebView'
        if node.tag == 'node':
            a['_in_web'] = web
            a['_parent_bounds'] = parent_bounds
            # Flutter merges the role heading and current title into the
            # encompassing source section semantics node. Its button is a
            # descendant inside (not below) the heading's reported rectangle.
            roles = ([h for h in SOURCE_HEADINGS if h in label(a).splitlines()]
                     if a.get('package') == PACKAGE and not web else [])
            assert len(roles) <= 1, ('Ambiguous audio source section', roles)
            if roles:
                source_heading, source_bounds = roles[0], a.get('bounds', '')
            a['_source_heading'] = source_heading
            a['_source_bounds'] = source_bounds
            out.append(a)
        for child in node:
            visit(child, web, a.get('bounds', parent_bounds), source_heading, source_bounds)
    visit(ET.fromstring(data))
    return out


def label(n):
    return '\n'.join(filter(None, [n.get('text'), n.get('content-desc')]))


def bounds(n):
    b = list(map(int, re.findall(r'\d+', n['bounds'])))
    assert len(b) == 4 and b[2] > b[0] and b[3] > b[1], n
    return b


def point(n, fraction=.5):
    x1, y1, x2, y2 = bounds(n)
    shell('input', 'tap', str(round(x1 + fraction * (x2-x1))), str((y1+y2)//2))
    time.sleep(.5)


def find(text, exact=True, timeout=45, enabled=True):
    until = time.monotonic() + timeout
    last = []
    while time.monotonic() < until:
        try:
            last = nodes()
            hits = [n for n in last if (text in label(n).splitlines() if exact else text in label(n)) and (not enabled or n.get('enabled') == 'true')]
            if hits:
                return hits[0]
        except (subprocess.SubprocessError, ValueError, AssertionError):
            pass
        time.sleep(.4)
    raise AssertionError((text, [(label(n), n.get('enabled')) for n in last if label(n)]))


def tap(text, exact=True):
    point(find(text, exact))
    print('TAP', text, flush=True)


def show(text, attempts=6, top=None):
    for _ in range(attempts):
        for n in nodes():
            if text in label(n).splitlines() and n.get('enabled') == 'true':
                return n
        shell('input', 'swipe', '440', str(top or 1390), '440', str((top or 1390)-380), '380')
        time.sleep(.4)
    raise AssertionError('Could not scroll to '+text)


def capture(name):
    raw = adb('exec-out', 'screencap', '-p')
    path = EVIDENCE / (name+'.png')
    path.write_bytes(raw)
    return Image.open(io.BytesIO(raw)).convert('RGB')


def screenshot_native(name):
    web = [n for n in nodes() if n.get('class') == 'android.webkit.WebView']
    assert web, 'No native WebView in installed accessibility hierarchy'
    rect = max((bounds(n) for n in web), key=lambda b:(b[2]-b[0])*(b[3]-b[1]))
    im = capture(name).crop(rect)
    assert im.width >= 100 and im.height >= 100, rect
    # Guard against an entirely blank/single-color surface. This is a pixel
    # presence/difference receipt, not a perceptual fidelity judgement.
    assert max(ImageStat.Stat(im).stddev) > 5, 'Native WebView appears blank'
    return im, rect


def seek_geometry(items, fraction, role):
    """Select only the real Flutter seek thumb, excluding offscreen DOM nodes.

    Android's Flutter semantics expose a small thumb rectangle, not the full
    track; the parent rect spans the track plus thumb hit padding. Drag the
    thumb along that verified parent track, never tap a fraction inside it.
    """
    role_pattern = r'^\d+%,\s*\d+:\d{2}$' if role == 'guide' else r'^\d+%,\s*\d+(?:\.\d+)?\s*s$'
    eligible = []
    for n in items:
        if (n.get('_in_web') or n.get('class') != 'android.widget.SeekBar' or
            n.get('enabled') != 'true' or not re.fullmatch(role_pattern, n.get('content-desc', ''))):
            continue
        try:
            thumb = bounds(n)
            track = bounds({'bounds': n['_parent_bounds']})
        except (AssertionError, KeyError):
            continue
        if not (track[0] <= thumb[0] < thumb[2] <= track[2] and track[1] <= thumb[1] < thumb[3] <= track[3]):
            continue
        eligible.append((n,thumb,track))
    assert len(eligible) == 1, ('Expected exactly one actual Flutter seek role',role,eligible)
    n,thumb,track = eligible[0]
    x1,y1,x2,y2 = thumb
    # On the exact Material Flutter app, the guide slider semantics thumb is
    # 96 px wide, inside an 868 px parent at 900x1600 and density 320. The
    # thumb center and parent geometry are measured, not blind coordinates.
    assert track[2]-track[0] > 2*(x2-x1), (thumb,track)
    inset = (x2-x1)/2
    start = round((x1+x2)/2); y = round((y1+y2)/2)
    left,right=track[0]+inset,track[2]-inset
    actual = (start-left)/(right-left)
    reported = int(n['content-desc'].split('%')[0])/100
    assert abs(actual-reported) <= .04, (actual,reported,thumb,track)
    target=round(left+(right-left)*fraction)
    return start,y,target,reported


def slider(fraction, role='guide'):
    start,y,target,before = seek_geometry(nodes(),fraction,role)
    shell('input','swipe',str(start),str(y),str(target),str(y),'550')
    # Require a fresh semantic acknowledgement of the requested position.
    until=time.monotonic()+15
    while time.monotonic()<until:
        _,_,_,actual=seek_geometry(nodes(),fraction,role)
        if abs(actual-fraction)<=.05:
            print('SEEK',role,before,'->',actual,flush=True)
            return
        time.sleep(.3)
    raise AssertionError(('Flutter seek did not reach requested position',role,fraction,actual))


def followed_audio_clock(items, pace_seconds):
    # Disabled Flutter Slider exports android.view.View on the observed Android host.
    # Require the actual disabled guide position (not DOM sliders),
    # actual enabled native-audio slider and elapsed text, no optimistic preview.
    app = [n for n in items if n.get('package') == PACKAGE and not n.get('_in_web') and positive(n)]
    assert not any('Could not play the selected audio. Check your files and output.' in label(n).splitlines()
                   for n in app), 'Product reported real audio failure while seeking'
    audio = [re.fullmatch(r'(\d+)%,\s*(\d+(?:\.\d+)?)\s*s', n.get('content-desc', ''))
             for n in app if n.get('class') == 'android.widget.SeekBar' and n.get('enabled') == 'true']
    audio = [m for m in audio if m]
    guide = [re.fullmatch(r'(\d+)%,\s*(\d+):(\d{2})', n.get('content-desc', ''))
             for n in app if n.get('class') in {'android.view.View','android.widget.SeekBar'} and n.get('enabled') == 'false']
    guide = [m for m in guide if m]
    if len(audio) != 1 or len(guide) != 1:
        return None
    ap, seconds = int(audio[0][1]), float(audio[0][2])
    gp, clock = int(guide[0][1]), int(guide[0][2])*60+int(guide[0][3])
    if not any(f'{seconds:.1f} / 300 s' in label(n).splitlines() for n in app):
        return None
    expected = seconds % pace_seconds
    # Material semantics round percent; practiceClock floors whole seconds.
    if abs(ap/100-seconds/300) > .015 or abs(gp/100-expected/pace_seconds) > .015 or abs(clock-expected) > 1.1:
        return None
    return seconds, gp


def verify_followed_phase(pace_seconds, phase):
    until = time.monotonic()+20
    scrolls=0
    def observe(clock, visible, qualified):
        (EVIDENCE/f'followed-phase-{pace_seconds}.json').write_text(json.dumps({
            'pace_seconds':pace_seconds,'expected_phase':phase,
            'observed_clock':clock,'visible_phases':visible,'caption_scrolls':scrolls,
            'qualified':qualified,
        },sort_keys=True,indent=2)+'\n')
    while time.monotonic() < until:
        items = nodes()
        clock = followed_audio_clock(items, pace_seconds)
        visible = visible_phases(items, package=PACKAGE)
        if clock is not None and abs(clock[0]/300-.55) <= .05:
            if phase in visible:
                observe(clock,visible,True)
                print('VERIFIED audio/visual clocks', clock, 'cycle', pace_seconds, phase, flush=True)
                return
            # After selecting custom pacing the real Flutter controls panel
            # can be scrolled just past the phase caption while both clocks
            # remain correct. Expose it through the same actual user scroll
            # surface; require the expected text AND both clocks afterwards.
            # Never scroll away a different visible phase or accept its absence.
            if not visible and scrolls<2:
                gesture=phase_scroll_gesture(items, package=PACKAGE)
                if gesture is not None:
                    own()
                    shell('input','swipe',*(str(v) for v in gesture),'380')
                    scrolls+=1
        observe(clock,visible,False)
        time.sleep(.3)
    raise AssertionError(('Actual guide did not follow committed audio seek', pace_seconds, phase))



def make_samples():
    # Synthetic short independent stereo pulse/test signals, no music or speech.
    rows=[]
    receipt=EVIDENCE/'fixture-transfer.json'
    def observe(complete):
        receipt.write_text(json.dumps({'schema':1,'fixtures':rows,'complete':complete,'installed_runtime_verified':False},sort_keys=True,indent=2)+'\n')
    observe(False)
    for k, name in enumerate(['bed','narration','ambience']):
        p = EVIDENCE.parent / ('ocf-qa-'+name+'.wav')
        # Exclusive host file creation; never overwrite another input.
        f=p.open('xb')
        try:
            with f, wave.open(f,'wb') as w:
                w.setparams((2,2,48000,0,'NONE','not compressed'))
                w.writeframes(b''.join(struct.pack('<hh', ((i//(90+k*43))%2*2-1)*400 if i%24000<1000 else 0, ((i//(121+k*57))%2*2-1)*300 if i%24000<1000 else 0) for i in range(48000*4)))
            rows.append(push_verified_fixture(p,shell,adb,own))
            observe(False)
        finally:
            p.unlink()
    observe(True)


DOC_PACKAGES = {'com.android.documentsui','com.google.android.documentsui'}
AUDIO_SETTINGS = 'Visual practice audio settings'
SOURCE_HEADINGS = ['Focus sound bed','Optional narration','Optional background ambience']


def positive(n):
    try:
        bounds(n); return True
    except (AssertionError,KeyError):
        return False


def select_document_node(items, filename):
    # Downloads grid exposes preview-card descriptions as well as the real
    # filename TextView. Match exact text in DocumentsUI only; never click the
    # card center / thumbnail which opens a separate media preview.
    matches=[n for n in items if n.get('package') in DOC_PACKAGES and
             n.get('class')=='android.widget.TextView' and n.get('text')==filename and
             n.get('enabled')=='true' and positive(n)]
    if not matches: return None
    assert len(matches)==1, ('Ambiguous document filename',filename,matches)
    return matches[0]


def picker_control(items, names):
    matches=[n for n in items if n.get('package') in DOC_PACKAGES and n.get('enabled')=='true' and
             positive(n) and any(name in label(n).splitlines() for name in names)]
    return matches[0] if matches else None


def source_section(items, heading):
    assert heading in SOURCE_HEADINGS, ('Unknown source role', heading)
    app = [n for n in items if n.get('package') == PACKAGE and not n.get('_in_web') and positive(n)]
    assert any(AUDIO_SETTINGS in label(n).splitlines() for n in app), 'Audio settings left actual OCF package'
    sections = [n for n in app if heading in label(n).splitlines()]
    assert len(sections) <= 1, ('Ambiguous source section', heading, sections)
    return app, sections[0] if sections else None


def source_button_node(items, heading):
    app, section = source_section(items, heading)
    if section is None:
        return None
    h = bounds(section)
    hits = []
    for n in app:
        if (n.get('_source_heading') != heading or
                n.get('_source_bounds') != section['bounds'] or
                n.get('class') != 'android.widget.Button' or
                n.get('enabled') != 'true' or n.get('clickable') != 'true' or
                'Choose file' not in label(n).splitlines()):
            continue
        b = bounds(n)
        if h[0] <= b[0] < b[2] <= h[2] and h[1] <= b[1] < b[3] <= h[3]:
            hits.append(n)
    assert len(hits) <= 1, ('Ambiguous Choose file for source section', heading, hits)
    return hits[0] if hits else None


def source_button(heading):
    # Re-evaluate current semantics on scroll. Never use a neighbouring role
    # merely because its Choose file label or rectangle is visible.
    for _ in range(12):
        node = source_button_node(nodes(), heading)
        if node is not None:
            return node
        shell('input','swipe','440','1390','440','1110','380');time.sleep(.4)
    raise AssertionError('No visible actual source section button for '+heading)


def source_selection_matches(items, heading, fixture):
    app, section = source_section(items, heading)
    if section is None:
        return False
    # The selected title is a line in the same section/descendants, not
    # arbitrary text anywhere on the settings screen or another audio role.
    lines = {line for n in app if n.get('_source_heading') == heading and
             n.get('_source_bounds') == section['bounds'] for line in label(n).splitlines()}
    return fixture in lines or fixture+'.wav' in lines


def wait_doc(filename, timeout=12):
    until=time.monotonic()+timeout
    while time.monotonic()<until:
        items=nodes()
        assert any(n.get('package') in DOC_PACKAGES for n in items), 'Expected system DocumentsUI, not external preview'
        match=select_document_node(items,filename)
        if match:return match
        time.sleep(.4)
    return None


def verify_app_selection(heading,fixture,timeout=60):
    until=time.monotonic()+timeout
    while time.monotonic()<until:
        items=nodes();app=[n for n in items if n.get('package')==PACKAGE and positive(n)]
        if any(AUDIO_SETTINGS in label(n).splitlines() for n in app) and source_selection_matches(items,heading,fixture):
            capture('ocf-selected-'+fixture)
            print('VERIFIED actual OCF selected',heading,fixture,flush=True)
            return
        if any(n.get('package')=='com.google.android.apps.youtube.music' for n in items):
            raise AssertionError('DocumentsUI opened preview instead of selecting '+fixture)
        time.sleep(.5)
    raise AssertionError('Did not return to actual OCF selection for '+fixture)


def pick_fixture(heading, fixture):
    point(source_button(heading));time.sleep(2)
    filename=fixture+'.wav'
    node=wait_doc(filename,timeout=8)
    if node is None:
        roots=picker_control(nodes(),{'Show roots'})
        assert roots, 'DocumentsUI root menu not present'
        point(roots)
        until=time.monotonic()+15
        downloads=None
        while time.monotonic()<until and downloads is None:
            downloads=picker_control(nodes(),{'Downloads'})
            if not downloads:time.sleep(.3)
        assert downloads,'DocumentsUI Downloads root not present'
        point(downloads);time.sleep(.5)
    # Prefer the native list layout when offered, but still select the actual
    # exact filename text (not a preview content-description) in either layout.
    listing=picker_control(nodes(),{'List view','Show as list'})
    if listing:point(listing);time.sleep(.5)
    node=wait_doc(filename,timeout=25)
    assert node, 'Exact DocumentsUI title missing: '+filename
    capture('documents-title-before-'+fixture)
    print('SELECT document text',filename,node['bounds'],flush=True)
    point(node)
    verify_app_selection(heading,fixture)


launcher_anr_recovered = False

def home():
    global launcher_anr_recovered
    own()
    launch = shell('am','start','-W','-n',QA.activity)
    (EVIDENCE/'ordinary-launch.txt').write_bytes(launch[:4096])
    until = time.monotonic() + 90
    ready = False
    while time.monotonic() < until:
        try:
            rows = nodes()
        except (subprocess.SubprocessError, ValueError, AssertionError):
            time.sleep(.4)
            continue
        close = close_launcher_anr(rows)
        if close is not None:
            # Only the exact already-observed unrelated launcher dialog on
            # this owned disposable AVD. Record it and dismiss once across
            # the entire runtime test. Any repeated or OCF ANR fails.
            if launcher_anr_recovered:
                raise AssertionError('Repeated Pixel Launcher ANR during ordinary guided home')
            own()
            capture('owned-guest-pixel-launcher-anr')
            (EVIDENCE/'launcher-anr-recovery.json').write_text(json.dumps({
                'scope':'owned-disposable-API35-Pixel-Launcher-dialog',
                'title':"Pixel Launcher isn't responding",
                'action':'exact android:id/aerr_close once; relaunch OCF',
                'installed_runtime_verified':False,
            },indent=2)+'\n')
            launcher_anr_recovered=True
            point(close)
            own()
            remaining=until-time.monotonic()
            if remaining<=0:
                raise TimeoutError('Ordinary guided home deadline expired')
            relaunched=shell('am','start','-W','-n',QA.activity,timeout=min(30,remaining))
            (EVIDENCE/'ordinary-relaunch.txt').write_bytes(relaunched[:4096])
            continue
        if actual_home(rows, package=PACKAGE):
            ready=True
            break
        time.sleep(.4)
    if not ready:
        raise AssertionError('Actual ordinary OCF Visual practice home not present before deadline')
    for name in ['Dismiss','Hide stereo tip']:
        if any(name in label(n).splitlines() for n in nodes()):
            tap(name)
    tap('Visual practice')
    find('Detailed 3D',timeout=60)


def main():
    own()
    shell('cmd','connectivity','airplane-mode','enable')
    shell('svc','wifi','disable')
    shell('wm','size','900x1600'); shell('wm','density','320')
    shell('input','keyevent','82')
    wait_external_storage(shell,adb,own,EVIDENCE)
    make_samples()
    if QA.play:
        install_play(QA,adb,shell,own)
    else:
        assert b'Success' in adb('install',str(APK),timeout=120)
    pkg = shell('dumpsys','package',PACKAGE).decode()
    assert f'versionCode={QA.code}' in pkg and 'versionName=0.1.0-alpha.990022' in pkg
    (EVIDENCE/'installed-version.txt').write_text('\n'.join(l for l in pkg.splitlines() if 'versionCode=' in l or 'versionName=' in l))
    home(); capture('ordinary-module-menu')
    tap('Energy Ball / REBAL guided practice')
    find('Play visuals',timeout=90)
    find('Begin at the heart center')
    before, first_rect = screenshot_native('detailed-energy-heart')
    tap('Play visuals'); find('Pause visuals'); tap('Pause visuals'); find('Play visuals')
    # Seek only the exposed enabled guide slider before audio is active.
    slider(.55)
    find('Keep the sphere established',timeout=20)
    after, second_rect = screenshot_native('detailed-energy-retained')
    assert first_rect == second_rect and before.size == after.size
    delta = sum(ImageStat.Stat(ImageChops.difference(before,after)).mean)/3
    assert delta > 1, f'Native phase pixel delta too small: {delta}'
    print('Verified native guide phase pixel delta',delta,flush=True)
    point(show('Return to manual viewer')); find('Save appearance'); tap('Save appearance')
    find('Appearance saved'); capture('appearance-saved')
    point(show('Choose guided visual practice')); tap('REBAL'); find('Play visuals'); capture('detailed-rebal')
    # The source deliberately labels this a shared elapsed clock, not verified
    # recorded-speech cues. Never claim spoken cue alignment with synthetic WAV.
    tap('Audio settings')
    for heading, fixture in [('Focus sound bed','ocf-qa-bed'),('Optional narration','ocf-qa-narration'),('Optional background ambience','ocf-qa-ambience')]:
        pick_fixture(heading,fixture)
    point(show('Save audio choices')); find('Play optional audio')
    point(show('Follow optional audio playback clock'))
    tap('Play optional audio'); find('Pause audio and visuals',timeout=60)
    capture('audio-visual-playing')
    tap('Pause audio and visuals'); find('Resume audio and visuals')
    slider(.55, role='audio')
    # Default practice cycle is ten minutes; the audio duration is five.
    # Verify the independent clocks and correct expanding phase before
    # explicitly selecting a matched five-minute cycle for the retained phase.
    verify_followed_phase(600, 'Expand around the body')
    capture('audio-visual-independent-paused-seek')
    tap('Resume audio and visuals'); find('Pause audio and visuals'); tap('Pause audio and visuals')
    tap('Stop audio'); find('Play optional audio')
    point(show('Practice pacing · 10:00')); find('Practice pacing')
    tap('5 min'); tap('OK'); show('Practice pacing · 5:00')
    tap('Play optional audio'); find('Pause audio and visuals',timeout=60)
    tap('Pause audio and visuals'); find('Resume audio and visuals')
    slider(.55, role='audio')
    verify_followed_phase(300, 'Let the field circulate')
    capture('audio-visual-paused-seek')
    tap('Resume audio and visuals'); find('Pause audio and visuals'); tap('Pause audio and visuals')
    tap('Stop audio'); find('Play optional audio')
    shell('am','force-stop',PACKAGE)
    home(); tap('Energy Ball / REBAL guided practice'); find('Play visuals',timeout=90)
    tap('Audio settings')
    for heading, fixture in zip(SOURCE_HEADINGS,['ocf-qa-bed','ocf-qa-narration','ocf-qa-ambience']):
        # Selection title may omit the filename extension.
        for _ in range(7):
            if source_selection_matches(nodes(),heading,fixture): break
            shell('input','swipe','440','1390','440','1000','380')
        else: raise AssertionError('Saved selection not restored: '+fixture)
    capture('saved-audio-options-restored')
    receipt_name='play-runtime-receipt.txt' if QA.play else 'runtime-receipt.txt'
    scope='Actual installed disposable API35 x64 Android Play-shaped synthetic split set.' if QA.play else 'Actual installed disposable API35 x64 Android.'
    (EVIDENCE/receipt_name).write_text(f'{scope} Native WebView phase pixel delta {delta:.3f}. Self-paced visual phase binding and synthetic three-lane shared audio clock tested; no protected recording, speech alignment, physical audio, TV or release claim.\n')


if __name__ == '__main__':
    try:
        main()
    except Exception:
        try: capture('failure-screen')
        except Exception: pass
        raise

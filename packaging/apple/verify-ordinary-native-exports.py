#!/usr/bin/env python3
"""Ordinary Apple engine ABI contract: require audio, forbid unadmitted Labs.

Derived from exact product source, never from an Android feature list. A future
Apple visual renderer or new platform gate requires explicit contract review.
"""
import argparse
from pathlib import Path
import re
import sys

LABS={'ocf_labs_visual_enable','ocf_labs_visual_read','ocf_labs_analysis_enable','ocf_labs_analysis_latest','ocf_labs_analysis_spectrum'}
ANDROID={'ocf_android_shared_engine'}
BASE={'ocf_'+n for n in ('engine_new','play_recording','file_duration','track_elapsed','take_whole_track_receipt','play_timeline_effects_v6','play_timeline_effects_v7','play_timeline_effects_v8','render_timeline_flac_v6','render_timeline_flac_v7','render_timeline_flac_v8','take_whole_timeline_receipt','record_start','record_finish')}

def require(value,message):
    if not value:raise ValueError(message)


def ordinary_contract(root):
    cmake=(root/'native/CMakeLists.txt').read_text();build=(root/'packaging/build-apple-audio.sh').read_text();engine=(root/'lib/engine.dart').read_text();main=(root/'lib/main.dart').read_text();visual=(root/'lib/labs_projectm_session.dart').read_text();measured=(root/'lib/labs_measured_stereo.dart').read_text()
    # The reviewed Simulator proof is not ordinary product admission. It
    # requires exact native settings AND exact candidate Dart markers. Default
    # Apple options remain OFF and the shipping binary still must have no Labs
    # exports; do not weaken the actual nm/dyld contract.
    for flag,var in (('OCF_LABS_VISUAL_AUDIO','visual'),('OCF_LABS_CONTINUOUS_ANALYSIS','analysis')):
        require(re.search(r'option\('+flag+r'\s+"[^"\n]+"\s+OFF\)',cmake) and
                build.count(flag)==1 and ('-D'+flag+'="$'+var+'"') in build and
                build.count(var+'=OFF')==1 and build.count(var+'=ON')==1,
                'Apple Labs native build contract changed: '+flag)
    require('visual=OFF\nanalysis=OFF' in build and
            'if [[ "${OCF_IOS_PROJECTM_PROOF:-}" == 1 ]]; then\n  [[ "$PLATFORM_NAME" == iphonesimulator ]]' in build and
            '  visual=ON\n  analysis=ON\nelif ' in build and
            all(marker+'=true' in build for marker in
                ('OCF_IOS_PROJECTM_PROOF','OCF_IOS_PROJECTM_ANALYSIS_PROOF',
                 'OCF_LABS_ORIGINAL_MOTION','OCF_EXPERIMENTAL_VISUAL_SOURCES')) and
            'assert decoded.count(name) == 1' in build and
            'assert "OCF_APPLE_PRODUCTION=true" not in decoded' in build,
            'Apple Labs native build contract changed: Simulator proof guard')
    require('OCF_LABS_PROJECTM_SOURCE' not in build and 'OCF_APPLE_STATIC_ENGINE=ON' in build,'Apple ordinary engine build changed')
    compact=lambda s:re.sub(r'\s+','',s)
    require('((enabled&&isAndroid)||hasLinuxBackend||hasIOSBackend)&&hasAudioEngine&&hasPlayback' in compact(visual) and
            'boolhasIOSBackend=false' in compact(visual) and
            "constiosProjectMProofEnabled=bool.fromEnvironment('OCF_IOS_PROJECTM_PROOF')&&bool.fromEnvironment('OCF_IOS_PROJECTM_ANALYSIS_PROOF')&&labsOriginalMotion&&experimentalVisualSourcesEnabled;" in compact(visual),
            'Apple visual backend admission changed')
    require('canShowEyesOpen(isAndroid:Platform.isAndroid,hasLinuxBackend:Platform.isLinux&&mainLinuxEyesOpen,hasIOSBackend:Platform.isIOS&&widget.iosVisualizerProof,' in compact(main) and
            'Platform.isIOS&&awaitdetectIOSProjectMProof()' in compact(main) and
            'this.iosVisualizerProof=false' in compact(main),
            'Now Playing visual platform gate changed')
    # The guided route has its own ordinary mixer, not the Labs PCM/analysis
    # tap. Retain the exact existing ProjectM platform predicate and ensure
    # the sole tap stays inside showEyesOpen's native renderer subtree.
    body=compact(main)
    require(re.search(r'finalshowEyesOpen=canShowEyesOpen\(.*?\);',body) and
        main.count('.openLabsVisualAudio()')==1 and
        0 <= body.find('if(showEyesOpen)Padding(') < body.find('.openLabsVisualAudio()'),
        'Unexpected visual tap call routes')
    require(re.search(r'option\(OCF_GUIDED_VISUAL_AUDIO\s+"[^"\n]+"\s+ON\)',cmake),
        'Ordinary guided visual audio contract changed')
    require('labsMeasuredAnalysisEnabled' in measured and 'regularAndroidMeasuredAnalysisEnabled' in measured and 'regularLinuxMeasuredAnalysisEnabled' in measured and "'OCF_APPLE' not in measured",'Apple measured visual admission changed')
    require("_ownsEngine=independent||!Platform.isAndroid" in compact(engine) and "_ownsEngine?'ocf_engine_new':'ocf_android_shared_engine'" in compact(engine),'Apple/Android engine selection changed')
    literals=set(re.findall(r"'((?:ocf_)[a-zA-Z0-9_]+)'",engine))
    unknown_labs={n for n in literals if n.startswith('ocf_labs_')}-LABS
    require(not unknown_labs,'New unreviewed Labs ABI: '+','.join(sorted(unknown_labs)))
    ordinary=literals-LABS-ANDROID
    require(BASE<=ordinary,'Ordinary audio ABI minimum changed')
    # Every required ordinary FFI literal must be declared in the reviewed
    # native headers; an unknown literal is not silently ignored.
    headers='\n'.join(p.read_text() for p in (root/'native').glob('*.h'))
    require(all(re.search(r'\b'+name+r'\b',headers) for name in ordinary),'Undeclared ordinary Apple audio ABI literal')
    return ordinary


def verify(root,nm):
    expected=ordinary_contract(root)
    actual=set(re.findall(r'(?m)\s_(ocf_[A-Za-z0-9_]+)$',nm))
    missing=expected-actual;require(not missing,'Missing ordinary Apple native audio exports: '+','.join(sorted(missing)))
    extra={n for n in actual if n.startswith('ocf_labs_') or n in ANDROID};require(not extra,'Unadmitted Labs/Android exports in ordinary Apple binary: '+','.join(sorted(extra)))
    return len(expected)


def main():
    p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('native_symbols',type=Path);a=p.parse_args()
    count=verify(a.source,a.native_symbols.read_text());print(f'ORDINARY_APPLE_AUDIO_ABI_PASS {count} required exports; Labs/Android exports absent by reviewed platform contract')

if __name__=='__main__':
    try:main()
    except (ValueError,OSError) as error:sys.exit(str(error))

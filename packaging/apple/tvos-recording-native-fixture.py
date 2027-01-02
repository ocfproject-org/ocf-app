#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Actual native engine transport proof with generated PCM silence; no outside media.

Run only against an isolated host library built with OCF_TEST_PACED_NULL_AUDIO.
The native UI/Swift cache and real Apple hardware are separate proof gates.
"""
import ctypes as C
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import time
import wave


def main():
    library = Path(sys.argv[1]).resolve()
    if not (library.parent / 'CMakeCache.txt').is_file() or 'OCF_TEST_PACED_NULL_AUDIO' not in (library.parent/'CMakeCache.txt').read_text():
        raise SystemExit("Require isolated paced-null build; never open a real audio device")
    engine = C.CDLL(str(library))
    ptr = C.c_void_p
    for name, args, result in [
        ('ocf_engine_new',[],ptr),('ocf_engine_free',[ptr],None),
        ('ocf_play_recording',[ptr,C.c_char_p,C.c_int,C.c_double,C.c_double],C.c_int),
        ('ocf_track_duration',[ptr],C.c_double),('ocf_track_elapsed',[ptr],C.c_double),
        ('ocf_track_seek',[ptr,C.c_double],C.c_int),('ocf_track_seek_state',[ptr],C.c_int),
        ('ocf_state',[ptr],C.c_int),('ocf_pause',[ptr],C.c_int),('ocf_resume',[ptr],C.c_int),
        ('ocf_stop',[ptr],C.c_int),('ocf_master',[ptr,C.c_float],None)]:
        fn=getattr(engine,name);fn.argtypes=args;fn.restype=result
    def wait(predicate):
        for _ in range(150):
            if predicate():return
            time.sleep(.02)
        raise AssertionError("Native transport timed out")
    with tempfile.TemporaryDirectory(prefix='ocf-tv-native-silence-') as directory:
        f=Path(directory)/'fixture.wav'
        with wave.open(str(f),'wb') as wav:
            wav.setparams((2,2,48000,0,'NONE','not compressed'))
            wav.writeframes(bytes(20*48000*4))
        digest=hashlib.sha256(f.read_bytes()).hexdigest()
        e=engine.ocf_engine_new();assert e
        try:
            engine.ocf_master(e,.3)
            assert engine.ocf_play_recording(e,str(f).encode(),0,0,0)==0
            wait(lambda: abs(engine.ocf_track_duration(e)-20)<.05)
            wait(lambda:engine.ocf_state(e)==1 and engine.ocf_track_elapsed(e)>.15)
            assert engine.ocf_pause(e)==0
            wait(lambda:engine.ocf_state(e)==2)
            at=engine.ocf_track_elapsed(e);time.sleep(.2)
            assert abs(engine.ocf_track_elapsed(e)-at)<.05
            assert engine.ocf_track_seek(e,10)==0
            wait(lambda:engine.ocf_track_seek_state(e)==0 and abs(engine.ocf_track_elapsed(e)-10)<.1)
            assert engine.ocf_state(e)==2 and engine.ocf_resume(e)==0
            wait(lambda:engine.ocf_state(e)==1 and engine.ocf_track_elapsed(e)>10.15)
            assert engine.ocf_stop(e)==0
            wait(lambda:engine.ocf_state(e)==0)
            assert hashlib.sha256(f.read_bytes()).hexdigest()==digest
        finally:engine.ocf_engine_free(e)
        print(json.dumps({'synthetic_wav_sha256':digest,'actual_native_duration':20,'native_pause_seek_resume_stop':True,
            'only_paced_null_audio':True,'network':False,'native_library_sha256':hashlib.sha256(library.read_bytes()).hexdigest()}))


if __name__=='__main__':main()

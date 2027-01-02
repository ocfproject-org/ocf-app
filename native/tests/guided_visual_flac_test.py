#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Independent decode of native visual-mix FLAC with synthetic DC fixtures."""
import ctypes as c
import math
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import wave
import zlib

RATE=48000
class Voice(c.Structure):
    _fields_=[('path',c.c_char_p),('start',c.c_uint64),('gain',c.c_float)]
class Block(c.Structure):
    _fields_=[('bed',c.c_char_p),('frames',c.c_uint64),('voices',c.c_void_p),('voice_count',c.c_uint32),('repeat',c.c_uint32),('gain',c.c_float),('offset',c.c_uint64),('window_start',c.c_uint64),('original_frames',c.c_uint64)]
Progress=c.CFUNCTYPE(c.c_int,c.c_uint64,c.c_uint64,c.c_void_p)
def png_chunk(tag,data):return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data))
cover=b'\x89PNG\r\n\x1a\n'+png_chunk(b'IHDR',struct.pack('>IIBBBBB',1,1,8,2,0,0,0))+png_chunk(b'IDAT',zlib.compress(b'\0\x12\x44\x66'))+png_chunk(b'IEND',b'')
def fixture(path,seconds,left,right):
    with wave.open(str(path),'wb') as wav:
        wav.setparams((2,2,RATE,0,'NONE',''));wav.writeframes(struct.pack('<hh',left,right)*int(RATE*seconds))
def decoded(path):
    data=subprocess.check_output(['flac','-d','--silent','-c','--force-raw-format','--endian=little','--sign=signed',str(path)])
    def sample(frame,ch):return int.from_bytes(data[frame*6+ch*3:frame*6+ch*3+3],'little',signed=True)/8388608
    return data,sample

def main():
    lib=c.CDLL(sys.argv[1]);render=lib.ocf_render_guided_visual_mix_flac_v1
    render.argtypes=[c.POINTER(Block),c.c_char_p,c.c_float,c.c_float,c.c_char_p,c.c_char_p,c.c_char_p,c.c_uint32,Progress,c.c_void_p];render.restype=c.c_int
    with tempfile.TemporaryDirectory(prefix='ocf-guided-export-fixture-') as temp:
        root=Path(temp);bed=root/'bed.wav';voice=root/'voice.wav';amb=root/'ambience.wav'
        fixture(bed,1.125,8192,0);fixture(voice,1.75,0,12288);fixture(amb,.875,4096,4096)
        bg,vg,ag,master=.2,.5,.75,.6
        spoken=Voice(bytes(voice),0,vg);total=4*RATE
        for mask in range(8):
            b=Block(bytes(bed) if mask&1 else None,total,c.cast(c.byref(spoken),c.c_void_p) if mask&2 else None,1 if mask&2 else 0,1 if mask&1 else 0,bg,0,0,0)
            out=root/f'mask-{mask}.flac';seen=[]
            @Progress
            def progress(done,all_frames,_):seen.append((done,all_frames));return 1
            status=render(c.byref(b),bytes(amb) if mask&4 else None,ag,master,bytes(out),b'Synthetic visual mix',cover,len(cover),progress,None)
            if not mask:
                assert status!=0 and not out.exists();continue
            assert status==0 and seen[-1]==(total,total)
            assert int(subprocess.check_output(['metaflac','--show-sample-rate',str(out)]))==RATE
            assert int(subprocess.check_output(['metaflac','--show-bps',str(out)]))==24
            data,sample=decoded(out);assert len(data)==total*6
            n=(bool(mask&1)+bool(mask&2)+bool(mask&4))
            left=((.25*bg if mask&1 else 0)+(.125*ag if mask&4 else 0))*master/n
            right=((.375*vg if mask&2 else 0)+(.125*ag if mask&4 else 0))*master/n
            after=(.125*ag if mask&4 else 0)*master/n
            for frame in [RATE//2,RATE+RATE//4]:
                assert abs(sample(frame,0)-left)<2e-6,(mask,frame,sample(frame,0),left)
                assert abs(sample(frame,1)-right)<2e-6,(mask,frame,sample(frame,1),right)
            assert abs(sample(3*RATE+RATE//4,0)-left)<2e-6
            assert abs(sample(3*RATE+RATE//4,1)-after)<2e-6
            # Independent all-zero master proves no hidden normalization/downstream gain.
            mute=root/f'mute-{mask}.flac';assert render(c.byref(b),bytes(amb) if mask&4 else None,ag,0,bytes(mute),b'Synthetic muted mix',cover,len(cover),progress,None)==0
            assert set(decoded(mute)[0])=={0}
        # Existing ordinary v8/v9 remain byte-equivalent at their default
        # master. A new visual export never changes their ambient or gain path.
        v8=lib.ocf_render_timeline_flac_v8;v9=lib.ocf_render_timeline_flac_v9
        args=[c.POINTER(Block),c.c_uint32,c.c_void_p,c.c_uint32,c.c_uint64,c.c_uint64,c.c_void_p,c.c_uint32,c.c_char_p,c.c_char_p,c.c_char_p,c.c_uint32,Progress,c.c_void_p,c.c_uint64,c.c_uint32,c.c_char_p,c.c_uint64,c.c_void_p,c.c_uint32]
        v8.argtypes=args;v9.argtypes=args+[c.c_void_p,c.c_uint32];v8.restype=v9.restype=c.c_int
        b=Block(bytes(bed),total,None,0,1,.35,0,0,0)
        old=root/'ordinary-v8.flac';new=root/'ordinary-v9.flac'
        base=[c.byref(b),1,None,0,0,0,None,0,bytes(old),b'Ordinary synthetic',cover,len(cover),Progress(lambda *_:1),None,0,0,None,0,None,0]
        assert v8(*base)==0;base[8]=bytes(new);assert v9(*base,None,0)==0
        assert decoded(old)[0]==decoded(new)[0]
        invalid=root/'invalid.flac';assert render(c.byref(b),None,0,1.01,bytes(invalid),b'Invalid',cover,len(cover),Progress(lambda *_:1),None)!=0 and not invalid.exists()
        cancelled=root/'cancelled.flac';assert render(c.byref(b),None,0,.5,bytes(cancelled),b'Cancel',cover,len(cover),Progress(lambda done,*_: int(done==0)),None)!=0 and not cancelled.exists()
        print('PASS 7 decoded visual FLAC source combinations, actual independent lane/master gains, one-shot voice, loop duration, zero-source rejection and zero-master silence')
if __name__=='__main__':main()

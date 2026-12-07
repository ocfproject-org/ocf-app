"""Synthesize two original, short, mono notification tones. No samples."""
import math
import struct
import wave
from pathlib import Path
root=Path('android/app/src/main/res/raw')
rate=24000
for name,duration,notes in [
    ('chime',1.05,[(0, 659.255, 1), (.24, 880, .75)]),
    ('bell',.9,[(0, 523.251, 1), (0, 1046.502, .22), (0, 1480, .1)]),
]:
    samples=[]
    for i in range(round(duration*rate)):
        t=i/rate
        value=0.
        for start,freq,volume in notes:
            elapsed=t-start
            if elapsed<0: continue
            envelope=min(1, elapsed/.026)*math.exp(-4.9*elapsed)
            value+=math.sin(2*math.pi*freq*elapsed)*envelope*volume
        fade=min(1,max(0,duration-t)/.12)
        samples.append(round(value*fade*6500))
    with wave.open(str(root/f'ocf_soft_{name}.wav'),'wb') as file:
        file.setparams((1,2,rate,0,'NONE','not compressed'))
        file.writeframes(struct.pack(f'<{len(samples)}h',*samples))

#!/usr/bin/env python3
"""Prepare only the three identified CC0 user-supplied WAVs. No download."""
import argparse
import array
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import tempfile

SOURCES = [
    ('584945__richwise__rain-loop-1.wav', '0a165a1390776c76e7c476415283060fff96d6d2a5f44c9d8022a74d49aaa811', 'Rain Loop 1', 'richwise', 'https://freesound.org/people/richwise/sounds/584945/', 'rain-field-v1.flac', 2, 48000, 24, 3492521, 0),
    ('829627__nox_sound__ambiance_ocean_praia_dos_moinhos_loop_stereo_02.wav', 'daebb480e1fab2bede1a3d74a41a64c6e6181e0aebca48c7a19520b0477f43f6', 'Ambiance_Ocean_Praia_dos_Moinhos_Loop_Stereo_02', 'Nox_Sound', 'https://freesound.org/people/Nox_Sound/sounds/829627/', 'ocean-field-v1.flac', 2, 96000, 24, 5568017, 0),
    ('621786__pospecstudio__sea-loop.wav', '45a8f351c35f39ee7dff114b497bf8dddf2445f9cc38430abb1c5f52eb58ff0a', 'sea loop.wav', 'PospecStudio', 'https://freesound.org/people/PospecStudio/sounds/621786/', 'sea-field-v1.flac', 1, 44100, 16, 2197726, 4800),
]
LICENSE = 'https://creativecommons.org/publicdomain/zero/1.0/'
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def run(*args, **kw):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, **kw)
def ff(*args):
    return run('ffmpeg', '-hide_banner', '-nostdin', '-threads', '1', '-filter_threads', '1', *args)
def measure(path):
    stderr = ff('-i',str(path),'-af','ebur128=peak=true','-f','null','-').stderr.decode()
    loud = float(re.findall(r'I:\s+(-?\d+\.\d+) LUFS',stderr)[-1])
    peak = float(re.findall(r'Peak:\s+(-?\d+\.\d+) dBFS',stderr)[-1])
    return loud, peak
def metrics(data,channels):
    frames=len(data)//channels
    diff=[math.sqrt(sum((data[n]-data[n-channels])**2 for n in range(c+channels,len(data),channels))/(frames-1)) for c in range(channels)]
    return {'frames':frames,'seconds':round(frames/48000,6),'peakDbfs':round(20*math.log10(max(map(abs,data))),2),
            'seamJumpOverDiffRms':[round(abs(data[c]-data[-channels+c])/diff[c],3) for c in range(channels)]}
def main():
    p=argparse.ArgumentParser()
    p.add_argument('source_directory',type=Path)
    p.add_argument('--output',type=Path,default=Path('assets/ambience'))
    args=p.parse_args()
    out=args.output
    if sys.byteorder != 'little':
        raise RuntimeError('This reproducibility tool requires little-endian PCM.')
    encoder=run('ffmpeg','-version').stdout.decode().splitlines()[0].split()[2]
    with tempfile.TemporaryDirectory() as temporary:
        tmp=Path(temporary)
        rows=[]
        for name, expected, title, creator, url, dest, channels, sr, bits, original_frames, overlap in SOURCES:
            source=args.source_directory/name
            if sha(source)!=expected: raise ValueError(f'Unexpected source bytes: {name}')
            pcm=array.array('f',ff('-i',str(source),'-ar','48000','-f','f32le','-').stdout)
            if overlap:
                # Join tail and head with complementary raised cosine weights.
                # Start after the blended portion; boundary follows original head
                # at adjacent samples, not the recording's original discontinuity.
                fade=array.array('f')
                for i in range(overlap):
                    w=.5-.5*math.cos(math.pi*i/(overlap-1))
                    for c in range(channels):
                        fade.append((1-w)*pcm[len(pcm)-overlap*channels+i*channels+c]+w*pcm[i*channels+c])
                pcm=pcm[overlap*channels:-overlap*channels]+fade
            raw=tmp/'loop.f32'
            raw.write_bytes(pcm.tobytes())
            baseline=tmp/'loop.wav'
            ff('-y','-f','f32le','-ar','48000','-ac',str(channels),'-i',str(raw),'-c:a','pcm_f32le',str(baseline))
            loud,peak=measure(baseline)
            gain=min(-26-loud,-12.7-peak)
            final=out/dest
            ff('-y','-i',str(baseline),'-map_metadata','-1','-af',f'volume={gain:.3f}dB','-c:a','flac','-sample_fmt','s16','-compression_level','8',str(final))
            loud,peak=measure(final)
            data=array.array('f',ff('-i',str(final),'-f','f32le','-').stdout)
            m=metrics(data,channels)
            if peak > -12.5 or max(m['seamJumpOverDiffRms'])>3 or max(map(abs,data))>.24:
                raise ValueError(f'Failed peak/seam bounds {dest}: {m}, {peak}')
            rows.append({'asset':dest,'title':title,'creator':creator,'source':url,'license':'CC0-1.0','licenseUrl':LICENSE,
                'originalFilename':name,'originalSha256':expected,'originalRateHz':sr,'originalPcmBits':bits,'originalFrames':original_frames,'encoderVersion':encoder,'channels':channels,'sampleRateHz':48000,
                'pcmBits':16,'staticGainDb':round(gain,3),'complementaryOverlapFrames':overlap,'lufsI':loud,'truePeakDbfs':peak,
                'bytes':final.stat().st_size,'sha256':sha(final),**m})
        (out/'field-recordings.json').write_text(json.dumps(rows,indent=2)+'\n')
        print(json.dumps(rows,indent=2))
if __name__=='__main__': main()

#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Compare decoded public v8 FLAC against verified native live reference."""
import ctypes as c
from pathlib import Path
import struct
import subprocess
import sys
import zlib

from timeline_flac_test import Block, C1Window, Progress, png_chunk


class Join(c.Structure):
    _fields_ = [("fade", c.c_uint64), ("cue", c.c_uint32)]


def main():
    lib = c.CDLL(str(Path(sys.argv[1]).resolve()))
    root = Path(sys.argv[2]).resolve()
    render7, render8 = lib.ocf_render_timeline_flac_v7, lib.ocf_render_timeline_flac_v8
    common = [
        c.POINTER(Block), c.c_uint32, c.c_void_p, c.c_uint32,
        c.c_uint64, c.c_uint64, c.POINTER(C1Window), c.c_uint32,
        c.c_char_p, c.c_char_p, c.c_char_p, c.c_uint32, Progress, c.c_void_p,
        c.c_uint64, c.c_uint32, c.c_char_p, c.c_uint64,
    ]
    render7.argtypes, render8.argtypes = common, common + [c.POINTER(Join), c.c_uint32]
    render7.restype = render8.restype = c.c_int
    rate, frames = 48000, 12 * 48000
    a, b = bytes(root / 'edge-a.wav'), bytes(root / 'edge-b.wav')
    blocks = (Block * 3)(Block(a, frames, None, 0, 1, .65, 0, 0, 0),
                         Block(b, frames, None, 0, 1, .55, 0, 0, 0),
                         Block(a, frames, None, 0, 1, .65, 0, 0, 0))
    cover = (b'\x89PNG\r\n\x1a\n' +
             png_chunk(b'IHDR', struct.pack('>IIBBBBB', 1, 1, 8, 6, 0, 0, 0)) +
             png_chunk(b'IDAT', zlib.compress(b'\x00\x12\x34\x56\xff')) +
             png_chunk(b'IEND', b''))
    mixed = (Join * 2)(Join(2 * rate, 1), Join(rate // 4, 2))
    uniform = (Join * 2)(Join(rate, 1), Join(rate, 1))

    def decode(name, joins=None, global_fade=0, global_cue=0, count=2, valid=True, noise=0, ambience=None, end_fade=0):
        destination = root / f'{name}.flac'
        destination.unlink(missing_ok=True)
        progress = []
        def report(done, total, _):
            progress.append((done, total))
            return 1
        args = [blocks, 3, None, 0, 0, 0, None, 0, bytes(destination), b'Synthetic', cover,
                len(cover), Progress(report), None, global_fade, (global_cue << 4) | noise, bytes(ambience) if ambience else None, end_fade]
        result = render7(*args) if joins is None else render8(*args, joins, count)
        if not valid:
            assert result != 0 and not destination.exists()
            return
        assert result == 0 and progress[-1] == (frames * 3, frames * 3)
        pcm = subprocess.check_output(['flac', '-d', '--silent', '-c', '--force-raw-format',
                                      '--endian=little', '--sign=signed', str(destination)])
        assert len(pcm) == frames * 3 * 6
        return pcm

    assert decode('placement-mixed', mixed) == (root / 'placement-reference.s24le').read_bytes()
    assert decode('placement-uniform', uniform) == decode('legacy-uniform', global_fade=rate, global_cue=1)
    assets = Path(__file__).resolve().parents[2] / 'assets' / 'ambience'
    for name, noise, ambience in [
        ('sweeping-pink', 4, None),
        ('rain-field', 0, assets/'rain-field-v1.flac'),
        ('ocean-field', 0, assets/'ocean-field-v1.flac'),
        ('sea-field', 0, assets/'sea-field-v1.flac'),
    ]:
        pcm = decode('placement-combined-'+name, mixed, noise=noise, ambience=ambience, end_fade=rate)
        assert pcm == (root/f'placement-{name}.s24le').read_bytes()
        assert pcm[-6:] == b'\0'*6
        print('Decoded v8 mixed joins + final fade +', name, 'match live stereo PCM')
    decode('placement-bad-count', mixed, count=1, valid=False)
    decode('placement-bad-cue', (Join * 2)(Join(rate, 1), Join(rate, 3)), valid=False)
    print('Decoded v8 FLAC: 1,728,000 exact stereo frames match verified live PCM; uniform legacy v7 parity; invalid joins rejected.')


if __name__ == '__main__':
    main()

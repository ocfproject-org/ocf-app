#!/usr/bin/env python3
"""Actual native paced-null engine symbol and tap lifecycle, fixture only.

Refuse to start playback unless the dedicated test-only symbol is present.
No audio output device, render dispatch, user files or music.
"""
import ctypes as c
import math
from pathlib import Path
import struct
import sys
import time
import wave


def require(value, message):
    if not value:
        raise RuntimeError(message)


def wait_for(predicate, seconds=20):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if predicate():
            return True
        time.sleep(.02)
    return False


class Spectrum(c.Structure):
    _fields_ = [("first_frame", c.c_uint64), ("sample_rate", c.c_uint32),
                ("pair_count", c.c_uint32), ("modulation_count", c.c_uint32),
                ("ambiguous", c.c_uint32), ("left_hz", c.c_double * 24),
                ("right_hz", c.c_double * 24), ("modulation_channel", c.c_uint32 * 2),
                ("modulation_carrier_hz", c.c_double * 2),
                ("modulation_rate_hz", c.c_double * 2), ("modulation_depth", c.c_double * 2)]


def main():
    require(len(sys.argv) == 3, "test engine path and new synthetic fixture path required")
    engine_path, fixture = map(Path, sys.argv[1:])
    require(engine_path.is_file() and not fixture.exists(), "invalid test fixture or engine")
    lib = c.CDLL(str(engine_path.resolve()))
    require(hasattr(lib, "ocf_test_resume_output"), "not the explicit paced-null test build")
    def bind(name, result, *args):
        fn = getattr(lib, name)
        fn.restype = result
        fn.argtypes = args
        return fn
    ptr = c.c_void_p
    new = bind("ocf_engine_new", ptr)
    free = bind("ocf_engine_free", None, ptr)
    play = bind("ocf_play_recording", c.c_int, ptr, c.c_char_p, c.c_int, c.c_double, c.c_double)
    elapsed = bind("ocf_track_elapsed", c.c_double, ptr)
    state = bind("ocf_state", c.c_int, ptr)
    pause = bind("ocf_pause", c.c_int, ptr)
    resume = bind("ocf_resume", c.c_int, ptr)
    stop = bind("ocf_stop", c.c_int, ptr)
    master = bind("ocf_master", None, ptr, c.c_float)
    enable_pcm = bind("ocf_labs_visual_enable", None, ptr, c.c_int)
    read_pcm = bind("ocf_labs_visual_read", c.c_uint32, ptr, c.POINTER(c.c_float), c.c_uint32)
    enable_analysis = bind("ocf_labs_analysis_enable", c.c_int, ptr, c.c_int)
    read_spectrum = bind("ocf_labs_analysis_spectrum", c.c_int, ptr, c.POINTER(Spectrum))
    seek = bind("ocf_track_seek", c.c_int, ptr, c.c_double)
    seek_state = bind("ocf_track_seek_state", c.c_int, ptr)
    # Basic synthetic stereo analysis fixture, not music or a user recording.
    rate = 48000
    with wave.open(str(fixture), "wb") as wav:
        wav.setparams((2, 2, rate, 0, "NONE", "not compressed"))
        for second in range(24):
            wav.writeframes(b"".join(struct.pack("<hh", round(16000*math.sin(math.tau*201*i/rate)),
                                                   round(8000*math.sin(math.tau*205*i/rate)))
                                     for i in range(second*rate, (second+1)*rate)))
    e = new()
    require(e, "test engine failed")
    pcm = (c.c_float * 1024)()
    spectrum = Spectrum()
    def pair():
        if not read_spectrum(e, c.byref(spectrum)):
            return False
        require(spectrum.sample_rate == 48000 and spectrum.pair_count == 1 and not spectrum.ambiguous,
                "incorrect measured pair eligibility")
        require(abs(spectrum.left_hz[0]-201) < .075 and abs(spectrum.right_hz[0]-205) < .075,
                "measured stereo carriers differ")
        return True
    try:
        master(e, 1)
        require(play(e, str(fixture.resolve()).encode("utf-8"), 0, 0, 0) == 0, "paced synthetic play")
        require(wait_for(lambda: elapsed(e) > .15), "clock not advancing")
        require(read_pcm(e, pcm, 512) == 0 and not read_spectrum(e, c.byref(spectrum)), "tap active without request")
        enable_pcm(e, 1)
        samples = []
        def copy_pcm():
            n = read_pcm(e, pcm, 512)
            require(n <= 512, "PCM overread")
            samples[:] = pcm[:n*2]
            return n > 0 and any(abs(v) > .01 for v in samples)
        require(wait_for(copy_pcm), "passive PCM missing")
        require(all(math.isfinite(v) for v in samples), "nonfinite passive PCM")
        require(enable_analysis(e, 1) == 0 and wait_for(pair), "measured result unavailable")
        first = spectrum.first_frame
        enable_pcm(e, 0)
        before = elapsed(e)
        require(read_pcm(e, pcm, 512) == 0 and state(e) == 1, "tap disable altered playback")
        require(wait_for(lambda: elapsed(e) > before+.1), "clock stalled when tap disabled")
        require(pause(e) == 0 and not read_spectrum(e, c.byref(spectrum)), "pause failed to invalidate analysis")
        require(seek(e, .5) == 0 and wait_for(lambda: seek_state(e) == 0), "paused seek failed")
        require(abs(elapsed(e)-.5) < .001 and not read_spectrum(e, c.byref(spectrum)), "stale seek result")
        require(resume(e) == 0 and not read_spectrum(e, c.byref(spectrum)), "stale resume result")
        enable_pcm(e, 1)
        require(wait_for(copy_pcm) and wait_for(pair), "fresh PCM/analysis after resume")
        require(spectrum.first_frame != first and spectrum.first_frame >= 24000, "non-fresh measured window")
        enable_pcm(e, 0)
        require(enable_analysis(e, 0) == 0 and not read_spectrum(e, c.byref(spectrum)), "analysis disable failed")
        require(state(e) == 1 and stop(e) == 0, "tap altered playback transport")
        print("PACED_NULL_NATIVE_PASS actual stereo PCM and measured carriers; pause/seek/resume; no physical audio output")
    finally:
        free(e)
        fixture.unlink(missing_ok=True)


if __name__ == "__main__":
    main()

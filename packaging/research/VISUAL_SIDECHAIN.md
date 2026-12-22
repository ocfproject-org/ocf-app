# Measured Visualizer sidechain feasibility (synthetic only)

This offline prototype is not imported by the app. It takes four seconds of
contiguous normalized stereo PCM at 32, 44.1 or 48 kHz. Separate Hann-windowed
spectra produce stationary carrier candidates; reciprocal, unambiguous
cross-channel matches report a signed frequency difference. Common carriers
are rejected even if their stereo phases differ. For the dominant carrier in
each channel, comparably strong symmetric sidebands plus a coherent complex
phase relation can support an AM candidate. The output is not an estimate of
a particular user's physiological response or proof of how a track was made.

Run the synthetic acceptance tests with:

    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -v -s packaging/research

Python and NumPy are research-host dependencies only. Synthetic checks cover
isolated stereo pairs at three rates, swapped channels, inverted mono,
phase-coherent AM and an incoherent sideband control, seeded noise, silence,
multiple/ambiguous partners, finite/complete windows and seek/resume/device
reset. Representative combined stereo/AM analysis on a Pop!_OS Intel
i7-11800H at 48 kHz took 23.59 ms median and 24.58 ms p95 across 32 warmed
runs under NumPy 2.0.2. This is desktop CPU evidence, not mobile, realtime
audio-thread, power or rendered timing evidence.

## Why it is not wired into OCF yet

The existing ProjectM tap intentionally skips older frames. Its read is
capped at 512 frames, and the Dart consumer polls roughly every 33 ms. At
48 kHz that is roughly a 512-frame observation per 1,584 input frames, not
a contiguous analysis window. Concatenating these frames would introduce
false frequencies and shifts.

A future opt-in native worker needs an independent, bounded sidechain
reader with monotonic frame indices, actual sample rate, and reset epochs
for seek, pause, source change, underrun, and route/rate changes. Drop a
candidate entirely after any gap until a full contiguous window is
available. Do not run spectral analysis on the realtime audio callback.
Ordinary ProjectM, manual reference and smooth flow should remain unchanged.

Real FM/SAM, closely spaced or ramping pairs, multi-source mixes, per-channel
noise and volume changes need more validation. A frequency difference and
phase-coherent spectral pattern cannot prove binaural provenance or recover
the public Focus asset's exact rendered phase. Any visual mapping should be
slow and bounded, with no deliberate brightness strobes, and a missing or
ambiguous result should not become a guessed Focus label.

## Native transport prototype

`native/labs_analysis_feed.hpp` is a separate, currently unwired SPSC feed:
up to 16 packets of at most 1,024 stereo frames, with no allocation,
lock, spinning, FFT, or audio-buffer mutation in its producer. An inactive
publish checks one atomic flag and returns. Full/invalid packets drop
without blocking and invalidate queued/held candidate data. Each accepted
packet carries sample rate, first frame, source epoch, subscription and
loss epoch. The worker should explicitly invalidate on seek, pause/resume
and route change, reclaim a full contiguous window before analysis, and
recheck the token before presenting an advisory estimate. Neither the
existing PCM tap nor its renderer changes.

The source callback must supply exact first-frame and format metadata for
the same copied region; the prototype intentionally does not pretend to
observe engine seek epochs that have not been wired. It does not guarantee
reconstructible acoustic phase after output conversion or resampling.
A dedicated off-audio worker, an audited engine call site with lifecycle
epochs, feature flag and device-level measurements are needed before use.

Native synthetic test (with optional AddressSanitizer/UndefinedBehaviorSanitizer):

    g++ -std=c++20 -O2 -Wall -Wextra -Werror -pthread \
      native/tests/labs_analysis_feed_test.cpp -o /tmp/labs-analysis-feed-test
    /tmp/labs-analysis-feed-test

The test checks exact unchanged stereo bytes; disabled/null input; adjacent
and broken sequence; rate/epoch changes; seek invalidation before new
samples; disable/re-enable; overflow; oversized input; and concurrent SPSC
publication. The 2M-call inactive benchmark is an isolated host measurement,
not an engine or mobile callback budget.

## Native engine integration experiment (compile default OFF)

Set CMake `OCF_LABS_CONTINUOUS_ANALYSIS=ON` in an experimental native build
and call the experiment's native enable API. The second opt-in starts a
worker. No Dart/ProjectM setting uses it. The callback copies an already
rendered output block after writing the device buffer, only if it comes
from one complete decoded source with no noise, extra lanes, underrun or
pending seek. It stamps the engine's 48 kHz output frame clock, not a
physical output/sample clock. Reconfiguration, routing and seek
invalidate epochs. If a callback was already running during invalidation,
its old token can't admit that chunk into a fresh window.

The off-callback worker reports four-second per-channel RMS diagnostics
only. No spectral candidate or display control is wired into OCF. The
prior synthetic NumPy analysis remains offline; actual PCM carrier
analysis, latency/power measurements, device acceptance, phase provenance
and rendered behavior are distinct remaining checks. This does not
measure or claim entrainment.

Test the engine with `-DOCF_TEST_PACED_NULL_AUDIO` on a disposable host,
using a 14-second 48 kHz synthetic stereo WAV with amplitudes 12000 and
6000 (16-bit PCM, different carriers). Build and run
`native/tests/labs_analysis_engine_test.cpp` against the enabled engine
with `OCF_LABS_CONTINUOUS_ANALYSIS` defined. It confirms native playback
advances, the worker reads 2:1 channel levels, seek/pause/resume require a
new window, disabled reads produce no result and Stop clears diagnostics.
It does not measure sound from hardware.

## Live native candidate estimator

The opt-in worker now also runs `LabsSpectrum` on completed contiguous
windows. It uses a bounded radix-2 FFT with reusable worker-only buffers,
per-channel carrier peaks, reciprocal unambiguous matching, and a
separate sideband/complex-phase check for an AM candidate. The native
diagnostic API returns pair frequencies with channel order, AM candidates,
and ambiguity. It is not called by Dart and does not drive screen pixels.
The callback and output-buffer copy do not change from the transport
prototype; there is no spectral compute, allocation or signal generation
on the callback. Results are withheld after any discontinuity until a
fresh four-second window. A slower worker may overrun the bounded queue
and lose a result safely.

The optimized synthetic 48 kHz combined stereo/AM workload measured
30.62 ms median and 30.96 ms p95 over 32 warmed Intel i7-11800H operations.
The ASan+UBSan test also passed (102.32 ms median under instrumentation,
not a production performance measure). Native cases cover 32/44.1/48
kHz, shifted/swapped carriers, opposite-phase mono, silence, seeded noise,
clipping/nonfinite samples, separable and ambiguous multi-pairs, coherent
AM and an opposed-phase control. The paced-null native engine verified
201 Hz left and 205 Hz right before and after seek/reset from an actual
synthetic WAV, while ordinary playback continued. The physical output,
DSP behavior for source material with ramps or mixes, and device power
budgets remain unverified. Do not infer Focus identity or listener effect.

## Worker lifecycle

The worker is created on first enable and waits on a condition variable
without a timeout when disabled. Turning the mode off invalidates results
and wakes the worker to park; it does not join or wait for an in-progress
FFT. Final engine destruction wakes and joins the worker off the audio
callback. If the active analysis cycle throws, the worker disables that
cycle, invalidates its results and waits for explicit re-enable. It
cannot disable a newer cycle after stop/restart.

`native/tests/labs_analysis_worker_lifecycle_test.cpp` checks zero polling
attempts over a disabled observation interval, deliberately injects an
activation failure, and verifies re-enable and no stale result. The
paced-null engine regression verifies normal playback continues and a
complete new window is required after disable/re-enable.

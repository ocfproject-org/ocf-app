# Optional waking C1 ending

In **Create → Build a session timeline → Ending**, choose **Waking C1 signal**
only if your session already has a spoken waking return and closer. The default
**No extra signal** leaves audio unchanged. **Leave asleep** also leaves audio
unchanged and stores that choice explicitly; it cannot contain waking markers.

Set three positions from the **start of the whole timeline**, not from the
start of a clip: when the waking return completes, when the first word of the
closer starts, and when the last closer word ends. Use the spoken end, not the
end of the audio file if it includes silence. Recheck marker positions after
moving or trimming blocks. A Focus 20 sleep block must end before or at the
waking-return marker; a later sleep block is not a waking ending.

C1 begins with the closer and fades out over the final eight seconds of the
30 seconds after the last spoken word. It is a background signal, not
narration. If the assembly or explicit stop cannot fit the tail, the editor
reports what is missing. Increase the relevant length or switch off the
signal; playback never silently extends a chosen limit. A stereo sweep and
C1 may be used in the same session, but their windows must not overlap.

The reference is [OCF-C1-WAKING-CLOSER-001 v1.0.0](https://github.com/ocfproject-org/open-consciousness-functions/blob/971dcbba822ff1070de304b70ce35e037aa3efb4/scripts/ocf_tools/waking_c1.py):
483, 608 and 632 Hz on the left; 467, 592 and 568 Hz on the right; −34 dBFS
steady RMS per channel before the ordinary player volume, with a four-second
squared-sine rise and eight-second fall. The existing bounded native producer
synthesizes it using the same PCM frame clock as the speech and beds. No new
audio download, file copy, or baked session is required. The app does not
implement the renderer's automatic master extension or word detection for
user recordings. A timeline package retains markers and requires the
`ocf.timeline.ending.v1` capability, so an older player cannot silently omit
the chosen ending. The original recordings are unchanged.

The nonprivate demo has a synthetic bed and synthetic closer marker, not a
spoken meditation. Return complete at 1:33, signal starts at 1:35, marked
closer ends at 1:40, fade starts at 2:02, and the signal ends at 2:10. Build
it with `python3 tool/make-waking-demo.py ocf-waking-c1-demo.zip`. Open it
from **Create → Import or export a session**.

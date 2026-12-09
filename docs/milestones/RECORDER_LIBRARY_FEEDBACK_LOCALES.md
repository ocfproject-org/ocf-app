# Recorder and Library feedback translation drafts

The 27 neutral Spanish and Brazilian Portuguese messages cover recording
permission/start/finish, audition and save feedback, plus file input,
rename, and deletion safeguards. The source blobs are pinned in the draft.
These are UI summaries, not changes to the recorder, media validation,
selection, persistence, or native file/permission behavior.

Use the existing localized busy-data message where the recorder catches
that condition. Keep denial distinct from a silent capture; only promise
that a draft or previous take survives on the exact paths where that is
true. The playback labels are generated fallbacks only; never relabel a
named take, exported audio, or durable metadata. The literal file formats
WAV, FLAC and MP3 and the 120-character limit are unchanged.

Use stable failure reasons and structured local presentation fields.
For the deletion guard, `{references}` is a locally displayed list of
the affected saved sessions/templates, never translation input or a
shareable log field. Do not automatically expose private titles, voice
recordings, file paths, or raw exceptions, and do not weaken the refusal
to delete media when dependent data cannot be checked.

Source only. No testing, microphone use, personal data access, build,
install, platform permission change or release was involved.

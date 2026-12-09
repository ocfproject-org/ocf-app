# Timeline and mix validation translations

This draft covers the 45 distinct validation messages at the recorded
timeline, mix, and time-entry source blobs. Spanish and Brazilian
Portuguese preserve the format versions, ranges, timing limits, and
the 5:00 example. `{blockTitle}` is supplied only at display time;
`{short}` is the remaining duration in seconds, not an asset or ID.
The 30-second ending requirement and 30+4-second transition windows are
distinct. Do not alter timeline duration, calculations or media references
when adopting these strings.

Use a typed error reason with structured display-only fields. Never match
translated prose, translate keys in exported recipes, rewrite saved or user
titles, or replace actionable validation with a misleading connectivity
notice. A block title may appear in the local editor as it does now;
it must not be included in shared diagnostics automatically. Preserve
the existing English behavior and privacy rules. Before use, align
button terminology against actual visible controls in both locales.

Only the source drafts and mapping were saved. No application code,
asset packaging, app install, tests, or release changed.

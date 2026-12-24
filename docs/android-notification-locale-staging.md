# Native notification copy in ordinary Android locale packages

The existing Spanish and Brazilian Portuguese draft XML remains outside the
main resource tree. Both marked Android release entrypoints stage the pair
only after exact ordinary locale receipt registration (channel, revision,
version, build, digest). A disposable archive is required. The helper
validates the resource and format-argument contracts, leaves English
unchanged, and writes a separate release-only resource directory.
Unmarked builds do not use that directory.

The native notification context uses the existing ordinary Android
admission (including the Preview signer) and requires the exact regional
resource marker. Failed admission explicitly uses English. An explicit
app language overrides the device locale; pt-PT does not select pt-BR by
default. The marked Play bundle disables language resource splits so the
in-app selection can differ from the Android locale. Unsigned package
verification checks compiled resource configurations and the actual Play
bundle configuration. The device locale, preference, alarms, channels,
transport actions and private user-authored content are unchanged.

Before delivery, verify actual signed Preview and Play installs with
language mismatches in both directions, notification permission denial,
mute/channel settings, alarms while backgrounded, process restart,
playback and backup messages, public/private reality-check content and
English override. Source checks alone do not establish installed behavior.

# Native notification copy for language-test Preview packages

Control labels in Flutter and the Android lock-screen cards are different UI
surfaces. Normal public English app and Play sources still package only the
default native resource set. The translated XML is in the existing review
directories; do not add it directly to the normal Android resource tree.

After composing a fresh isolated locale-canary build tree with the existing
`AndroidLocaleCanary` signer and receipt verification, and before building
its APK, stage exactly the locales carried by the receipt:

```sh
python3 packaging/stage-android-notification-copy.py \
  --staging-root "$VERIFIED_PREVIEW_BUILD_TREE" \
  --copy-source "$AUDITED_SOURCE_TREE" --locale es,pt-BR
```

Include the printed staged paths in the candidate's signed-package
provenance. The helper validates all IDs and format arguments against default
resources. It writes only the four locale-qualified XML files and the
notification-only context adapter for a paired build. It refuses an existing
output rather than replacing it. In a single-locale build it stages only that
pair of resource files; inside the app the existing receipt is authoritative
for which of those locales can actually be selected. Do not invoke this stage on
a normal checkout or merge its generated resources into an English release.

The preview adapter calls the existing native runtime package, signing
certificate, receipt hash and build-kind verification before accepting the
app's language choice. It explicitly chooses English resources if the adapter
is in an unadmitted package/copy. Only the private resource context is changed;
the system locale, preference, recurring schedules, alarm IDs, action IDs,
notification privacy and user-entered checks are unchanged. An explicit
language overrides the device; device default supports regional Spanish but
does not mistake pt-PT for pt-BR.

An installed test must verify actual notification delivery with the app in
the background, process restart, and an explicit app/device locale mismatch
in both directions. Inspect the Android-public reality notification separately:
it must not include titles or prompts from user-written checks. Verify
notification permission denial, unchanged scheduled reminder times,
existing channel mute settings, and English override on a non-English device.
System-owned permission dialog text/Android controls use OS language.
This source change does not add iOS notifications; the app only exposes native
practice notifications on Android. No Apple permission rationale or new
permissions were added.

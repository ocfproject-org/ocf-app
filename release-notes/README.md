# App prerelease notes

Add a new file under release-notes/fragments in the PR that makes a user-facing
change. Review it as public copy. Use one plain-text line, at most 280 characters,
with no URLs, personal data, credentials, or unpublished material. Choose a
unique lowercase file name ending in .txt, with one of these prefixes:

- feature- for new capabilities.
- fix- for fixes people can notice.
- locale- for language or translation changes.
- install- for installation or update notes.

For example, fix-download-progress.txt might say that download progress now
appears beneath the playback controls. Once a fragment has merged, do not
rename, edit or remove it. If a correction is needed, add a new note instead.
Maintenance with no user-facing effect does not need a fragment.

The generator takes the version planner's alpha version and two exact Git
commit SHAs: the previous published release source and the candidate. For the
first release, explicitly choose the reviewed starting commit. Both commits
and their ancestry must be available in the app checkout. Only newly added
fragments in that range are included. They are grouped and sorted consistently.
The generator prints Markdown; it does not tag, publish, sign or update the
source tree. Verified packages are the source of minimum OS, signing, download,
hash and install or update details, not CI logs or commit messages.

For a signed private preview, render with `--bundled --private` from its last
delivered source **before** packaging Flutter assets. Render into a temporary
file and replace the build checkout's `CHANGELOG.md` only on success. Use a
clean build checkout; do not commit generated build-only notes. Verify the
actual delivery APK with `packaging/check-android-delivery.py`, which requires
the preview's declared version in the bundled notes. Pass `--version-name` for
other Android delivery channels. For other platforms use
`python3 packaging/bundled_changelog.py VERSION FILE` on the extracted asset,
or specify its exact `--member` for ZIP-based installers.

For subsequent LAN builds, also pass `--prior-history` (the changelog asset
extracted from the last verified delivered APK) and `--prior-version`. This
carries forward already-shipped entries without overwriting corrected source
history. Do not use a draft package as the history source.

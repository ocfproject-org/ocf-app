# Windows Setup updates

The manual Settings → About → Check for Windows updates action is only
shown for an x64 direct setup installed under the standard per-user Programs
directory with the exact OCF installer marker. Portable ZIP, custom
locations and store installs do not stage or open an update through this
flow. Nothing checks automatically or runs in the background.

The check offers only a newer published OCF release with the exact Windows
Setup and published checksum. After choosing Download setup, the app
verifies the size and SHA-256. It asks Windows Attachment Services to save
the file under Windows attachment policy. Failure or quarantine stops the
flow; the official releases page remains available. The user is told the
setup is unsigned and must confirm opening it separately. Opening uses
the native Windows shell through the external launcher, not a command
interpreter, and does not request elevation or bypass Windows UI. Save your work and close OCF normally when setup asks. The setup checks the running app through the session-local OCF installer mutex; neither side force-closes the app or restarts it automatically.

A release checksum detects mismatched downloads, not a publisher
signature. The metadata, setup and checksum share GitHub as a trust
domain. Declining or failing to open a staged installer removes the
temporary copy. On successful shell handoff the staged copy remains in
the system temporary directory for Windows Setup to use.

The intended final rehearsal is a standard-user in-place install, checking
the same installed app and retained Settings/data before and after. The
no-publish Windows source workflow compiles the native handler and runs
synthetic consent tests, not a real install of an official package.

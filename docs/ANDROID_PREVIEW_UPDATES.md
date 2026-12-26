# App updates for Android Preview

These controls are for the **OCF Preview APK from GitHub**. If you installed
OCF from Google Play, update it through Google Play instead.

1. Open **Settings → About OCF → App updates**.
2. Tap **Check now** to look for a compatible build. This works even if both
   switches are off and needs an internet connection.
3. If an update is available, **What’s new in [version]** shows notes for that
   exact version when available. **Release history on GitHub** opens the list
   of releases; it is not a substitute for the version’s notes.
4. **Open GitHub release** opens that exact release in your browser. It does
   not download or install the update inside OCF.

Current signed GitHub Preview packages include **Download verified update**.
The compatible APK is verified before requesting Android installation. The
public Alpha.273 Preview detected Alpha.277 on a clean API 36 emulator and
showed the install-source and manual Downloads alternatives when permission
was absent. An explicit user action and Android confirmation are still
required; opening the GitHub release does not start installation.

If Android has not allowed OCF Preview to request installations, the update
offer checks this before downloading and prominently offers **Open Android
install settings** to grant or decline the per-app permission. Return to OCF;
it rechecks permission and offers a fresh explicit download only after a
grant. Use **Check permission again** if Settings did not trigger a normal
return event. Returning to OCF never starts an installation automatically. On Android 10
or later, **Save verified APK to Downloads** is also available after a
denied or unavailable installation source. OCF verifies the exact APK and
reads back the saved file before making it visible. Choose **Open Downloads**
(or open Downloads in Files yourself) and tap the APK when ready. Android
may require permission for the app you use to open it, and still asks you to
confirm installation. OCF does not grant permissions or install through an
alternate app. Older Android versions retain the GitHub download option.

**Automatically check for updates** and **Show update notifications** are
independent and both off by default. Automatic checks run roughly once a day
when you open or return to OCF, not in the background. Notices appear within
OCF, not as Android system notifications.

Before updating, use **Settings → App backup and restore** to make and verify
a backup of your local data. Follow the exact release’s install notes and check
its checksum. Install the signed Preview APK over the copy you already have.
If Android refuses an in-place update, stop. Do not uninstall OCF or clear
its data. Preview and Google Play are separate installs.


### Permission-flow acceptance and historical readback

The direct GitHub Preview build alone declares the exact system Settings
action with `package` scheme, and resolves the current installed package's
permission page. Play, F-Droid, ordinary Preview and non-GitHub Labs retain
no direct installer permission/provider/query capability. The current
candidate validator and receipt generator always require this exact query.
The historical readback-only `packaging/verify-historical-preview-predecessor.py`
recognizes **only** the exact publicly released alpha.289 ARM64 and x64 pair
and receipt, pinned by filename, SHA-256, size, version, signer and ABI. It
re-verifies the original manifest contract; it cannot create a receipt or
relax a current candidate. No predecessor APKs are committed to source.

The exact Alpha.294 signed APK was installed in an isolated emulator and the package-scoped system Settings page was opened and exercised (deny, grant, return, revoke). This directly verifies the OS route, not the new offer button.

Before declaring the new permission UX device-verified, a fixed signed
Preview build needs a *later* compatible signed offer (an upgrade **into**
the fix exercises only the earlier installer). On an owned disposable guest:

1. Install the fixed package and save a synthetic preference. Deny Preview's
   install-source app-op while a separate Labs/Files app may already be allowed.
2. Open the later verified offer. Confirm the prominent permission action
   is present before downloading and opening the offer does not launch Settings.
3. Press the Settings action; confirm Android identifies **OCF Preview**, not
   Labs/Files. Return without granting and confirm no installation or loop.
4. Grant it, return and confirm permission is rechecked. The user must press
   a fresh Download button, then confirm in the system installer. Explicit
   Check permission again covers OEM/multi-window return-event differences.
5. Exercise the separate verified Downloads fallback under denied/unavailable
   permission; no Android installer starts automatically. Verify signatures,
   bytes, installed version, unchanged UID and saved preference on the later
   update. Revoke temporary guest install-source app-ops and preserve evidence.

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

If Android has not allowed OCF Preview to request installations, choose
**Open Android install settings** to grant or decline that permission.
Returning to OCF never starts an installation automatically. On Android 10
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

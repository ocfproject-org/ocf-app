# Local storage and export locations

**Settings → Manage local storage** lists space for disposable official audio
and intentional offline downloads separately. Neither action clears your own
audio, saved timelines, session packages, catalog list, or preferences.

The managed app root stays in the platform's established data directory.
Organized areas include:

- `media/`: imported files and saved recordings, including reusable clips.
- `session-packs/` and the saved mix/timeline files: imported or saved sessions.
- `catalog-cache/`: small catalog data kept so downloaded recordings are still
  discoverable offline.
- `official-offline/`: recordings intentionally kept on the device.
- `official-temporary/`, `smart-play-sources/`, `smart-play-working/`:
  temporary original and Smart Play media. Clearing does not follow symbolic
  links or remove unrecognized contents. A recognized interrupted download's
  partial payload is disposable, even when staged beside offline files.
- `pack-exports/`: scoped staging while a Save As action is in progress.

The controls wait for official transfers and block during active or paused
playback. On supported desktop builds a second running copy cannot use the
same managed root. The offline purge is separate and asks for confirmation.
Files outside the root, such as previously exported ZIPs, are not targets.

The export folder is independent of the managed app data folder. On desktop
Save As suggests `Documents/OCF` under the home/profile folder unless you
choose another folder. The default folder is created when first needed.
On Android the default is the system file picker; select a location with
**Choose export folder** to remember it. The app retains read permission for
the selected folder only to remember where to open the document picker (on
Android 8+). Save As still asks you to confirm the name and destination, and
may open elsewhere if the provider cannot resolve the folder. Resetting the
preference releases the retained grant and leaves exports untouched. See
[Android’s document picker and grants](https://developer.android.com/training/data-storage/shared/documents-files)
and [initial location behavior](https://developer.android.com/reference/android/provider/DocumentsContract#EXTRA_INITIAL_URI).

Changing the export folder does not migrate app data. There is no in-app
managed-root migration in this preview.

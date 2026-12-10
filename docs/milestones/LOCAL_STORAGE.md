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

### Whole offline recording editions

Under **Play → Browse official recordings → Download an offline edition**,
the recording-format selector starts with the setting from the app.
Choosing another format here does not change that setting. FLAC is offered
as a complete edition only when every original recording has a verified,
same-source FLAC. There is no silent format substitution. The app lists
recording bytes, additional transcript/Smart Play bytes, and total package
size separately; a resume may transfer less than the full package.

Downloaded copies of each format get their own verified receipt, while
an edition's transcripts are shared. Offline Smart Play currently has only
FLAC assets; only the FLAC pack offers them. The MP3 pack includes original
MP3s and transcripts without fetching FLAC. Previously cached Smart Play
files are not removed when the user changes format. A FLAC download does
not replace an existing MP3. To save portable files, select a completed
format and use its copy button.

Use **Downloaded editions** on that same page to remove one specific
edition, even if it no longer appears in the catalog. Confirm the version
before removing. Both formats and the shared files for that edition are
removed. Other editions, individually saved recordings, exported folders,
custom sessions, templates, and personal recordings stay in place.

The cold-cache regression downloads a compact sealed test release in FLAC,
then removes a different edition, blocks HTTP, and reconstructs the cache
reader from disk. It verifies the original FLAC, the right transcript, and
Smart Play assembly. The published edition fixture exercises proof and
format availability for the real catalog without downloading gigabytes of
release audio. Device runtime validation is separate.

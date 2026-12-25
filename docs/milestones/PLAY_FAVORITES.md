# Main Play favorites (source draft)

The Play home **Favorites** destination reuses the local catalog and the
existing subject-wide official Browse Favorite flag; website-imported favorites
remain visible, and no second official flag store is introduced. It presents
both official recording shortcuts and favorite saved timelines. Tap a recording
to open its existing details route; tap a timeline to review its saved blocks,
then explicitly choose Play or (for a local editable session) Edit. Neither
opening Favorites nor opening a row auto-plays, downloads, or replaces a working
timeline. In Create → Saved sessions, use the heart action on a custom timeline.
Custom mixes are not silently converted into timeline favorites. Missing sources
or unknown references remain visible and removable, rather than substituting a
new recording or dropping the original shortcut.

A saved timeline uses its existing validated content-addressed recipe identity;
when a named edit changes that identity, both My Morning pins and timeline
favorites move within the same serialized settings transaction. Deleting a
validated local recipe or removing a verified imported copy clears its
shortcuts, never the original ZIP. Separate native `nativeTimelineFavorites`
references live in `website-library.json`; they are strictly validated bounded
SHA-256 IDs, not website flags or shared text. Whole backup and saved-session
selective backup carry these references; other selective categories exclude
them. Restore merges references without clearing pre-existing choices. A
selective saved-session backup carries only its projected favorites fields,
not official flags, affirmation favorites, My Morning pins, or working drafts.

New controls reuse existing localized button, title, and error keys, keeping
English copy and other current locale resources unchanged. Before integrating
this source into a release, verify the ordinary packaged device journey,
update final Help/README/screenshot/feature-fragment evidence and all supported
locale copies against the actual merged UI; no protected merge or release is
implied by this draft.

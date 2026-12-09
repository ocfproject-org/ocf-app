# Localized website reference articles in the native app

`localization/drafts/website-help.{es,pt-BR}.json` contains the neutral Spanish
and Brazilian Portuguese drafts for the four website reference articles
already bundled in English: Start here, How OCF works, Glossary and FAQ,
and Smart Play on the website. Each has 41 sections and 68 text blocks.
The source asset is `assets/help/listening-help.json` at the recorded app
revision, derived from website revision `5c609991662703d66c94926c52c1affa0eaee374`.

Use this set as source copy, not a runtime asset. It preserves page and section
IDs, link targets, order, and the function-count token. Link labels and copy
are localized; unchanged URLs are not evidence of a localized live destination.
Exact cues quoted from **English recordings** are explicitly labeled as such.
For self-recorded localized sessions, use the approved complete phrase from
the corresponding command ID in the localized catalog, not the English
example or a cue assembled from translated fragments.

Treat these as reference articles, separate from the app-native help drafts
in [NATIVE_APP_HELP_LOCALES.md](NATIVE_APP_HELP_LOCALES.md). In particular,
website Smart Play instructions describe only the website; app controls,
navigation, and behavior belong in native help. Before wiring a preview,
review article-specific terminology against the catalog and visible UI,
mark remaining English link destinations clearly, and verify default English
and in-app routes unchanged. No build, test run, locale activation, website
change, or package accompanies this draft.

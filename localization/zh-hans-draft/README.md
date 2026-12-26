# Simplified Chinese / 简体中文 source draft (inactive)

Source: local-only maintenance aggregate f70ce945c922c661fa5bade1feba54d3adb9a3f2 on actual Alpha.288 main. Exact frozen Alpha.288 release history retained; no new version reservation.
This is translation preparation only. Do not place incomplete ARBs in
`lib/l10n`, admit a language, change package pins, or claim translated recordings.

Terminology: "时间线" timeline, "声底" sound bed, "背景声音" continuous
background, "语音片段" voice clip, "个人功能" Personal Function, "功能指南"
Function Guide, "功能链" Function Chain, "预设" Preset, "媒体库" Library.
Keep OCF, Focus levels and stable IDs unchanged. Core's provisional native
Mandarin cue prefix is 启动 (qǐ dòng), used only for faithfully translated
complete canonical cue display/reading. Do not infer/recreate cues or audio
from App UI text. Official recordings stay in their original language.
User-authored text and filenames stay unchanged. No AI/external translation
service receives project content. Native-language review and installed
device/keyboard/large-text coverage are independent of technical completeness.

Flutter's zh_Hans generator needs a base zh ARB. The base must be generated
mechanically from this complete exact script-specific source, not translated
separately. It is a framework fallback artifact only; it does not admit
generic Chinese, zh-Hant, or any other locale. Exact package/language admission,
regional selector behavior, and CJK glyph/layout/large-text checks remain
required before adding anything to the product.

The complete UI draft has passed pinned Flutter 3.50.1 gen-l10n in a disposable
project, including the generated base fallback and AppLocalizationsZhHans.
The inactive notification files mirror all current canonical Android keys and
placeholders. They must not be moved into a resource source set before the
existing exact-package validation path admits the language.

## Complete source checkpoint

- 2,094/2,094 App ARB messages with exact keys, placeholders and English
  resource metadata; base fallback generated only in disposable scratch.
- 4 playback and 45 reminder/backup/reality-check Android resource values.
- All source-pinned listening reference articles (4, 41 sections, 68 blocks)
  and 15 native contextual help articles (23 sections, 64 paragraphs).
- Six generic Apple/Linux/Windows reminder labels, exact merged source receipt, inactive copy only.
- Complete Android privacy policy.
- All 187 exact bundled release records (186 previously published and one actual frozen Alpha.288 draft), 620 blocks; deduplicated
  292 exact English blocks, then rebuilt each record with the existing
  runtime-compatible source fingerprint and preserved release/date identity.
- Manual source-copy worksheet for PlaybackCopy, MixWebsiteBackupCopy,
  IntervalCueWords, Original MilkDrop UI, and official/reader/reality
  boundary strings. `prepare-manual-adapters.py --output /tmp/empty-draft`
  generates only scratch candidate copies for all 17 presentation adapters,
  including native help and content-boundary copy. No existing source or
  admission policy changes.

Run
`python localization/zh-hans-draft/validate-draft.py --changelog /path/to/exact/frozen-alpha288-bundled-CHANGELOG.md`
to verify the exact source receipt. The complete App-owned UI and documentary
text is a provisional translation draft, not an admitted or released locale.
The recorded English cue examples in source help are explicitly identified as
original English examples; only approved exact Core cue projections may
supply localized practice wording. No recording language changes.

The scratch CJK widget test (saved as `scratch-cjk-test.dart.txt`) passed on
the pinned Flutter/material_ui runtime with actual host Noto CJK font,
360px viewport, 200% text and a scrollable dialog, testing generated ICU
parameters and representative source chooser labels. It does not establish
an installed product build or full locale route coverage. Device CJK glyphs,
screen-reader tags, font fallback, layout, search and keyboard tests remain
part of the ordinary package gate.


A detached exact-main App scratch checkout also compiled the translated
adapter candidates and exercised the real `ListeningHelp.localized` reader
(including Chinese substring search and stable URL/ID retention), native
contextual guide rendering, Smart Play/Farfield and website backup copy,
actual TimelinePage at 360px/200% CJK text, and actual AppChangelogPage
against the exact published .287 source. The test source is preserved as
`scratch-app-runtime-test.dart.txt`. The changelog was supplied an explicit
scratch-only locale seam; production derives its asset tag from admitted
`OcfLanguage` values and remains unchanged. The test is not an installed
package, admission receipt, or complete device-level route walkthrough.

For admission later, add an exact script-specific `Locale.fromSubtags(
languageCode: 'zh', scriptCode: 'Hans')` choice only after package gates pass.
Without a separately approved region mapping, generic zh, zh-Hant and
ambiguous zh without a script must fall back under the existing resolver;
do not silently designate Traditional Chinese or generic Chinese as supported.
Localized native assets/readers and package pins must use the exact approved
Core and Audio source receipts, with original official English recording
labels and all historical/personal wording preserved.

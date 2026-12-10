# Provisional function text contract fixtures

These are provisional text fixtures in assets/previews, not recordings or a second translation source.
Both files were exported from the public OCF core locale YAML and preview
tool at core commit `21570049f08ef3f6910c134023e98e421409d0be`:

```sh
PYTHONPATH=scripts python -m ocf_tools.function_text_preview es OCF-BOD-010
PYTHONPATH=scripts python -m ocf_tools.function_text_preview pt-BR OCF-BOD-010
```

An eventual opt-in app consumer must pin the payload digest, exact locale,
function ID and command IDs in its trusted preview inventory. This parser
does not fetch resources, activate a locale, modify learned state, change
English guides or cues, or turn this text into a recording or playable
session. The fixture includes the separate Food Less mode; both locale
drafts are provisional and only visible in an explicitly enabled preview build.

For a local preview build or widget test, set
`--dart-define=OCF_PROVISIONAL_TEXT_PREVIEW=true`. The standard build
does not show the feature. From Browse Official, open Nutricia's guide,
expand **Translation preview**, and choose Español or Português (Brasil).
This opens selectable reference text with both modes and the function
script in order. Back returns to the unchanged English guide and cue.
No translated audio, shared preparation, or automatic self-recording
template is enabled in this first preview.

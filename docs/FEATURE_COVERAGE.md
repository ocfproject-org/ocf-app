# Keep user-facing app guides current

Update features and their help in the same pull request. Do not wait for the release announcement to explain something people can already use.

- Update the root README’s **What you can do** list and every README whose scope, steps, or platform support changed. Do not repeat unrelated instructions.
- Add or update the matching offline article in the in-app Listening help directory. Add a help button at the point of use when it would save people a trip to Settings. Keep the article in sync with the controls, what is saved, and what still needs a network connection.
- Capture changed user-visible screens from the actual app in a clean profile. Use sample data only. Give every image meaningful alt text and record the platform and exact build or commit. Reuse a repo screenshot in the offline guide when it helps explain the UI. Text and accessible controls must still make sense without an image. If a feature is not visual, name the existing screen relevant to the change and explain why that screenshot remains accurate.
- Update the [test matrix](APP_TEST_MATRIX.md) when coverage or platform behavior changes, and add the appropriate [release note](../release-notes/README.md).

For a new `feature-*.txt` release fragment, add an entry keyed by its file name to [feature-coverage.json](feature-coverage.json). Name the feature as it appears in the README, its stable in-app article ID, the screenshots and capture build, and any image bundled into the offline guide. CI checks that the linked sources and assets exist. A passing check does not verify screenshot fidelity; reviewers still compare the actual UI in both themes where applicable.

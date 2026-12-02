# OCF Preview launcher artwork

The PNG in this directory and the SVG installed by the Linux package are
the unmodified app icon assets from the OCF Cosmic Path brand kit v1 in
[`open-consciousness-functions`](https://github.com/ocfproject-org/open-consciousness-functions/tree/bdef77bdf5d91e4f5fcf0bd95070708d7c421da3/brand/imports/ocf-cosmic-path-brand-kit-v1).
Used here for the private native preview, not as a new public brand approval.
Neither the cinematic reference images nor third-party marks are included.

- `ocf-app-icon-1024.png`: SHA-256 `0ce55e43680eade9df8fb111caf4bfbcfc82a9f451cbfecece554cb042ca595d`
- `packaging/org.ocfproject.ocf.preview.svg`: SHA-256 `bc0b7a3db8acf86ff0937c47b8cf8aa388463ee9c584daaf5a3921f66df34749`

To regenerate the checked-in Android density variants, run
`python3 packaging/generate-launcher-icons.py` with ImageMagick and FFmpeg
with librsvg enabled. Legacy resources use the supplied PNG; adaptive
resources derive background and emblem layers from the supplied SVG, with
an emblem silhouette for Android's themed-icon option.

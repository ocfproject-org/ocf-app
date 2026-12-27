# OCF launcher artwork

The original Cosmic Path source is preserved byte for byte as
`ocf-cosmic-path-original.svg` from the OCF Cosmic Path brand kit v1 in
[`open-consciousness-functions`](https://github.com/ocfproject-org/open-consciousness-functions/tree/bdef77bdf5d91e4f5fcf0bd95070708d7c421da3/brand/imports/ocf-cosmic-path-brand-kit-v1).
Neither cinematic reference images nor third-party marks are included.

- Original SVG SHA-256: `bc0b7a3db8acf86ff0937c47b8cf8aa388463ee9c584daaf5a3921f66df34749`.
- The historical original 1024 PNG remains in that source kit, SHA-256 `0ce55e43680eade9df8fb111caf4bfbc82a9f451cbfecece554cb042ca595d`.

The new launcher artwork is a derived, consistently wordmarked presentation of
that same Cosmic Path design. The original vector emblem and palette are not
redrawn; the figure is scaled uniformly and a geometric **OCF** wordmark
occupies a separate lower field. This keeps the wordmark readable without
covering the path or star, including in small launcher icons and within
adaptive masks. The vector letters require no system font.

The common `packaging/org.ocfproject.ocf.preview.svg` is installed by Linux;
Windows includes a six-size ICO; Android has legacy and adaptive layers and a
matching monochrome silhouette (including OCF). The iOS/iPadOS and macOS
AppIcon catalogs use the same opaque square artwork rather than pre-rounding
System app icons. The system applies the appropriate Apple icon mask. The
full-bleed 1024 PNG is shared with the Play listing icon generator, which
reduces it to native 512×512 pixels; the existing feature graphic's composition
is unchanged.

To regenerate all checked-in launcher assets, run
`bash packaging/generate-all-launcher-icons.sh` with ImageMagick and FFmpeg
with librsvg enabled. The 1024 masters are rasterized directly from the vector
and reduced, never upscaled from a small icon. `launcher-icons.sha256` pins the
original, derived vector and Android/Linux/Windows/shared PNG outputs;
`apple-app-icons.sha256` pins every Apple catalog image and shared full master.
The tests verify source identity and exact native slots. See [Apple’s app icon
guidance](https://developer.apple.com/design/human-interface-guidelines/app-icons/).
Native package/icon and store acceptance remain separate release gates.

The Android TV launcher banner is derived from the full-bleed master, not a
new mark. Run `python3 packaging/generate-tv-banner.py` with ImageMagick and
DejaVu Sans Bold available to regenerate the 320×180 opaque xhdpi banner.
Its bitmap size and both phone/TV launcher routes are checked by
`packaging/tests/test_android_tv_manifest.py`. Stock TV launcher admission
and Play Console TV availability remain separate gates.

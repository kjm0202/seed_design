# Third-party sources

## SEED Design System

Reference: https://github.com/daangn/seed-design

The YAML token and component snapshot in `test/fixtures/seed_official_reference.json`
comes from revision `0480e4c1ccfa7d2455b5800735b1d0c9c02a8217` (CSS 3.7.1 and
rootage-artifacts 3.6.3), except for `floating-action-button`, which uses the
updated geometry from [SEED #3010](https://github.com/daangn/seed-design/pull/3010)
at revision `44db1e4c005ddaa4b49f7c2c836c823a31b443e0`. With PyYAML installed, use
`python tool/seed_reference.py doc/react_package_3.3.0 --check` to verify the
snapshot against the release tag and this commit. Omit `--check` to regenerate the fixture.

The gradient stop definitions in `lib/src/foundations/gradient/seed_gradient.dart`
were generated from revision `5c98c886e1b4bec422b420f073e70401eb3803db` (3.3.0),
and CSS 3.7.1 carries the same gradient definitions. Reviewed design specification
values and manner-temperature boundaries are based on the official source.
The upstream project uses Apache License 2.0. A copy is included at
`third_party/seed-design/LICENSE`. Manner-temperature boundary logic was adapted
to Dart with finite-number validation. Official emote images are not bundled.

The upstream attribution notice is reproduced without changes at `third_party/seed-design/NOTICE`. SEED-derived material remains subject to Apache License 2.0; the package's MIT license applies to its original Flutter-specific implementation. The adapted temperature logic is in `lib/src/components/manner_temp/seed_manner_temp.dart`, which identifies the source and modifications.

### Content Placeholder presets

The twelve vector presets in `lib/src/components/layout/seed_content_placeholder_presets.dart`
are adapted from `packages/react/src/components/ContentPlaceholder/presets.tsx`
at SEED Design revision `14aa12a20fc1ce39044212f531b2127c6787eab0` (React v3.0.1).
The modification converts the SVG path commands and fill rules to Flutter `Path`
commands; `tool/generate_content_placeholder_presets.py` reproduces the conversion
from the vendored reference. These paths remain under Apache License 2.0, with the
license and upstream notice included at `third_party/seed-design/`.

### Image Frame reaction heart

The heart paths in `lib/src/components/layout/seed_image_frame.dart` are adapted
from `packages/react/src/components/ImageFrame/ImageFrame.tsx` at revision
`14aa12a20fc1ce39044212f531b2127c6787eab0`. The SVG geometry and fill rules were
converted to Flutter Canvas paths. Copyright 2025 주식회사 당근마켓;
Apache License 2.0, with the license and notice in `third_party/seed-design/`.

### Identity Placeholder artwork

The person and business paths in `lib/src/components/layout/seed_identity_placeholder.dart`
are adapted from `packages/react/src/components/IdentityPlaceholder/IdentityPlaceholder.tsx`
at revision `14aa12a20fc1ce39044212f531b2127c6787eab0`. SVG commands were
converted to Flutter `Path` commands, preserving the original 640 × 640 geometry.
Copyright 2025 주식회사 당근마켓; Apache License 2.0, with the license and
notice in `third_party/seed-design/`.

### Stackflow example image

`example/assets/peng.jpeg` is an unmodified copy of
`examples/stackflow-spa/src/assets/peng.jpeg` from the SEED Design repository.
The source repository is distributed under Apache License 2.0; its license and
notice are included at `third_party/seed-design/`.

## Wanted Sans (tests and SPA example)

The unmodified font is from Wanted Sans v1.0.3, revision `f4f2f8fd93c19f1399cf5a7d17d05bb4b103ac14`:
https://github.com/wanteddev/wanted-sans/tree/f4f2f8fd93c19f1399cf5a7d17d05bb4b103ac14

License: SIL Open Font License 1.1. The SPA example bundles the font and its license at `example/assets/fonts/OFL.txt` so Korean text renders without network font downloads. The library does not require a particular font.

## Material Icons

Rendering tests load the Material Icons font supplied by the Flutter SDK through its normal asset bundle.

## Flutter

Reference: https://github.com/flutter/flutter

`lib/src/components/input/seed_reorderable_sliver.dart` is adapted from
`packages/flutter/lib/src/widgets/reorderable_list.dart` at Flutter 3.50.0
(`SliverReorderableList` and its drag-start listeners). The classes are renamed
with a `Seed` prefix, are not exported, and gain `canReorderItem`, which leaves
the move accessibility actions off items that cannot be reordered. Copyright
2014 The Flutter Authors; BSD 3-Clause License, included at
`third_party/flutter/LICENSE`.

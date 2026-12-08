# Stackflow SPA example

[한국어](README_ko.md)

The default example is a Flutter port of the official SEED Design `examples/stackflow-spa`. Browse component activities from `ActivityHome`, or open `/demo/home` for the article list, category filter, and detail demo. The app follows the system light/dark theme.

[Open the web showcase](https://kjm0202.github.io/seed_design/).

Requires Flutter 3.47.0 or later and Dart 3.13.0 or later.

## Run

From the repository root:

```sh
cd example
flutter pub get
flutter run
```

For the browser, use `flutter run -d chrome`. The same default entrypoint is used for every platform and the published web showcase.

The port uses Flutter’s `Navigator` for named routes, push/replace/pop, and native back gestures. DOM/CSS-only behavior and some transitions are adapted for Flutter. Intentional web bug reproducers, performance probes, and E2E fixtures are excluded from the supported tour.

## Flutter package examples

The Home sections follow the official Stackflow SPA tour and include Flutter adaptations such as `SeedBox.margin` with `EdgeInsets` at `/margin-playground`. Use the widgets icon in the Home app bar to open the separate **Flutter 패키지 예제** catalog at `/flutter`. It contains focused examples of additional public widgets.

| Example route | Public API demonstrated |
| --- | --- |
| `/flutter/scroll` | `SeedScrollArea` keyboard navigation, scroll-driven `SeedFloatingActionButton` label transitions, and a `SeedContextualFloatingButton` that returns to the top |
| `/flutter/disclosure` | `SeedNotificationBadge` icon and text placement in both reading directions, `SeedCollapsible` closing and preserving input, and declarative `SeedModalTrigger` opened with `SeedTextButton` |
| `/flutter/layout` | `SeedSelectFormField` validation, save, and reset, `SeedBottomNavigation` destination selection, and composition with `SeedGrid`, `SeedContentPlaceholder`, `SeedMiddleTruncate`, and `SeedFooter` |

The examples use the public `seed_design.dart` import. See [Flutter package example source](lib/stackflow_spa/flutter_example_pages.dart).

## Source files

| File | Contents |
| --- | --- |
| [main.dart](lib/main.dart) | Default app entrypoint |
| [stackflow_spa.dart](lib/stackflow_spa/stackflow_spa.dart) | App theme, route handling, and activity home |
| [spa_catalog.dart](lib/stackflow_spa/spa_catalog.dart) | Home sections and activity links |
| [spa_paths.dart](lib/stackflow_spa/spa_paths.dart) | Activity names and route paths |
| [forms_pages.dart](lib/stackflow_spa/forms_pages.dart) | Input and selection activities |
| [display_pages.dart](lib/stackflow_spa/display_pages.dart) | Buttons, badges, and display activities |
| [navigation_pages.dart](lib/stackflow_spa/navigation_pages.dart) | Navigation and layout activities |
| [overlay_pages.dart](lib/stackflow_spa/overlay_pages.dart) | Dialog, sheet, and overlay activities |
| [screen_pages.dart](lib/stackflow_spa/screen_pages.dart) | App screen and transition activities |
| [extra_pages.dart](lib/stackflow_spa/extra_pages.dart) | Additional component activities |
| [demo_pages.dart](lib/stackflow_spa/demo_pages.dart) | Article list, filters, and detail screens |

## Tests

From the example directory:

```sh
flutter test
```

Widget tests cover the default entrypoint, supported activity routes, component variants, and article/filter/detail interactions.

## Web deployment

The [GitHub Pages workflow](../.github/workflows/showcase.yml) builds and deploys this app when the example or library changes on `master`. You can also run it manually from the repository’s Actions tab.

To build the same site locally, run this from the example directory:

```sh
flutter pub get
flutter build web --release --wasm --no-pub --base-href /seed_design/
dart tool/prepare_showcase_pages.dart
```

Serve `build/web` under `/seed_design/`. Registered showcase pages have a directory index, so `/seed_design/demo/home/` returns HTTP 200. The host may redirect `/seed_design/demo/home` to the trailing-slash URL. For a local preview, enable `index.html` as the directory index and use `404.html` as the error page with HTTP 404 for missing paths.

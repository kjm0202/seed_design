# SEED Design for Flutter

[한국어](https://github.com/kjm0202/seed_design/blob/master/README_ko.md)

An unofficial Flutter port of Karrot’s [SEED Design](https://seed-design.io/).

[Try the web showcase](https://kjm0202.github.io/seed_design/) in your browser.

## Requirements

- Flutter `>=3.47.0` (no upper bound in this package’s Flutter constraint)
- Dart `>=3.13.0 <4.0.0` (use a Flutter SDK that bundles a Dart version in this range)
- `material_ui` `>=1.7.0 <2.0.0` (`^1.7.0`)

Verified with Flutter 3.50.4 (stable) and Dart 3.14.4.

## Installation

Upgrading from 2.x? Read the [3.0.0 migration notes](https://github.com/kjm0202/seed_design/blob/master/CHANGELOG.md#300) before changing your version constraint. Update exhaustive switches to handle `SeedOverlayDismissReason.keyboardClose` and `SeedLabel.disabled`.

Add these dependencies to your app’s `pubspec.yaml`. Enable
`uses-material-design` in the same file to bundle the Material icon font used
by `Icon(Icons.add)` and other `Icons` glyphs.

```yaml
dependencies:
  flutter:
    sdk: flutter
  material_ui: ^1.7.0
  seed_design: ^3.0.0

flutter:
  uses-material-design: true
```

```sh
flutter pub get
```

This package uses the separate Material package, `material_ui`. Your app should use these imports instead of `package:flutter/material.dart`:

```dart
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
```

## Themes

Register the light and dark themes on your app. This example follows the device’s appearance setting and uses English for built-in Material labels.

```dart
MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  darkTheme: SeedThemeData.dark().toThemeData(),
  themeMode: ThemeMode.system,
  locale: const Locale('en'),
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  supportedLocales: const [Locale('en')],
  home: const HomeScreen(),
);
```

Access colors and text styles through the build context:

```dart
final colors = context.seedColor;
final typography = context.seedTypography;

Text(
  'Neighborhood news',
  style: typography.screenTitle.copyWith(color: colors.fg.neutral),
);
```

Wrap part of your app in `SeedTheme` to give it a different theme.

```dart
SeedTheme(data: SeedThemeData.dark(), child: const PreviewScreen());
```

To apply SEED styles to an existing theme, use `withSeedDesign()`.

```dart
final theme = existingTheme.withSeedDesign();
final customFontTheme = existingTheme.withSeedDesign(fontFamily: 'MyFont');
```

`fontFamily` takes precedence over the font in a supplied `seedTheme` or the
host theme. The selected theme supplies the fallback fonts. Without a font
override, the supplied `seedTheme` provides the typography, or the host font
settings carry over when SEED creates the default theme. A supplied `seedTheme`
also determines brightness. For a default SEED theme, `brightness` takes
precedence over the host brightness.

You can also apply the styles to a single screen:

```dart
const SeedMaterialBridge(child: ExistingScreen());
```

Use `material_ui` widgets inside the bridge. The bridge’s `theme` argument
accepts a `SeedThemeData` and takes precedence over its `brightness` argument.

The default SEED Material theme gives `Checkbox`, `Switch`, and `Radio` the
same selected brand color as the default SEED controls. The Material checkmark
and switch thumb use the contrasting `fg.onBrandSolid` token.

## Migrate a Material app incrementally

Keep your `MaterialApp`, `Scaffold`, Router and the Material widgets your app needs. Start with themes. To preserve existing component overrides such as button padding, shapes and input padding, opt in below. Host values take precedence and SEED fills unset nullable values. A partial override such as a dialog's `insetPadding` keeps the SEED dialog shape and colors. The default `false` installs SEED component themes.

```dart
final light = existingLightTheme.withSeedDesign(preserveComponentThemes: true);
final dark = existingDarkTheme.withSeedDesign(preserveComponentThemes: true);
SeedMaterialBridge(preserveComponentThemes: true, child: ExistingScreen());
```

Material component themes style Material widgets. SEED widgets use SEED tokens and their own props.

Material input theme flags such as `filled` have non-nullable defaults. A host
theme that sets only `contentPadding` therefore keeps `filled: false` in
preservation mode. To keep that padding and draw the SEED fill, set
`filled: true` on the host input theme before migration.

```dart
final filledHost = existingLightTheme.copyWith(
  inputDecorationTheme:
      existingLightTheme.inputDecorationTheme.copyWith(filled: true),
);
final lightWithFilledInputs =
    filledHost.withSeedDesign(preserveComponentThemes: true);
```

The default Material `FilledButton` keeps the SEED brand background. On an opaque
fill, its enabled label has at least 4.5:1 contrast at rest. To retain the original
SEED brand foreground and interaction colors on a Material button, set its
`style` to `FilledButton.styleFrom(foregroundColor: context.seedColor.fg.onBrandSolid)`.
For an app-wide override, use that style in the host's `FilledButtonThemeData`
and migrate with `preserveComponentThemes: true`.

`withSeedDesign()` and `SeedMaterialBridge` apply themes. Use
`SeedMigration.componentMapping` as a reference when replacing widgets and
adapting their arguments manually.

| Existing widget/behavior | Migration |
| --- | --- |
| `TextField` | `SeedTextInput` with the existing controller or `defaultValue`. Retain `hintText` and `onSubmitted`. |
| `TextFormField` | `SeedTextField` with `defaultValue`, `placeholder` and `onFieldSubmitted`. Retain `validator`, `onSaved` and `Form.reset()` support with `onReset` if needed. |
| `DropdownButtonFormField` | `SeedSelectFormField`: validation, save and reset; single selection also uses a list |
| `Tooltip` | `SeedHelpBubbleTooltip(title: message, child: child)` for hover and focus behavior |
| `LinearProgressIndicator` | Keep the Material widget under the SEED theme, retaining `value` and semantics |
| `TabBar` + `TabBarView` | `SeedTabBar` + existing `TabBarView`, sharing a controller or `DefaultTabController` |
| `AppBar` | `SeedTopNavigation`: automatic Drawer/back controls and `bottom: SeedTabBar(...)` |
| `SnackBar` | `showSeedSnackbar`: action close reason; actions persist by default, or use `persist: false` |
| `FloatingActionButton` | `SeedFloatingActionButton`: explicitly forward `heroTag` and `tooltip` |
| Advanced Material features | Keep existing Material widgets under a SEED theme and replace incrementally |

Use `SeedField` to lay out a label and input, `SeedHelpBubble` for a bubble
card, and `SeedSkeleton` for a loading placeholder.

For a chip tab bar, use `SeedTopNavigation(bottom: tabs.withPreferredSize(context))` in the build method that creates the `Scaffold`. Pass a context under the theme and text scaling the tabs will use so the app bar reserves enough height for larger labels.

Use `SeedTextField` and `SeedSelectFormField` inside your existing `Form`:

```dart
SeedTextField(
  label: 'Email',
  autofillHints: const [AutofillHints.email],
  keyboardType: TextInputType.emailAddress,
  textInputAction: TextInputAction.done,
  validator: (value) => value?.contains('@') == true ? null : 'Check email',
  onFieldSubmitted: (_) => submit(),
  onSaved: (value) => saveEmail(value),
);

SeedSelectFormField<String>(
  label: 'Contact method',
  groups: const [SeedSelectGroup(items: [
    SeedSelectItem(value: 'chat', label: 'Chat'),
    SeedSelectItem(value: 'email', label: 'Email'),
  ])],
  validator: (values) => values == null || values.isEmpty ? 'Choose a method' : null,
  onSaved: (values) => saveContact(values),
);
```

`SeedTextField.errorMessage` and `forceErrorText` make `Form.validate()` fail; `forceErrorText` takes precedence. Exceeding `maxGraphemeCount` also fails validation while retaining the original text. To limit input itself, set `enforceMaxLength: true`. `required` provides presentation and accessibility information; implement required validation in your validator. Plain `SeedSelect` does not register with a Form; use `SeedSelectFormField` for form behavior.

`SeedTextField`, `SeedSelectFormField`, `SeedSegmentedTextInputFormField`, and
`SeedFormField` automatically register with an enclosing `Form`. Use
`SeedSegmentedTextInputFormField` to validate, save, and reset the `List<String>`
of segment values. Standalone `SeedSegmentedTextInput` manages editing
independently of `Form`. To add form behavior to other standalone inputs such
as `SeedCheckbox`, wrap them in a `SeedFormField`:

```dart
SeedFormField<bool>(
  initialValue: false,
  validator: (agreed) => agreed == true ? null : 'Agree to continue',
  onSaved: (agreed) => saveConsent(agreed),
  builder: (field) => SeedCheckbox(
    label: 'Agree to terms',
    checked: field.value ?? false,
    onCheckedChange: field.didChange,
  ),
);
```

Inputs forward Flutter options for autofill, IME actions, editing completion, capitalization, autocorrect, outside taps, undo and context menus. Set `restorationId` and the app's `restorationScopeId` to restore internally owned text controllers. The app owns restoration and disposal of external controllers.

Dialog/BottomSheet helpers accept exactly one of `child` or `builder`, plus `useRootNavigator`, `routeSettings` and `requestFocus`. BottomSheet `constraints` can override its default maximum width of 480. Place ordinary providers above the selected Navigator when needed: captured themes and SEED label overrides do not clone arbitrary providers.

Default labels follow the app locale. SEED-specific copy has Korean and English defaults; common labels also use Material translations. Override other translations using `SeedLocalizations`. Nested overrides inherit unspecified labels from enclosing scopes, including when a dialog is opened. Explicit widget labels are preserved.

```dart
SeedLocalizations(
  labels: const {SeedLabel.clearInput: 'Effacer', SeedLabel.selectPlaceholder: 'Choisir'},
  child: MyScreen(),
);
```

DatePicker and TimePicker follow the app locale by default. Pass `locale: const Locale('ko', 'KR')` to keep Korean formatting in an app that uses another language.

A null callback does not disable SEED Switch/Checkbox controls: set `enabled: false` for permission/loading restrictions. SEED Slider defaults to 0–100 with step 1. Keep a Material Slider for continuous 0–1 behavior, or explicitly choose the SEED range and step/divisions. These defaults follow official SEED contracts.

## Buttons and inputs

```dart
SeedButton(
  label: 'Chat',
  variant: SeedButtonVariant.brandSolid,
  onPressed: () {},
);

SeedButton.iconOnly(
  icon: const Icon(Icons.add),
  semanticsLabel: 'Create a post',
  onPressed: () {},
);

SeedField(
  label: 'Price',
  required: true,
  child: SeedTextInput(
    hintText: 'Enter a price',
    keyboardType: TextInputType.number,
    onChanged: (value) {},
  ),
);
```

Buttons fit their content by default. Set `isFullWidth: true` to fill the parent’s width. Use `onPressed: null` or `enabled: false` to disable a button. Setting `loading: true` shows a loading indicator and prevents activation.

Buttons default to `brandSolid`; badges default to `solid`. Use an explicit variant to retain another appearance. Set `disableOnLoading: false` when a loading button must remain actionable. `SeedBadgeAction` adds keyboard activation and button semantics to a badge’s `action` slot; provide its `semanticsLabel` and `onPressed`.

`showSeedAlertDialog` ignores backdrop taps by default. Escape closes the dialog and can return `null`. Treat only `true` as confirmation. Set `closeOnEscape: false` to disable Escape or `barrierDismissible: true` to allow backdrop dismissal. The default actions stack vertically and long content scrolls.

Give icon-only buttons a `semanticsLabel` so screen readers can describe their action. If you pass a `TextEditingController` or `FocusNode` to an input, you are responsible for disposing of it.

Use the official React prop names for each component. Select uses list-valued `value/defaultValue/onValueChange` for single and multiple selection. Non-null values are parent-controlled, including `value: []` for an empty selection. Set `controlled: true` to keep control when passing `null`. Default values initialize local state once. Supply either a text/attachment controller or values and defaults.

See the [example code](https://github.com/kjm0202/seed_design/tree/master/example/lib/stackflow_spa) for other components.

## Stateful UI and React feature counterparts

Use `SeedDatePicker` for single/range/multiple selection and month/two-month/week/continuous layouts; continuous calendars require `height`, `minHeight` or `maxHeight`. `SeedDatePickerController` navigates and focuses dates without selecting them.

`SeedSelect(multiple: true)`, `SeedSlider.range`, `SeedTextField`, `SeedFieldButton`, `SeedAccordion`, `SeedTabsView` and `SeedChipTabsView` provide their corresponding state and content behavior. Overlay trigger widgets provide controlled opening, placement, focus and dismissal policies. The Stackflow SPA example groups component demos into activity routes and includes an article browsing demo.

Attachments are UI-only. Supply entries and update progress/status through `SeedAttachmentDisplayField` or `SeedAttachmentController`; handle actual selection and uploading in your app. This package does not select, receive, validate or upload files.

`SeedAttachmentDisplayField` defaults to one entry, matching React; set `maxEntries: 10` for multiple attachments. `enabled: false` blocks adding, retrying and reordering, while allowing removal of existing entries. Use `readOnly: true` to prevent removal as well; per-entry restrictions still apply.


## Run the example

The example runs the Flutter port of SEED Design’s Stackflow SPA, with a component activity catalog and article/filter/detail demo.

```sh
cd example
flutter pub get
flutter run
```

## Dart API reference

All exported public types, constructors, properties, callbacks, and methods
have Dartdoc comments, including defaults, state ownership, Flutter extensions,
and compatibility aliases. To build and check the HTML reference locally:

```sh
dart analyze lib
dart doc --validate-links .
```

The output is generated in `doc/api/`. Serve that folder with an HTTP server
to use the search and navigation interface. Generated files are excluded from Git.

## Tests

Run the test suites from a source checkout:

```sh
flutter analyze
flutter test
cd example
flutter test
```

## License

The original Flutter implementation is licensed under [MIT](https://github.com/kjm0202/seed_design/blob/master/LICENSE). Portions adapted from SEED Design are subject to [Apache License 2.0](https://github.com/kjm0202/seed_design/blob/master/third_party/seed-design/LICENSE), with the [upstream notice](https://github.com/kjm0202/seed_design/blob/master/third_party/seed-design/NOTICE) included. See [third-party notices](https://github.com/kjm0202/seed_design/blob/master/THIRD_PARTY_NOTICES.md) for details and test font credits.

## Disclaimer

This package and its developer are not affiliated with (주)당근마켓 (Karrot Corp.). SEED Design, Karrot, Danggn, and all related trademarks and copyrights belong to (주)당근마켓 (Karrot Corp.).

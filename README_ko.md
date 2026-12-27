# seed_design

[영문 문서](README.md)

당근의 [시드 디자인](https://seed-design.io/)을 플러터로 옮긴 비공식 패키지입니다.

[웹 쇼케이스](https://kjm0202.github.io/seed_design/)에서 컴포넌트를 직접 써볼 수 있습니다.

## 개발 환경

- Flutter `>=3.47.0` (이 패키지의 Flutter 제약에는 상한이 없습니다)
- Dart `>=3.13.0 <4.0.0` (이 범위의 Dart를 포함한 Flutter SDK를 사용하세요)
- `material_ui` `>=1.7.0 <2.0.0` (`^1.7.0`)

현재 검증 SDK는 Flutter 3.50.4(stable, Dart 3.14.4)입니다.

## 설치

2.x에서 올리는 경우 먼저 [3.0.0 마이그레이션 안내](https://github.com/kjm0202/seed_design/blob/master/CHANGELOG_ko.md#300)를 확인하세요. 열거형 값을 모두 나열하는 `switch`에는 `SeedOverlayDismissReason.keyboardClose`와 `SeedLabel.disabled`를 각각 추가하세요.

앱의 `pubspec.yaml`에 의존성을 추가합니다. `Icon(Icons.add)` 등 `Icons`의
글리프에 필요한 Material 아이콘 폰트를 번들에 포함하려면 같은 파일에
`uses-material-design`을 설정합니다.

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

이 패키지는 별도로 분리된 머티리얼 패키지인 `material_ui`를 사용합니다. 앱에서도 `package:flutter/material.dart` 대신 아래 구문으로 가져와야 합니다.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
```

## 테마 설정

앱에 밝은 테마와 어두운 테마를 등록합니다. 아래 예제는 기기의 화면 모드에 따라 테마를 바꾸고, 기본 머티리얼 문구를 한국어로 표시합니다.

```dart
MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  darkTheme: SeedThemeData.dark().toThemeData(),
  themeMode: ThemeMode.system,
  locale: const Locale('ko'),
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  supportedLocales: const [Locale('ko')],
  home: const HomeScreen(),
);
```

색상과 글꼴 스타일은 다음처럼 꺼내 쓸 수 있습니다.

```dart
final colors = context.seedColor;
final typography = context.seedTypography;

Text(
  '동네 소식',
  style: typography.screenTitle.copyWith(color: colors.fg.neutral),
);
```

일부 화면만 다른 테마로 보여주려면 `SeedTheme`로 감싸면 됩니다.

```dart
SeedTheme(data: SeedThemeData.dark(), child: const PreviewScreen());
```

기존 앱의 테마에 적용할 때는 `withSeedDesign()`을 사용합니다.

```dart
final theme = existingTheme.withSeedDesign();
final customFontTheme = existingTheme.withSeedDesign(fontFamily: 'MyFont');
```

`fontFamily`를 명시하면 전달한 `seedTheme`나 기존 앱 테마의 글꼴보다
우선합니다. 대체 글꼴 목록은 선택된 테마의 설정을 따릅니다. `fontFamily`를
생략하면 전달한 `seedTheme`의 타이포그래피를 사용하고, 기본 SEED 테마를
만드는 경우에는 기존 앱의 글꼴 설정을 이어받습니다. 밝기는 전달한
`seedTheme`가 결정합니다. 기본 SEED 테마를 만들 때는 `brightness`가 기존
앱 테마의 밝기보다 우선합니다.

화면 단위로 적용할 수도 있습니다.

```dart
const SeedMaterialBridge(child: ExistingScreen());
```

브리지 안에서는 `material_ui` 위젯을 사용합니다. 브리지의 `theme`에는
`SeedThemeData`를 전달할 수 있으며, 이 값이 `brightness`보다 우선합니다.

기본 SEED Material 테마에서 `Checkbox`, `Switch`, `Radio`의 선택 상태에는
기본 SEED 컨트롤과 같은 브랜드 색을 사용합니다. Material 체크 표시와 스위치
손잡이에는 대비를 위한 `fg.onBrandSolid` 토큰을 적용합니다.

## Material 앱에서 점진적으로 이전하기

기존 `MaterialApp`, `Scaffold`, Router와 필요한 Material 위젯을 유지하면서 테마부터 적용하세요. 기존 버튼 padding·모양, 입력 padding 같은 component theme 설정을 보존하려면 아래 옵션을 사용합니다. 호스트 값이 우선하며 null인 필드는 SEED 값으로 채워집니다. Dialog의 `insetPadding`만 바꾼 경우에도 SEED dialog 모양과 색상은 유지됩니다. 기본값은 SEED component theme으로 교체하는 `false`입니다.

```dart
final light = existingLightTheme.withSeedDesign(preserveComponentThemes: true);
final dark = existingDarkTheme.withSeedDesign(preserveComponentThemes: true);
SeedMaterialBridge(preserveComponentThemes: true, child: ExistingScreen());
```

Material component theme은 Material 위젯에 적용됩니다. SEED 위젯은 SEED 토큰과 각 위젯의 props로 조정합니다.

Material 입력 테마의 `filled`는 기본값이 `false`인 비널 필드입니다.
`contentPadding`만 지정한 입력도 보존 모드에서 `filled: false`를 유지합니다.
기존 패딩과 SEED 배경 채움을 함께 사용하려면 이전 전에 호스트 입력 테마에
`filled: true`를 지정합니다.

```dart
final filledHost = existingLightTheme.copyWith(
  inputDecorationTheme:
      existingLightTheme.inputDecorationTheme.copyWith(filled: true),
);
final lightWithFilledInputs =
    filledHost.withSeedDesign(preserveComponentThemes: true);
```

기본 Material `FilledButton`은 SEED 브랜드 배경을 유지합니다. 활성 버튼의
기본 상태에서 불투명 배경과 레이블의 대비는 4.5:1 이상입니다. 기존 SEED 브랜드 전경과 상호작용 색을
유지할 Material 버튼에는 `style`로
`FilledButton.styleFrom(foregroundColor: context.seedColor.fg.onBrandSolid)`를
지정합니다. 앱 전역에 적용하려면 호스트의 `FilledButtonThemeData`에 이 스타일을
추가하고 `preserveComponentThemes: true`로 이전합니다.

`withSeedDesign()`과 `SeedMaterialBridge`는 테마를 적용합니다. 위젯을 직접
교체하고 인자를 옮길 때 `SeedMigration.componentMapping`을 참고하세요.

| 기존 위젯/동작 | 이전 방법 |
| --- | --- |
| `TextField` | `SeedTextInput`에 기존 컨트롤러 또는 `defaultValue`를 사용합니다. `hintText`와 `onSubmitted`는 유지합니다. |
| `TextFormField` | `SeedTextField`에 `defaultValue`, `placeholder`, `onFieldSubmitted`를 사용합니다. `validator`, `onSaved`, `Form.reset()`을 계속 사용하고 필요하면 `onReset`을 지정합니다. |
| `DropdownButtonFormField` | `SeedSelectFormField`: 검증·저장·reset을 지원하며 단일 선택도 리스트 값을 사용 |
| `Tooltip` | 마우스 호버와 포커스에 반응하는 `SeedHelpBubbleTooltip(title: message, child: child)`를 사용합니다. |
| `LinearProgressIndicator` | Material 위젯을 SEED 테마 아래 유지하고 `value`와 접근성 의미를 보존합니다. |
| `TabBar` + `TabBarView` | `SeedTabBar` + 기존 `TabBarView`: controller 또는 `DefaultTabController`로 양방향 연결 |
| `AppBar` | `SeedTopNavigation`: Drawer/뒤로가기 자동 연결, `bottom: SeedTabBar(...)` 지원 |
| `SnackBar` | `showSeedSnackbar`: 액션 종료 사유는 `action`, 액션이 있으면 기본 유지. 시간 제한이 필요하면 `persist: false` |
| `FloatingActionButton` | `SeedFloatingActionButton`: 기존 `heroTag`, `tooltip`을 명시적으로 전달 |
| 고급 Material 기능 | 기존 Material 위젯을 SEED 테마 아래 유지하고 필요한 부분부터 교체 |

라벨과 입력을 배치할 때는 `SeedField`, 말풍선 카드를 표시할 때는
`SeedHelpBubble`, 로딩 자리를 표시할 때는 `SeedSkeleton`을 사용합니다.

칩 탭을 앱 바에 넣을 때는 `Scaffold`를 만드는 빌드 메서드에서 `SeedTopNavigation(bottom: tabs.withPreferredSize(context))`를 사용하세요. 탭에 적용할 테마와 글자 배율이 상속되는 컨텍스트를 전달하면 큰 라벨에 필요한 높이를 앱 바가 확보합니다.

폼에는 `SeedTextField`와 `SeedSelectFormField`를 사용하세요. 예를 들어 기존 `Form`의 자식으로 다음 필드를 배치할 수 있습니다.

```dart
SeedTextField(
  label: '이메일',
  autofillHints: const [AutofillHints.email],
  keyboardType: TextInputType.emailAddress,
  textInputAction: TextInputAction.done,
  validator: (value) => value?.contains('@') == true ? null : '이메일 확인',
  onFieldSubmitted: (_) => submit(),
  onSaved: (value) => saveEmail(value),
);

SeedSelectFormField<String>(
  label: '연락 방법',
  groups: const [SeedSelectGroup(items: [
    SeedSelectItem(value: 'chat', label: '채팅'),
    SeedSelectItem(value: 'email', label: '이메일'),
  ])],
  validator: (values) => values == null || values.isEmpty ? '선택해 주세요' : null,
  onSaved: (values) => saveContact(values),
);
```

`SeedTextField.errorMessage`와 `forceErrorText`는 `Form.validate()`를 실패시키며, 둘 다 지정하면 `forceErrorText`가 우선합니다. `maxGraphemeCount` 초과도 검증에 반영되지만 원문은 유지합니다. 입력 자체를 제한하려면 `enforceMaxLength: true`를 지정하세요. `required`는 표시·접근성 정보이므로 필수 검증은 validator로 작성합니다. `SeedSelect` 자체는 폼에 등록되지 않으므로 폼에서는 전용 `SeedSelectFormField`를 사용하세요.

`SeedTextField`, `SeedSelectFormField`, `SeedSegmentedTextInputFormField`,
`SeedFormField`는 상위 `Form`에 자동으로 등록됩니다. 분할 입력의 칸별 값인
`List<String>`을 검증·저장·초기화하려면 `SeedSegmentedTextInputFormField`를
사용하세요. 단독 `SeedSegmentedTextInput`은 `Form`과 독립적으로 편집 상태를
관리합니다. `SeedCheckbox` 같은 단독 입력에 폼 동작을 추가하려면
`SeedFormField`로 감싸세요.

```dart
SeedFormField<bool>(
  initialValue: false,
  validator: (agreed) => agreed == true ? null : '약관에 동의해 주세요',
  onSaved: (agreed) => saveConsent(agreed),
  builder: (field) => SeedCheckbox(
    label: '약관 동의',
    checked: field.value ?? false,
    onCheckedChange: field.didChange,
  ),
);
```

입력은 autofill, IME 액션, 편집 완료, 자동 수정·대문자화, 외부 탭, undo, context menu 등의 Flutter 옵션을 전달합니다. `restorationId`와 앱의 `restorationScopeId`를 지정하면 내부 텍스트 컨트롤러가 복원됩니다. 외부 컨트롤러의 저장·복원·해제는 앱이 담당합니다.

Dialog/BottomSheet helper는 `child` 또는 `builder` 중 하나를 받으며 `useRootNavigator`, `routeSettings`, `requestFocus`를 지원합니다. BottomSheet의 `constraints`로 기본 최대 폭 480을 변경할 수 있습니다. 일반 provider가 필요한 경우 해당 Navigator 위에 provider를 설치하세요. 테마와 SEED 문구 override는 자동 캡처되지만 일반 provider를 복제하지는 않습니다.

기본 문구는 앱 locale을 따릅니다. 한국어·영어 SEED 문구와 Material 공통 번역을 제공하고, 다른 번역은 다음처럼 지정할 수 있습니다. 명시한 위젯 문구가 우선합니다. 중첩된 `SeedLocalizations`는 생략한 문구를 바깥 설정에서 이어받으며, 대화상자에도 이 설정이 전달됩니다.

```dart
SeedLocalizations(
  labels: const {SeedLabel.clearInput: 'Effacer', SeedLabel.selectPlaceholder: 'Choisir'},
  child: MyScreen(),
);
```

DatePicker와 TimePicker는 기본으로 앱의 로케일을 따릅니다. 다른 언어를 사용하는 앱에서 한국어 형식을 유지하려면 `locale: const Locale('ko', 'KR')`를 지정하세요.

Switch/Checkbox의 콜백을 null로 만드는 것과 SEED의 비활성화는 다릅니다. 권한·로딩에 따라 잠그려면 `enabled: false`를 명시하세요. SEED Slider는 기본 0~100, step 1입니다. 기존 연속 0~1 Slider 동작이 필요하면 Material Slider를 유지하고, SEED로 교체할 때는 범위·step/divisions를 명시하세요. 이 기본값은 공식 SEED 계약을 유지합니다.

## 버튼과 입력창

```dart
SeedButton(
  label: '채팅하기',
  variant: SeedButtonVariant.brandSolid,
  onPressed: () {},
);

SeedButton.iconOnly(
  icon: const Icon(Icons.add),
  semanticsLabel: '새 글 작성',
  onPressed: () {},
);

SeedField(
  label: '판매 가격',
  required: true,
  child: SeedTextInput(
    hintText: '가격을 입력해 주세요',
    keyboardType: TextInputType.number,
    onChanged: (value) {},
  ),
);
```

버튼은 내용에 맞춰 너비가 정해집니다. 부모의 너비를 채우려면 `isFullWidth: true`를 지정하세요. `onPressed: null`이나 `enabled: false`로 비활성화할 수 있고, `loading: true`이면 로딩 표시와 함께 클릭이 막힙니다.

버튼의 기본 variant는 `brandSolid`, 배지는 `solid`입니다. 다른 외형을 유지하려면 variant를 명시하세요. 로딩 중에도 동작해야 하는 버튼에는 `disableOnLoading: false`를 지정하세요. 배지의 `action`에 `SeedBadgeAction`을 넣고 `semanticsLabel`과 `onPressed`를 지정하면 키보드 조작과 버튼 의미론을 제공합니다.

`showSeedAlertDialog`는 기본적으로 배경 탭을 무시합니다. Escape로 닫으면 `null`이 반환될 수 있으므로 `true`일 때만 확인으로 처리하세요. Escape를 막으려면 `closeOnEscape: false`를, 배경 탭으로 닫으려면 `barrierDismissible: true`를 지정하세요. 기본 액션은 세로로 배치되며 긴 내용은 스크롤됩니다.

아이콘만 있는 버튼에는 화면 읽기 프로그램이 용도를 안내할 수 있도록 `semanticsLabel`을 넣어주세요. 입력창에 직접 전달한 `TextEditingController`와 `FocusNode`는 사용한 쪽에서 해제해야 합니다.

API 이름은 각 컴포넌트의 공식 React prop을 기준으로 합니다. Select는 단일·다중 선택 모두 리스트형 `value/defaultValue/onValueChange`를 사용합니다. 빈 선택을 뜻하는 `value: []`를 포함해 null이 아닌 값은 부모가 관리합니다. `null`을 전달할 때도 부모가 관리하려면 `controlled: true`를 지정하세요. default 값은 내부 상태를 한 번 초기화합니다. 텍스트·첨부 입력에는 컨트롤러 또는 값과 초깃값 중 한 방식만 전달합니다.

다른 컴포넌트의 사용법은 [예제 코드](example/lib/stackflow_spa)에서 확인할 수 있습니다.

## 상태·콘텐츠를 포함한 UI

`SeedDatePicker`는 단일·범위·다중 선택과 월·두 달·주·연속 보기를 지원합니다. 연속 보기에는 `height`, `minHeight`, `maxHeight` 중 하나가 필요합니다. `SeedDatePickerController`로 선택을 바꾸지 않고 날짜 이동·포커스를 제어할 수 있습니다.

`SeedSelect(multiple: true)`, `SeedSlider.range`, `SeedTextField`, `SeedFieldButton`, `SeedAccordion`, `SeedTabsView`, `SeedChipTabsView`로 상태와 콘텐츠를 함께 구성할 수 있습니다. 오버레이 trigger는 개폐 상태·배치·포커스·닫기 정책을 제공합니다. Stackflow SPA 예제에서 컴포넌트별 화면과 게시글 탐색 데모를 확인할 수 있습니다.

첨부는 UI만 제공합니다. `SeedAttachmentDisplayField`/`SeedAttachmentController`에 외부 항목과 진행률·상태를 전달하세요. 실제 파일 선택·OS drop·파일 검사·업로드는 앱이 담당하며 이 패키지는 수행하지 않습니다.

`SeedAttachmentDisplayField`는 공식처럼 기본 최대 1개이며, 여러 항목이 필요하면 `maxEntries: 10`을 지정합니다. `enabled: false`는 추가·재시도·재정렬을 막되 기존 항목의 삭제는 허용합니다. 삭제도 막으려면 `readOnly: true`를 지정하세요. 개별 항목의 제한은 계속 적용됩니다.


## 예제 실행

공식 SEED Design의 Stackflow SPA를 Flutter로 옮긴 예제입니다. 컴포넌트별 화면과 게시글 목록·필터·상세 데모를 제공합니다.

```sh
cd example
flutter pub get
flutter run
```

## Dart API 문서

공개한 모든 타입·생성자·속성·콜백·메서드에 Dartdoc 주석을 작성했습니다.
기본값, 상태 소유권, Flutter 전용 기능과 호환 별칭도 설명합니다.
소스 저장소에서 HTML API 문서를 생성하고 확인하려면 다음 명령을 사용합니다.

```sh
dart analyze lib
dart doc --validate-links .
```

출력 위치는 `doc/api/`입니다. 검색과 탐색 기능은 HTTP 서버로 해당 폴더를
제공해야 동작합니다. 생성물은 Git에 추가되지 않습니다.

## 테스트

소스 저장소를 내려받은 뒤 테스트를 실행합니다.

```sh
flutter analyze
flutter test
cd example
flutter test
```

## 라이선스

이 패키지의 자체 구현에는 [MIT 라이선스](https://github.com/kjm0202/seed_design/blob/master/LICENSE)가 적용됩니다. SEED Design에서 가져오거나 수정한 부분에는 [Apache License 2.0](https://github.com/kjm0202/seed_design/blob/master/third_party/seed-design/LICENSE)이 적용되며, [원본 고지](https://github.com/kjm0202/seed_design/blob/master/third_party/seed-design/NOTICE)를 함께 제공합니다. 자세한 내용과 테스트용 글꼴의 출처는 [외부 자료 출처](https://github.com/kjm0202/seed_design/blob/master/THIRD_PARTY_NOTICES.md)에서 확인할 수 있습니다.

## 고지

이 패키지 및 개발자는 (주)당근마켓과 일체의 관련이나 제휴 관계가 없으며, SEED Design, Karrot, 당근마켓 등은 (주)당근마켓의 상표 또는 저작물입니다.

## 3.0.0

공식 SEED Design React 3.6.2, CSS 3.7.1, rootage-artifacts 3.6.3을 반영했습니다. 모바일 동작은 Lynx React와 CSS 1.8.0을 기준으로 비교했습니다. 최소 지원 버전은 Flutter 3.47.0과 Dart 3.13.0으로 유지합니다.

정식 태그 이후 공식 개발 브랜치의 변경 두 가지도 반영했습니다. 플로팅 액션 버튼은 펼치고 접는 동안 높이 48과 아이콘 크기 20을 논리 픽셀 단위로 유지합니다. 알림 대화상자의 기본 확인 버튼에는 Neutral을 사용하고, 삭제 등 위험한 작업에는 기존처럼 Critical을 사용합니다.

### 2.x에서 업그레이드하기

의존성을 `seed_design: ^3.0.0`으로 올린 뒤 `flutter analyze`를 실행하세요. 열거형의 모든 값을 나열하는 `switch`에는 새 값 두 개에 대한 처리가 필요합니다.

- Select에서 강조된 항목이 없을 때 Enter나 Space로 닫으면 `SeedOverlayDismissReason.keyboardClose`를 전달합니다. 항목을 선택한 경우와 구분하세요.
- 라벨을 직접 번역하는 경우 `SeedLabel.disabled`를 처리하세요. Flutter 웹에서 비활성 상태를 전달하지 못하는 역할에 이 안내를 사용합니다.

pub.dev의 2.2.0을 사용 중이라면 이번 버전에 포함된 [2.3.0 변경 사항](#230)도 확인하세요. 특히 트리거가 기본적으로 루트 내비게이터를 사용하고 날짜 선택기 휠은 닫을 때 값을 확정합니다.

`implements`를 사용하는 클래스와 생성자를 함수로 전달하는 래퍼에서 새 선택 인자와 getter를 확인하세요. `SeedGrid`는 간격이 음수이거나 유한한 수가 아니면 `ArgumentError`를 던집니다. 두 축에 별도 간격을 지정해도 공통 `gap`을 검사합니다. 항목을 겹치려면 `Stack`을 사용하세요.

| 대상 | 바뀐 동작 | 이전 동작을 유지하려면 |
| --- | --- | --- |
| ResponsivePair | 기본 간격이 0입니다. | `gap: 8`을 지정하세요. |
| Select | 앵커 메뉴를 트리거의 가운데에 맞춥니다. | `SeedSelect`나 `SeedSelectFormField`에 `align: SeedOverlayAlign.start`를 지정하세요. |
| 팝오버 | 내부 액션의 스타일을 생략하면 브랜드 색으로 채웁니다. | `variant: SeedButtonVariant.neutralSolid`를 지정하세요. |
| 분할 텍스트 입력 | 칸에 `false`를 명시하면 상위 필드의 비활성·읽기 전용 상태를 재정의할 수 있습니다. 입력 자체의 제한은 유지합니다. | 상위 필드의 제한을 따르려면 칸의 `disabled`와 `readOnly`를 생략하세요. |
| 텍스트 입력과 필드 | `autoResize: true`일 때 명시한 `maxLines`까지 높이가 늘어납니다. | 제한 없이 늘리려면 `maxLines`를 생략하거나 null을 지정하세요. |
| 다이얼로그 | 작은 화면에서 시트로 전환하면 본문 좌우 기본 여백은 16dp입니다. 스크롤하지 않는 대화상자에도 지정한 여백이 적용됩니다. | 예전 시트 여백은 `bodyPadding: const EdgeInsets.symmetric(horizontal: 24)`로 지정하세요. 스크롤하지 않는 본문은 중복 여백을 확인하세요. |
| 첨부 | 독립 입력에서 미디어 없이 이름과 크기만 있으면 일반 파일로 표시합니다. | 이미지 자리 표시자가 필요하면 `type: SeedAttachmentType.image`를 지정하세요. |
| 메뉴 시트 | 손잡이 표시 여부가 `swipeable`을 따릅니다. 헬퍼로 연 시트를 드래그로 닫을 수 있으면 취소 버튼을 숨깁니다. | `showHandle: true` 또는 `showCancelButton: true`를 명시하세요. |
| 스냅 바텀 시트 | `enableDrag: false`를 지정하면 손잡이와 본문을 끌어 높이를 바꾸거나 닫을 수 없습니다. | 높이만 조절하려면 `showSeedBottomSheet`에 `enableDrag: true, dragDismissible: false`를 지정하세요. |
| 당겨서 새로고침 | `displacement` 기본값은 44dp입니다. | 이전 로딩 위치를 유지하려면 `threshold`가 88 이상일 때 `displacement`를 `40`으로, 더 작을 때는 `40 + (88 - threshold)`로 설정하세요. |
| 태그 그룹 | 기본 구분자 앞뒤에 공백이 붙습니다. | 예전 고정 간격은 `separatorWidget: const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('·'))`로 지정하세요. |

### 탭, 오버레이, 시트

- `SeedTabItem.onTap`은 선택이 바뀌기 전에 호출하며, 같은 탭을 다시 누를 때도 호출합니다. 스와이프와 방향키로 이동하면 선택만 바뀝니다.
- 일반 탭과 칩 탭에 패널을 추가하거나 높이를 바꿔도 `swipeable: false`를 유지합니다. 스와이프 시작·종료 콜백은 한 번씩 호출합니다. `orientation`으로 키보드 이동 축을 정하고, 밑줄 탭에는 `tone: SeedTabsTone.transparent`로 투명한 배경을 적용할 수 있습니다.
- `scrollAlign`으로 선택한 탭을 시작, 가운데, 끝 또는 가장 가까운 쪽에 맞춥니다. 생략하면 React와 같은 기존 가시 영역 여백을 유지합니다. 선택한 탭으로 이동하는 도중 화면 폭이 바뀌면 새 폭에 맞춰 위치를 조정합니다. 사용자가 직접 스크롤한 위치는 유지합니다.
- 세그먼트 컨트롤은 좁은 화면에서 각 항목을 같은 폭으로 줄입니다. 2.3.0의 네 개 상한을 없앴습니다. 항목은 두 개 이상이어야 합니다.
- 모달 트리거의 `lazyMount`와 `unmountOnExit` 기본값은 모두 true입니다. 닫았다 다시 열 때 초안을 유지하려면 `unmountOnExit: false`를 사용하세요. 숨은 시트에서는 이전에 누른 손잡이의 지연 동작을 취소합니다.
- 바텀 시트를 연 상태에서 모달 여부를 바꿀 수 있습니다. 중첩된 화면에서는 Escape와 뒤로 가기가 맨 위 레이어에 작동합니다. 비모달 시트 아래에 보이는 메뉴에서 항목을 선택하면 해당 메뉴만 닫힙니다.
- 콘텐츠에 맞는 스냅 지점은 `SeedSheetSnapPoint.fit`으로 지정합니다. `onActiveSnapChange`, `onSnapChange`, `onPositionChange`에서 각각 목표 지점, 도착 지점, 화면에 보이는 높이를 받습니다. `snapToSequentialPoint`로 빠른 드래그가 끝점까지 건너뛰는 동작을 끌 수 있습니다. 길게 끌면 여러 지점을 이동할 수 있습니다.
- 웹의 스냅 시트는 평균 드래그 속도가 2dp/ms를 넘으면 끝점으로 이동하거나 닫힙니다. 그 밖에 속도가 0.4dp/ms를 넘고 이동 거리가 화면 높이의 40% 미만이면 한 칸 이동하거나 최저점에서 닫힙니다. 나머지는 가장 가까운 지점에 멈춥니다. 네이티브에서는 최저점 아래로 당겨 닫는 기준을 유지합니다.
- 바텀 시트와 메뉴 시트에서 바깥을 눌러 닫는 동작을 꺼도 `onBackdropTap`으로 배경 탭을 알립니다.
- 모달 대화상자·시트·사이드 패널에서는 기본적으로 Tab과 Shift+Tab이 열린 화면 안에서 순환합니다. 시트의 모달 설정을 끄면 내비게이터의 탐색 정책을 복원합니다. 메뉴 시트의 숨은 닫기 버튼은 포커스를 받아 나타나도 탐색 순서의 마지막에 남습니다.
- 시트 트리거에 `fixed`, `repositionInputs`, `autoFocus`, `scrollLockTimeout`, `onClose`를 추가했습니다. 열림 상태 변경 요청은 `onOpenChange`, 전환 완료는 `onAnimationEnd`로 구분합니다. 픽셀 단위로 높이를 지정해도 안전 영역을 지킵니다.
- 팝오버와 도움말은 바뀐 안전 영역을 반영하며 대체 배치의 우선순위를 지정할 수 있습니다. 좁은 팝오버에서도 푸터 버튼이 터치 영역 안에 표시됩니다. 메뉴, Select, 팝오버 밖으로 Shift+Tab을 눌러 이동해도 키보드 탐색이 이어집니다.

### 입력과 접근성

- `SeedSideNavigation.semanticsLabel`로 여러 탐색 영역을 구분할 수 있습니다. 헤더와 푸터에서는 `SeedSideNavigationContextValue.transitioning`으로 폭이 바뀌는 동안 툴팁을 숨길 수 있습니다. 바깥 프로바이더에는 프레임이 끝난 뒤 각 사이드바의 전환 상태를 종합해 반영합니다.
- 순서를 바꿀 수 있는 첨부 파일은 업로드 중이거나 재시도 버튼이 표시될 때도 보조 기술로 파일명을 확인할 수 있습니다. 키보드로 목록 양끝에 진입하고 비활성 파일을 건너뛸 때 필요한 항목만 불러옵니다.
- 버튼 안에 다른 버튼이 있을 때 키보드 입력을 받는 버튼에만 포커스 테두리를 표시하고 접근성 포커스를 알립니다.
- Flutter Web에서 첫 편집 전에 접근성 기능을 켜면 `SeedSearchInput`이 한글 조합을 유지합니다. 음절을 확정하는 Enter로 검색이 실행되지 않습니다. 편집 가능한 검색어가 있으면 Escape로 먼저 검색어를 비우고 다음 Escape로 상위 대화상자를 닫습니다.
- Flutter Web의 분할 입력란에 여러 칸의 값을 한 번에 붙여 넣어도 포커스가 지나친 일반 칸의 값이 접근성 트리에 반영됩니다. 각 칸과 뒤쪽 아이콘의 터치 영역도 분리했습니다.
- `SeedSegmentedTextInput`은 글자 조합이 확정될 때까지 다음 칸으로 넘어가지 않습니다. 조합을 취소하거나 길이 제한을 초과하면 부모가 마지막으로 전달한 값을 복원합니다. 웹 접근성 입력란에 읽기 전용 상태와 숫자 키보드 설정을 반영합니다.
- Flutter Web 3.50.3에서 편집을 시작한 뒤 접근성 기능을 켜면 글자 조합이 끊길 수 있습니다. 보조 기술로 한글을 입력할 때는 페이지를 새로 열고 첫 편집 전에 접근성 기능을 켜세요.
- 폭이 좁으면 `SeedFooterLinkText`의 아이콘이 다음 줄로 내려갑니다. 단독 `SeedMannerTemp`는 행의 시작 쪽에 맞춥니다. 끝에 배치하려면 `Align(alignment: AlignmentDirectional.centerEnd)`로 감싸세요.
- 읽기 전용 날짜 선택기에서도 연·월을 이동할 수 있습니다. 날짜 선택과 초기화는 차단됩니다. 탐색까지 막으려면 `disabled: true`를 지정하세요.
- 첨부 필드에서 `required`로 보조 기술에 알릴 필수 상태와 `showRequiredIndicator`로 표시할 필수 기호를 따로 지정할 수 있습니다. `required`를 생략하면 기존처럼 표시 설정을 따릅니다. 파일 검증은 별도로 처리하세요.
- 날짜·수량 선택기의 아이콘, 체크박스와 라디오의 표시, Select의 선택 표시, 슬라이더 말풍선, 시간 선택기 휠을 바꿀 수 있습니다. 그리드의 행·열 크기와 정렬, 줄바꿈, 기준선 설정도 확장했습니다.
- Tab으로 범위 슬라이더에 진입하면 트랙과 손잡이가 보이도록 스크롤합니다. 사이드 패널과 사이드 내비게이션에서는 본문 다음에 고정 푸터로 이동하며, 포커스된 본문 항목이 하단 그라데이션에 가리지 않게 합니다.
- 웹에서 터치로 스크롤한 뒤에도 슬라이더의 이름과 값, 유효성 오류를 유지합니다. 수량 조절 버튼, 대화상자, 첨부 항목에는 더 구체적인 접근성 라벨을 제공합니다.
- `SeedPullToRefresh`에서 `onRefresh`를 생략하면 당기는 동작만 관찰할 수 있습니다. 로딩 상태로 전환하지 않고 새로고침 액션도 제공하지 않습니다.
- 중립 진행 표시기에 `bg.neutralWeakAlpha`를 적용했습니다. 고정 색은 `trackColor`로 지정하세요. `SeedHapticPreset`과 `SeedHapticPrimitive`로 시스템 및 사용자 정의 햅틱을 지원합니다.

### 웹 예제

홈 탭을 빠르게 전환해도 마지막으로 선택한 섹션을 표시합니다. 브라우저 이력에서 상세 링크와 중첩 시트를 복원합니다. Stackflow 예제를 기준으로 폼 제출, 초안 보존, 이미지 로딩, 반응형 패널과 키보드 탐색을 수정했습니다. 사이드 패널 본문을 선택할 수 있고, 글자를 키워도 너비 예제의 기준선이 보입니다. Chrome의 접근성 모드에서 내용에 맞게 커지는 여러 줄 입력란 안을 쓸어도 예제 화면이 스크롤됩니다.

긴 목록에서 비활성 행이 이어져도 Tab과 Shift+Tab으로 활성 항목을 모두 방문할 수 있습니다. 폼에서는 마지막 약관 다음에 제출 버튼으로 이동합니다.

홈 목록은 1열부터 4열까지 섹션 순서대로 탐색합니다. 메뉴·팝오버·도움말 예제에서는 본문을 지나 상단 바로 이동하고, 안전 영역 예제에서는 고정 하단 바 위로 포커스된 항목이 드러납니다. 채팅 시트에서는 키보드 포커스가 있는 방과 선택한 방을 구분해 알립니다.

## 2.3.0

Git 태그 `v2.3.0`에서 먼저 제공한 아래 변경 사항은 3.0.0에 포함됩니다. 키보드가 열려도 하단 버튼을 사용할 수 있는 폼 레이아웃을 추가하고, 날짜·시간·휠 선택기의 제어 방식과 접근성 안내를 개선했습니다. SEED Design React와 CSS 3.5.0을 기준으로 모바일 동작을 Lynx React 1.5.0과 대조했습니다. 최소 지원 버전은 Flutter 3.47.0과 Dart 3.13.0으로 유지됩니다.

### 2.2.0에서 업그레이드할 때

2.2.0에서 올리는 경우 아래 기본 동작을 확인하세요.

| 대상 | 바뀐 동작 | 이전 동작을 유지하려면 |
| --- | --- | --- |
| 날짜 선택기 | 연·월 휠을 닫을 때 최종 선택을 한 번만 적용합니다. 편집 없이 닫으면 외부에서 바꾼 `viewDate`를 유지합니다. | 선택할 때마다 반영하려면 `commitWheelOnClose: false`를 지정하세요. 이 모드에서 부모가 거절한 연도는 다음 월 선택에 영향을 주지 않습니다. |
| 모달 트리거 | 트리거로 여는 다이얼로그·시트·모달 사이드 패널은 기본적으로 루트 Navigator를 사용합니다. | 가장 가까운 Navigator에서 열려면 트리거에 `useRootNavigator: false`를 지정하세요. |
| 메뉴 시트 | `showSeedMenuSheet`는 드래그로 닫을 수 있을 때 취소 버튼을 기본으로 숨깁니다. Tab으로 이동하면 닫기 버튼이 하단 안전 영역 위에 나타납니다. | 취소 버튼을 항상 표시하려면 `showCancelButton: true`를 지정하세요. |
| Pressable | 터치·스타일러스로 탭해도 키보드 포커스가 이동하지 않습니다. 마우스·트랙패드·키보드·접근성 동작으로 활성화하면 포커스가 이동합니다. | 터치로도 포커스를 옮기려면 `FocusNode`를 전달하고 `onTap`에서 `requestFocus()`를 호출하세요. |
| 수량 선택기 | 비제어 모드에서 허용 범위를 좁혀도 기존 수량을 유지합니다. 새 범위 밖의 값이 표시될 수 있습니다. | 즉시 보정하려면 부모에서 새 범위에 맞춘 `value`를 전달하세요. |
| 텍스트 | `SeedText`에 `maxLines`를 지정하면 기본적으로 말줄임표를 표시합니다. | 넘치는 글자를 잘라내려면 `overflow: TextOverflow.clip`을 지정하세요. |
| 상단 내비게이션 | Cupertino 앱 바 텍스트 버튼의 기본 최대 너비는 96 논리 픽셀입니다. Android 앱 바와 독립 버튼은 그대로입니다. | 너비 제한을 없애려면 `maxWidth: double.infinity`를 지정하세요. |

#### 소스 호환성

기존 공개 이름은 모두 유지했습니다. 다만 아래와 같은 2.2.0 코드는 컴파일 오류가 날 수 있습니다.

- **테마 컬렉션** — `SeedColorScheme`, `SeedTypography`, `SeedShadows`는 이제 값으로 비교합니다. 객체를 `const`로 생성할 수 있지만 상수 Map의 키나 상수 Set의 원소로는 사용할 수 없습니다. 컬렉션의 const를 제거하거나 문자열·열거형 키를 사용하세요. 인스턴스별 캐시에는 `Map.identity()`를 사용할 수 있습니다.
- **직접 구현한 타입** — `implements`를 쓴 클래스는 새 멤버를 구현해야 합니다. 예를 들어 `SeedWheelColumn`을 직접 구현했다면 `valueChangeBehavior`에서 `SeedWheelPickerValueChangeBehavior.auto`를 반환할 수 있습니다. 이 getter가 없어 `noSuchMethod`가 `NoSuchMethodError`를 던지는 기존 구현체에는 즉시 이동을 적용합니다. 상속한 클래스의 자체 `id`는 기존 타입을 유지할 수 있습니다.
- **리스트 행을 상속한 클래스** — `SeedCheckListItem`과 `SeedSwitchListItem`의 `value` 인자가 선택 사항으로 바뀌었습니다. 생성자에서 null을 허용하지 않으려면 `required bool super.value`로 명시하세요. 인스턴스에서 읽는 `value`는 여전히 `bool`입니다.
- **래퍼와 이름 충돌** — 생성자 참조로 타입을 추론한 변수에 기존 함수를 다시 대입한다면 변수에 필요한 함수 타입을 명시하거나 래퍼에서 새 선택 인자를 받도록 하세요. 재정의한 멤버와 확장 메서드의 이름 충돌도 확인하세요. 가져온 타입 이름이 겹치면 import 접두사로 구분할 수 있습니다.
- **사용 중단 예정** — `SeedSelectBoxGroupScope`와 `SeedSelectBoxFocusCoordinator`를 사용하는 코드는 `SeedSelectBoxGroup.radio`로 이전하세요. 두 보조 타입은 이번 버전에서도 사용할 수 있습니다.

릴리스 빌드에서도 잘못된 입력에 `ArgumentError`가 발생합니다. `SeedSegmentedControl`의 항목 수는 2.3.0에서만 2~4개로 제한됩니다. 3.0.0부터는 두 개 이상이면 됩니다. 그리드 행·열 수와 테이블 페이지 크기에는 양수를 사용하세요. `SeedQuantityPicker`에서는 `min <= max`를 지켜야 합니다.

### 테마와 Material 연동

- **Material 색상** — 기본 Material `FilledButton`은 불투명한 배경에서 4.5:1 이상의 대비를 확보하도록 전경색을 조정합니다. 브랜드 색상을 사용한 버튼의 글자색이 달라질 수 있습니다. Material 다이얼로그와 모달 시트의 배경 가림막은 기본적으로 SEED 오버레이 색상을 사용합니다.
- **글꼴과 자간** — `withSeedDesign(fontFamily: ...)`의 글꼴을 `primaryTextTheme`에도 적용합니다. `SeedTypography.toTextTheme()`는 지정하지 않은 자간을 0으로 설정합니다. Material 기본 자간을 사용했다면 줄바꿈과 골든 이미지를 확인하세요.
- **사용자 정의 테마** — 테마 전환 중에도 스켈레톤이 사용자 정의 색상 체계를 지원합니다. 텍스트 스타일을 연속적으로 보간하려면 양쪽의 `inherit` 값을 같게 지정하세요.

### 폼과 선택기

- **키보드와 텍스트 입력** — `SeedKeyboardAvoidingScrollView`는 하단 영역을 키보드 위에 고정하고 포커스된 입력란이 보이도록 스크롤합니다. 입력란의 안쪽 여백을 탭해도 포커스가 이동하고, 터치로 내용을 지워도 편집 포커스가 유지됩니다. 필드 표시자 간격은 라벨의 글자 배율을 따릅니다.
- **분할 입력** — 포커스된 읽기 전용 칸을 다시 눌러도 `SeedSegmentedTextInputSegment.onTap`이 호출되므로 외부 키패드를 열 수 있습니다. 유니코드 문자 경계를 지켜 편집하며, 사용자 정의 폼 상태에서도 편집·저장·초기화가 동작합니다.
- **휠 선택기** — 열을 새로 만들며 순서를 바꿀 때 선택·스크롤·포커스를 유지하려면 각 열에 고유하고 변하지 않는 `id`를 지정하세요. 상속한 클래스에서는 `super(id: ...)`로 전달합니다. 외부 갱신을 애니메이션으로 표시하려면 `valueChangeBehavior: SeedWheelPickerValueChangeBehavior.smooth`를, 햅틱을 끄려면 선택기에 `hapticFeedback: false`를 지정하세요. 기본값은 즉시 이동입니다. 기본 라벨은 선택 띠 안에 있는 부분만 강조하며 스크린 리더는 마지막으로 확정된 값을 읽습니다.
- **날짜와 시간** — 날짜 안내에 요일을 포함하고 연·월은 현재 언어와 문자 체계에 맞춰 읽습니다. 주간·2주간 팝오버의 모서리를 둥글게 하고 선택 띠를 전체 너비로 표시합니다. 12시간제에서 Home과 End는 각각 1시와 12시로 이동합니다. 한 바퀴 돌아 같은 시각이 되면 변경 콜백을 생략합니다.
- **Select** — 비활성·읽기 전용 상태에서도 부모가 지정한 `open`을 반영하며 편집은 차단합니다. 사용자 정의 옵션의 접근성 이름과 비활성 상태의 오류 테두리를 유지합니다. `SeedSelectFormField.restorationValueCodec`으로 사용자 정의 값을 복원할 수 있습니다.
- **리스트 컨트롤** — 체크·스위치 행에 `checked`, `defaultChecked`, `onCheckedChange`를 추가했습니다. 체크 행은 `indeterminate`로 혼합 상태도 표시합니다. 기존 `value`와 `onChanged` 호출은 제어 방식으로 동작합니다. 체크·라디오·스위치 색상이 부드럽게 바뀌고 행을 눌러도 표시가 두 번 축소되지 않습니다. 체크박스 그룹의 고유 크기를 측정할 수 있으며 사용자 정의 라벨에 `Spacer`를 넣을 수 있습니다.
- **Select Box** — 스크롤 영역 안에서도 다열 그룹의 높이를 가장 높은 카드에 맞춥니다. 접었다 펼쳐도 하단 입력을 유지합니다. 키보드 이동은 키가 있는 카드의 현재 순서를 따릅니다. 사용자 정의 라벨은 제목 스타일을 상속합니다.
- **슬라이더와 수량** — 범위 손잡이가 겹쳐도 `thumbSemanticsLabelBuilder`로 각각을 구분합니다. 마커 행은 글자 높이를 따릅니다. 수량 버튼에는 `incrementSemanticsLabel`과 `decrementSemanticsLabel`을 지정할 수 있습니다.

### 첨부와 이미지

- **순서 변경** — 타일 위에서 밀면 목록이 스크롤됩니다. 250ms 동안 누른 뒤 끌면 순서가 바뀝니다. 마우스는 바로 끌 수 있습니다. 가장자리에서 24 논리 픽셀 이내로 끌면 자동 스크롤합니다. 모션 줄이기 설정에서는 항목 사이 간격과 놓기 애니메이션을 생략합니다. 추가·재정렬 후 목록이 그대로면 `onEntriesChange`를 호출하지 않습니다.
- **미리보기** — 업로드 실패 시 미리보기나 파일 정보를 유지하고 `onRetry`를 전달하면 재시도 버튼을 표시합니다. 정렬 가능한 항목에서 활성화된 삭제·재시도 동작을 스크린 리더로 사용할 수 있습니다. `previewSemanticLabelBuilder`, `durationBadge`, `durationSemanticsLabel`로 미리보기 안내와 재생시간 배지를 지정할 수 있습니다. 파일 타일과 오버레이에는 삭제 버튼 둘레에 투명한 홈을 냅니다. 읽기 전용 파일은 불투명도를 유지하고 비활성 전경색을 사용하며, 읽기 전용 이미지는 50% 불투명도를 유지합니다.
- **아바타** — 스택의 직접 자식으로 넣은 아바타는 지정한 크기를 유지합니다. 스택 크기를 따르려면 `SeedAvatar.inheritSize()`를 사용하세요. 스택 밖에서의 기본 크기와 일반 생성자의 기본 크기는 모두 48입니다. 키가 있는 자식은 순서를 바꿔도 상태를 유지합니다. 항목이 있고 `maxVisible <= 0`이면 초과 배지만 표시합니다. `onLoadingStatusChange`와 `SeedAvatarImageLoadingStatus`로 이미지 로딩 상태를 확인하고 `semanticLabel`로 설명을 지정할 수 있습니다.
- **이미지 프레임** — 첫 프레임이 도착할 때까지 `loading`이나 `fallback`을 표시합니다. `bleed`로 이미지를 확장하고 `SeedImageFrameFloater.safeArea`로 컨트롤을 안쪽에 배치할 수 있습니다. 하트는 토글 상태를 알리며 40픽셀 터치 영역 안에서 크기가 변합니다.

### 오버레이와 탐색

- **바텀 시트** — 기본 높이를 가용 영역의 90% 이내로 제한하고 상단 안전 영역과 키보드를 피합니다. 스냅 시트는 핸들이나 맨 위까지 스크롤한 본문을 최저 지점 아래로 끌어 닫을 수 있습니다. `handleOnly`와 `dragDismissible`로 동작을 조절하세요. `showSeedBottomSheet`의 `onAnimationEnd`는 진입 완료 시 `true`, 화면에서 제거된 뒤 `false`를 전달합니다.
- **다이얼로그·메뉴·팝오버** — 기준 요소에 붙는 오버레이가 안전 영역 안에서 키보드를 피합니다. 배경과 팝업은 SEED 전환 곡선을 따릅니다. 메뉴 구분선과 그룹 제목 간격을 조정했습니다. 짧은 화면에서도 사이드 패널 상하단의 버튼을 사용할 수 있습니다. 툴팁 설명은 트리거에서 스크린 리더로 들을 수 있으며 Escape로 닫으면 포커스가 복원됩니다.
- **스낵바** — 메시지당 액션을 한 번만 실행하고 퇴장 중에는 입력과 포커스를 받지 않습니다. 즉시 교체하면 퇴장 대기가 끝나기 전에 대기 중인 메시지가 취소될 수 있습니다.
- **탭** — 선택 콜백을 중복 호출하지 않고 스와이프를 따라 밑줄의 위치와 길이를 바꿉니다. 한 번의 스와이프로 비활성 페이지를 건너뜁니다. 라벨 색상은 200ms 동안 전환됩니다. 칩 탭은 글자 크기에 맞춰 커집니다. 상속한 글꼴과 글자 배율을 높이에 반영하려면 `SeedTabBar` 인스턴스에서 `tabBar.withPreferredSize(context)`를 호출하세요.
- **페이지 이동과 분할 컨트롤** — 페이지 수가 바뀌면 새 범위 안에서 이동합니다. 테이블 페이지 이동 문구에서 `{range}`와 `{rowsPerPage}`를 인식합니다. 라벨이 줄바꿈돼도 각 항목의 터치 영역이 행 높이를 채우며 알림 점이 라벨을 밀어내지 않습니다.

### 레이아웃·피드백·접근성

- **스크롤** — 포커스된 스크롤 영역은 Home, End, Page Up, Page Down, Space, Shift+Space를 지원합니다. `SeedScrollFogMask`의 방향별 크기가 0이면 공통 `size`를 사용합니다. 특정 방향을 끄려면 `placement`에서 제외하세요.
- **당겨서 새로고침** — `onPullStart`, `onPullMove`, `onPullEnd`에서 `SeedPullToRefreshDetails`를 받을 수 있습니다. `indicatorBuilder`로 표시기를 교체할 수 있습니다. 기본 `displacement`가 40에서 44 논리 픽셀로 바뀌며, 손을 떼면 300ms 동안 복귀합니다.
- **리스트와 접이식 본문** — 리스트에 부모 배경이 비칩니다. 이전 배경을 유지하려면 `layerDefault` 색상의 `ColoredBox`로 감싸세요. 아코디언 본문의 여백과 배경은 호출자가 지정합니다. 이전 모양은 `Padding`과 `ColoredBox`로 복원할 수 있습니다. Accordion과 Collapsible은 닫기 시작한 본문을 접근성 탐색에서 즉시 제외합니다.
- **글자와 간격** — `SeedFlex`와 스택에서 `textBaseline`을 지정할 수 있습니다. `SeedSkeleton.lineHeight`는 글자 배율을 따르는 `SeedSkeletonLineHeight` 토큰을 받습니다. 태그 그룹의 기본 구분자는 `" · "`이며 `truncate: false`이면 다음 태그와 함께 줄바꿈합니다. 이전 고정 간격이 필요하면 `Text('·')`에 좌우 4 논리 픽셀 여백을 준 위젯을 `separatorWidget`으로 전달하세요.
- **배너와 콜아웃** — 페이지 배너를 눌러도 닫기 버튼의 크기가 유지됩니다. 본문 링크를 눌러도 글자가 줄어들지 않습니다. `linkUrl`을 전달하면 접근성 트리에서 링크로 노출됩니다.
- **버튼과 배지** — 변경 핸들러가 없는 제어형 토글·반응 버튼은 비활성 색상을 사용합니다. 오류 상태의 입력·필드 버튼은 비활성화돼도 오류 테두리를 유지합니다. 플로팅 액션 버튼은 라벨과 아이콘을 애니메이션으로 전환합니다. 토글 칩은 접근성 트리에서 체크박스 역할만 제공합니다. `countBuilder`로 반응 수를 표시하고 `disabledMouseCursor`로 비활성 커서를 지정할 수 있습니다. 알림 배지는 지정한 크기를 우선합니다. `SeedMannerTemp.level`로 온도 수치를 유지하면서 단계를 지정할 수 있습니다.
- **지역화** — 배지, 반응 수, 온도는 현재 언어에 맞는 숫자로 표시합니다. 중첩된 번역 설정이 바깥쪽 값을 보존합니다. `SeedLocalizations`에 `attachmentDurationFormatter`, `datePickerResetLabel`, `unreadNotificationsFormatter`를 추가했습니다. 날짜 선택기에 직접 지정한 `resetLabel`이 우선합니다.

### 예제와 웹

Stackflow 쇼케이스는 화면 내부의 단계별 방문 기록을 복원하고 이전 링크를 처리합니다. iOS에서 뒤로 갈 때 이전 화면이 다시 밝아지는 전환을 공식 예제에 맞춰 조정했습니다. `/flutter` 카탈로그에 위젯별 예제를 추가했습니다. 정적 호스팅에서도 각 경로로 바로 진입할 수 있습니다. 글자를 크게 설정해도 폼·메뉴·화면 하단 버튼을 사용할 수 있도록 배치를 조정했습니다.

## 2.2.0

SEED Design React/CSS 3.5.0 기준입니다.

### 변경 사항

- **Attachments:** `SeedAttachmentItem.duration`으로 이미지 항목에 동영상 재생시간 뱃지를 표시합니다. 1시간 미만은 `2:05`, 1시간 이상은 `1:02:05` 형식입니다. 스크린리더는 "재생시간 1시간 2분 5초"처럼 읽습니다(`SeedLabel.playbackDuration`, `durationHours`, `durationMinutes`, `durationSeconds` 추가). `durationLabel`로 보이는 문구를 바꾸고, `copyWith(clearDuration: true)`로 뱃지를 없앱니다.
- **Attachments:** 대표 뱃지 뒤의 썸네일을 흐리게 합니다(2px 백드롭 블러).

### 예제와 웹

- **Attachments:** AttachmentDisplayField 화면에 재생시간 뱃지 데모를 추가합니다.

## 2.1.0

SEED Design React 3.4.0, CSS·rootage 3.4.1 기준입니다.

### 변경 사항

- **Attachments:** 드래그 중인 항목을 Material elevation으로 띄우지 않고, 다른 누름 요소처럼 자기 크기에 맞춰 축소합니다. 드래그 중인 이미지는 50% 투명도로, 파일은 비활성 전경색으로 표시합니다.
- **Page Banner:** CSS 3.4.1 수치를 따릅니다. prefix 아이콘을 16px로 고정하고, 아이콘·chevron·닫기 버튼을 첫 줄 가운데에 맞춥니다. 최소 높이 40px를 없애 한 줄 배너는 39px가 됩니다. 닫기 버튼은 40×40 터치 영역에 아이콘을 끝 가장자리에서 16px 안쪽에 두고, 링크 글자 위치는 그대로 두고 터치 영역만 사방으로 11px 넓힙니다.
- **Pagination:** 고정 0.97 누름 축소를 크기 기반 Scale Feedback으로 바꿉니다. 40px 컨트롤은 0.95로 축소됩니다.
- **Time Picker:** 시 열을 끝 정렬해 한 자리·두 자리 시의 끝 가장자리를 맞춥니다.
- **Wheel Picker:** 커스텀 `itemBuilder`의 결과를 열 정렬에 맞춥니다.

### 예제와 웹

- **Foldables:** 데모 화면이 옆·아래 시스템 inset에 가리지 않게 합니다. 자체 Scaffold를 쓰는 화면에 셸의 좌우 safe area를 적용하고, 사이드 내비게이션 내용을 상태 표시줄 아래에 두며, 폼의 고정 제출 버튼을 제스처 바 위에 유지하고, 투명 AppScreen 미리보기에서 대비되는 상태 표시줄 아이콘을 고릅니다.

## 2.0.0

SEED Design React/CSS 3.3.0 기준입니다.

### 브레이킹 체인지

#### 소스 호환성

- **Aspect Ratio:** `SeedAspectRatio`가 `AspectRatio`를 상속하지 않고 내부에서 사용합니다. 상속받던 `aspectRatio` getter 대신 `ratio`를 사용하고, 해당 타입이 필요한 곳에는 Flutter의 `AspectRatio`를 직접 사용하세요.
- **Colors:** `SeedBgColors` 생성자를 직접 호출할 때 `neutralSolidMuted`와 `neutralSolidMutedPressed`를 지정해야 합니다.
- **Date Picker:** `SeedDatePickerLayout.twoWeeks`를 추가합니다. 이 enum을 빠짐없이 다루는 switch에 `twoWeeks` case를 추가하세요.
- **Input Button:** `SeedInputButtonSize.large`를 추가합니다. 모든 case를 나열한 switch에 `large` case를 추가하세요. `small`은 `medium`과 같은 40px 크기의 별도 사용 중단 예정 값으로 남습니다.
- **List:** `SeedListItem`, `SeedListLinkItem`, `SeedCheckListItem`, `SeedRadioListItem`, `SeedSwitchListItem`의 `showDivider`를 `bool?`로 노출합니다. null이면 `SeedList.showDividers`를 따르고, 단독 행에서는 false입니다. 읽을 때 null을 처리하고, 필요하면 부모 목록 설정을 사용하세요.
- **Quantity Picker:** 초기값이 nullable이 됩니다. `picker.defaultValue ?? picker.min`으로 읽은 뒤 범위에 맞춰 보정하세요.
- **Slider:** 마커 정렬이 nullable이 됩니다. 실제 정렬은 `SeedSliderMarker.resolveAlign(min, max)`로 확인하세요. 생략하면 최솟값에서는 시작, 최댓값에서는 끝, 그 외에는 가운데로 정해집니다.
- **Widget types:** `SeedToggleButton`(`StatelessWidget` → `StatefulWidget`)과 `SeedResponsivePair`(`StatelessWidget` → `MultiChildRenderObjectWidget`)의 타입을 바꿉니다. 이 위젯을 담거나 반환하기만 하는 변수와 반환 타입에는 `Widget`을 사용하세요.

#### 기본값과 동작

- **Attachments:** `SeedAttachmentInput.maxCount` 기본값을 10에서 1로 바꿉니다. 이전 한도를 유지하려면 `maxCount: 10`을 전달하세요.
- **Attachments:** 이동할 수 없는 항목(비활성·읽기 전용)은 이동 접근성 액션을 노출하지 않습니다.
- **Attachments:** 키보드로 옮기는 항목을 임시 위치에 보여 주고 시작·취소·놓기를 안내합니다.
- **Attachments:** 목록에 Material `ReorderableListView`를 사용하지 않습니다. 그 타입으로 목록을 찾는 테스트를 수정하세요.
- **Attachments:** RTL에서 트리거가 있으면 시작 쪽 padding을 트리거 앞에 둡니다.
- **Button:** `SeedButton.textColor`는 `enabled: true`인 ghost 버튼에만, `fontWeight`는 ghost 버튼에만 적용합니다.
- **Checkbox / Radio / Switch:** 단독 컨트롤은 공식 시각 크기와 44px 터치 영역을, 라벨이 있는 행은 공식 최소 높이를 사용합니다.
- **Checkbox / Radio / Switch:** 이 컨트롤과 체크·라디오·스위치 목록 행은 Enter가 아닌 Space로 토글합니다.
- **Colors:** SEED 3.3.0에 맞춰 `bg.neutralWeakAlpha`와 pressed 색에 `gray-alpha-200/300`을, `stroke.neutralWeak`에 반투명 `gray-alpha-400`을 사용합니다.
- **Colors:** `neutralOutline`·`brandOutline` 버튼, neutral outline Badge, outline Chip, ReactionButton, 비활성 square Checkbox의 외곽선을 `stroke.neutralMuted`에서 `stroke.neutralWeak`로 바꿉니다. 이 색을 불투명 값으로 비교하는 테스트를 수정하세요.
- **Date Picker:** 현재 선택된 날짜를 다시 선택해도 `onValueChange`를 호출하지 않습니다.
- **Date Picker:** continuous가 아닌 레이아웃에서 표시 구간이 바뀌면 새 날짜 줄을 20px 슬라이드와 함께 페이드인합니다. 동작 줄이기 설정에서는 페이드만 적용합니다.
- **Date Picker:** `firstDate`, `lastDate`, `monthRange`, `yearRange` 중 여러 개를 지정하면 하나를 우선하지 않고 모두가 허용하는 가장 좁은 범위를 사용합니다.
- **Date Picker:** multiple 모드에서 날짜를 해제할 때도 `constraints`를 적용합니다. `seedMaxSelectionCount`는 해제를 항상 허용합니다.
- **Date Picker / Time Picker:** `locale`을 생략하면 앱 로케일을 따르고, 사용할 수 있는 로케일이 없으면 영어(`en_US`)로 표시합니다. 다른 언어를 쓰는 앱에서 한국어 형식을 유지하려면 `locale: const Locale('ko', 'KR')`를 지정하세요. 공개 `locale` 속성은 null일 수 있습니다.
- **Float:** `SeedFloat.offset` 기본값을 사방 16px에서 0으로 바꿉니다. 이전 레이아웃을 유지하려면 이전 값을 명시하세요.
- **Footer:** 이전 저작권 문구를 표시하려면 `SeedFooter.copyright`를 직접 지정하세요.
- **Forms:** 제어되지 않는 `SeedRadioGroup`과 `SeedQuantityPicker`를 상위 폼에 등록하지 않습니다. 검증·저장·초기화를 폼이 맡아야 하면 `SeedFormField`로 감싸세요.
- **Grid:** 자동 배치에 희소 배치를 사용하고, `rows`만 지정하면 행 방향 흐름에 열 하나를 사용합니다. 이전 배치에 의존하던 레이아웃에는 열이나 명시적인 `row`·`column` 위치를 지정하세요.
- **Help Bubble:** `SeedHelpBubbleTrigger`는 포커스가 콘텐츠를 벗어나면 닫힙니다. 열린 상태를 유지하려면 `closeOnInteractOutside: false`를 지정하세요.
- **Input Button:** `SeedInputButtonSize.medium`을 40px로 줄입니다. 기존 52px `medium`이 필요하면 `large`를 사용하세요. 기본값은 `large`(52px)로 유지됩니다.
- **List:** 구분선을 기본적으로 숨깁니다. 유지하려면 목록에 `showDividers: true`를, 행에 `showDivider: true`를 지정하세요.
- **Material Snackbar:** `showSeedSnackbar`는 액션을 선택하면 `hide` 대신 `SnackBarClosedReason.action`을 전달합니다. 이전 사유로 분기하는 `ScaffoldFeatureController.closed` 소비자를 수정하세요.
- **Material Snackbar:** 액션 라벨과 콜백이 모두 있는 스낵바는 기본적으로 사라지지 않습니다. 시간 제한을 유지하려면 `persist: false`를 전달하세요.
- **Menu:** Tab은 닫기를 요청하고 포커스를 메뉴 밖으로 옮깁니다. Shift+Tab은 메뉴를 연 채로 트리거로 돌아갈 수 있습니다. 키보드 핸들러와 테스트에서 이 포커스 전환을 고려하세요.
- **Quantity Picker:** 수량을 생략하면 `min`에서 시작합니다. 이전 초기값을 유지하려면 `defaultValue: 1`을 전달하세요(선택기 범위 적용).
- **Responsive:** `SeedResponsive.largeBreakpoint`를 1024에서 1280으로 바꿉니다. 이전 레이아웃을 유지하려면 이전 값을 명시하세요.
- **Select:** 기본 팝업에 앵커 오버레이와 8px 메뉴 간격을 사용합니다. 간격 0을 유지하려면 `menuOffset: Offset.zero`를 지정하세요. 기본값이 아닌 `menuAlignment`는 계속 `MenuAnchor`를 사용합니다. 기본 팝업을 `MenuAnchor` 구현으로 찾는 위젯 테스트를 수정하세요.
- **Select:** `SeedSelect(multiple: true)` 트리거는 삭제 가능한 칩 대신 React의 `SelectValue`처럼 선택된 라벨을 `, `로 이어 표시합니다. 텍스트는 `formatValue`로, 칩이나 다른 사용자 지정 콘텐츠는 `valueBuilder`로 바꾸세요.
- **Side Navigation:** 접힌 상태의 flyout을 `SeedNavigationMenu` 기반 disclosure로 바꿉니다. hover는 200ms 뒤 열고 100ms 뒤 닫으며, hover와 마우스 클릭은 포커스를 옮기지 않고, `onTap`이 없는 하위 항목도 활성 상태를 유지합니다.
- **Side Navigation:** flyout에서 선택된 하위 항목의 배경을 강조하지 않습니다.
- **Side Panel:** `SeedSidePanel`을 스와이프해 닫으면 `outside` 대신 `SeedOverlayDismissReason.drag`를 전달합니다. 이전 사유로 분기하는 핸들러를 수정하세요.
- **Slider:** 기본 값 라벨은 소수 값을 소수점 한 자리로 반올림하지 않고 그대로 표시합니다(0.25가 0.3으로 표시되지 않음). 고정 형식이 필요하면 `valueFormatter`를 사용하세요.
- **Snackbar:** 현재 항목이 퇴장한 뒤 다음 항목이 등장합니다.
- **Snackbar:** `SeedSnackbarController.show`의 `removeDelay` 기본값은 200ms이고, 현재 항목의 `onClose`는 제거된 뒤 호출합니다. 제거 시점에 의존하는 로직은 이 콜백으로 옮기세요.
- **Tabs:** `SeedTabs.fill` 기본값을 true로 바꿉니다. 탭의 고유 너비를 유지하려면 `fill: false`를 전달하세요.
- **Tabs:** 선택한 탭이 스크롤 가장자리 16px 안에 있으면 16px 여백이 남도록 스크롤합니다. ChipTabs의 reveal 상자에서 8px 간격을 제외합니다.
- **Text Field:** `SeedTextField`의 서버 오류와 글자 수 제한 위반을 `FormState.validate()`에 반영합니다. 폼을 다시 제출할 수 있게 되면 서버 오류를 지우세요.
- **Text Input / Text Field:** 지우기 버튼을 유지하려면 `SeedTextInput`이나 `SeedTextField`에 `clearable: true`를 지정하세요.
- **Time Picker:** 분이 정확히 중간이면 올림합니다. 10분 간격에서 10:05는 10:10이 됩니다.
- **Top Navigation:** 적응형 `SeedTopNavigation`은 iOS에서만 제목을 가운데 정렬하고, 기본 뒤로 가기 동작에 쉐브론 아이콘을 사용합니다. 이전 모습이 필요하면 `centerTitle`을 지정하거나 `leading`을 제공하세요.
- **Top Navigation:** Drawer와 EndDrawer 동작을 추론합니다. 버튼을 직접 제어하려면 `leading`과 `actions`를 명시하고, 추론을 끄려면 `automaticallyImplyLeading: false`를 지정하세요.
- **Top Navigation:** 문자열 제목과 부제목은 계속 주변 텍스트 배율을 1.0–1.2로 제한합니다. 다른 배율을 쓰려면 `titleTextScaler`를 전달하세요.
- **Top Navigation:** 텍스트 버튼 라벨이 시스템 글자 배율을 1.0~1.2 범위에서 따르고, 버튼은 느슨한 제약의 슬롯을 채우지 않고 라벨 크기에 맞춥니다.

### 추가 및 사용 중단 예정 API

- **Accordion:** `SeedAccordionItem`에 `titleWidget`, `descriptionWidget`, `suffixIcon`을 추가합니다.
- **Aspect Ratio:** `SeedAspectRatio.ratio`를 생략할 수 있으며 기본값은 4/3입니다.
- **Attachments:** 일반 목록과 순서 변경 가능한 목록의 스크롤 콘텐츠용 `SeedAttachmentInput.scrollPadding`(기본값 `EdgeInsets.zero`)을 추가합니다.
- **Bottom Sheet:** `onClosePressed`, 제약 조건 재정의, `showSeedBottomSheet`의 `dragDismissible`을 추가합니다.
- **Breakpoints:** 공식 `base`·`sm`·`md`·`lg`·`xl`을 나타내는 `SeedBreakpoint`(뷰포트 기준 `SeedBreakpoint.of(context)` 포함)와 breakpoint별 값을 담는 `SeedResponsiveValue<T>`를 추가합니다.
- **Buttons:** ContextualFloatingButton, ReactionButton, ToggleButton에 `disableOnLoading`을 추가합니다.
- **Callout:** `showCloseButton`을 추가합니다.
- **Checkbox:** 체크박스를 공식 4px 간격으로 쌓는 `SeedCheckboxGroup`을 추가합니다.
- **Checkbox / Radio / Switch:** `invalid`와 `required`를 추가합니다.
- **Collapsible:** 공식 headless Collapsible에 대응하는 `SeedCollapsible`, `SeedCollapsibleTrigger`, `SeedCollapsibleContent`와 열림 상태를 읽는 `SeedCollapsible.of`를 추가합니다.
- **Colors:** 밝은·어두운 테마의 `SeedPalette.grayAlpha100Light`–`grayAlpha1000Dark` 색과 `SeedColorScheme.banner`(`SeedBannerColors`)를 추가합니다.
- **Consistent Width:** `SeedConsistentWidth`를 추가합니다.
- **Date Picker:** 두 주를 표시하고 2주씩 이동하는 `SeedDatePickerLayout.twoWeeks`를 추가합니다.
- **Date Picker:** 연·월 휠을 바꿀 수 있는 `wheelBuilder`와 `SeedDatePickerWheelRenderProps`, `SeedDatePickerWheelColumn`을 추가합니다.
- **Dialog / Sheets:** Dialog와 시트 도우미 함수가 라우트 빌더와 Navigator, 라우트, 포커스 옵션을 받습니다.
- **Docs:** 영어·한국어 마이그레이션 가이드를 추가합니다.
- **FAB:** `SeedFloatingActionButton`에 선택적인 Hero 태그와 툴팁을 추가합니다.
- **Field / Text Input:** Field에 `description`을, TextInput에 `placeholder`를 추가합니다. `helperText`와 `hintText`는 호환 입력으로 유지합니다.
- **Field Button:** `SeedFieldButton`에 칩과 일반 텍스트 중 표시 방식을 고르는 `showValueChips`를 추가합니다.
- **Field Button:** `SeedFieldButton.indicator`를 추가합니다.
- **Fieldset:** `SeedFieldset`에 `required`, `labelBold`, `errorMessage`, `errorIcon`을 추가합니다.
- **Footer:** 링크 의미 정보를 위한 `SeedFooterLink.uri`를 추가합니다.
- **Form Field:** `SeedFormField`에 `forceErrorText`와 `restorationId`를 추가합니다.
- **Grid:** CSS 방식의 `colSpan`, 1부터 시작하는 시작·끝 선, `SeedGridItem.full`을 통한 전체 너비 배치를 추가합니다.
- **Image Frame:** 모서리 슬롯과 floater에 쓰는 `SeedImageFrameIndicator`, `SeedImageFrameIcon`을 추가합니다.
- **Input Button:** `SeedInputButton`에 `showDefaultSuffix`와 `contentScale`을 추가합니다.
- **Invalid state:** Field, TextInput, InputButton, Select, QuantityPicker에 `invalid`를 추가하고, 해당하는 `isInvalid`, `hasError`, `isError` 입력은 사용 중단 예정으로 표시합니다.
- **Labels and indicators:** TextField, FieldButton, Select, Slider, RadioGroup, 첨부 필드에 `labelWeight`를 추가합니다.
- **Labels and indicators:** Field에 `indicatorText`를, TextField·첨부 필드·Slider에 `indicator`를, Field·TextField·FieldButton·RadioGroup·Slider에 `showRequiredIndicator`를 추가합니다.
- **Layout:** 밀도 프리셋을 가진 `SeedLayoutContent`를 추가합니다.
- **Loading Indicator:** `SeedLoadingIndicator`를 추가합니다.
- **Localization:** 로케일을 따르고 재정의할 수 있는 라벨을 `SeedLabel` 키로 제공하는 `SeedLocalizations`를 추가합니다. 생략한 라벨은 로케일을 따르고, 명시한 문자열이 우선합니다.
- **Material bridge:** 선택형 `preserveComponentThemes`(기본값 false)를 추가합니다. 활성화하면 지정한 Material 컴포넌트 테마 필드가 우선하고 SEED가 나머지를 채웁니다.
- **Middle Truncate:** 텍스트 가운데를 줄이고 끝의 `end` 글자를 남기는 `SeedMiddleTruncate`를 추가합니다. 첨부 파일 이름도 이 위젯을 사용합니다.
- **Modals:** 모달 콘텐츠가 현재 표시 형태를 알 수 있는 `SeedModalScope`를 추가합니다. 반응형 다이얼로그·사이드 패널이 바텀시트로 바뀌었는지는 `shouldUseBottomSheet`로 확인합니다.
- **Navigation Menu:** `SeedNavigationMenu`와 root, trigger, content, group, item 위젯을 추가합니다.
- **Overlays:** HelpBubbleTrigger와 AnchoredOverlay에 순서를 지정하는 `flipFallbackSides`를, AnchoredOverlay에 `fitMinExtent`와 `tabExitsContent`를 추가합니다.
- **Pagination:** 화살표를 포함해 컨트롤 7개 또는 9개를 표시하는 `SeedPagination.visibleItemCount`를 추가합니다. `maxVisibleSlots`는 계속 페이지 슬롯 수를 의미합니다.
- **Pressable:** `SeedPressable`에 컨트롤 포커스 링과 포커스·링크 의미 정보를 사용자 지정하는 옵션을 추가합니다.
- **Pressable:** Space로만 활성화하는 `activateOnEnter: false`와, 비활성 선택 행을 포인터로 탭하면 네이티브 컨트롤처럼 포커스된 입력을 해제하는 `unfocusOnDisabledTap`을 추가합니다.
- **Pressable:** `SeedPressable`에 `semanticsReadOnly`와 `semanticsValidationResult`를, `SeedInteractionState`에 `focusVisible`과 `surfaceSize`를 추가합니다.
- **Radio:** Radio에 `rowBuilder`를, RadioListItem에 `tone`을 추가합니다.
- **Radio:** `SeedRadioGroup`에 `invalid`와 `errorMessage`를 추가합니다. invalid인 그룹은 하위 옵션도 invalid로 노출하고, 설명 자리에 오류 메시지를 표시합니다.
- **Safe area:** Tabs, TabBar, TabsView, ChipTabsView, PageBanner, AttachmentInput, 첨부 필드에 `extendSafeAreaX`를 추가합니다.
- **Scroll Area:** `focusableWhenScrollable`을 추가합니다.
- **Scroll Fog:** `SeedScrollFogMask`를 추가합니다.
- **Search Input:** `onSubmit`, `blurOnSubmit`, 입력 포커스를 유지하는 지우기 버튼을 갖춘 `SeedSearchInput`을 추가합니다.
- **Segmented Text Input:** 칸, 구분자, 마스킹 점, 붙여넣기·자동완성 분배를 지원하는 `SeedSegmentedTextInput`과 `SeedSegmentedTextInputFormField`를 추가합니다.
- **Select:** 검증, 저장, 초기화, 복원을 지원하는 `SeedSelectFormField`를 추가합니다.
- **Select:** 옵션이 아직 로드되지 않은 선택값도 `SeedSelectSelectedItem`으로 표시 문구를 만드는 `SeedSelect.formatSelectedValue`를 추가합니다. `SeedSelectFormField`에서도 사용할 수 있습니다.
- **Select:** 표시 문구와 검색어를 따로 지정하는 `SeedSelectItem`의 `textValue`와 `typeaheadLabel`을 추가합니다.
- **SelectBox:** 명시적인 라디오 그룹을 만드는 `SeedSelectBoxGroup.radio`를 추가합니다.
- **Semantics:** SegmentedControl, Select, InputButton, SelectBoxGroup, ChipRadioGroup, Menu, Popover에 `semanticsLabel`을 추가합니다.
- **Side Navigation:** 내비게이션 옆 콘텐츠에서 접힘 상태를 읽고 바꿀 수 있는 `SeedSideNavigationProvider`, `SeedSideNavigationContextValue`, `SeedSideNavigationInset`을 추가합니다.
- **Side Panel:** `SeedSidePanelTrigger`에 `closeOnInteractOutside`와 `closeOnEscape`를 추가합니다.
- **Slider:** `jumpMultiplier`를 추가합니다.
- **Snackbar:** `showSeedSnackbar.onVisible`과, 표시되기 전에 제거된 항목을 알리는 `SeedSnackbarController.show`의 `onDiscard`를 추가합니다.
- **Table Pagination:** `SeedTablePagination.rangeLabel`을 추가합니다.
- **Tabs:** Material `TabController`·`TabBarView`와 연동하는 `SeedTabBar`를 추가합니다.
- **Text Field:** `hideCharacterCount`를 추가합니다.
- **Text Input:** 자동 완성, IME, 편집, 복원 옵션을 추가합니다.
- **Toggle Button:** `pressed`, `defaultPressed`, `onPressedChange`를 추가합니다. `selected`와 `onSelectedChanged`는 사용 중단 예정 별칭으로 유지합니다.
- **Tokens:** 토큰과 공식 참조 fixture를 SEED React/CSS 3.3.0에 맞춥니다.
- **Top Navigation:** 리딩과 트레일링 액션 사이를 채우는 사용자 지정 콘텐츠용 `SeedTopNavigation.slot`을 추가합니다. 제목·부제목 입력과 별도로 사용하세요.
- **Top Navigation:** `bottom`, `titleTextScaler`, `automaticallyImplyLeading`을 추가합니다.
- **Typography:** 42개의 `tNStatic{Regular,Medium,Bold}` 텍스트 스타일과 `SeedFontSize`·`SeedLineHeight`의 `t1Static`–`t14Static` 토큰을 갖춘 `SeedStaticTextScope`를 추가합니다.
- **Variants:** ContextualFloatingButton·Checkbox·Checkmark에 `variant`를 추가합니다. 기존 `tone`과 `shape` 입력은 사용 중단 예정 별칭으로 유지합니다.

### 수정 및 접근성

- **Accordion:** 콘텐츠가 완전히 접히면 그 안의 포커스를 해제해, 숨겨진 컨트롤이 Enter나 Space로 활성화되지 않습니다.
- **Accordion:** 항목 포커스를 값에 따라 유지합니다.
- **Attachments:** 필드가 가득 차거나 비활성이어도 dropzone 드래그 안내 문구의 `fg.neutralSubtle` 색을 유지합니다. 파일 선택 버튼만 흐려집니다.
- **Attachments:** 드롭존이 필드 너비 전체를 차지하고, `SeedAttachmentController.updateStatus`가 이전 진행률을 지웁니다.
- **Attachments:** 순서 변경 가능한 목록에서 키보드 재정렬을 지원합니다. Space로 포커스된 항목을 집고, 방향키로 옮기고, Space로 놓으며, Escape로 취소합니다.
- **Attachments:** 키보드 재정렬 시 양쪽 inset을 지키고, 임시 이동 목표가 사라지면 이동을 취소합니다.
- **Attachments:** 방향키를 빠르게 눌러 새 위치로 스크롤해도 옮기는 항목의 포커스를 유지해, Space로 새 순서를 확정할 수 있습니다.
- **Attachments:** 제거 버튼을 항목에 걸치는 위치에 맞추고, 걸친 부분을 탭해도 버튼이 눌립니다.
- **Attachments:** `onRetry`를 지정했을 때만 재시도 동작을 표시합니다.
- **Badge:** 텍스트에 붙는 배지를 줄의 위쪽에 맞춥니다.
- **Bottom Sheet / Menu Sheet:** 드래그 닫기를 React 기준인 높이의 25% 또는 0.4px/ms에 맞추고, 드래그 중 배경을 페이드합니다.
- **Bottom Sheet:** 스냅하는 시트의 푸터를 콘텐츠 바로 옆에 둡니다.
- **Button:** `SeedButton(bleed: true)`에 가로 방향 레이아웃 bleed를 사용합니다.
- **Choice controls:** 선택 마크는 줄바꿈된 라벨의 첫 줄에, 늘어난 Switch 라벨은 뒤쪽 가장자리에 둡니다.
- **Chip:** 아이콘 간격을 유지합니다.
- **Chip / Tag:** 칩 삭제와 태그 액션을 접근성 트리에 노출합니다.
- **Date Picker:** 2주 달력에서 이동 가능한 첫 주와 마지막 주까지 탐색할 수 있습니다. 레이아웃이나 주 시작 요일이 바뀌면 이전 전환을 끝냅니다.
- **Date Picker:** 두 달 달력은 한 달씩 이동합니다.
- **Dialog:** 스크롤되는 본문이 키보드 포커스와 화살표 키 스크롤을 받습니다. 루트의 불필요한 Tab 정지점을 제거합니다.
- **Dialog / Alert Dialog:** 그림자를 제거합니다.
- **Examples:** Android가 첫 프레임에 0 크기 화면을 전달해도 홈 그리드가 정상적으로 빌드됩니다.
- **Field:** 필수 표시를 정렬하고 기본 오류 아이콘을 표시합니다.
- **Field Button:** 기본 쉐브론을 표시하지 않습니다.
- **Field Button / Select:** 필드 이름과 표시된 값을 노출합니다.
- **Fieldset:** 비활성 상태를 버튼, 텍스트 입력, 입력 버튼에 적용하며, 중첩된 Fieldset에서도 적용됩니다.
- **Fieldset:** 설명을 컨트롤 아래에 두고 중간 굵기의 필드 라벨 타이포그래피를 사용합니다.
- **Flex:** 줄바꿈되는 `SeedFlex`에 정렬을 적용합니다.
- **Focus rings:** 컨트롤 마크 주위에 그리고, List 행과 Accordion 트리거에서는 안쪽에, `SeedToggleButton`에서는 완전한 pill 반경으로 그립니다.
- **Footer:** 국가 선택기를 내비게이션 영역으로 옮깁니다.
- **Grid:** 끝선만 지정한 배치와 전체 너비 우선순위를 반영합니다.
- **Grid:** `rows`를 지정한 열 방향 Grid에서 `row`만 지정한 항목은 그 행에 머뭅니다.
- **Help Bubble:** 콘텐츠에 화살표를 제외한 영역을 가진 dialog 이름을 부여합니다. 의미 정보 테스트에서 `SeedHelpBubble` 안의 dialog 노드를 찾을 수 있습니다.
- **List:** 목록 링크를 단일 링크 노드로 노출합니다.
- **List Header / Popover:** 닫기 버튼의 구조를 맞춥니다.
- **Localization:** Field의 선택 표시와 Chip 삭제 안내를 현지화하고, 읽지 않은 알림이 한 개일 때 단수 문구를 씁니다.
- **Localization:** 중첩 범위와 대화상자에서 바깥 라벨 재정의를 이어받습니다.
- **Localization:** 사이드바 토글과 첨부 제거·재시도 동작 등 현지화 기본값을 갱신합니다.
- **Material Snackbar:** 액션 콜백이 중복 호출되지 않도록 합니다.
- **Menu:** 화살표 키로 메뉴를 엽니다. 닫힌 트리거에서 위쪽 화살표를 누르면 마지막 활성 항목에서 열립니다.
- **Menu:** Accordion이 접힌 뒤에도 중첩 메뉴의 키보드 포커스와 Escape 처리를 복원합니다.
- **Menu:** 콘텐츠가 들어가면 요청한 방향을 유지하고, 긴 메뉴는 대체 방향을 시도하기 전에 크기를 먼저 줄입니다.
- **Menu:** Tab은 항상 메뉴를 닫고 트리거 다음 정지점으로 포커스를 옮깁니다. 순회를 건너뛰는 트리거나 자체 `FocusScope`의 마지막 트리거에서도 마찬가지입니다.
- **Menu / Select:** 포인터나 접근성 활성화 뒤 첫 화살표 키는 Menu에서는 알맞은 활성 항목을, Select에서는 선택된 옵션이 있으면 그 옵션을 대상으로 합니다.
- **Menu / Popover / Select:** Menu와 Popover 트리거는 펼침 상태를, Menu와 Select의 옵션 그룹은 이름이 있는 그룹으로 노출합니다.
- **Menu Sheet:** 항목 높이를 최소 52px로 유지합니다.
- **Menu Sheet:** 보이는 취소 버튼을 숨겨도 접근 가능한 닫기 동작을 유지합니다.
- **Navigation Menu:** 제어되는 메뉴를 다시 열 때 다른 곳의 포커스를 유지합니다.
- **Navigation Menu / Side Navigation:** 포인터가 떠나 닫힌 탐색 메뉴나 접힌 사이드바 플라이아웃을 다시 호버하면 다시 열립니다. React처럼 키보드로 연 플라이아웃만 포커스가 벗어날 때 닫힙니다.
- **Overlays:** 닫을 수 있는 라우트에서 바깥을 탭하면 가장 위의 Select, Menu, Popover가 닫히고, 움직이는 앵커를 추적합니다.
- **Page Banner:** 아이콘을 첫 줄에 맞추고 액션이 있어도 40px 최소 높이를 유지합니다.
- **Pagination / Table Pagination:** Material 조상 없이 렌더링됩니다.
- **Popover:** 포커스가 다른 곳에 있을 때 열어도 곧바로 닫히지 않습니다.
- **Popover:** 일반 텍스트 콘텐츠는 `minWidth`와 `maxWidth` 안에서 크기가 정해지고, 넘칠 때만 스크롤 페이드 영역을 확보합니다. 사용자 지정 콘텐츠는 최대 너비 레이아웃을 유지하고, 좁은 푸터에서도 액션 라벨을 읽을 수 있습니다.
- **Popover:** 렌더링된 제목과 설명에서 접근성 이름과 설명을 가져옵니다. 사용자 지정 `title`이나 `description` 위젯이 대신하면 `titleText`와 `descriptionText`는 적용되지 않으며, `semanticsLabel`은 계속 우선합니다.
- **Pressable:** 눌림 피드백은 측정된 표면 크기를 기준으로 확대·축소하고, 동작 줄이기 설정에서는 애니메이션 없이 적용합니다.
- **Pull to refresh:** 콘텐츠의 텍스트 선택을 유지합니다.
- **Pull to refresh:** 명시적인 `ScrollController`나 `primary: false`를 사용할 때도 화면에 다 들어가는 콘텐츠에서 당기기를 받습니다.
- **Quantity Picker:** 범위 변경을 반영합니다.
- **Radio:** 라디오 그룹을 이름이 있는 라디오 그룹으로 노출합니다.
- **Radio:** 이미 선택된 Radio를 다시 활성화해도 변경을 알리지 않습니다.
- **Radio List Item:** 행 안에서 큰 마크를 사용합니다.
- **Reaction Button:** 라벨을 접근성 이름으로 사용합니다.
- **Responsive modals:** 레이아웃이 768px 경계를 넘나들어도 본문 상태를 유지합니다. Bottom Sheet 형태에서도 Dialog의 최대 높이와 본문 padding, 사이드 패널의 사용자 지정 제목·설명 위젯, 닫기 버튼, 본문 padding을 유지합니다.
- **Responsive Pair:** `SeedResponsivePair`의 자식이 공간을 똑같이 나눠 갖고, 넘치면 전체 너비로 역순 배치됩니다.
- **Safe area:** `SafeArea` 안에서도 뷰의 가로 inset 변경을 반영합니다.
- **Safe area:** 실행 중에 `extendSafeAreaX`를 바꿔도 콘텐츠를 다시 마운트하지 않습니다. TabsView는 선택된 캐러셀 페이지와 페이지 상태를, Tabs와 ChipTabsView는 탭 목록의 스크롤 위치를, AttachmentInput은 스크롤 위치·키보드 포커스·진행 중인 키보드 재정렬을, PageBanner는 콘텐츠 상태를 유지합니다.
- **Scroll Area:** `fogOnlyWhenScrollable`과 관계없이 콘텐츠가 넘치기 시작하거나 멈출 때 `focusableWhenScrollable` 상태를 갱신합니다.
- **Scroll Fog:** `SeedScrollFog`의 불투명도와 마스크 방향을 바로잡습니다.
- **Search Input:** 제출 콜백이 요청한 포커스를 보존합니다.
- **Segmented Text Input:** 마스킹된 입력이 키보드 포커스를 받으면 커서를 끝에 두고, `fill` 칸의 안내 문구에는 할당된 칸 너비를 사용합니다.
- **Segmented Text Input:** 각 칸이 그룹 테두리 안에서 앱 테마의 Material 입력 외곽선을 그리지 않습니다.
- **Select:** 옵션 스타일과 전환 효과를 맞추고, 타입어헤드와 순환 화살표 이동을 추가하며, 단일 선택에 `formatValue`를 적용하고, 오래된 포인터 상태를 지웁니다.
- **Select:** 눌림 피드백은 InputButton 루트가 아닌 Select 콘텐츠를 확대합니다.
- **SelectBox:** indeterminate 체크 표시를 대시로 표시합니다.
- **Semantics:** 필드 라벨 탭, 시트 핸들, 첨부 드롭존에 이름 없는 버튼 노드를 만들지 않습니다.
- **Semantics:** `SeedSegment.invalid`를 접근성 트리에 노출합니다.
- **Sheets:** 래퍼에서도 시트의 닫기·핸들 콜백을 전달합니다.
- **Side Navigation:** 재삽입된 항목은 초기 상태로 시작합니다. 너비 전환이 끝난 뒤 플라이아웃과 툴팁을 활성화합니다.
- **Side Navigation:** 접힌 상태와 현재 항목 표시를 유지합니다.
- **Side Navigation:** 플라이아웃은 최소 너비 240px과, 툴팁이 덮지 않는 그룹 제목을 갖습니다.
- **Side Navigation:** 항목 라벨은 한 줄로 줄이고, 눌림 표면을 안쪽으로 들이며, 헤더와 푸터 구분선을 제거합니다.
- **Side Navigation:** 새로 추가된 항목에만 `defaultOpen`을 적용하고, 접힌 플라이아웃에 하위 항목 배지를 표시합니다.
- **Slider:** 26px 트랙 레이아웃과 20px 썸, 범위 안에 머무는 단일 값 말풍선으로 맞추고, 단계가 있는 범위에서 Material 점을 표시하지 않습니다.
- **Slider:** 단계 정밀도를 유지하고 `allowedValues`를 따라 이동하며 Home, End, PageUp, PageDown, Shift+화살표를 지원합니다.
- **Slider:** `allowedValues`가 있는 범위 Slider는 React처럼 `minStepsBetweenThumbs`를 적용하지 않습니다. 연속 Slider는 키보드와 접근성 증감을 `step` 단위로 이동합니다.
- **Slider:** 라벨이 있는 단일 Slider는 하나의 슬라이더 노드를 노출합니다.
- **Snackbar:** 컨트롤러를 바꿔도 플로팅 컨트롤을 가리지 않습니다.
- **Snackbar:** `immediate` 방식의 `SeedSnackbarController.show`는 React처럼 대기 중인 항목을 모두 대체하고, 각 항목을 `onClose`와 `onDiscard`로 알립니다.
- **Snackbar:** `SeedSnackbarAvoidOverlap`은 영역의 크기뿐 아니라 위치도 추적하며, 스낵바는 등록된 영역과 겹칠 때만 위로 이동합니다.
- **Strokes:** 테두리 때문에 입력, 수량, 반응, outline Chip, SelectBox의 콘텐츠가 밀리지 않습니다.
- **Switch / Tabs / Wheel Picker:** 라벨과 항목이 바뀌어도 선택을 유지합니다.
- **Table Pagination:** 표 선택기를 40px로 값 크기에 맞추고, `51-75`처럼 간결한 범위 라벨을 사용합니다.
- **Tabs:** 탭을 화살표 키로 이동할 때 페이지 스크롤 위치를 유지합니다.
- **Tabs:** 제어하는 부모가 선택을 거부하거나 늦춰도 키보드 포커스가 있는 탭을 화면에 보여 줍니다.
- **Tabs View:** 탭 순서가 바뀌거나 탭이 추가·제거되어도 지연 마운트된 페이지와 측정된 높이를 탭 값에 따라 유지합니다.
- **Text Input:** 내부에서 만든 텍스트 컨트롤러를 Flutter의 편집 생명주기로 복원합니다.
- **Themes:** 부분 테마 재정의를 유지합니다.
- **Time Picker:** 열 너비를 고정 비율 대신 React의 `max-content`처럼 가장 넓은 값에 맞춥니다.
- **Tooltip:** `SeedTooltipDelayGroup` 안의 툴팁은 같은 그룹의 다른 툴팁이 열려 있으면 지연 없이 열립니다. 자체 `openDelay`나 `closeDelay`가 그룹 값보다 우선합니다.
- **Top Navigation:** `SeedTopNavigation.slot`의 텍스트 버튼을 아이콘 버튼처럼 10px 패딩이 바 가장자리와 슬롯 쪽으로 겹치게 배치해, 라벨을 바의 16px 여백에 맞춥니다. Android 레이아웃에서는 앞쪽 버튼과 슬롯 사이에 16px 간격을 둡니다.
- **Visual feedback:** 나머지 시각 피드백을 React에 맞춥니다. Accordion 호버 표면, 평면 스타일의 WheelPicker, 잉크 효과가 없는 DatePicker·Menu·Footer·SideNavigation 컨트롤이 포함됩니다.
- **Wheel Picker:** 고정·유연 열이 섞인 경우를 수정하고, 마우스 드래그와 PageUp/PageDown을 지원하며, 수정된 스크롤 페이드 마스크를 사용합니다.
- **Wheel Picker:** 열이 비활성이나 읽기 전용이 되거나 옵션이 바뀌면 확정된 선택으로 돌아가고, 동작 줄이기 설정에서는 애니메이션 없이 이동합니다.

### 예제와 웹

- **App Bar:** 텍스트 버튼 데모를 추가합니다.
- **Search Bar:** 홈 진입점을 추가합니다. 본문을 누르면 키보드를 닫고, 루트 화면으로 열리면 닫기 동작을 제자리에 표시합니다.
- **Safe area:** 데모에 실시간 inset 값, 스와이프 탭과 내용 너비 탭, magic 배너, 첨부 목록, Dropzone, Image Frame 오버레이를 추가합니다.
- **Attachments:** 데모에 키보드 재정렬 방법을 안내합니다.
- **Demos:** 검색 입력, 분할 번호 입력, 탐색 메뉴, 2주 달력, 고정 텍스트 너비, 로딩, 고정 배율 타이포그래피, 가로 안전 영역, Accordion 및 Fieldset 슬롯 데모를 추가합니다.
- **Showcase:** 카드번호·주민등록번호·검색 바를 쇼케이스 조합으로 제공합니다.
- **Stackflow:** 쇼케이스의 플랫폼 전환, 반응형 레이아웃, 브라우저 글꼴 배율, 컴포넌트 데모를 맞춥니다.
- **Stackflow:** 새 Activity를 분리하면서 Activity별 Step 히스토리를 유지하고, 푸시된 모달의 부모 화면을 유지하며, 시트의 초안 컨트롤러를 닫히는 동안에도 살려 둡니다.
- **Textarea:** `/e2e/textarea-autoresize-scroll`에 자동 크기 조절과 스크롤 데모를 추가합니다.
- **Web:** 쇼케이스 경로가 직접 열리고 새로고침 후에도 유지되도록 경로 URL과 GitHub Pages `404.html` 앱 셸을 사용합니다.

## 1.0.0

SEED Design React/CSS 3.0.1 기준입니다.

### 브레이킹 체인지

- **Select:** 단일·다중 선택 모두 리스트형 `value/defaultValue/onValueChange`를 사용합니다.
- **Time Picker:** 기본 시간을 00:00, 기본 시간 간격을 5분으로 설정합니다. 분 간격은 1/5/10/15/30분만 허용합니다.
- **Text Input / Text Field:** 컨트롤러를 값 또는 기본값과 함께 지정할 수 없도록 합니다.
- **Attachments:** 기본 첨부 개수를 1개로 설정하고, 컨트롤러를 첨부 항목 또는 기본 항목과 함께 지정할 수 없도록 합니다.
- **Menu:** 항목 선택 시 닫힘 사유로 `action` 대신 `SeedOverlayDismissReason.itemClick`을 전달합니다. 닫힘 사유를 검사하는 코드는 이에 맞게 수정해야 합니다.
- **Snackbar:** 컨트롤러와 Provider의 기본 전략을 `SeedSnackbarStrategy.immediate`로 설정합니다. 대기열 동작을 유지하려면 `queued`를 명시하세요. 호버·포커스로 인한 일시 정지가 끝나면 전체 표시 시간을 다시 시작합니다.
- **Tooltip:** 기본 열기 지연을 500ms에서 200ms로, `keepOpenOnContentHover`를 false로 변경합니다. 이전 동작을 유지하려면 값을 명시하세요. 닫기 지연은 100ms로 유지합니다.
- **Bottom Sheet:** 스냅 지점을 지정한 `showSeedBottomSheet`는 기본 콘텐츠 높이를 뷰포트의 90%로 제한하고, 마지막 스냅 인덱스부터 배경을 페이드합니다. 비율형 스냅 지점을 사용하던 레이아웃은 확인이 필요합니다. `SeedSnappingBottomSheet`를 직접 사용하는 경우에는 전체 높이를 기준으로 하는 기존 기본값을 유지합니다.
- **Side Panel:** 모바일뿐 아니라 데스크톱에도 안전 영역 너비의 80%라는 기본 상한을 적용합니다. 상한을 직접 지정하려면 `maxWidth`를 사용하세요.

### 버그 수정

- **State management:** 기본값은 한 번만 초기화하고, 부모가 제어하는 편집 결과, 빈 선택, 폼 초기화를 존중합니다.
- **Accessibility:** 접근성 포커스와 활성화 동작을 실제 키보드 포커스에 연결합니다. 방향키 반복 입력을 처리하고 비활성 선택지를 건너뜁니다.
- **Themes:** SEED 테마를 전달한 경우에도 명시적으로 지정한 글꼴을 적용합니다.
- **Material controls:** 선택 상태의 색상을 Seed 브랜드 색상에 맞춥니다.
- **Material migration:** 폼 필드와 Tooltip의 대체 방법 안내를 수정합니다.
- **Linear Progress Indicator:** 마이그레이션 시 수치형 진행률과 접근성 의미 정보를 유지합니다.
- **Accordion:** 독립적으로 이름이 부여된 버튼을 제목 안에 노출합니다. 단일 항목 펼침 동작과 전체 너비 카드의 눌림 상태를 수정합니다.
- **Attachments:** 한 항목만 허용할 때의 일괄 추가, 미리보기 넘침, 파일 확장자, 비활성 상태의 액션을 수정합니다.
- **Attachment dropzone:** 드래그 중이 아닐 때도 점선 테두리를 표시합니다.
- **Avatar:** 배지 형태, 20px 크기의 배지 표시 여부, 대체 콘텐츠 클리핑, 로딩·오류 시 플레이스홀더를 수정합니다.
- **Alert Dialog:** 반응형 액션과 콘텐츠 넘침을 수정합니다. 배경을 눌러 닫는 동작은 명시적으로 활성화해야 합니다.
- **Badge:** 기본 스타일 변형을 React에 맞춥니다.
- **Bottom Sheet:** 스냅 인덱스, 컨트롤러 동기화, 최소 높이에 따른 크기 조정, 닫기 설정을 유지합니다. 핸들 드래그를 방해하지 않으면서 뷰포트 크기가 바뀌면 픽셀형 스냅 지점을 다시 계산합니다.
- **Button:** 기본 스타일 변형을 React에 맞추고, 상호작용이 비활성화되어도 각 스타일의 로딩 배경을 유지합니다.
- **Callout:** 링크·아이콘 기본값, 여러 줄 정렬, magic 아이콘 색상, 40px 닫기 터치 영역을 수정합니다.
- **Checkbox:** 기본 브랜드 톤을 React에 맞춥니다.
- **Chip:** 기본 solid 스타일을 React에 맞춥니다.
- **Content Placeholder:** 공식 일러스트 12개를 올바른 클리핑과 크기로 렌더링합니다.
- **Date Picker:** 연속형 달력의 초기 멈춤 현상을 수정하고 월·연도 휠 탐색을 복원합니다.
- **Dialog:** 닫힘 애니메이션의 배율, 헤더가 없을 때 닫기 버튼에 필요한 공간, 본문이 짧을 때의 간격과 페이드 효과를 수정합니다.
- **FAB:** 콘텐츠 너비와 Contextual Floating Button 기본값을 수정합니다. 아이콘만 있는 버튼에는 라벨을 필수로 지정하도록 합니다.
- **Field:** 라벨을 활성화하면 입력에 포커스를 옮깁니다.
- **Footer:** 좁은 레이아웃에서 콘텐츠가 넘치지 않도록 합니다.
- **Help Bubble:** 콘텐츠 높이에 맞추고 38px 닫기 터치 영역을 유지합니다.
- **Image Frame:** 기본값과 오버레이 안쪽 여백을 수정합니다.
- **Input Button:** 지우기 버튼을 사용할 수 있는 조건을 수정합니다.
- **List:** 눌림 상태에서도 레이아웃과 구분선 숨김 설정을 유지합니다.
- **Manner Badge:** 장식용 이모지를 스크린 리더에서 제외합니다.
- **Menu:** 작은 크기의 스타일, 키보드 검색·순환 이동, 접근성 역할, 콜백 없는 항목의 선택 동작을 수정합니다.
- **Menu Sheet:** 핸들을 스와이프해 닫는 동작을 맞추고, 닫기가 금지된 시트를 유지하며, 스와이프 가능 여부에 따라 올바른 헤더 간격을 적용합니다.
- **Notification Badge:** Bottom Navigation과 Tabs에서 배지 위치를 수정합니다.
- **Overlays:** 중첩된 팝업의 외부 클릭 경계, 최상위 팝업의 Escape 처리, 콘텐츠 초기 포커스, Tab/Shift+Tab 이동, 트리거 포커스 복원을 수정합니다. 부모가 제어하는 상태에서도 닫힘 사유를 유지하고, Popover의 기본 포커스 이탈 정책이 `closeOnInteractOutside`를 따르도록 합니다.
- **Pagination:** 축약 표시할 때의 페이지 범위를 수정합니다.
- **Progress Circle:** 진행률이 정해지지 않은 상태에서는 잘못된 백분율 대신 `loading...`을 알립니다. 명시적으로 지정한 접근성 값은 그대로 적용합니다.
- **Pull to refresh:** 스크롤을 처리하는 영역을 유지하고, 손가락이 시작점 위로 돌아가면 당김 기준점을 갱신하며, 다시 활성화되거나 로딩이 끝난 뒤에도 누르고 있는 손가락으로 새로 당길 수 있게 합니다. 멀티터치로 중단된 제스처는 차단하고 실패한 새로고침도 안전하게 종료합니다. 터치가 드래그로 인식되는 이동 임계값을 맞추고, 새로고침 임계값을 넘는 각 이동마다 준비 콜백을 호출합니다.
- **Radio:** 상호작용 피드백과 포인터 선택을 복원합니다.
- **Reaction Button:** 터치 영역을 아이콘 크기와 독립적으로 유지합니다.
- **Segmented Control:** 선택된 비활성 항목의 색상을 수정합니다.
- **Select:** 부모가 닫기 요청을 거절하면 제어 중인 팝업을 열린 상태로 유지하되, Tab에 의한 닫기 요청은 `focusOut`으로 전달합니다. 선택된 옵션 또는 첫 번째 활성 옵션에 포커스를 옮기고, 읽기 전용 트리거는 편집을 허용하지 않으면서 포커스를 받을 수 있게 합니다.
- **Side Navigation:** 부모 항목의 액션, 활성 자식 항목의 펼침 동작, 접힌 하위 메뉴 접근을 수정합니다.
- **Side Panel:** 데스크톱 너비를 수정합니다.
- **Snackbar:** 명시적인 queued 전략의 선입선출 순서, 도우미 함수의 앞쪽 아이콘, 경로 전환 시 Provider 생명주기를 유지합니다.
- **Switch:** 행의 터치 영역을 스위치 그래픽과 독립적으로 유지합니다. 부모가 값을 제어하는 스위치는 콜백이 없어도 활성 상태를 유지하고, 브랜드 톤의 체크된 트랙은 비활성 상태에서도 브랜드 색상을 유지합니다.
- **Table Pagination:** 범위 선택기와 전체 개수를 분리하고 중간 크기의 선택기를 사용합니다.
- **Tabs:** 값의 우선순위, 큰 라벨의 크기, 캐러셀 높이, 전환 중 중간 페이지가 선택되는 문제를 수정합니다. LTR·RTL 레이아웃에서 선택된 Line·Chip 탭이 보이도록 스크롤하고, 마우스 캐러셀 드래그와 지연 마운트·마운트 해제 정책을 지원합니다.
- **Tag:** 글자가 커져도 넘치지 않도록 하고, 실제 렌더링된 콘텐츠를 측정하며, 잘라 표시할 때도 접근성 라벨을 유지합니다.
- **Text Input / Text Field:** 외부 컨트롤러와 폼 검증을 동기화합니다.
- **Tooltip:** Help Bubble의 배치와 전환 효과에 맞춥니다. 설명용 콘텐츠를 키보드·접근성 포커스 이동 대상에서 제외합니다.
- **Wheel Picker:** 스크롤이 멈춘 뒤 선택을 확정하고 Small 크기·사용자 지정 행 높이를 적용합니다. 열마다 값을 조절할 수 있는 접근성 컨트롤 하나를 노출하고, 부모가 값·옵션을 바꿔도 포커스를 유지하며, 빠른 키 반복 입력의 목표 위치와 읽기 전용 상태의 포커스 경계를 유지합니다.
- **Examples:** Manner Temp와 첨부 데모를 수정하고 중복 컨트롤을 제거하며, 카테고리·탭 상태와 중첩 모달의 부모 화면을 유지합니다.
- **Packaging:** 예제에 포함된 글꼴·이미지의 출처 표기를 갱신하고 배포 패키지에서 개발용 문서를 제외합니다.

### 기능 추가

- **Public API:** 공식 React 콜백 이름을 추가하고, 기존 별칭은 대체 API 안내와 함께 사용 중단 예정 API로 유지합니다.
- **Examples:** 자체 구성한 컴포넌트 카탈로그를 당근 공식 SEED Design React의 Stackflow SPA 예제를 재현한 Flutter 앱으로 전면 교체합니다. 컴포넌트·폼·화면 Activity 경로, 게시글·필터·상세 데모, 브라우저 URL·뒤로 가기·앞으로 가기·모달 Step 히스토리 동기화, 브라우저 기본 알림창을 사용하는 목록 예제와 네이티브 Flutter 대체 동작을 포함합니다. 기존 카탈로그 테스트를 SPA 경로·상호작용 테스트로 교체합니다.
- **Accordion:** 그룹, 접근성을 지원하는 제목, 콘텐츠 페이드 효과를 추가합니다.
- **Attachments:** `SeedAttachmentController`, 진행률·재시도 컨트롤, 독립적인 `invalid` 상태, `showRequiredIndicator`, 대표 배지 문구를 설정하는 `representativeLabel`을 추가합니다.
- **Badge:** 접근성을 지원하는 액션과 크기가 고정된 아이콘 슬롯을 추가합니다.
- **Bottom Navigation:** 비활성 항목과 스크린 리더용 알림 값을 추가합니다.
- **Bottom Sheet:** 스냅 지점, 핸들 탭으로 스냅 지점을 순환하는 동작, 키보드에 따른 위치 조정 옵션 `fixed/repositionInputs`, 콘텐츠 높이 설정 `snapContentHeightFraction/contentHeightFraction`을 추가합니다.
- **Callout:** 부모가 표시 여부를 제어하는 기능과 자체 닫기 동작을 추가합니다.
- **Checkbox:** `checked/defaultChecked/onCheckedChange`를 추가합니다.
- **Chip:** 체크 상태 API와 라디오 그룹을 추가합니다.
- **Date Picker:** 타입이 지정된 `.range/.multiple` 생성자, `selectionMode/visibleRange`, 레이아웃과 제약 조건을 추가합니다.
- **FAB:** 전환 효과를 추가합니다.
- **Image Frame:** 눌림 상태 API, 접근성을 지원하는 하트 토글, 9개 위치에 배치할 수 있는 오버레이, 이미지 콜백을 추가합니다.
- **Input Button:** 반응형 크기를 추가합니다.
- **List:** 접근성 의미 정보, `SeedListItem.linkUrl`, URI와 앱에서 탐색을 처리하는 콜백을 갖춘 `SeedListLinkItem`을 추가합니다.
- **Menu:** 반응형 크기를 추가합니다.
- **Menu Sheet:** 선택·닫기 옵션, 그룹별 정렬을 지정하는 `groupLabelAlignments`, `swipeable/handleDragDismissible` 옵션을 추가합니다.
- **Notification Badge:** 크기, 접근성 라벨, 아이콘·텍스트 배치 기능을 추가합니다.
- **Overlays:** 부모가 열림 상태를 제어하는 트리거, 위치·포커스·닫기 설정, Alert와 Sheet 각각의 Escape 정책, 앵커에 연결된 콘텐츠의 포커스를 제어하는 Flutter 전용 `contentFocusable`을 추가합니다.
- **Pagination:** `page`를 추가합니다.
- **Pull to refresh:** 당겨서 새로고침 기능을 추가합니다.
- **Reaction Button:** `pressed/defaultPressed/onPressedChange`를 추가합니다.
- **SelectBox:** 체크 상태 API와 라디오 그룹의 `onValueChange`를 추가합니다.
- **Side Navigation:** 접힘 상태 API와 항목별 `onOpenChange`를 추가합니다.
- **Side Panel:** 반응형 레이아웃과 제목을 시각적으로 숨긴 경우 접근성 이름을 지정하는 `semanticsLabel`을 추가합니다.
- **Slider:** `values/defaultValues/onValuesChange/onValuesCommit`을 추가합니다.
- **Snackbar:** 대기열 전략과 일시 정지 기능을 추가합니다.
- **Switch:** 체크 상태 API와 행 전체가 하나의 조작 대상인 구성을 추가합니다.
- **Table Pagination:** 페이지와 페이지 크기를 함께 관리하는 상태를 추가합니다.
- **Tabs:** 문자열 값, 캐러셀, 탭과 탭 뷰의 여백을 설정하는 `chipListPadding`을 추가합니다.
- **Text Field:** 구조화된 필드와 사용자 인식 문자 단위를 처리하는 콜백을 추가합니다.
- **Tooltip:** bool만 전달하는 `onOpenChange`와 지연 시간 설정을 추가합니다.
- **Wheel Picker:** 값의 기본값, 변경 상세 정보, 인덱스 콜백, 순환, 항목 탭, 비활성 상태를 추가합니다.

## 0.3.0

- 넓은 화면에서 Menu Sheet의 너비와 안전 영역 정렬을 수정합니다.
- Side Panel의 레이아웃과 스크롤을 공식 사양에 맞추고, 기본 너비를 480px에서 720px로 변경합니다.
- 확인 대화상자, 하단 시트, 상세 패널 예제를 개선합니다.
- 카탈로그에서 숫자형 페이지네이션을 가운데 정렬합니다.

## 0.2.0

- 그라데이션 토큰, `articleNote`, 반응 버튼 라벨, 입력·선택기 크기 옵션, 세로형 SelectBox 레이아웃을 추가합니다.
- 컴포넌트의 치수, 타이포그래피, 색상, 상호작용 상태를 공식 SEED 사양에 맞춥니다. 기본 크기와 스타일 변경을 포함합니다.
- Bottom Sheet의 레이아웃, 키보드 처리, 헤더 사용자 지정을 개선합니다. 기본적으로 닫기 버튼을 표시하고 핸들을 숨깁니다.
- 좁은 화면의 페이지네이션과 Segmented Control을 수정하고, Result Section의 안쪽 여백 재정의 옵션을 추가하며, Alert Dialog 텍스트를 읽기 방향의 시작점에 정렬합니다.
- 키보드로 조작할 때 포커스 링을 표시하고 포인터 클릭 뒤에는 숨깁니다.

## 0.1.1

- 자동 배포를 지원하는 Flutter Web 쇼케이스를 GitHub Pages에 추가합니다.
- 영문·한국어 README에 쇼케이스 링크를 추가합니다.

## 0.1.0

- 최초 릴리스입니다.
- Flutter 3.47.0 이상과 Dart 3.13.0 이상을 지원하고, 패키지와 예제의 SDK 요구 사항을 맞춥니다.

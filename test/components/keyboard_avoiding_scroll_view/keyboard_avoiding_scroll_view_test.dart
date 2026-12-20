import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

const _inputKey = ValueKey('input');
const _footerKey = ValueKey('footer');
const _screenHeight = 640.0;
const _keyboardHeight = 260.0;
const _keyboardTop = _screenHeight - _keyboardHeight;

void main() {
  testWidgets('existing input padding and Scaffold bottom bar reproduce D6', (
    tester,
  ) async {
    _setView(tester);
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: SeedTextField(key: _inputKey),
          bottomNavigationBar: SizedBox(key: _footerKey, height: 48),
        ),
      ),
    );
    final editable = find.byType(EditableText);
    expect(
      tester.widget<EditableText>(editable).scrollPadding,
      const EdgeInsets.all(20),
    );
    await tester.showKeyboard(editable);
    await _setKeyboard(tester, _keyboardHeight);
    expect(tester.getBottomLeft(find.byKey(_footerKey)).dy, _screenHeight);
    expect(
      tester.getTopLeft(find.byKey(_footerKey)).dy,
      greaterThan(_keyboardTop),
    );
  });

  testWidgets('ordinary scrolling outside Scaffold leaves the input occluded', (
    tester,
  ) async {
    _setView(tester);
    await tester.pumpWidget(
      _app(
        const SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(height: 560),
              SeedTextInput(key: _inputKey),
            ],
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    await _setKeyboard(tester, _keyboardHeight);
    expect(
      tester.getBottomLeft(find.byKey(_inputKey)).dy,
      greaterThan(_keyboardTop),
    );
  });

  testWidgets('an external editor leaves a footerless viewport unchanged', (
    tester,
  ) async {
    _setView(tester);
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            SeedTextInput(),
            Expanded(
              child: SeedKeyboardAvoidingScrollView(
                content: SizedBox(height: 900),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    await _setKeyboard(tester, _keyboardHeight);
    expect(
      tester.getBottomLeft(find.byType(SingleChildScrollView)).dy,
      _screenHeight,
    );
  });

  for (final clearance in [8.0, 40.0]) {
    testWidgets('parent clearance $clearance counts towards the keyboard gap', (
      tester,
    ) async {
      _setView(tester);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: _keyboardTop - clearance,
              child: const SeedKeyboardAvoidingScrollView(
                content: SeedTextInput(),
              ),
            ),
          ),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await _setKeyboard(tester, _keyboardHeight);
      expect(
        tester.getBottomLeft(find.byType(SingleChildScrollView)).dy,
        _keyboardTop - (clearance < 24 ? 24 : clearance),
      );
    });
  }

  testWidgets('instant reveal includes the error below an oversized field', (
    tester,
  ) async {
    _setView(tester);
    await tester.pumpWidget(
      _app(
        const SeedKeyboardAvoidingScrollView(
          scrollBehavior: SeedKeyboardAvoidingScrollBehavior.instant,
          content: Column(
            children: [
              SizedBox(height: 240),
              SeedTextField(
                key: _inputKey,
                label: 'Address',
                errorMessage: 'Required',
              ),
              SizedBox(height: 500),
            ],
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    await tester.pumpAndSettle();
    final available = tester.getSize(find.byKey(_inputKey)).height - 8;
    tester.view.viewInsets = FakeViewPadding(
      bottom: _screenHeight - available - 24,
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(_inputBottom(tester), closeTo(available, 0.01));
    expect(
      tester.getTopLeft(find.byType(SeedTextInput)).dy,
      greaterThanOrEqualTo(0),
    );
  });

  testWidgets('a layout change defers reveal until the drag ends', (
    tester,
  ) async {
    _setView(tester);
    final leading = ValueNotifier<double>(240);
    addTearDown(leading.dispose);
    await tester.pumpWidget(
      _app(
        SeedKeyboardAvoidingScrollView(
          scrollBehavior: SeedKeyboardAvoidingScrollBehavior.instant,
          content: Column(
            children: [
              ValueListenableBuilder(
                valueListenable: leading,
                builder: (_, height, _) => SizedBox(height: height),
              ),
              // A touch outside the editor normally unfocuses it on web.
              // Keep the editor active while testing deferred reveal.
              SeedTextInput(key: _inputKey, onTapOutside: (_) {}),
              const SizedBox(height: 800),
            ],
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    await _setKeyboard(tester, _keyboardHeight);
    final initialBottom = _inputBottom(tester);
    final drag = await tester.startGesture(const Offset(100, 160));
    await drag.moveBy(const Offset(0, -40));
    await drag.moveBy(const Offset(0, -40));
    await tester.pump();
    final editor = tester.widget<EditableText>(find.byType(EditableText));
    expect(editor.focusNode.hasFocus, isTrue);
    final before = _inputBottom(tester);
    expect(before, lessThan(initialBottom));
    leading.value += 300;
    await tester.pump();
    await tester.pump();
    expect(_inputBottom(tester), closeTo(before + 300, .01));
    await drag.up();
    await tester.pumpAndSettle();
    expect(_inputBottom(tester), closeTo(_keyboardTop - 24, .01));
  });

  for (final gap in [null, 8.0]) {
    testWidgets('standalone content reveals the full input with gap $gap', (
      tester,
    ) async {
      _setView(tester);
      await tester.pumpWidget(
        _app(
          gap == null
              ? const SeedKeyboardAvoidingScrollView(content: _FormContent())
              : SeedKeyboardAvoidingScrollView(
                  keyboardGap: gap,
                  content: const _FormContent(),
                ),
        ),
      );
      await tester.tap(find.byKey(_inputKey));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
      await _setKeyboard(tester, _keyboardHeight);
      expect(_keyboardTop - _inputBottom(tester), closeTo(gap ?? 24, 0.01));
      expect(
        tester.getTopLeft(find.byKey(_inputKey)).dy,
        greaterThanOrEqualTo(0),
      );
    });
  }

  for (final layout in _FormLayout.values) {
    testWidgets('footer follows the IME once in $layout', (tester) async {
      _setView(tester);
      var presses = 0;
      await tester.pumpWidget(
        _app(
          layout.wrap(
            SeedKeyboardAvoidingScrollView(
              content: const _FormContent(leadingHeight: 480),
              footer: SizedBox(
                key: _footerKey,
                height: 48,
                child: SeedButton(
                  label: 'Continue',
                  onPressed: () => presses++,
                ),
              ),
            ),
          ),
        ),
      );
      final footer = find.byKey(_footerKey);
      expect(tester.getBottomLeft(footer).dy, _screenHeight);
      await tester.tap(find.byKey(_inputKey));
      await tester.pump();
      expect(
        tester.testTextInput.log.map((call) => call.method),
        containsAllInOrder(['TextInput.setClient', 'TextInput.show']),
      );
      await _setKeyboard(tester, 100);
      expect(tester.getBottomLeft(footer).dy, _screenHeight - 100);
      await _setKeyboard(tester, _keyboardHeight);
      expect(tester.getBottomLeft(footer).dy, _keyboardTop);
      expect(
        tester.getTopLeft(footer).dy - _inputBottom(tester),
        closeTo(24, 0.01),
      );
      await tester.enterText(find.byType(EditableText), 'hello');
      expect(find.text('hello'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      expect(presses, 1);
      tester.testTextInput.hide();
      await _setKeyboard(tester, 100);
      expect(tester.getBottomLeft(footer).dy, _screenHeight - 100);
      await _setKeyboard(tester, 0);
      expect(tester.getBottomLeft(footer).dy, _screenHeight);
    });
  }

  testWidgets('a system-resized view with zero inset reveals focus once', (
    tester,
  ) async {
    _setView(tester);
    await tester.pumpWidget(
      _app(
        const SeedKeyboardAvoidingScrollView(
          content: _FormContent(leadingHeight: 480),
          footer: SizedBox(key: _footerKey, height: 48),
        ),
      ),
    );
    await tester.tap(find.byKey(_inputKey));
    await tester.pump();
    tester.view.physicalSize = const Size(360, _keyboardTop);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.byKey(_footerKey)).dy, _keyboardTop);
    expect(_inputBottom(tester), lessThanOrEqualTo(_keyboardTop - 48));
  });

  testWidgets('a footer input can open IME without moving content scroll', (
    tester,
  ) async {
    _setView(tester);
    await tester.pumpWidget(
      _app(
        const SeedKeyboardAvoidingScrollView(
          content: SizedBox(height: 900),
          footer: SeedTextInput(key: _footerKey),
        ),
      ),
    );
    final scroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(_footerKey));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    await _setKeyboard(tester, _keyboardHeight);
    expect(tester.getBottomLeft(find.byKey(_footerKey)).dy, _keyboardTop);
    expect(scroll.position.pixels, 0);
  });

  testWidgets('a new visible focus supersedes an in-flight reveal', (
    tester,
  ) async {
    _setView(tester);
    final upperFocus = FocusNode();
    addTearDown(upperFocus.dispose);
    const upperKey = ValueKey('upper input');
    await tester.pumpWidget(
      _app(
        SeedKeyboardAvoidingScrollView(
          content: Column(
            children: [
              const SizedBox(height: 100),
              SeedTextInput(key: upperKey, focusNode: upperFocus),
              const SizedBox(height: 400),
              const SeedTextInput(key: _inputKey),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_inputKey));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboardHeight);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_inputBottom(tester), greaterThan(_keyboardTop));
    upperFocus.requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(upperKey)).dy, greaterThanOrEqualTo(0));
  });
}

class _FormContent extends StatelessWidget {
  const _FormContent({this.leadingHeight = 540});

  final double leadingHeight;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(height: leadingHeight),
      const SeedTextInput(key: _inputKey),
    ],
  );
}

enum _FormLayout {
  standalone,
  scaffold,
  paddedByAncestor,
  partiallyPaddedByAncestor,
  resizedMediaQuery;

  Widget wrap(Widget form) => switch (this) {
    standalone => form,
    scaffold => Scaffold(body: form),
    paddedByAncestor || partiallyPaddedByAncestor => Builder(
      builder: (context) {
        final inset = MediaQuery.viewInsetsOf(context).bottom;
        return Padding(
          padding: EdgeInsets.only(
            top: this == partiallyPaddedByAncestor ? 32 : 0,
            bottom: this == paddedByAncestor ? inset : inset / 2,
          ),
          child: this == paddedByAncestor
              ? MediaQuery.removeViewInsets(
                  context: context,
                  removeBottom: true,
                  child: form,
                )
              : form,
        );
      },
    ),
    resizedMediaQuery => Builder(
      builder: (context) {
        final media = MediaQuery.of(context);
        return Padding(
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: MediaQuery(
            data: media.copyWith(
              size: Size(
                media.size.width,
                media.size.height - media.viewInsets.bottom,
              ),
            ),
            child: form,
          ),
        );
      },
    ),
  };
}

double _inputBottom(WidgetTester tester) =>
    tester.getBottomLeft(find.byKey(_inputKey)).dy;

Widget _app(Widget home) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Material(child: home),
);

void _setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, _screenHeight);
  addTearDown(tester.view.reset);
}

Future<void> _setKeyboard(WidgetTester tester, double height) async {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  await tester.pumpAndSettle();
}

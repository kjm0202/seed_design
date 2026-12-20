import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

final attachmentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIW2P4z8DwHwAFgAI/ScLbtAAAAABJRU5ErkJggg==',
);

Future<void> openShowcaseRoute(WidgetTester tester, String path) async {
  await tester.pumpWidget(const StackflowSpaApp());
  tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(path);
  await tester.pumpAndSettle();
}

// Web streams and FileReader complete via the browser event loop. Pumping
// only Flutter's virtual clock cannot finish either a header or a preview.
Future<void> pumpFileReads(
  WidgetTester tester, {
  bool Function()? ready,
}) async {
  if (kIsWeb) {
    final turns = ready == null ? 2 : 60;
    for (var i = 0; i < turns; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      if (ready?.call() ?? false) return;
    }
    if (ready != null) expect(ready(), isTrue, reason: 'File read completed');
  } else {
    await tester.pump();
    await tester.pump();
  }
}

Finder keyboardReorderHandle(Finder item) => find.descendant(
  of: item,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Focus &&
        widget.onKeyEvent != null &&
        widget.focusNode != null,
  ),
);

FocusNode keyboardReorderNode(WidgetTester tester, Finder item) =>
    tester.widget<Focus>(keyboardReorderHandle(item).first).focusNode!;

// Moves focus with real Tab key presses until [target] has primary focus.
Future<void> tabUntilFocused(
  WidgetTester tester,
  FocusNode target, {
  int maxTabs = 300,
}) async {
  for (var i = 0; i < maxTabs && !target.hasPrimaryFocus; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
  }
  expect(target.hasPrimaryFocus, isTrue, reason: 'Tab reaches the item');
}

// The semantics node carrying the item's reorder hint.
SemanticsNode reorderHint(WidgetTester tester, Finder item) {
  SemanticsNode? node = tester.getSemantics(keyboardReorderHandle(item).first);
  while (node != null && node.hint.isEmpty) {
    node = node.parent;
  }
  expect(node, isNotNull, reason: 'item exposes a reorder hint');
  return node!;
}

String semanticsText(SemanticsNode node) {
  final buffer = StringBuffer(node.label);
  node.visitChildren((child) {
    buffer.write(' ${semanticsText(child)}');
    return true;
  });
  return buffer.toString();
}

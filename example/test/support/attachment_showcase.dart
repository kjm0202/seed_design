import 'dart:convert';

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

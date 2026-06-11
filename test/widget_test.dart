import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab06_mobile/main.dart';

void main() {
  testWidgets('Document Filter app rendering test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const DocumentFilterApp());

    // Verify that the title is rendered.
    expect(find.text('AndroidDocumentFilter'), findsOneWidget);

    // Verify that the empty state is displayed initially.
    expect(find.text('No Document Loaded'), findsOneWidget);
    expect(find.text('Load Shadowed Book Demo'), findsOneWidget);
  });
}

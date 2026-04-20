import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

import 'package:maya_flutter/app/maya_app.dart';

void main() {
  testWidgets('renders Maya shell chrome', (WidgetTester tester) async {
    await tester.pumpWidget(const MayaApp());
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(Scaffold), findsWidgets);
  });
}

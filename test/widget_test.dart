import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dotbox/main.dart';
import 'package:dotbox/screens/onboarding_name_screen.dart';
import 'package:dotbox/widgets/dotbox_logo.dart';

void main() {
  testWidgets('DotBoxApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const DotBoxApp());
    expect(find.byType(DotBoxLogo), findsOneWidget);
  });

  testWidgets('OnboardingNameScreen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: OnboardingNameScreen()));
    expect(find.text("What's your name?"), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });
}

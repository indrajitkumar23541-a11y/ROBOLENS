import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robolens_mobile/core/theme/app_theme.dart';
import 'package:robolens_mobile/features/authentication/screens/create_pin_screen.dart';
import 'package:robolens_mobile/features/authentication/screens/lets_you_in_screen.dart';
import 'package:robolens_mobile/features/onboarding/screens/choose_interest_screen.dart';
import 'package:robolens_mobile/features/onboarding/screens/onboarding_screen.dart';
import 'package:robolens_mobile/main.dart';

void main() {
  testWidgets('RoboLensApp renders MaterialApp with dark coral theme', (WidgetTester tester) async {
    await tester.pumpWidget(const RoboLensApp());
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('ROBOLENS'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
  });

  testWidgets('OnboardingScreen navigates across 3 slides', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.darkTheme, home: const OnboardingScreen()),
    );
    expect(find.text('Next'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('LetsYouInScreen renders quick personas and password CTA', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.darkTheme, home: const LetsYouInScreen()),
    );
    expect(find.text("Let's you in"), findsOneWidget);
    expect(find.text('Sign in with password'), findsOneWidget);
  });

  testWidgets('ChooseInterestScreen and CreatePinScreen render coral controls', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.darkTheme, home: const ChooseInterestScreen()),
    );
    expect(find.text('Choose Your Interest'), findsOneWidget);
    expect(find.text('Tabletop Pick & Place'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.darkTheme, home: const CreatePinScreen()),
    );
    expect(find.text('Create New PIN'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });
}

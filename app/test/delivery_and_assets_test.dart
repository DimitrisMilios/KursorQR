import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/core/constants/app_colors.dart';
import 'package:kursorqr/core/theme/app_theme.dart';
import 'package:kursorqr/widgets/shared/ambient_background.dart';
import 'package:kursorqr/widgets/shared/brand_logo.dart';

void main() {
  test('AppTheme.light() uses bundled Nunito font family', () {
    final theme = AppTheme.light();

    expect(theme.textTheme.bodyMedium?.fontFamily, 'Nunito');
    expect(theme.textTheme.displayLarge?.fontFamily, 'Nunito');
    expect(theme.textTheme.labelLarge?.fontFamily, 'Nunito');
  });

  testWidgets('AmbientBackground renders flat warm canvas with zero Image widgets',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AmbientBackground(
            child: Text('Content'),
          ),
        ),
      ),
    );

    expect(find.text('Content'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    final box = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byType(AmbientBackground),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(box.color, AppColors.sand);
  });

  testWidgets('BrandLogo renders zero Hero widgets', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BrandLogo(),
        ),
      ),
    );

    expect(find.byType(BrandLogo), findsOneWidget);
    expect(find.byType(Hero), findsNothing);
  });

  test('web/index.html drops fonts.gstatic.com preconnect and 280ms splash delay',
      () {
    final html = File('web/index.html').readAsStringSync();

    expect(html, isNot(contains('fonts.gstatic.com')));
    expect(html, isNot(contains('setTimeout(removeSplash, 280)')));
    expect(
      html,
      contains(RegExp(r'function onFlutterUp\(\)\s*\{\s*removeSplash\(\);\s*\}')),
    );
  });
}

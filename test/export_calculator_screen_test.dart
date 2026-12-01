import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/features/tools/presentation/screens/export_price_calculator.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAnalytics extends Fake implements AnalyticsService {
  @override
  Future<void> logToolUse({required String toolName, String? action}) async {}
}

Future<void> _pump(WidgetTester tester, Locale locale) async {
  tester.view.physicalSize = const Size(360, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    Provider<AnalyticsService>.value(
      value: _FakeAnalytics(),
      child: MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('hi')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const ExportPriceCalculatorScreen(),
      ),
    ),
  );
  // The language file is read from the asset bundle.
  await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in const [Locale('en'), Locale('hi')]) {
    testWidgets('wizard runs end to end (${locale.languageCode})', (
      tester,
    ) async {
      await _pump(tester, locale);

      // Intro -> details. Required fields block "Next" while empty.
      await _tap(tester, find.byIcon(Icons.arrow_forward_rounded));
      await _tap(tester, find.byType(FilledButton));
      expect(find.byType(Form), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Industrial Scrap');
      await tester.enterText(fields.at(1), '25000');
      await tester.ensureVisible(fields.at(3));
      await tester.enterText(fields.at(3), '20');
      await _tap(tester, find.byType(FilledButton));

      // Factory, ICD, port.
      for (var step = 0; step < 3; step++) {
        expect(find.byType(Form), findsNothing);
        // On the port step the first box is Profit %, above the charges.
        final box = find.byType(TextField).at(step == 2 ? 1 : 0);
        await tester.enterText(box, '1000');
        await tester.pumpAndSettle();
        await _tap(tester, find.byType(FilledButton));
      }

      // Results: 500000 + 3 x 1000 = 503000, plus 20%.
      expect(find.text('₹5,00,000'), findsOneWidget);
      expect(find.text('₹6,03,600'), findsOneWidget);

      // Back walks one step and keeps what was typed.
      await _tap(tester, find.byIcon(Icons.arrow_back_rounded));
      expect(find.text('1000'), findsOneWidget);
    });
  }
}

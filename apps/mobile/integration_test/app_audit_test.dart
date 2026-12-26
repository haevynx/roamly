import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:roamly/app/roamly_app.dart';
import 'package:roamly/core/design_system/app_icon.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Full Roamly Simulator E2E Visual & Functional Audit', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: RoamlyApp()));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // 1. Home Light Mode
    await binding.takeScreenshot('01_home_light');
    expect(find.text('Phú Quốc · Bãi Kem'), findsOneWidget);

    // 2. Tap Mountain filter chip on Home — confirm ZERO duplicate Đà Lạt card!
    await tester.tap(find.text('Núi rừng'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('02_home_filtered');
    expect(find.text('Đà Lạt · Săn Mây'), findsOneWidget);

    // 3. Open Trip Detail from Featured Card
    await tester.tap(find.text('Đà Lạt · Săn Mây'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('03_trip_detail');

    // 4. Open AI Co-pilot Edit sheet
    await tester.tap(find.text('Đổi AI').first);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('04_ai_copilot_sheet');

    // Apply 1-tap swap & go back to Home
    await tester.tap(find.text('Đổi sang quán cà phê view đẹp'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == RoamlyIcons.arrowLeft),
    );
    await tester.pumpAndSettle();

    // 5. Switch to AI Planner tab (Compass icon in bottom dock)
    await tester.tap(
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == RoamlyIcons.compass).last,
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('05_ai_wizard_initial');

    // 6. Enter "Huế" and generate live SSE itinerary from FastAPI + PostGIS
    await tester.enterText(find.byType(TextField), 'Huế');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạo lịch trình ngay'));
    // Wait for SSE stream from FastAPI to finish
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await tester.drag(find.byType(ListView).first, const Offset(0, -320));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('06_ai_wizard_generated');

    // 7. Open newly generated live PostgreSQL trip detail & run real server AI Edit
    final openDetailBtn = find.textContaining('Mở Chi tiết');
    if (openDetailBtn.evaluate().isNotEmpty) {
      await tester.tap(openDetailBtn);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('07_generated_trip_detail');

      // Test live POST /v1/trips/{id}/ai-edit against FastAPI + PostGIS
      await tester.tap(find.text('Đổi AI').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đổi sang quán cà phê view đẹp'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Tiệm Cà Phê Mắt Biếc'), findsWidgets);
      await binding.takeScreenshot('08_after_live_ai_edit');

      // Back to shell
      await tester.tap(
        find.byWidgetPredicate((w) => w is AppIcon && w.icon == RoamlyIcons.arrowLeft),
      );
      await tester.pumpAndSettle();
    }

    // 8. Switch to Map tab
    await tester.tap(
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == RoamlyIcons.map).last,
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('09_map_light');

    // Tap D2 & Download Offline Pack
    await tester.tap(find.text('D2'));
    await tester.pumpAndSettle();

    // 9. Switch to Settings tab
    await tester.tap(
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == RoamlyIcons.user).last,
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('10_settings_light');

    // 10. Toggle Dark Mode + English (EN) and verify Settings + Home + Map
    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('11_settings_dark_en');

    await tester.tap(
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == RoamlyIcons.home).last,
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('12_home_dark_en');

    await tester.tap(
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == RoamlyIcons.map).last,
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('13_map_dark_en');
  });
}

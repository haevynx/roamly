import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roamly/app/roamly_app.dart';
import 'package:roamly/core/design_system/app_icon.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Roamly switches tabs cleanly and runs AI Co-pilot Swap on Trip Detail', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: RoamlyApp()));
    await tester.pumpAndSettle();

    expect(find.text('Phú Quốc · Bãi Kem'), findsOneWidget);

    // 1. Switch forward to Settings and back to Home
    await tester.tap(
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == RoamlyIcons.user),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nâng cấp Roamly Pro'), findsOneWidget);

    await tester.tap(
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == RoamlyIcons.home),
    );
    await tester.pumpAndSettle();

    final settingsOpacity = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('tab-branch-3'), skipOffstage: false),
    );
    final homeOpacity = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('tab-branch-0')),
    );
    expect(settingsOpacity.opacity, 0.0);
    expect(find.byKey(const ValueKey('tab-branch-3')), findsNothing);
    expect(homeOpacity.opacity, 1.0);

    // 2. Open Trip Detail screen from Featured Hero Card
    await tester.tap(find.text('Phú Quốc · Bãi Kem'));
    await tester.pumpAndSettle();
    expect(find.text('Bún Quậy Kiến Xây'), findsOneWidget);
    expect(find.text('Đổi AI'), findsWidgets);

    // 3. Trigger AI Co-pilot Edit sheet and apply 1-tap swap
    await tester.tap(find.text('Đổi AI').first);
    await tester.pumpAndSettle();
    expect(find.text('AI Co-pilot · Đổi địa điểm'), findsOneWidget);

    await tester.tap(find.text('Đổi sang quán cà phê view đẹp'));
    await tester.pumpAndSettle();
    expect(find.text('Cà Phê Cheo Veooo'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/design_system/roamly_theme.dart';
import '../core/providers/app_preferences_provider.dart';
import '../l10n/app_localizations.dart';
import 'router/app_router.dart';

class RoamlyApp extends ConsumerWidget {
  const RoamlyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(appLocaleProvider);
    final themeMode = ref.watch(appThemeModeProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Roamly',
      theme: RoamlyTheme.light(),
      darkTheme: RoamlyTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: appRouter,
    );
  }
}

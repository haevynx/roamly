import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'app/roamly_app.dart';
import 'core/config/env_config.dart';
import 'core/providers/app_preferences_provider.dart';
import 'core/services/notification_service.dart';
import 'core/services/production_services.dart';

Future<void> bootstrap(EnvConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Notifications & RevenueCat SDK cleanly
  unawaited(RoamlyNotificationService.instance.init());
  unawaited(RevenueCatBillingService.instance.init());

  // Global crash handlers for production resilience
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(
      RoamlyTelemetry.captureException(details.exception, details.stack),
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(RoamlyTelemetry.captureException(error, stack));
    return true;
  };

  void startApp() {
    runApp(
      ProviderScope(
        overrides: [
          envConfigProvider.overrideWithValue(config),
        ],
        child: const RoamlyApp(),
      ),
    );
  }

  if (RoamlyTelemetry.sentryDsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) {
        options.dsn = RoamlyTelemetry.sentryDsn;
        options.environment = config.flavor.name;
        options.tracesSampleRate = 0.2;
      },
      appRunner: startApp,
    );
  } else {
    startApp();
  }
}

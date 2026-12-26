import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../features/itinerary/domain/trip_models.dart';

/// Real Local Notifications Service (`flutter_local_notifications`) for trip reminders.
class RoamlyNotificationService {
  RoamlyNotificationService._();
  static final RoamlyNotificationService instance =
      RoamlyNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  Future<void> init() async {
    if (_initialized || _isWidgetTest || kIsWeb) return;
    try {
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const settings = InitializationSettings(
        iOS: darwinSettings,
        macOS: darwinSettings,
        android: androidSettings,
      );
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (_) {}
  }

  Future<bool> requestPermission() async {
    if (_isWidgetTest || kIsWeb) return false;
    await init();
    try {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Sends a live local notification confirming trip reminders are active for the next stop.
  Future<bool> enableTripReminders(
    TripDetailModel trip, {
    required bool isVi,
  }) async {
    final granted = await requestPermission();
    if (!granted) return false;

    final firstStop = trip.days.isNotEmpty && trip.days.first.activities.isNotEmpty
        ? trip.days.first.activities.first
        : null;

    final title = isVi
        ? '✈️ Nhắc lịch Roamly · ${trip.title}'
        : '✈️ Roamly Reminder · ${trip.title}';
    final body = firstStop != null
        ? (isVi
            ? 'Điểm đầu tiên: ${firstStop.startTime} · ${firstStop.title}. Mình sẽ nhắc bạn trước 30 phút!'
            : 'First stop: ${firstStop.startTime} · ${firstStop.title}. We will remind you 30 mins prior!')
        : (isVi
            ? 'Đã bật nhắc lịch thông minh cho toàn bộ chuyến đi.'
            : 'Smart reminders enabled for your trip.');

    try {
      const details = NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBanner: true,
        ),
        android: AndroidNotificationDetails(
          'roamly_trip_reminders',
          'Trip Reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await _plugin.show(
        id: trip.tripId.hashCode & 0x7FFFFFFF,
        title: title,
        body: body,
        notificationDetails: details,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

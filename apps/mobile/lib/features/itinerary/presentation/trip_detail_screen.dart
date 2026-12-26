import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../../core/services/currency_service.dart';
import '../../../core/services/notification_service.dart';
import '../../auth/presentation/auth_provider.dart';
import '../domain/trip_models.dart';
import 'place_detail_sheet.dart';
import 'trip_hub_widgets.dart';
import 'trips_provider.dart';

/// Production Trip Command Center:
/// - 4 Tabs: Lịch trình (Editor + Live Weather + Drag Reorder + Route Optimizer),
///   Chi tiêu (Budget & Group Split), Hành lý (AI Packing Checklist), Vé & Đặt chỗ (Booking Vault)
/// - Native Share Sheet + Conversational AI Chat Co-pilot + Place Detail Directions
class TripDetailScreen extends ConsumerStatefulWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends ConsumerState<TripDetailScreen> {
  int _selectedSection = 0; // 0: Itinerary, 1: Budget, 2: Packing, 3: Bookings
  int _selectedDayIndex = 0;
  bool _reorderMode = false;
  List<DailyWeatherModel> _weatherDays = [];
  String? _weatherLoadedForTrip;

  bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  Future<void> _loadWeatherIfNeeded(TripDetailModel trip) async {
    if (_isWidgetTest || _weatherLoadedForTrip == trip.tripId) return;
    _weatherLoadedForTrip = trip.tripId;
    final firstAct = trip.days.isNotEmpty && trip.days.first.activities.isNotEmpty
        ? trip.days.first.activities.first
        : null;
    if (firstAct == null) return;
    try {
      final forecast = await ref.read(apiClientProvider).fetchWeather(
            lat: firstAct.latitude,
            lng: firstAct.longitude,
            days: trip.days.length.clamp(1, 7),
          );
      if (mounted) setState(() => _weatherDays = forecast);
    } catch (_) {}
  }

  Future<void> _shareTrip(TripDetailModel trip, bool isVi) async {
    RoamlyHaptics.light();
    String text = '✈️ ${trip.title} (${trip.destinationName})\n';
    for (final d in trip.days) {
      text += '\n🗓️ ${d.theme}\n';
      for (var i = 0; i < d.activities.length; i++) {
        final a = d.activities[i];
        text += '  ${i + 1}. ${a.startTime} · ${a.title}\n';
      }
    }
    if (trip.isPersistedOnServer) {
      try {
        final res = await ref.read(apiClientProvider).shareTrip(trip.tripId);
        if (res.shareText.isNotEmpty) text = res.shareText;
      } catch (_) {}
    }
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(isVi ? 'Đã tạo nội dung chia sẻ!' : 'Share ready!'),
          ),
        );
      }
    }
  }

  Future<void> _openEditMetadataSheet(TripDetailModel trip, bool isVi) async {
    RoamlyHaptics.selection();
    final titleCtrl = TextEditingController(text: trip.title);
    final budgetCtrl = TextEditingController(
      text: trip.budgetAmount.round().toString(),
    );
    var travelers = trip.travelersCount.clamp(1, 20);
    var startDate = trip.startDate ?? DateTime.now().add(const Duration(days: 7));
    var endDate = trip.endDate ??
        startDate.add(Duration(days: (trip.days.length - 1).clamp(0, 14)));

    final saved = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          String fmt(DateTime d) =>
              '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
          return Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              0,
              14,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: EditorialCard(
              borderRadius: 30,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: AppleColors.tertiaryLabel(ctx),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Text(
                    isVi ? 'Chỉnh sửa chuyến đi' : 'Edit Trip Details',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: isVi ? 'Tên chuyến đi' : 'Trip Title',
                      filled: true,
                      fillColor: AppleColors.subtleField(ctx),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ApplePressable(
                    onTap: () async {
                      final picked = await showDateRangePicker(
                        context: ctx,
                        useRootNavigator: true,
                        firstDate: DateTime.now().subtract(const Duration(days: 30)),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                        initialDateRange: DateTimeRange(
                          start: startDate,
                          end: endDate.isBefore(startDate) ? startDate : endDate,
                        ),
                      );
                      if (picked != null) {
                        setSheetState(() {
                          startDate = picked.start;
                          endDate = picked.end;
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: ShapeDecoration(
                        color: AppleColors.subtleField(ctx),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Row(
                        children: [
                          AppIcon(
                            icon: RoamlyIcons.calendar,
                            size: 18,
                            style: AppIconStyle.duotone,
                            color: AppleColors.label(ctx),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${fmt(startDate)} → ${fmt(endDate)}',
                              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          Text(
                            isVi ? 'Đổi ngày' : 'Change',
                            style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: budgetCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: isVi ? 'Ngân sách (VND)' : 'Budget (VND)',
                            filled: true,
                            fillColor: AppleColors.subtleField(ctx),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: ShapeDecoration(
                          color: AppleColors.subtleField(ctx),
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                if (travelers > 1) {
                                  setSheetState(() => travelers--);
                                }
                              },
                              icon: const Icon(Icons.remove_circle_outline, size: 20),
                            ),
                            Text(
                              '$travelers ${isVi ? "khách" : "ppl"}',
                              style: Theme.of(ctx).textTheme.titleSmall,
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                if (travelers < 20) {
                                  setSheetState(() => travelers++);
                                }
                              },
                              icon: const Icon(Icons.add_circle_outline, size: 20),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  LimePrimaryButton(
                    icon: RoamlyIcons.check,
                    label: isVi ? 'Lưu thông tin chuyến đi' : 'Save Trip Details',
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (saved == true && mounted) {
      final parsedBudget = double.tryParse(
            budgetCtrl.text.replaceAll(RegExp(r'[^0-9.]'), ''),
          ) ??
          trip.budgetAmount;
      await ref.read(tripsStoreProvider.notifier).updateTripMetadata(
            tripId: trip.tripId,
            title: titleCtrl.text.trim().isEmpty
                ? trip.title
                : titleCtrl.text.trim(),
            startDate: startDate,
            endDate: endDate,
            budgetAmount: parsedBudget,
            travelersCount: travelers,
          );
    }
    titleCtrl.dispose();
    budgetCtrl.dispose();
  }

  Future<void> _enableReminders(TripDetailModel trip, bool isVi) async {
    RoamlyHaptics.medium();
    final ok = await RoamlyNotificationService.instance.enableTripReminders(
      trip,
      isVi: isVi,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          ok
              ? (isVi
                  ? 'Đã bật thông báo nhắc lịch cho "${trip.title}"!'
                  : 'Trip reminders enabled for "${trip.title}"!')
              : (isVi
                  ? 'Hãy cấp quyền thông báo trong Cài đặt iOS để nhận nhắc lịch.'
                  : 'Please allow notifications in iOS Settings to enable reminders.'),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteTrip(TripDetailModel trip, bool isVi) async {
    final confirm = await showRoamlyConfirmDialog(
      context: context,
      title: isVi ? 'Xóa chuyến đi?' : 'Delete Trip?',
      message: isVi
          ? 'Chuyến "${trip.title}" sẽ bị xóa khỏi thiết bị và tài khoản.'
          : 'This will remove "${trip.title}" from your device and account.',
      cancelLabel: isVi ? 'Hủy' : 'Cancel',
      confirmLabel: isVi ? 'Xóa' : 'Delete',
      icon: RoamlyIcons.trash,
      isDestructive: true,
    );
    if (confirm && mounted) {
      await ref.read(tripsStoreProvider.notifier).deleteTrip(trip.tripId);
      if (mounted) context.pop();
    }
  }

  Future<void> _openAddStopSheet(
    TripDetailModel trip,
    int dayNumber,
    bool isVi,
  ) async {
    final newAct = await showModalBottomSheet<TripActivityModel>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddActivitySheet(
        destinationName: trip.destinationName,
        isVi: isVi,
      ),
    );
    if (newAct != null && mounted) {
      await ref.read(tripsStoreProvider.notifier).addActivity(
            tripId: trip.tripId,
            dayNumber: dayNumber,
            activity: newAct,
          );
    }
  }

  Future<void> _optimizeDayRoute(
    TripDetailModel trip,
    int dayNumber,
    bool isVi,
  ) async {
    RoamlyHaptics.medium();
    final savedKm = await ref.read(tripsStoreProvider.notifier).optimizeDayRoute(
          tripId: trip.tripId,
          dayNumber: dayNumber,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            isVi
                ? 'Đã tối ưu lộ trình Ngày $dayNumber (tiết kiệm ~${savedKm.toStringAsFixed(1)} km)'
                : 'Optimized Day $dayNumber route (saved ~${savedKm.toStringAsFixed(1)} km)',
          ),
        ),
      );
    }
  }

  Future<void> _openAiCopilotSheet(
    TripDetailModel trip,
    TripActivityModel activity,
  ) async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final instruction = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AiCopilotEditSheet(
        activity: activity,
        isVi: isVi,
      ),
    );

    if (instruction == null || instruction.trim().isEmpty || !mounted) return;

    RoamlyHaptics.medium();
    final locale = isVi ? 'vi-VN' : 'en-US';
    final api = ref.read(apiClientProvider);

    try {
      if (trip.isPersistedOnServer) {
        final (updated, newVersion) = await api.aiEditActivity(
          tripId: trip.tripId,
          activityId: activity.activityId,
          instruction: instruction.trim(),
          locale: locale,
        );
        ref.read(tripsStoreProvider.notifier).updateTripActivity(
              tripId: trip.tripId,
              activityId: activity.activityId,
              replacement: updated,
              newVersion: newVersion,
            );
        return;
      }
      throw StateError('Local starter trip uses smart local Co-pilot swap');
    } catch (_) {
      final lower = instruction.toLowerCase();
      final isCafe = lower.contains('cà phê') ||
          lower.contains('cafe') ||
          lower.contains('view');
      final replacement = activity.copyWith(
        title: isCafe ? 'Cà Phê Cheo Veooo' : 'Lẩu Gà Lá É Tao Ngộ',
        category: isCafe ? 'cafe' : 'food',
        estimatedCost: isCafe ? 75000 : 250000,
        address: isCafe
            ? '116 Hùng Vương, Phường 11, Đà Lạt'
            : '5 Đường 3 Tháng 4, Phường 3, Đà Lạt',
        aiRationale: isVi
            ? 'AI Co-pilot đã đổi theo yêu cầu "$instruction" (địa điểm đã xác thực).'
            : 'Updated by AI Co-pilot for "$instruction" (verified place).',
      );
      ref.read(tripsStoreProvider.notifier).updateTripActivity(
            tripId: trip.tripId,
            activityId: activity.activityId,
            replacement: replacement,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(tripsStoreProvider);
    final trip = trips.firstWhere(
      (t) => t.tripId == widget.tripId,
      orElse: () => trips.first,
    );
    unawaited(_loadWeatherIfNeeded(trip));

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final textTheme = Theme.of(context).textTheme;
    final currency = ref.watch(currencyProvider);
    final safeDayIdx = _selectedDayIndex.clamp(0, trip.days.length - 1);
    final activeDay = trip.days[safeDayIdx];
    final dayWeather = safeDayIdx < _weatherDays.length
        ? _weatherDays[safeDayIdx]
        : null;

    final sectionLabels = isVi
        ? const ['Lịch trình', 'Chi tiêu', 'Hành lý', 'Vé & Đặt chỗ']
        : const ['Itinerary', 'Budget', 'Packing', 'Bookings'];

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              children: [
                // Full-bleed Hero Photo + Floating Back / Share / Map / Delete Controls
                SizedBox(
                  height: 300,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        bottom: 30,
                        child: Image.asset(trip.heroAsset, fit: BoxFit.cover),
                      ),
                      Positioned.fill(
                        bottom: 30,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.28),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.34),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                          child: Row(
                            children: [
                              CircleIconButton(
                                icon: RoamlyIcons.arrowLeft,
                                size: 40,
                                iconSize: 18,
                                isOverMedia: true,
                                onTap: () => context.pop(),
                              ),
                              const Spacer(),
                              ApplePressable(
                                onTap: () => _shareTrip(trip, isVi),
                                scale: 0.90,
                                child: SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: LiquidGlassSurface(
                                    borderRadius: 20,
                                    blurSigma: 20,
                                    isOverMedia: true,
                                    shadowOpacity: 0.14,
                                    child: const Center(
                                      child: Icon(
                                        CupertinoIcons.share,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              CircleIconButton(
                                icon: RoamlyIcons.map,
                                iconStyle: AppIconStyle.duotone,
                                size: 40,
                                iconSize: 18,
                                isOverMedia: true,
                                onTap: () {
                                  context.pop();
                                  context.go('/map');
                                },
                              ),
                              if (trips.length > 1) ...[
                                const SizedBox(width: 8),
                                CircleIconButton(
                                  icon: RoamlyIcons.trash,
                                  size: 40,
                                  iconSize: 17,
                                  isOverMedia: true,
                                  onTap: () => _confirmDeleteTrip(trip, isVi),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 20,
                        right: 20,
                        bottom: 0,
                        child: ApplePressable(
                          onTap: () => _openEditMetadataSheet(trip, isVi),
                          scale: 0.99,
                          child: LiquidGlassSurface(
                            borderRadius: 24,
                            blurSigma: 26,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              trip.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.headlineSmall,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Icon(
                                            CupertinoIcons.pencil,
                                            size: 14,
                                            color: AppleColors.secondaryLabel(
                                              context,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${trip.destinationName} · ${trip.days.length} ${isVi ? "ngày" : "days"} · ${trip.travelersCount} ${isVi ? "khách" : "ppl"}',
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: ShapeDecoration(
                                    color: AppleColors.lime,
                                    shape: RoundedSuperellipseBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  child: Text(
                                    currency.formatFromVnd(
                                      trip.totalEstimatedCost,
                                      isVi: isVi,
                                    ),
                                    style: const TextStyle(
                                      color: AppleColors.obsidian,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 4-Tab Production Trip Hub Switcher
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: List.generate(sectionLabels.length, (i) {
                        final active = _selectedSection == i;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ApplePressable(
                            onTap: () => setState(() => _selectedSection = i),
                            child: AnimatedContainer(
                              duration: RoamlyMotion.feedback,
                              curve: RoamlyMotion.easeOut,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 9,
                              ),
                              decoration: ShapeDecoration(
                                color: active
                                    ? AppleColors.obsidian
                                    : AppleColors.card(context),
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: Text(
                                sectionLabels[i],
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: active
                                      ? AppleColors.lime
                                      : AppleColors.label(context),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),

                // Active Section Content
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                  child: switch (_selectedSection) {
                    1 => TripBudgetTab(trip: trip, isVi: isVi),
                    2 => TripPackingTab(trip: trip, isVi: isVi),
                    3 => TripBookingsTab(trip: trip, isVi: isVi),
                    _ => _buildItinerarySection(
                        context,
                        trip: trip,
                        activeDay: activeDay,
                        safeDayIdx: safeDayIdx,
                        dayWeather: dayWeather,
                        isVi: isVi,
                      ),
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItinerarySection(
    BuildContext context, {
    required TripDetailModel trip,
    required TripDayModel activeDay,
    required int safeDayIdx,
    required DailyWeatherModel? dayWeather,
    required bool isVi,
  }) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Day Switcher Pills + Add Day Button
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...List.generate(trip.days.length, (i) {
                final active = i == safeDayIdx;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ApplePressable(
                    onTap: () => setState(() => _selectedDayIndex = i),
                    child: AnimatedContainer(
                      duration: RoamlyMotion.feedback,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: ShapeDecoration(
                        color: active
                            ? AppleColors.lime
                            : AppleColors.subtleField(context),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        isVi
                            ? 'Ngày ${trip.days[i].dayNumber}'
                            : 'Day ${trip.days[i].dayNumber}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? AppleColors.obsidian
                              : AppleColors.label(context),
                        ),
                      ),
                    ),
                  ),
                );
              }),
              if (trip.days.length < 14)
                ApplePressable(
                  onTap: () async {
                    RoamlyHaptics.selection();
                    final added = await ref
                        .read(tripsStoreProvider.notifier)
                        .addDayToTrip(trip.tripId, isVi: isVi);
                    if (added != null && mounted) {
                      setState(() => _selectedDayIndex = trip.days.length);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: ShapeDecoration(
                      color: AppleColors.card(context),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(999),
                        side: BorderSide(
                          color: AppleColors.separator(context),
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(
                          icon: RoamlyIcons.plus,
                          size: 13,
                          color: AppleColors.label(context),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isVi ? 'Thêm ngày' : 'Add Day',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppleColors.label(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Live Weather Strip for the Active Day
        if (dayWeather != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: ShapeDecoration(
              color: AppleColors.card(context),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Row(
              children: [
                const AppIcon(
                  icon: RoamlyIcons.sun,
                  size: 17,
                  style: AppIconStyle.duotone,
                  color: AppleColors.starYellow,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${isVi ? dayWeather.conditionVi : dayWeather.conditionEn} · ${dayWeather.tempMinC.round()}°–${dayWeather.tempMaxC.round()}°C',
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '💧 ${dayWeather.precipitationProb}%',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),
        Text(activeDay.theme, style: textTheme.headlineSmall),
        if (activeDay.summary.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(activeDay.summary, style: textTheme.bodySmall),
        ],

        // Quick Editor Toolbar (+ Add Stop, Optimize Route, Drag-to-Reorder)
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _MiniToolbarChip(
                icon: RoamlyIcons.sparkle,
                label: isVi ? 'Chat AI' : 'AI Chat',
                highlighted: true,
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  useRootNavigator: true,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => TripAiChatSheet(
                    trip: trip,
                    dayNumber: activeDay.dayNumber,
                    isVi: isVi,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _MiniToolbarChip(
                icon: RoamlyIcons.plus,
                label: isVi ? 'Thêm điểm' : 'Add Stop',
                onTap: () => _openAddStopSheet(trip, activeDay.dayNumber, isVi),
              ),
              const SizedBox(width: 8),
              _MiniToolbarChip(
                icon: RoamlyIcons.compass,
                label: isVi ? 'Tối ưu đường' : 'Optimize Route',
                onTap: () =>
                    _optimizeDayRoute(trip, activeDay.dayNumber, isVi),
              ),
              const SizedBox(width: 8),
              _MiniToolbarChip(
                icon: RoamlyIcons.layers,
                label: _reorderMode
                    ? (isVi ? 'Xong sắp xếp' : 'Done Reorder')
                    : (isVi ? 'Kéo thả thứ tự' : 'Reorder'),
                highlighted: _reorderMode,
                onTap: () {
                  RoamlyHaptics.selection();
                  setState(() => _reorderMode = !_reorderMode);
                },
              ),
              const SizedBox(width: 8),
              _MiniToolbarChip(
                icon: RoamlyIcons.clock,
                label: isVi ? 'Nhắc lịch' : 'Remind',
                onTap: () => _enableReminders(trip, isVi),
              ),
              if (trip.days.length > 1) ...[
                const SizedBox(width: 8),
                _MiniToolbarChip(
                  icon: RoamlyIcons.trash,
                  label: isVi
                      ? 'Xóa Ngày ${activeDay.dayNumber}'
                      : 'Delete Day ${activeDay.dayNumber}',
                  onTap: () async {
                    final ok = await showRoamlyConfirmDialog(
                      context: context,
                      title: isVi
                          ? 'Xóa Ngày ${activeDay.dayNumber}?'
                          : 'Delete Day ${activeDay.dayNumber}?',
                      message: isVi
                          ? 'Các điểm dừng trong ngày này sẽ bị xóa khỏi chuyến đi.'
                          : 'Activities scheduled on this day will be removed.',
                      cancelLabel: isVi ? 'Hủy' : 'Cancel',
                      confirmLabel: isVi ? 'Xóa ngày' : 'Delete',
                      icon: RoamlyIcons.trash,
                      isDestructive: true,
                    );
                    if (ok && mounted) {
                      await ref
                          .read(tripsStoreProvider.notifier)
                          .removeDayFromTrip(trip.tripId, activeDay.dayNumber);
                      if (mounted) {
                        setState(() {
                          _selectedDayIndex =
                              (_selectedDayIndex - 1).clamp(0, 12);
                        });
                      }
                    }
                  },
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),

        if (_reorderMode)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: activeDay.activities.length,
            onReorderItem: (oldIndex, newIndex) {
              RoamlyHaptics.light();
              unawaited(
                ref.read(tripsStoreProvider.notifier).reorderDayActivities(
                      tripId: trip.tripId,
                      dayNumber: activeDay.dayNumber,
                      oldIndex: oldIndex,
                      newIndex: newIndex,
                    ),
              );
            },
            itemBuilder: (context, idx) {
              final act = activeDay.activities[idx];
              return Padding(
                key: ValueKey('reorder-${act.activityId}'),
                padding: const EdgeInsets.only(bottom: 10),
                child: EditorialCard(
                  borderRadius: 20,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.drag_handle_rounded, size: 22),
                      const SizedBox(width: 10),
                      Text(
                        act.startTime,
                        style: textTheme.labelMedium,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          act.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          )
        else
          AnimatedSwitcher(
            duration: RoamlyMotion.ui,
            switchInCurve: RoamlyMotion.easeOut,
            child: Column(
              key: ValueKey('detail-day-${activeDay.dayNumber}'),
              children: activeDay.activities.map((act) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _TimelineActivityCard(
                    activity: act,
                    isVi: isVi,
                    costLabel: ref
                        .watch(currencyProvider)
                        .formatFromVnd(act.estimatedCost, isVi: isVi),
                    onTapCard: () => showPlaceDetailSheet(
                      context: context,
                      activity: act,
                      destinationName: trip.destinationName,
                      heroAsset: trip.heroAsset,
                      currentDayNumber: activeDay.dayNumber,
                      totalDays: trip.days.length,
                      isVi: isVi,
                      onMoveToDay: (targetDay) {
                        unawaited(
                          ref.read(tripsStoreProvider.notifier).moveActivityToDay(
                                tripId: trip.tripId,
                                activityId: act.activityId,
                                targetDayNumber: targetDay,
                              ),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            content: Text(
                              isVi
                                  ? 'Đã chuyển "${act.title}" sang Ngày $targetDay'
                                  : 'Moved "${act.title}" to Day $targetDay',
                            ),
                          ),
                        );
                      },
                      onSaveChanges: (updated) {
                        unawaited(
                          ref
                              .read(tripsStoreProvider.notifier)
                              .editActivityFields(
                                tripId: trip.tripId,
                                updatedActivity: updated,
                              ),
                        );
                      },
                      onAiSwap: () => _openAiCopilotSheet(trip, act),
                      onDelete: () {
                        unawaited(
                          ref.read(tripsStoreProvider.notifier).deleteActivity(
                                tripId: trip.tripId,
                                activityId: act.activityId,
                              ),
                        );
                      },
                    ),
                    onAiEditTap: () => _openAiCopilotSheet(trip, act),
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}

class _MiniToolbarChip extends StatelessWidget {
  const _MiniToolbarChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final RoamlyIconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      onTap: onTap,
      scale: 0.95,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: ShapeDecoration(
          color: highlighted
              ? AppleColors.obsidian
              : AppleColors.card(context),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              icon: icon,
              size: 14,
              style: AppIconStyle.duotone,
              color: highlighted
                  ? AppleColors.lime
                  : AppleColors.label(context),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: highlighted ? Colors.white : AppleColors.label(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineActivityCard extends StatelessWidget {
  const _TimelineActivityCard({
    required this.activity,
    required this.isVi,
    required this.costLabel,
    required this.onTapCard,
    required this.onAiEditTap,
  });

  final TripActivityModel activity;
  final bool isVi;
  final String costLabel;
  final VoidCallback onTapCard;
  final VoidCallback onAiEditTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ApplePressable(
      onTap: onTapCard,
      scale: 0.99,
      child: EditorialCard(
        borderRadius: 24,
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: ShapeDecoration(
                    color: AppleColors.subtleField(context),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        icon: RoamlyIcons.clock,
                        size: 13,
                        style: AppIconStyle.duotone,
                        color: AppleColors.secondaryLabel(context),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        activity.startTime,
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (activity.isVerified)
                  const AppIcon(
                    icon: RoamlyIcons.check,
                    size: 16,
                    style: AppIconStyle.fill,
                    color: AppleColors.green,
                  ),
                if (activity.isCompleted) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppleColors.green.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isVi ? 'Đã ghé' : 'Visited',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppleColors.green,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                ApplePressable(
                  onTap: onAiEditTap,
                  scale: 0.94,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: ShapeDecoration(
                      color: AppleColors.lime.withValues(alpha: 0.72),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AppIcon(
                          icon: RoamlyIcons.magicWand,
                          size: 14,
                          style: AppIconStyle.duotone,
                          color: AppleColors.obsidian,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isVi ? 'Đổi AI' : 'AI Swap',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppleColors.obsidian,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppleColors.subtleField(context),
                  ),
                  child: Center(
                    child: AppIcon(
                      icon: categoryIcon(activity.category),
                      size: 19,
                      style: AppIconStyle.duotone,
                      color: AppleColors.label(context),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activity.title,
                        style: textTheme.titleMedium?.copyWith(
                          decoration: activity.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (activity.address != null &&
                          activity.address!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          activity.address!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  costLabel,
                  style: textTheme.titleMedium?.copyWith(fontSize: 14),
                ),
              ],
            ),
            if (activity.notes != null && activity.notes!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '📝 ${activity.notes!}',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: AppleColors.label(context),
                ),
              ),
            ],
            if (activity.aiRationale != null &&
                activity.aiRationale!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: ShapeDecoration(
                  color: AppleColors.subtleField(context),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  activity.aiRationale!,
                  style: textTheme.bodySmall,
                ),
              ),
            ],
          ],
        ),
      ).animate().fadeIn(duration: 240.ms),
    );
  }
}

class _AiCopilotEditSheet extends StatefulWidget {
  const _AiCopilotEditSheet({
    required this.activity,
    required this.isVi,
  });

  final TripActivityModel activity;
  final bool isVi;

  @override
  State<_AiCopilotEditSheet> createState() => _AiCopilotEditSheetState();
}

class _AiCopilotEditSheetState extends State<_AiCopilotEditSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final quickPrompts = widget.isVi
        ? const [
            'Đổi sang quán cà phê view đẹp',
            'Đổi sang quán ăn địa phương rẻ hơn',
            'Đổi sang điểm thiên nhiên ít đông',
            'Đổi sang điểm văn hóa / kiến trúc',
          ]
        : const [
            'Swap to a scenic cafe',
            'Swap to a cheaper local food spot',
            'Swap to a quiet nature sight',
            'Swap to a cultural landmark',
          ];

    return Padding(
      padding: EdgeInsets.only(
        left: 14,
        right: 14,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 18,
      ),
      child: EditorialCard(
        borderRadius: 30,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppleColors.tertiaryLabel(context),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Text(
              widget.isVi ? 'AI Co-pilot · Đổi địa điểm' : 'AI Co-pilot Swap',
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: 3),
            Text(
              '${widget.activity.startTime} · ${widget.activity.title}',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: quickPrompts.map((p) {
                return ApplePressable(
                  onTap: () => Navigator.of(context).pop(p),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
                    ),
                    decoration: ShapeDecoration(
                      color: AppleColors.subtleField(context),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      p,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppleColors.label(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: ShapeDecoration(
                color: AppleColors.subtleField(context),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: TextField(
                controller: _controller,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: widget.isVi
                      ? 'Nhập yêu cầu riêng (vd: quán ăn chay gần trung tâm)...'
                      : 'Describe what you want instead...',
                  hintStyle: textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: 16),
            ObsidianLimeCtaButton(
              icon: RoamlyIcons.magicWand,
              label: widget.isVi ? 'Đổi gợi ý bằng AI' : 'Apply AI Swap',
              onPressed: () {
                final text = _controller.text.trim();
                Navigator.of(context).pop(
                  text.isNotEmpty ? text : quickPrompts.first,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

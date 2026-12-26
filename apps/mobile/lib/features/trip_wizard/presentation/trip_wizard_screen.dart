import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../itinerary/domain/trip_models.dart';
import '../../itinerary/presentation/trips_provider.dart';

class _StreamedStop {
  const _StreamedStop({
    required this.time,
    required this.title,
    required this.costText,
  });

  final String time;
  final String title;
  final String costText;
}

class _StreamedDay {
  const _StreamedDay({
    required this.dayNumber,
    required this.theme,
    required this.stops,
  });

  final int dayNumber;
  final String theme;
  final List<_StreamedStop> stops;
}

/// Faithful Screen 2 aesthetic: Crisp azure mountain backdrop, frosted search pill,
/// frosted category pills, white filter card with razor-thin Lime RangeSlider,
/// Phosphor Duotone facility tiles, and Obsidian-Lime dual CTA.
class TripWizardScreen extends ConsumerStatefulWidget {
  const TripWizardScreen({super.key});

  @override
  ConsumerState<TripWizardScreen> createState() => _TripWizardScreenState();
}

class _TripWizardScreenState extends ConsumerState<TripWizardScreen> {
  final _destinationController = TextEditingController(text: 'Đà Lạt');
  String _destinationType = 'beach';
  RangeValues _budgetRange = const RangeValues(2.0, 7.5);
  int _days = 3;
  DateTime _startDate = DateTime.now().add(const Duration(days: 3));
  int _travelers = 2;
  String _pace = 'balanced';
  final Set<String> _selectedFacilities = {'food', 'cafe', 'nature'};
  bool _autoDownloadOffline = true;
  bool _generating = false;
  String? _lastGeneratedTripId;
  final List<_StreamedDay> _streamedDays = [];

  Future<void> _pickDateRange() async {
    RoamlyHaptics.selection();
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      useRootNavigator: true,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(
        start: _startDate,
        end: _startDate.add(Duration(days: (_days - 1).clamp(1, 13))),
      ),
    );
    if (picked != null && mounted) {
      final span = (picked.duration.inDays + 1).clamp(1, 14);
      setState(() {
        _startDate = picked.start;
        _days = span;
      });
    }
  }

  String _formatDateShort(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  void _openQuickDestinationPicker(bool isVi) {
    RoamlyHaptics.selection();
    const destinations = [
      ('Đà Lạt', 'Cao nguyên · Săn mây', 'mountain'),
      ('Phú Quốc', 'Biển đảo · Hoàng hôn', 'beach'),
      ('Đà Nẵng', 'Biển · Thành phố đáng sống', 'beach'),
      ('Hội An', 'Phố cổ · Di sản đèn lồng', 'luxury'),
      ('Hà Nội', 'Ẩm thực · 36 phố phường', 'luxury'),
      ('TP. Hồ Chí Minh', 'Sôi động · Ẩm thực đêm', 'luxury'),
      ('Sa Pa', 'Núi rừng · Fansipan', 'mountain'),
      ('Nha Trang', 'Vịnh biển · Đảo san hô', 'beach'),
      ('Huế', 'Cố đô · Kinh thành', 'luxury'),
      ('Ninh Bình', 'Tràng An · Hang Múa', 'mountain'),
    ];
    final searchCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = AppleColors.isDark(ctx);
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = destinations.where((d) {
            if (q.isEmpty) return true;
            return d.$1.toLowerCase().contains(q) ||
                d.$2.toLowerCase().contains(q);
          }).toList();

          return Container(
            margin: EdgeInsets.only(
              top: MediaQuery.paddingOf(ctx).top + 72,
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF13151B) : Colors.white,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.9),
                  width: 0.9,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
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
                    Row(
                      children: [
                        Text(
                          isVi ? 'Chọn điểm đến' : 'Choose Destination',
                          style: Theme.of(ctx).textTheme.headlineSmall,
                        ),
                        const Spacer(),
                        ApplePressable(
                          onTap: () => Navigator.of(ctx).pop(),
                          scale: 0.90,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppleColors.subtleField(ctx),
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppleColors.label(ctx),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: ShapeDecoration(
                        color: AppleColors.subtleField(ctx),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Row(
                        children: [
                          AppIcon(
                            icon: RoamlyIcons.search,
                            size: 16,
                            style: AppIconStyle.regular,
                            color: AppleColors.secondaryLabel(ctx),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: searchCtrl,
                              onChanged: (_) => setSheetState(() {}),
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: isVi
                                    ? 'Tìm thành phố (Đà Lạt, Phú Quốc...)'
                                    : 'Search city...',
                                hintStyle: Theme.of(ctx).textTheme.bodySmall,
                              ),
                            ),
                          ),
                          if (q.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                searchCtrl.clear();
                                setSheetState(() {});
                              },
                              child: Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: AppleColors.secondaryLabel(ctx),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 380),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final (city, sub, type) = filtered[i];
                          final selected = _destinationController.text
                                  .trim()
                                  .toLowerCase() ==
                              city.toLowerCase();
                          return ApplePressable(
                            onTap: () {
                              RoamlyHaptics.selection();
                              Navigator.of(ctx).pop();
                              setState(() {
                                _destinationController.text = city;
                                _destinationType = type;
                              });
                            },
                            scale: 0.985,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              decoration: ShapeDecoration(
                                color: selected
                                    ? (isDark
                                        ? AppleColors.lime
                                            .withValues(alpha: 0.12)
                                        : AppleColors.lime
                                            .withValues(alpha: 0.22))
                                    : AppleColors.subtleField(ctx),
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(18),
                                  side: BorderSide(
                                    color: selected
                                        ? (isDark
                                            ? AppleColors.lime
                                                .withValues(alpha: 0.72)
                                            : AppleColors.obsidian
                                                .withValues(alpha: 0.22))
                                        : Colors.transparent,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: selected
                                          ? AppleColors.lime
                                          : (isDark
                                              ? Colors.white
                                                  .withValues(alpha: 0.08)
                                              : Colors.white),
                                    ),
                                    child: Center(
                                      child: AppIcon(
                                        icon: type == 'beach'
                                            ? RoamlyIcons.island
                                            : (type == 'mountain'
                                                ? RoamlyIcons.mountain
                                                : RoamlyIcons.location),
                                        size: 17,
                                        style: AppIconStyle.duotone,
                                        color: selected
                                            ? AppleColors.obsidian
                                            : AppleColors.label(ctx),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          city,
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          sub,
                                          style:
                                              Theme.of(ctx).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (selected)
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isDark
                                            ? AppleColors.lime
                                            : AppleColors.obsidian,
                                      ),
                                      child: Center(
                                        child: AppIcon(
                                          icon: RoamlyIcons.check,
                                          size: 14,
                                          style: AppIconStyle.fill,
                                          color: isDark
                                              ? AppleColors.obsidian
                                              : AppleColors.lime,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _destinationController.dispose();
    super.dispose();
  }

  String _formatVnd(num amount) {
    if (amount <= 0) return 'Miễn phí';
    final str = amount.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '${buffer.toString()} ₫';
  }

  Future<void> _startLiveSseGeneration() async {
    RoamlyHaptics.medium();
    FocusScope.of(context).unfocus();
    setState(() {
      _generating = true;
      _lastGeneratedTripId = null;
      _streamedDays.clear();
    });

    final locale = ref.read(appLocaleProvider).languageCode == 'vi'
        ? 'vi-VN'
        : 'en-US';
    final client = ref.read(apiClientProvider);
    final destination = _destinationController.text.trim().isEmpty
        ? 'Đà Lạt'
        : _destinationController.text.trim();

    String? serverTripId;
    String tripTitle = '$destination · ${_days}N${(_days - 1).clamp(1, 14)}Đ';
    final List<TripDayModel> fullDays = [];

    try {
      final stream = client.streamGenerateTrip(
        idempotencyKey: 'roamly-${DateTime.now().millisecondsSinceEpoch}',
        locale: locale,
        payload: {
          'destination_name': destination,
          'destination_country_code': 'VN',
          'start_date': _startDate.toIso8601String().split('T').first,
          'days': _days,
          'budget_amount': (_budgetRange.end * 1000000).round(),
          'budget_currency': 'VND',
          'travelers_count': _travelers,
          'pace': _pace,
          'interests': _selectedFacilities.toList(),
          'locale': locale,
        },
      );

      await for (final event in stream) {
        if (!mounted) return;
        if (event.event == 'trip_started') {
          serverTripId = event.data['trip_id'] as String?;
          tripTitle = (event.data['title'] as String?) ?? tripTitle;
        } else if (event.event == 'day_ready') {
          final parsedDay = TripDayModel.fromJson(event.data);
          fullDays.add(parsedDay);

          final stops = parsedDay.activities
              .map(
                (a) => _StreamedStop(
                  time: a.startTime,
                  title: a.title,
                  costText: _formatVnd(a.estimatedCost),
                ),
              )
              .toList();

          RoamlyHaptics.light();
          setState(() {
            _streamedDays.add(
              _StreamedDay(
                dayNumber: parsedDay.dayNumber,
                theme: parsedDay.theme,
                stops: stops,
              ),
            );
          });
        }
      }

      if (serverTripId != null && fullDays.isNotEmpty && mounted) {
        final detail = TripDetailModel(
          tripId: serverTripId,
          title: tripTitle,
          destinationName: destination,
          currency: 'VND',
          startDate: _startDate,
          endDate: _startDate.add(Duration(days: (_days - 1).clamp(0, 13))),
          travelersCount: _travelers,
          budgetAmount: _budgetRange.end * 1000000,
          days: fullDays,
          isPersistedOnServer: true,
        );
        ref.read(tripsStoreProvider.notifier).upsertTrip(detail);
        if (_autoDownloadOffline) {
          final packs = ref.read(offlinePacksProvider).packs;
          final match = packs.where(
            (p) => destination.toLowerCase().contains(
                  p.cityName.toLowerCase().split(' ').first,
                ),
          );
          if (match.isNotEmpty && !match.first.isDownloaded) {
            unawaited(
              ref.read(offlinePacksProvider.notifier).downloadPack(match.first),
            );
          }
        }
        setState(() => _lastGeneratedTripId = serverTripId);
      }
    } catch (_) {
      final fallbackId = 'local-${DateTime.now().millisecondsSinceEpoch}';
      for (var day = 1; day <= _days; day++) {
        await Future<void>.delayed(const Duration(milliseconds: 280));
        if (!mounted) return;
        RoamlyHaptics.light();
        final dayModel = TripDayModel(
          dayNumber: day,
          theme: 'Ngày $day · $destination',
          summary: 'Lịch trình gợi ý offline.',
          activities: [
            TripActivityModel(
              activityId: '$fallbackId-d$day-1',
              title: 'Bánh Căn Lệ',
              category: 'food',
              startTime: '08:30',
              durationMins: 60,
              estimatedCost: 70000,
              latitude: 11.9438,
              longitude: 108.4426,
            ),
            TripActivityModel(
              activityId: '$fallbackId-d$day-2',
              title: 'Hồ Xuân Hương',
              category: 'nature',
              startTime: '10:30',
              durationMins: 90,
              estimatedCost: 0,
              latitude: 11.9404,
              longitude: 108.4449,
            ),
            TripActivityModel(
              activityId: '$fallbackId-d$day-3',
              title: 'Tiệm Cà Phê Túi Mơ To',
              category: 'cafe',
              startTime: '15:00',
              durationMins: 90,
              estimatedCost: 85000,
              latitude: 11.9646,
              longitude: 108.4773,
            ),
          ],
        );
        fullDays.add(dayModel);
        setState(() {
          _streamedDays.add(
            _StreamedDay(
              dayNumber: day,
              theme: dayModel.theme,
              stops: const [
                _StreamedStop(
                  time: '08:30',
                  title: 'Bánh Căn Lệ',
                  costText: '70.000 ₫',
                ),
                _StreamedStop(
                  time: '10:30',
                  title: 'Hồ Xuân Hương',
                  costText: 'Miễn phí',
                ),
                _StreamedStop(
                  time: '15:00',
                  title: 'Tiệm Cà Phê Túi Mơ To',
                  costText: '85.000 ₫',
                ),
              ],
            ),
          );
        });
      }
      if (mounted && fullDays.isNotEmpty) {
        ref.read(tripsStoreProvider.notifier).upsertTrip(
              TripDetailModel(
                tripId: fallbackId,
                title: tripTitle,
                destinationName: destination,
                currency: 'VND',
                days: fullDays,
                isPersistedOnServer: false,
              ),
            );
        setState(() => _lastGeneratedTripId = fallbackId);
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isDark = AppleColors.isDark(context);
    final textTheme = Theme.of(context).textTheme;

    final categoryPills = [
      ('beach', isVi ? 'Biển đảo' : 'Beach', RoamlyIcons.island),
      ('mountain', isVi ? 'Núi rừng' : 'Mountain', RoamlyIcons.mountain),
      ('luxury', isVi ? 'Nghỉ dưỡng' : 'Luxury', RoamlyIcons.crown),
    ];

    final interestTiles = [
      ('food', l10n.interestFood, RoamlyIcons.food),
      ('cafe', l10n.interestCafe, RoamlyIcons.cafe),
      ('nature', l10n.interestNature, RoamlyIcons.mountain),
      ('culture', l10n.interestCulture, RoamlyIcons.camera),
      ('stay', isVi ? 'Khách sạn' : 'Resort', RoamlyIcons.bed),
    ];

    return Scaffold(
      body: Stack(
        children: [
          const AtmosphericHeaderBackdrop(),
          SafeArea(
            bottom: false,
            child: ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 118),
              children: [
                // Top Bar with frosted circular buttons
                Row(
                  children: [
                    CircleIconButton(
                      icon: RoamlyIcons.sparkle,
                      iconStyle: AppIconStyle.duotone,
                      size: 40,
                      iconSize: 19,
                      onTap: () {
                        RoamlyHaptics.medium();
                        const cities = [
                          'Đà Lạt',
                          'Phú Quốc',
                          'Hội An',
                          'Đà Nẵng',
                          'Sa Pa',
                          'Ninh Bình',
                          'Nha Trang',
                          'Huế',
                        ];
                        final current = _destinationController.text.trim();
                        final idx = cities.indexOf(current);
                        final nextCity = cities[(idx + 1) % cities.length];
                        setState(() => _destinationController.text = nextCity);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(milliseconds: 1400),
                            content: Text(
                              isVi
                                  ? 'AI gợi ý điểm đến: $nextCity ✨'
                                  : 'AI Surprise Pick: $nextCity ✨',
                            ),
                          ),
                        );
                      },
                    ),
                    const Spacer(),
                    CircleIconButton(
                      icon: RoamlyIcons.filter,
                      size: 40,
                      iconSize: 18,
                      onTap: () => _openQuickDestinationPicker(isVi),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  isVi ? 'Tìm & Tạo Lịch Trình' : 'Search Destinations',
                  style: textTheme.headlineMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  isVi
                      ? 'AI ghép cụm địa điểm thật theo gu của bạn'
                      : 'Find your perfect getaway',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 16),

                // Frosted Translucent Search Pill (azure peaks shine subtly behind!)
                LiquidGlassSurface(
                  borderRadius: 999,
                  blurSigma: 20,
                  padding: const EdgeInsets.fromLTRB(16, 4, 5, 4),
                  child: Row(
                    children: [
                      AppIcon(
                        icon: RoamlyIcons.search,
                        size: 18,
                        style: AppIconStyle.regular,
                        color: AppleColors.secondaryLabel(context),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _destinationController,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            hintText: l10n.wizardDestinationHint,
                            hintStyle: textTheme.bodySmall,
                          ),
                        ),
                      ),
                      CircleIconButton(
                        icon: RoamlyIcons.location,
                        size: 36,
                        iconSize: 17,
                        useGlass: false,
                        backgroundColor: Colors.white.withValues(
                          alpha: isDark ? 0.10 : 0.92,
                        ),
                        onTap: () => _openQuickDestinationPicker(isVi),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Frosted Category Pills (Beach / Mountain / Luxury)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: categoryPills.map((c) {
                      final (key, label, icon) = c;
                      return Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: TravelCategoryPill(
                          label: label,
                          icon: icon,
                          selected: _destinationType == key,
                          onTap: () {
                            setState(() {
                              _destinationType = key;
                              if (key == 'beach') {
                                _destinationController.text = 'Phú Quốc';
                              } else if (key == 'mountain') {
                                _destinationController.text = 'Đà Lạt';
                              } else {
                                _destinationController.text = 'Đà Nẵng';
                              }
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 14),

                // Crisp White Filter Card (clean continuous Lime RangeSlider + wider non-truncating tiles)
                EditorialCard(
                  borderRadius: 28,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            isVi ? 'Ngân sách dự kiến' : 'Price Range',
                            style: textTheme.titleMedium,
                          ),
                          const Spacer(),
                          Text(
                            '${_budgetRange.start.toStringAsFixed(1)}tr – ${_budgetRange.end.toStringAsFixed(1)}tr ₫',
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: AppleColors.lime,
                          inactiveTrackColor: AppleColors.fill(context),
                          thumbColor: Colors.white,
                          overlayColor: AppleColors.lime.withValues(alpha: 0.2),
                          trackHeight: 4,
                          rangeTickMarkShape:
                              const RoundRangeSliderTickMarkShape(
                            tickMarkRadius: 0,
                          ),
                          rangeThumbShape: const RoundRangeSliderThumbShape(
                            enabledThumbRadius: 9,
                            elevation: 2,
                          ),
                        ),
                        child: RangeSlider(
                          values: _budgetRange,
                          min: 1.0,
                          max: 15.0,
                          divisions: 28,
                          onChanged: (values) {
                            RoamlyHaptics.selection();
                            setState(() => _budgetRange = values);
                          },
                        ),
                      ),
                      Row(
                        children: [
                          Text('1tr ₫', style: textTheme.labelSmall),
                          const Spacer(),
                          Text('15tr+ ₫', style: textTheme.labelSmall),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Real Date Range Picker + Travelers Stepper
                      Row(
                        children: [
                          Expanded(
                            child: ApplePressable(
                              onTap: _pickDateRange,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: ShapeDecoration(
                                  color: AppleColors.subtleField(context),
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    AppIcon(
                                      icon: RoamlyIcons.calendar,
                                      size: 17,
                                      style: AppIconStyle.duotone,
                                      color: AppleColors.label(context),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isVi
                                                ? 'Ngày đi – về'
                                                : 'Travel Dates',
                                            style: textTheme.labelSmall,
                                          ),
                                          Text(
                                            '${_formatDateShort(_startDate)} → ${_formatDateShort(_startDate.add(Duration(days: (_days - 1).clamp(0, 13))))}',
                                            style: textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: ShapeDecoration(
                              color: AppleColors.subtleField(context),
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ApplePressable(
                                  onTap: () {
                                    if (_travelers > 1) {
                                      setState(() => _travelers--);
                                    }
                                  },
                                  child: const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: Icon(Icons.remove, size: 16),
                                  ),
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  child: Column(
                                    children: [
                                      Text(
                                        isVi ? 'Khách' : 'Guests',
                                        style: textTheme.labelSmall,
                                      ),
                                      Text(
                                        '$_travelers',
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ApplePressable(
                                  onTap: () {
                                    if (_travelers < 12) {
                                      setState(() => _travelers++);
                                    }
                                  },
                                  child: const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: Icon(Icons.add, size: 16),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Duration + Pace Pills
                      Row(
                        children: [
                          Text(l10n.wizardDaysLabel,
                              style: textTheme.titleMedium),
                          const Spacer(),
                          ApplePressable(
                            onTap: () {
                              const paces = ['relaxed', 'balanced', 'packed'];
                              final next = paces[
                                  (paces.indexOf(_pace) + 1) % paces.length];
                              setState(() => _pace = next);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: ShapeDecoration(
                                color: AppleColors.subtleField(context),
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: Text(
                                switch (_pace) {
                                  'relaxed' =>
                                    isVi ? 'Nhịp: Thong thả' : 'Pace: Relaxed',
                                  'packed' =>
                                    isVi ? 'Nhịp: Dày đặc' : 'Pace: Packed',
                                  _ => isVi ? 'Nhịp: Cân bằng' : 'Pace: Balanced',
                                },
                                style: textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [2, 3, 4, 5].map((d) {
                          final active = _days == d;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ApplePressable(
                              onTap: () => setState(() => _days = d),
                              child: AnimatedContainer(
                                duration: RoamlyMotion.fast,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                  vertical: 8,
                                ),
                                decoration: ShapeDecoration(
                                  color: active
                                      ? (isDark
                                          ? AppleColors.lime
                                          : AppleColors.obsidian)
                                      : AppleColors.subtleField(context),
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: Text(
                                  isVi ? '$d ngày' : '$d days',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: active
                                        ? (isDark
                                            ? AppleColors.obsidian
                                            : Colors.white)
                                        : AppleColors.label(context),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 14),

                      // Phosphor Duotone Facilities/Style Tiles (78px width prevents Vietnamese truncation)
                      Text(
                        l10n.wizardInterestsLabel,
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: interestTiles.map((tile) {
                            final (key, label, icon) = tile;
                            final active = _selectedFacilities.contains(key);
                            return Padding(
                              padding: const EdgeInsets.only(right: 9),
                              child: ApplePressable(
                                onTap: () {
                                  setState(() {
                                    if (active &&
                                        _selectedFacilities.length > 1) {
                                      _selectedFacilities.remove(key);
                                    } else {
                                      _selectedFacilities.add(key);
                                    }
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: RoamlyMotion.fast,
                                  width: 78,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 6,
                                  ),
                                  decoration: ShapeDecoration(
                                    color: active
                                        ? AppleColors.lime.withValues(
                                            alpha: isDark ? 0.90 : 0.45,
                                          )
                                        : AppleColors.subtleField(context),
                                    shape: RoundedSuperellipseBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: BorderSide(
                                        color: active
                                            ? AppleColors.limeMuted
                                            : Colors.transparent,
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppIcon(
                                        icon: icon,
                                        size: 20,
                                        style: AppIconStyle.duotone,
                                        color: active && isDark
                                            ? AppleColors.obsidian
                                            : AppleColors.label(context),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: active && isDark
                                              ? AppleColors.obsidian
                                              : AppleColors.label(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                      const SizedBox(height: 12),
                      const AppleHairlineDivider(indent: 0),
                      const SizedBox(height: 6),

                      Row(
                        children: [
                          AppIcon(
                            icon: RoamlyIcons.download,
                            size: 18,
                            style: AppIconStyle.duotone,
                            color: AppleColors.label(context),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isVi
                                  ? 'Tự động lưu bản đồ Offline'
                                  : 'Auto-save Offline Map',
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          RoamlyModernSwitch(
                            value: _autoDownloadOffline,
                            onChanged: (v) {
                              setState(() => _autoDownloadOffline = v);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Signature Reference Screen 2 CTA
                ObsidianLimeCtaButton(
                  icon: RoamlyIcons.magicWand,
                  loading: _generating,
                  label: _generating
                      ? l10n.wizardGenerating
                      : l10n.wizardGenerateCta,
                  onPressed: _generating ? null : _startLiveSseGeneration,
                ),

                // Live SSE Streamed Itinerary Cards
                if (_lastGeneratedTripId != null && !_generating) ...[
                  const SizedBox(height: 16),
                  LimePrimaryButton(
                    icon: RoamlyIcons.magicWand,
                    label: isVi
                        ? 'Mở Chi tiết & Chỉnh sửa bằng AI →'
                        : 'Open Detail & AI Co-pilot Edit →',
                    onPressed: () =>
                        context.push('/trip/$_lastGeneratedTripId'),
                  ),
                ],
                if (_streamedDays.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  ..._streamedDays.map((day) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: EditorialCard(
                        borderRadius: 24,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: ShapeDecoration(
                                    color: AppleColors.lime,
                                    shape: RoundedSuperellipseBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  child: Text(
                                    isVi
                                        ? 'Ngày ${day.dayNumber}'
                                        : 'Day ${day.dayNumber}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppleColors.obsidian,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    day.theme,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleMedium,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ...day.stops.map(
                              (stop) => Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                decoration: ShapeDecoration(
                                  color: AppleColors.subtleField(context),
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    AppIcon(
                                      icon: RoamlyIcons.clock,
                                      size: 16,
                                      style: AppIconStyle.duotone,
                                      color: AppleColors.secondaryLabel(context),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      stop.time,
                                      style: textTheme.labelMedium,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        stop.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      stop.costText,
                                      style: textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                          .animate()
                          .fadeIn(duration: 320.ms)
                          .slideY(
                            begin: 0.08,
                            end: 0,
                            curve: RoamlyMotion.appleSpring,
                          ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

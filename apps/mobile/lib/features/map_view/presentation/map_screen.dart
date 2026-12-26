import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../../core/services/production_services.dart';
import '../../../l10n/app_localizations.dart';
import '../../itinerary/domain/trip_models.dart';
import '../../itinerary/presentation/place_detail_sheet.dart';
import '../../itinerary/presentation/trips_provider.dart';
import '../data/apple_map_styles.dart';
import '../data/route_service.dart';

enum _RoamlyCustomMapTheme {
  appleDay(
    labelVi: 'Sáng Apple Maps',
    labelEn: 'Apple Day',
    isDark: false,
  ),
  appleNight(
    labelVi: 'Đêm Obsidian',
    labelEn: 'Obsidian Night',
    isDark: true,
  );

  const _RoamlyCustomMapTheme({
    required this.labelVi,
    required this.labelEn,
    required this.isDark,
  });

  final String labelVi;
  final String labelEn;
  final bool isDark;

  String get styleJson =>
      isDark ? AppleMapStyles.appleNightJson : AppleMapStyles.appleDayJson;
}

/// Custom 2D Editorial Map built with handcrafted Apple Maps Day/Night vector styles,
/// real OSRM driving road geometry + ETA, always-visible `@3x` numbered pins,
/// live-anchored Liquid Glass callout pill, and Emil Kowalski motion discipline.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen>
    with SingleTickerProviderStateMixin {
  MapLibreMapController? _mapController;

  int _selectedTripIndex = 0;
  int _selectedDayIndex = 0;
  int _focusedStopIndex = 0;
  int _lastStopDirection = 1;
  bool _styleLoaded = false;
  bool _initialOverviewFitted = false;
  bool? _lastAppIsDark;
  bool? _lastOffline;
  _RoamlyCustomMapTheme _mapTheme = _RoamlyCustomMapTheme.appleDay;

  String _resolvedStyleJson({required bool isOffline}) {
    if (isOffline) {
      return _mapTheme.isDark
          ? AppleMapStyles.offlineNightJson
          : AppleMapStyles.offlineDayJson;
    }
    return _mapTheme.styleJson;
  }

  DrivingRouteResult? _activeRoute;
  String? _activeRouteKey;
  bool _pendingFocusAfterStyleLoad = false;

  final Set<String> _registeredPinImages = {};
  final Map<String, int> _symbolIdToStopIndex = {};

  Future<void> _centerOnUserGps(bool isVi) async {
    RoamlyHaptics.light();
    final ctrl = _mapController;
    if (ctrl == null || !_styleLoaded) return;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(
                isVi
                    ? 'Hãy cấp quyền vị trí để xem vị trí hiện tại của bạn.'
                    : 'Allow location permission to center on your current position.',
              ),
            ),
          );
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      await ctrl.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(pos.latitude, pos.longitude),
            zoom: 14.5,
          ),
        ),
        duration: const Duration(milliseconds: 520),
      );
    } catch (_) {
      // Fallback: refit day route cleanly if Simulator has no GPS set
      final stops = _currentDay(
        _currentTrip(ref.read(tripsStoreProvider)),
      ).activities;
      unawaited(_fitDayRoute(stops));
    }
  }

  /// Live screen projection of the focused stop in logical pixels (for anchored callout pill).
  Offset? _focusedStopScreenPos;
  bool _projecting = false;

  /// One-shot GPU-only arrival ripple triggered on stop focus (zero idle loop; respects reduceMotion).
  late final AnimationController _beaconController;

  bool get _isHeadlessWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();
    _beaconController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _beaconController.dispose();
    super.dispose();
  }

  void _triggerStopRipple() {
    if (!mounted || RoamlyMotion.reduceMotion(context)) return;
    _beaconController.forward(from: 0.0);
  }

  TripDetailModel _currentTrip(List<TripDetailModel> trips) {
    final safeIdx = _selectedTripIndex.clamp(0, trips.length - 1);
    return trips[safeIdx];
  }

  TripDayModel _currentDay(TripDetailModel trip) {
    final safeIdx = _selectedDayIndex.clamp(0, trip.days.length - 1);
    return trip.days[safeIdx];
  }

  /// Renders a razor-sharp `@3x` numbered map marker (`1`, `2`, `3`) to PNG bytes.
  Future<Uint8List> _renderNumberedMarkerPng({
    required int number,
    required bool focused,
    required bool isDarkMap,
  }) async {
    const double scale = 3.0;
    final double size = focused ? 38.0 : 30.0;
    final int px = (size * scale).round();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale);

    final center = Offset(size / 2, size / 2);
    final radius = focused ? 14.5 : 11.2;

    // Soft ambient elevation shadow
    canvas.drawCircle(
      Offset(center.dx, center.dy + 2.0),
      radius,
      Paint()
        ..color = Colors.black.withValues(alpha: isDarkMap ? 0.45 : 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
    );

    if (focused) {
      // Glowing Electric Lime core + crisp Obsidian outer ring + white halo
      canvas.drawCircle(
        center,
        radius + 1.8,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = AppleColors.lime,
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = AppleColors.obsidian
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    } else {
      // Crisp Obsidian / Slate badge with clean white border
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color =
              isDarkMap ? const Color(0xFF1F2532) : AppleColors.obsidian,
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }

    final tp = TextPainter(
      text: TextSpan(
        text: '$number',
        style: TextStyle(
          color: focused ? AppleColors.obsidian : Colors.white,
          fontSize: focused ? 13.0 : 11.0,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(px, px);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return byteData!.buffer.asUint8List();
  }

  Future<void> _updateAnchoredCalloutPosition() async {
    final ctrl = _mapController;
    if (ctrl == null || !_styleLoaded || _projecting || !mounted) return;

    final trips = ref.read(tripsStoreProvider);
    final stops = _currentDay(_currentTrip(trips)).activities;
    if (stops.isEmpty) return;

    final stop = stops[_focusedStopIndex.clamp(0, stops.length - 1)];
    _projecting = true;
    try {
      final pt = await ctrl.toScreenLocation(
        LatLng(stop.latitude, stop.longitude),
      );
      if (!mounted) return;
      final next = Offset(pt.x.toDouble(), pt.y.toDouble());
      if (_focusedStopScreenPos == null ||
          (next - _focusedStopScreenPos!).distance > 0.4) {
        setState(() => _focusedStopScreenPos = next);
      }
    } catch (_) {
      // Ignore during map teardown/reload
    } finally {
      _projecting = false;
    }
  }

  Future<DrivingRouteResult> _ensureDayRoute(
    List<TripActivityModel> stops,
  ) async {
    final coords = stops.map((s) => LatLng(s.latitude, s.longitude)).toList();
    final key = coords
        .map(
          (p) =>
              '${p.longitude.toStringAsFixed(4)},${p.latitude.toStringAsFixed(4)}',
        )
        .join(';');

    if (_activeRoute != null && _activeRouteKey == key) {
      return _activeRoute!;
    }

    final route = await MapRouteService.instance.fetchDayRoute(coords);
    if (mounted) {
      setState(() {
        _activeRoute = route;
        _activeRouteKey = key;
      });
    }
    return route;
  }

  Future<void> _syncMapAnnotations(List<TripActivityModel> activities) async {
    final ctrl = _mapController;
    if (ctrl == null || !_styleLoaded || activities.isEmpty) return;

    final isDarkMap = _mapTheme.isDark;
    final route = await _ensureDayRoute(activities);
    if (!mounted || _mapController == null || !_styleLoaded) return;

    await ctrl.clearLines();
    await ctrl.clearCircles();
    await ctrl.clearSymbols();
    _symbolIdToStopIndex.clear();

    // 3-layer glowing REAL driving road polyline (OSRM road geometry!)
    if (route.polyline.length >= 2) {
      await ctrl.addLine(
        LineOptions(
          geometry: route.polyline,
          lineColor: isDarkMap ? '#3B82F6' : '#007AFF',
          lineWidth: 13.0,
          lineOpacity: isDarkMap ? 0.24 : 0.16,
          lineJoin: 'round',
        ),
      );
      await ctrl.addLine(
        LineOptions(
          geometry: route.polyline,
          lineColor: isDarkMap ? '#0D1117' : '#FFFFFF',
          lineWidth: 7.4,
          lineOpacity: 0.95,
          lineJoin: 'round',
        ),
      );
      await ctrl.addLine(
        LineOptions(
          geometry: route.polyline,
          lineColor: isDarkMap ? '#3B82F6' : '#007AFF',
          lineWidth: 4.4,
          lineOpacity: 1.0,
          lineJoin: 'round',
        ),
      );
    }

    // Always-visible @3x numbered stop pins (`1`, `2`, `3`)
    for (var i = 0; i < activities.length; i++) {
      final stop = activities[i];
      final focused = i == _focusedStopIndex;
      final imageKey =
          'roamly_num_${i + 1}_${focused ? "focus" : "idle"}_${isDarkMap ? "d" : "l"}';

      if (!_registeredPinImages.contains(imageKey)) {
        final bytes = await _renderNumberedMarkerPng(
          number: i + 1,
          focused: focused,
          isDarkMap: isDarkMap,
        );
        await ctrl.addImage(imageKey, bytes, false, 3.0);
        _registeredPinImages.add(imageKey);
      }

      final symbol = await ctrl.addSymbol(
        SymbolOptions(
          geometry: LatLng(stop.latitude, stop.longitude),
          iconImage: imageKey,
          iconSize: 1.0,
          iconAnchor: 'center',
          zIndex: focused ? 20 : 10,
        ),
        {'stopIndex': i},
      );
      _symbolIdToStopIndex[symbol.id] = i;
    }

    try {
      await ctrl.setSymbolIconAllowOverlap(true);
      await ctrl.setSymbolIconIgnorePlacement(true);
    } catch (_) {}

    unawaited(_updateAnchoredCalloutPosition());
  }

  /// Smoothly frames the focused stop cleanly in the optical center of the upper map area.
  Future<void> _flyToStop(TripActivityModel stop) async {
    final ctrl = _mapController;
    if (ctrl == null || !_styleLoaded) {
      _pendingFocusAfterStyleLoad = true;
      return;
    }

    // Zoom 13.6 gives ideal neighborhood + coastal road context without feeling lost in empty streets
    const double zoom = 13.6;
    const double opticalCenterOffsetLat = 0.0046;

    await ctrl.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(
            stop.latitude - opticalCenterOffsetLat,
            stop.longitude,
          ),
          zoom: zoom,
          tilt: 0.0,
          bearing: 0.0,
        ),
      ),
      duration: const Duration(milliseconds: 520),
    );
    unawaited(_updateAnchoredCalloutPosition());
  }

  /// Fits the entire day's real driving road route cleanly into the unobstructed upper map area
  /// using exact Web Mercator math (100% deterministic on iOS & Android, zero padding clamp glitches).
  Future<void> _fitDayRoute(
    List<TripActivityModel> stops, {
    bool haptic = true,
  }) async {
    final ctrl = _mapController;
    if (ctrl == null || !_styleLoaded || stops.isEmpty || !mounted) return;
    if (haptic) RoamlyHaptics.light();

    final routePoints = (_activeRoute?.polyline.isNotEmpty ?? false)
        ? _activeRoute!.polyline
        : stops.map((s) => LatLng(s.latitude, s.longitude)).toList();

    if (routePoints.length < 2) {
      await _flyToStop(stops.first);
      return;
    }

    var minLat = routePoints.first.latitude;
    var maxLat = routePoints.first.latitude;
    var minLng = routePoints.first.longitude;
    var maxLng = routePoints.first.longitude;

    for (final p in routePoints) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    final screen = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final double openTop = pad.top + 148.0; // Room for top bar + callout pill above top stop
    final double openBottom = screen.height - (pad.bottom + 336.0);
    final double openH = math.max(180.0, openBottom - openTop);
    final double openW = math.max(180.0, screen.width - 96.0);

    double mercY(double latDeg) {
      final rad = latDeg * math.pi / 180.0;
      return math.log(math.tan(math.pi / 4.0 + rad / 2.0)) / (2.0 * math.pi);
    }

    final double dy = math.max(1e-6, (mercY(maxLat) - mercY(minLat)).abs());
    final double dx = math.max(1e-6, (maxLng - minLng).abs() / 360.0);

    final double zoomY = math.log(openH / (dy * 512.0)) / math.ln2;
    final double zoomX = math.log(openW / (dx * 512.0)) / math.ln2;
    final double zoom = math.min(zoomX, zoomY).clamp(9.8, 14.2);

    final double centerLat = (minLat + maxLat) / 2.0;
    final double centerLng = (minLng + maxLng) / 2.0;

    // Shift camera target slightly south so route sits dead-center in the open area above Command Dock
    final double openCenterY = (openTop + openBottom) / 2.0;
    final double shiftPx = (screen.height / 2.0) - openCenterY;
    final double worldPx = 512.0 * math.pow(2.0, zoom);
    final double degPerPx =
        (360.0 * math.cos(centerLat * math.pi / 180.0)) / worldPx;
    final double targetLat = centerLat - shiftPx * degPerPx;

    await ctrl.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(targetLat, centerLng),
          zoom: zoom,
          tilt: 0.0,
          bearing: 0.0,
        ),
      ),
      duration: const Duration(milliseconds: 560),
    );
    unawaited(_updateAnchoredCalloutPosition());
  }

  Future<void> _selectStop(List<TripActivityModel> stops, int index) async {
    if (index < 0 || index >= stops.length) return;
    RoamlyHaptics.selection();
    setState(() {
      _lastStopDirection = index >= _focusedStopIndex ? 1 : -1;
      _focusedStopIndex = index;
    });
    unawaited(_syncMapAnnotations(stops));
    await _flyToStop(stops[index]);
    _triggerStopRipple();
  }

  Future<void> _toggleMapTheme() async {
    RoamlyHaptics.selection();
    final next = _mapTheme == _RoamlyCustomMapTheme.appleDay
        ? _RoamlyCustomMapTheme.appleNight
        : _RoamlyCustomMapTheme.appleDay;
    setState(() {
      _mapTheme = next;
      _styleLoaded = false;
    });
    _registeredPinImages.clear();
    if (_mapController != null) {
      await _mapController!.setStyle(next.styleJson);
    }
  }

  void _openTripPickerSheet(List<TripDetailModel> trips, bool isVi) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
        child: EditorialCard(
          borderRadius: 28,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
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
                isVi ? 'Chọn chuyến đi trên bản đồ' : 'Select Trip on Map',
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              ...trips.asMap().entries.map((entry) {
                final idx = entry.key;
                final t = entry.value;
                final active = idx == _selectedTripIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ApplePressable(
                    onTap: () {
                      Navigator.of(ctx).pop();
                      setState(() {
                        _selectedTripIndex = idx;
                        _selectedDayIndex = 0;
                        _focusedStopIndex = 0;
                        _activeRoute = null;
                        _activeRouteKey = null;
                      });
                      final firstStops = t.days.first.activities;
                      if (firstStops.isNotEmpty) {
                        unawaited(_syncMapAnnotations(firstStops).then((_) {
                          if (mounted) {
                            unawaited(_fitDayRoute(firstStops, haptic: false));
                          }
                        }));
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: ShapeDecoration(
                        color: active
                            ? AppleColors.lime.withValues(
                                alpha: AppleColors.isDark(ctx) ? 0.14 : 0.24,
                              )
                            : AppleColors.subtleField(ctx),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: active
                                ? (AppleColors.isDark(ctx)
                                    ? AppleColors.lime.withValues(alpha: 0.7)
                                    : AppleColors.obsidian
                                        .withValues(alpha: 0.2))
                                : Colors.transparent,
                            width: 1.1,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          AppIcon(
                            icon: RoamlyIcons.map,
                            size: 18,
                            style: AppIconStyle.duotone,
                            color: AppleColors.label(ctx),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              t.title,
                              style: Theme.of(ctx).textTheme.titleMedium,
                            ),
                          ),
                          Text(
                            '${t.days.length} ${isVi ? "ngày" : "days"}',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _openRouteDrawer(TripDetailModel trip, TripDayModel day, bool isVi) {
    final stops = day.activities;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _RouteSearchDrawer(
        trip: trip,
        dayIndex: _selectedDayIndex,
        stops: stops,
        focusedStopIndex: _focusedStopIndex,
        isVi: isVi,
        onSelectDay: (dayIdx) {
          setState(() {
            _selectedDayIndex = dayIdx;
            _focusedStopIndex = 0;
            _activeRoute = null;
            _activeRouteKey = null;
          });
          final dayStops = trip.days[dayIdx].activities;
          if (dayStops.isNotEmpty) {
            unawaited(_syncMapAnnotations(dayStops).then((_) {
              if (mounted) unawaited(_fitDayRoute(dayStops, haptic: false));
            }));
          }
        },
        onSelectStop: (idx) {
          Navigator.of(ctx).pop();
          unawaited(_selectStop(stops, idx));
        },
        onOpenFullDetail: () {
          Navigator.of(ctx).pop();
          context.push('/trip/${trip.tripId}');
        },
      ),
    );
  }

  void _openOfflinePackSheet(TripDetailModel trip, bool isVi) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final offlineState = sheetRef.watch(offlinePacksProvider);
          final totalMb =
              (offlineState.totalDownloadedBytes / (1024 * 1024)).toStringAsFixed(2);
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
            child: EditorialCard(
              borderRadius: 28,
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.mapOfflinePackTitle,
                          style: Theme.of(ctx).textTheme.headlineSmall,
                        ),
                      ),
                      Text(
                        '$totalMb MB',
                        style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isVi
                        ? 'Tải gói bản đồ vector .pmtiles lưu trực tiếp trên máy để xem đường đi khi mất mạng.'
                        : 'Download vector .pmtiles city packs to disk for true offline navigation.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: offlineState.packs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final pack = offlineState.packs[i];
                        final progress =
                            offlineState.downloadingProgress[pack.packId];
                        final sizeLabel = pack.sizeBytes >= 1024 * 1024
                            ? '${(pack.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
                            : '${(pack.sizeBytes / 1024).round()} KB';
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: ShapeDecoration(
                            color: AppleColors.subtleField(ctx),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      pack.cityName,
                                      style: Theme.of(ctx).textTheme.titleSmall,
                                    ),
                                    Text(
                                      pack.isDownloaded
                                          ? (isVi
                                              ? 'Đã lưu trên máy · $sizeLabel'
                                              : 'Saved offline · $sizeLabel')
                                          : 'v${pack.version} · $sizeLabel',
                                      style: Theme.of(ctx).textTheme.bodySmall,
                                    ),
                                    if (progress != null) ...[
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        child: LinearProgressIndicator(
                                          value: progress,
                                          minHeight: 4,
                                          valueColor:
                                              const AlwaysStoppedAnimation(
                                            AppleColors.lime,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (progress != null)
                                Text(
                                  '${(progress * 100).round()}%',
                                  style: Theme.of(ctx).textTheme.labelMedium,
                                )
                              else if (pack.isDownloaded)
                                ApplePressable(
                                  onTap: () => sheetRef
                                      .read(offlinePacksProvider.notifier)
                                      .deletePack(pack.packId),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppleColors.coral
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      isVi ? 'Xóa' : 'Remove',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppleColors.coral,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                ApplePressable(
                                  onTap: () {
                                    RoamlyHaptics.medium();
                                    unawaited(
                                      sheetRef
                                          .read(offlinePacksProvider.notifier)
                                          .downloadPack(pack),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppleColors.lime,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      isVi ? 'Tải về' : 'Download',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppleColors.obsidian,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Returns real OSRM driving ETA string to the next (or previous) stop when available.
  String? _activeLegEtaText(int focusIdx, bool isVi) {
    final legs = _activeRoute?.legs;
    if (legs == null || legs.isEmpty) return null;
    if (focusIdx < legs.length) {
      return legs[focusIdx].formatEta(isVi: isVi);
    }
    if (focusIdx - 1 >= 0 && focusIdx - 1 < legs.length) {
      return legs[focusIdx - 1].formatEta(isVi: isVi);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(tripsStoreProvider);
    final trip = _currentTrip(trips);
    final day = _currentDay(trip);
    final stops = day.activities;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isAppDark = AppleColors.isDark(context);
    final isOffline = ref.watch(isOfflineProvider);
    final reducedMotion = RoamlyMotion.reduceMotion(context);
    final packId = trip.mapPackId ?? 'da-lat';
    final offlinePacksState = ref.watch(offlinePacksProvider);
    final isPackDownloaded = offlinePacksState.packs
        .any((p) => p.packId == packId && p.isDownloaded);

    // Sync map theme cleanly with app Light <-> Dark mode and Online <-> Offline fallback
    if (_lastAppIsDark != null && _lastAppIsDark != isAppDark) {
      final target = isAppDark
          ? _RoamlyCustomMapTheme.appleNight
          : _RoamlyCustomMapTheme.appleDay;
      if (_mapTheme != target) {
        _mapTheme = target;
        _styleLoaded = false;
        _registeredPinImages.clear();
        if (_mapController != null) {
          unawaited(
            _mapController!.setStyle(_resolvedStyleJson(isOffline: isOffline)),
          );
        }
      }
    } else if (_lastAppIsDark == null) {
      _mapTheme = isAppDark
          ? _RoamlyCustomMapTheme.appleNight
          : _RoamlyCustomMapTheme.appleDay;
    }
    _lastAppIsDark = isAppDark;

    if (_lastOffline != null && _lastOffline != isOffline) {
      _styleLoaded = false;
      _registeredPinImages.clear();
      if (_mapController != null) {
        unawaited(
          _mapController!.setStyle(_resolvedStyleJson(isOffline: isOffline)),
        );
      }
    }
    _lastOffline = isOffline;

    final safeFocusIdx = stops.isEmpty
        ? 0
        : _focusedStopIndex.clamp(0, stops.length - 1);
    final focusedStop = stops.isNotEmpty ? stops[safeFocusIdx] : null;
    final initialTarget = focusedStop != null
        ? LatLng(focusedStop.latitude - 0.0046, focusedStop.longitude)
        : const LatLng(11.9378, 108.4449);

    final size = MediaQuery.sizeOf(context);
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final isDarkMap = _mapTheme.isDark;
    final etaText = _activeLegEtaText(safeFocusIdx, isVi);

    final anchorPos = _focusedStopScreenPos;
    final bool anchorVisible = focusedStop != null &&
        anchorPos != null &&
        anchorPos.dx > 12 &&
        anchorPos.dx < size.width - 12 &&
        anchorPos.dy > safeTop + 68 &&
        anchorPos.dy < size.height - (safeBottom + 278);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDarkMap ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Custom Handcrafted Apple Maps 2D Vector Canvas
            Positioned.fill(
              child: _isHeadlessWidgetTest
                  ? ColoredBox(
                      color: isDarkMap
                          ? const Color(0xFF13161C)
                          : const Color(0xFFF3F2ED),
                    )
                  : MapLibreMap(
                      styleString: _resolvedStyleJson(isOffline: isOffline),
                      initialCameraPosition: CameraPosition(
                        target: initialTarget,
                        zoom: 12.2,
                        tilt: 0.0,
                        bearing: 0.0,
                      ),
                      trackCameraPosition: true,
                      compassEnabled: false,
                      logoEnabled: false,
                      attributionButtonMargins: const math.Point(-200, -200),
                      rotateGesturesEnabled: false,
                      tiltGesturesEnabled: false,
                      scrollGesturesEnabled: true,
                      zoomGesturesEnabled: true,
                      onMapCreated: (controller) {
                        _mapController = controller;
                        controller.onSymbolTapped.add((symbol) {
                          final idx = _symbolIdToStopIndex[symbol.id];
                          if (idx != null && mounted) {
                            final currentStops = _currentDay(
                              _currentTrip(ref.read(tripsStoreProvider)),
                            ).activities;
                            unawaited(_selectStop(currentStops, idx));
                          }
                        });
                      },
                      onStyleLoadedCallback: () {
                        _styleLoaded = true;
                        _registeredPinImages.clear();
                        final currentStops = _currentDay(
                          _currentTrip(ref.read(tripsStoreProvider)),
                        ).activities;
                        unawaited(
                          _syncMapAnnotations(currentStops).then((_) {
                            if (!mounted || currentStops.isEmpty) return;
                            if (_pendingFocusAfterStyleLoad) {
                              _pendingFocusAfterStyleLoad = false;
                              final safeIdx = _focusedStopIndex.clamp(
                                0,
                                currentStops.length - 1,
                              );
                              unawaited(_flyToStop(currentStops[safeIdx]));
                            } else if (!_initialOverviewFitted) {
                              _initialOverviewFitted = true;
                              unawaited(
                                _fitDayRoute(currentStops, haptic: false),
                              );
                            }
                          }),
                        );
                      },
                      onCameraMove: (_) {
                        unawaited(_updateAnchoredCalloutPosition());
                      },
                      onCameraIdle: () {
                        unawaited(_updateAnchoredCalloutPosition());
                      },
                    ),
            ),

            // 2. One-shot arrival ripple anchored at active stop (GPU-only transform/opacity)
            if (anchorVisible && !reducedMotion)
              Positioned(
                left: anchorPos.dx - 26,
                top: anchorPos.dy - 26,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _beaconController,
                    builder: (context, _) {
                      if (!_beaconController.isAnimating) {
                        return const SizedBox.shrink();
                      }
                      final t = RoamlyMotion.easeOut.transform(
                        _beaconController.value,
                      );
                      final scale = 0.72 + t * 1.18;
                      final opacity = (1.0 - t) * 0.55;
                      return Transform.scale(
                        scale: scale,
                        child: Opacity(
                          opacity: opacity,
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppleColors.lime,
                                width: 2.2,
                              ),
                              color: AppleColors.lime.withValues(alpha: 0.16),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

            // 3. Pixel-Centered Floating Liquid Glass Callout Pill above the active pin
            if (anchorVisible)
              Positioned(
                left: (anchorPos.dx - 125).clamp(12.0, size.width - 262.0),
                top: (anchorPos.dy - 72).clamp(safeTop + 66, size.height - 355),
                width: 250,
                child: Center(
                  child: _AnchoredStopCalloutPill(
                    key: ValueKey(
                      'callout-${trip.tripId}-$_selectedDayIndex-$safeFocusIdx',
                    ),
                    stop: focusedStop,
                    stopNumber: safeFocusIdx + 1,
                    etaText: etaText,
                    isVi: isVi,
                    isDarkMap: isDarkMap,
                    onTap: () => showPlaceDetailSheet(
                      context: context,
                      activity: focusedStop,
                      destinationName: trip.destinationName,
                      isVi: isVi,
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
                    ),
                  ),
                ),
              ),

            // 4. Subtle Top Edge Scrim for Status Bar Legibility
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 108,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        (isDarkMap
                                ? const Color(0xFF13161C)
                                : const Color(0xFFF3F2ED))
                            .withValues(alpha: 0.65),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 5. Compact Trip Pill Top-Left + Apple Maps Vertical Utility Pill Top-Right
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: ApplePressable(
                          onTap: () => _openTripPickerSheet(trips, isVi),
                          scale: 0.98,
                          child: _MapGlassPill(
                            isDarkMap: isDarkMap,
                            padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppleColors.lime,
                                  ),
                                  child: const Center(
                                    child: AppIcon(
                                      icon: RoamlyIcons.location,
                                      size: 16,
                                      style: AppIconStyle.duotone,
                                      color: AppleColors.obsidian,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        trip.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: isDarkMap
                                              ? Colors.white
                                              : AppleColors.obsidian,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      Text(
                                        etaText ??
                                            (isVi
                                                ? _mapTheme.labelVi
                                                : _mapTheme.labelEn),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w500,
                                          color: isDarkMap
                                              ? Colors.white
                                                  .withValues(alpha: 0.62)
                                              : AppleColors.obsidian
                                                  .withValues(alpha: 0.56),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AppIcon(
                                  icon: RoamlyIcons.arrowRight,
                                  size: 12,
                                  style: AppIconStyle.regular,
                                  color: isDarkMap
                                      ? Colors.white.withValues(alpha: 0.65)
                                      : AppleColors.obsidian
                                          .withValues(alpha: 0.55),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _MapGlassPill(
                        isDarkMap: isDarkMap,
                        borderRadius: 22,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 4,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _MapGlassIconBtn(
                              icon:
                                  isDarkMap ? RoamlyIcons.sun : RoamlyIcons.moon,
                              isDarkMap: isDarkMap,
                              onTap: () => unawaited(_toggleMapTheme()),
                            ),
                            _MapGlassIconBtn(
                              icon: RoamlyIcons.compass,
                              isDarkMap: isDarkMap,
                              onTap: () => unawaited(_fitDayRoute(stops)),
                            ),
                            _MapGlassIconBtn(
                              icon: RoamlyIcons.location,
                              isDarkMap: isDarkMap,
                              onTap: () => unawaited(_centerOnUserGps(isVi)),
                            ),
                            _MapGlassIconBtn(
                              icon: isPackDownloaded
                                  ? RoamlyIcons.check
                                  : RoamlyIcons.download,
                              isDarkMap: isDarkMap,
                              iconColor:
                                  isPackDownloaded ? AppleColors.lime : null,
                              onTap: () => _openOfflinePackSheet(trip, isVi),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 6. Floating Beckon-Inspired Command Dock cleanly above Circular Bottom Nav
            Positioned(
              left: 14,
              right: 14,
              bottom: safeBottom + 86,
              child: _BeckonFloatingCommandDock(
                trip: trip,
                dayIndex: _selectedDayIndex,
                stops: stops,
                focusedIndex: safeFocusIdx,
                slideDirection: _lastStopDirection,
                etaText: etaText,
                isVi: isVi,
                isDarkMap: isDarkMap,
                onTapSearch: () => _openRouteDrawer(trip, day, isVi),
                onCycleDay: () {
                  if (trip.days.length <= 1) return;
                  RoamlyHaptics.selection();
                  final nextDay = (_selectedDayIndex + 1) % trip.days.length;
                  setState(() {
                    _selectedDayIndex = nextDay;
                    _focusedStopIndex = 0;
                    _lastStopDirection = 1;
                    _activeRoute = null;
                    _activeRouteKey = null;
                  });
                  final dayStops = trip.days[nextDay].activities;
                  if (dayStops.isNotEmpty) {
                    unawaited(
                      _syncMapAnnotations(dayStops).then((_) {
                        if (mounted) {
                          unawaited(_fitDayRoute(dayStops, haptic: false));
                        }
                      }),
                    );
                  }
                },
                onSelectStop: (idx) => unawaited(_selectStop(stops, idx)),
                onOpenDetail: () => context.push('/trip/${trip.tripId}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Anchored floating callout pill over the active stop on the map.
/// Animates entrance with Emil Kowalski's `easeOut` (`200ms`, `scale(0.94->1.0)` + `opacity`).
class _AnchoredStopCalloutPill extends StatefulWidget {
  const _AnchoredStopCalloutPill({
    super.key,
    required this.stop,
    required this.stopNumber,
    required this.etaText,
    required this.isVi,
    required this.isDarkMap,
    required this.onTap,
  });

  final TripActivityModel stop;
  final int stopNumber;
  final String? etaText;
  final bool isVi;
  final bool isDarkMap;
  final VoidCallback onTap;

  @override
  State<_AnchoredStopCalloutPill> createState() =>
      _AnchoredStopCalloutPillState();
}

class _AnchoredStopCalloutPillState extends State<_AnchoredStopCalloutPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: RoamlyMotion.ui,
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = RoamlyMotion.reduceMotion(context);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: RoamlyMotion.easeOut,
    );

    final subtitle = widget.etaText != null
        ? '${widget.stop.startTime} · ${widget.etaText}'
        : '#${widget.stopNumber} · ${widget.stop.startTime} · ${formatVndCompact(widget.stop.estimatedCost, isVi: widget.isVi)}';

    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) {
        final t = curved.value;
        final double scale = reduced ? 1.0 : (0.94 + 0.06 * t);
        final double dy = reduced ? 0.0 : (6.0 * (1.0 - t));
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
          ),
        );
      },
      child: ApplePressable(
        onTap: widget.onTap,
        scale: 0.96,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 236),
                  padding: const EdgeInsets.fromLTRB(6, 6, 13, 6),
                  decoration: BoxDecoration(
                    color: widget.isDarkMap
                        ? const Color(0xFF171A22).withValues(alpha: 0.90)
                        : AppleColors.obsidian.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                      width: 0.9,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.30),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppleColors.lime,
                        ),
                        child: Center(
                          child: AppIcon(
                            icon: categoryIcon(widget.stop.category),
                            size: 15,
                            style: AppIconStyle.duotone,
                            color: AppleColors.obsidian,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.stop.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                              ),
                            ),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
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
            Container(
              width: 2.2,
              height: 9,
              decoration: BoxDecoration(
                color: AppleColors.lime,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BeckonFloatingCommandDock extends StatelessWidget {
  const _BeckonFloatingCommandDock({
    required this.trip,
    required this.dayIndex,
    required this.stops,
    required this.focusedIndex,
    required this.slideDirection,
    required this.etaText,
    required this.isVi,
    required this.isDarkMap,
    required this.onTapSearch,
    required this.onCycleDay,
    required this.onSelectStop,
    required this.onOpenDetail,
  });

  final TripDetailModel trip;
  final int dayIndex;
  final List<TripActivityModel> stops;
  final int focusedIndex;
  final int slideDirection;
  final String? etaText;
  final bool isVi;
  final bool isDarkMap;
  final VoidCallback onTapSearch;
  final VoidCallback onCycleDay;
  final ValueChanged<int> onSelectStop;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final reduced = RoamlyMotion.reduceMotion(context);
    final focusedStop = stops.isNotEmpty
        ? stops[focusedIndex.clamp(0, stops.length - 1)]
        : null;
    final double progress =
        stops.isEmpty ? 0.0 : (focusedIndex + 1) / stops.length;

    final panelBg = isDarkMap
        ? const Color(0xFF14171F).withValues(alpha: 0.86)
        : Colors.white.withValues(alpha: 0.90);
    final innerFieldBg = isDarkMap
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.045);
    final primaryText = isDarkMap ? Colors.white : AppleColors.obsidian;
    final secondaryText = isDarkMap
        ? Colors.white.withValues(alpha: 0.62)
        : AppleColors.obsidian.withValues(alpha: 0.56);
    final borderColor = isDarkMap
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.94);

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: panelBg,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: borderColor, width: 1.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDarkMap ? 0.45 : 0.10),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: Search Bar + Day Selector Capsule
              Row(
                children: [
                  Expanded(
                    child: ApplePressable(
                      onTap: onTapSearch,
                      scale: 0.985,
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        decoration: BoxDecoration(
                          color: innerFieldBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          children: [
                            AppIcon(
                              icon: RoamlyIcons.search,
                              size: 16,
                              style: AppIconStyle.regular,
                              color: secondaryText,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isVi
                                    ? 'Điểm dừng tại ${trip.destinationName}...'
                                    : 'Search stops in ${trip.destinationName}...',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: secondaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ApplePressable(
                    onTap: onCycleDay,
                    scale: 0.94,
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      decoration: BoxDecoration(
                        color: isDarkMap
                            ? Colors.white.withValues(alpha: 0.11)
                            : AppleColors.obsidian,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIcon(
                            icon: RoamlyIcons.calendar,
                            size: 14,
                            style: AppIconStyle.duotone,
                            color: AppleColors.lime,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isVi
                                ? 'Ngày ${dayIndex + 1}'
                                : 'Day ${dayIndex + 1}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // Row 2: Quick Stop Shortcut Chips
              if (stops.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: stops.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, idx) {
                      final stop = stops[idx];
                      final active = idx == focusedIndex;
                      return ApplePressable(
                        onTap: () => onSelectStop(idx),
                        scale: 0.95,
                        child: AnimatedContainer(
                          duration: RoamlyMotion.feedback,
                          curve: RoamlyMotion.easeOut,
                          padding: const EdgeInsets.fromLTRB(6, 4, 11, 4),
                          decoration: BoxDecoration(
                            color: active
                                ? (isDarkMap
                                    ? AppleColors.lime
                                    : AppleColors.obsidian)
                                : innerFieldBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: active
                                      ? (isDarkMap
                                          ? AppleColors.obsidian
                                          : AppleColors.lime)
                                      : (isDarkMap
                                          ? Colors.white.withValues(alpha: 0.14)
                                          : Colors.black
                                              .withValues(alpha: 0.08)),
                                ),
                                child: Center(
                                  child: Text(
                                    '${idx + 1}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: active
                                          ? (isDarkMap
                                              ? AppleColors.lime
                                              : AppleColors.obsidian)
                                          : primaryText,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 120),
                                child: Text(
                                  stop.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: active
                                        ? (isDarkMap
                                            ? AppleColors.obsidian
                                            : Colors.white)
                                        : primaryText,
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

              // Row 3: Active Stop Live Card + Real ETA + Animated Circular Progress Ring
              if (focusedStop != null) ...[
                const SizedBox(height: 10),
                ApplePressable(
                  onTap: onOpenDetail,
                  scale: 0.985,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: isDarkMap
                          ? Colors.white.withValues(alpha: 0.07)
                          : AppleColors.subtleField(context),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDarkMap
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.04),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDarkMap
                                ? const Color(0xFF3B82F6)
                                    .withValues(alpha: 0.20)
                                : const Color(0xFF007AFF)
                                    .withValues(alpha: 0.12),
                          ),
                          child: Center(
                            child: AppIcon(
                              icon: categoryIcon(focusedStop.category),
                              size: 18,
                              style: AppIconStyle.duotone,
                              color: isDarkMap
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF007AFF),
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: RoamlyMotion.ui,
                            switchInCurve: RoamlyMotion.easeOut,
                            switchOutCurve: RoamlyMotion.easeOut,
                            layoutBuilder: (currentChild, previousChildren) {
                              return Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  ...previousChildren,
                                  if (currentChild != null) currentChild,
                                ],
                              );
                            },
                            transitionBuilder: (child, animation) {
                              if (reduced) {
                                return FadeTransition(
                                  opacity: animation,
                                  child: child,
                                );
                              }
                              final dx = slideDirection * 10.0;
                              return AnimatedBuilder(
                                animation: animation,
                                builder: (context, _) {
                                  final t = animation.value;
                                  return Opacity(
                                    opacity: t,
                                    child: Transform.translate(
                                      offset: Offset(dx * (1.0 - t), 0),
                                      child: child,
                                    ),
                                  );
                                },
                              );
                            },
                            child: Column(
                              key: ValueKey(
                                'stop-$dayIndex-$focusedIndex-${focusedStop.title}',
                              ),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  focusedStop.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: primaryText,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  etaText != null
                                      ? '${focusedStop.startTime} · ${formatVndCompact(focusedStop.estimatedCost, isVi: isVi)} · $etaText'
                                      : '${focusedStop.startTime} · ${formatVndCompact(focusedStop.estimatedCost, isVi: isVi)} · ${focusedStop.address ?? trip.destinationName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _AnimatedStopProgressRing(
                          progress: progress,
                          current: focusedIndex + 1,
                          total: stops.length,
                          isDarkMap: isDarkMap,
                          reducedMotion: reduced,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedStopProgressRing extends StatelessWidget {
  const _AnimatedStopProgressRing({
    required this.progress,
    required this.current,
    required this.total,
    required this.isDarkMap,
    required this.reducedMotion,
  });

  final double progress;
  final int current;
  final int total;
  final bool isDarkMap;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: progress),
      duration:
          reducedMotion ? Duration.zero : const Duration(milliseconds: 240),
      curve: RoamlyMotion.easeInOut,
      builder: (context, value, _) {
        return SizedBox(
          width: 42,
          height: 42,
          child: CustomPaint(
            painter: _ProgressRingPainter(
              progress: value,
              trackColor: isDarkMap
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.black.withValues(alpha: 0.08),
              arcColor: isDarkMap ? AppleColors.lime : const Color(0xFF007AFF),
            ),
            child: Center(
              child: Text(
                '$current/$total',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: isDarkMap ? Colors.white : AppleColors.obsidian,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  const _ProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.arcColor,
  });

  final double progress;
  final Color trackColor;
  final Color arcColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 2.5;
    const stroke = 3.2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.arcColor != arcColor ||
      oldDelegate.trackColor != trackColor;
}

class _RouteSearchDrawer extends StatefulWidget {
  const _RouteSearchDrawer({
    required this.trip,
    required this.dayIndex,
    required this.stops,
    required this.focusedStopIndex,
    required this.isVi,
    required this.onSelectDay,
    required this.onSelectStop,
    required this.onOpenFullDetail,
  });

  final TripDetailModel trip;
  final int dayIndex;
  final List<TripActivityModel> stops;
  final int focusedStopIndex;
  final bool isVi;
  final ValueChanged<int> onSelectDay;
  final ValueChanged<int> onSelectStop;
  final VoidCallback onOpenFullDetail;

  @override
  State<_RouteSearchDrawer> createState() => _RouteSearchDrawerState();
}

class _RouteSearchDrawerState extends State<_RouteSearchDrawer>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchCtrl = TextEditingController();
  late final AnimationController _staggerController;
  String _query = '';
  late int _activeDayIdx;

  @override
  void initState() {
    super.initState();
    _activeDayIdx = widget.dayIndex;
    _staggerController = AnimationController(
      vsync: this,
      duration: RoamlyMotion.drawer,
    )..forward();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _staggerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = RoamlyMotion.reduceMotion(context);
    final dayStops = widget.trip.days[_activeDayIdx].activities;
    final q = _query.trim().toLowerCase();
    final filtered = dayStops.asMap().entries.where((e) {
      if (q.isEmpty) return true;
      return e.value.title.toLowerCase().contains(q) ||
          (e.value.address ?? '').toLowerCase().contains(q) ||
          e.value.category.toLowerCase().contains(q);
    }).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: EditorialCard(
        borderRadius: 30,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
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
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: ShapeDecoration(
                color: AppleColors.subtleField(context),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                children: [
                  AppIcon(
                    icon: RoamlyIcons.search,
                    size: 17,
                    style: AppIconStyle.regular,
                    color: AppleColors.secondaryLabel(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      style: Theme.of(context).textTheme.bodyMedium,
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: widget.isVi
                            ? 'Tìm điểm dừng, quán ăn...'
                            : 'Search stops, restaurants...',
                        hintStyle: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppleColors.secondaryLabel(context),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(widget.trip.days.length, (i) {
                  final active = i == _activeDayIdx;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ApplePressable(
                      onTap: () {
                        setState(() => _activeDayIdx = i);
                        widget.onSelectDay(i);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppleColors.obsidian
                              : AppleColors.subtleField(context),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          widget.isVi ? 'Ngày ${i + 1}' : 'Day ${i + 1}',
                          style: TextStyle(
                            fontSize: 12,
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
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          widget.isVi
                              ? 'Không tìm thấy điểm dừng phù hợp'
                              : 'No matching stops',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, rowIdx) {
                        final entry = filtered[rowIdx];
                        final idx = entry.key;
                        final stop = entry.value;
                        final focused = _activeDayIdx == widget.dayIndex &&
                            idx == widget.focusedStopIndex;

                        final start = (rowIdx.clamp(0, 4) * 0.12);
                        final end = (start + 0.52).clamp(0.0, 1.0);
                        final rowAnim = CurvedAnimation(
                          parent: _staggerController,
                          curve: Interval(
                            start,
                            end,
                            curve: RoamlyMotion.easeOut,
                          ),
                        );

                        return AnimatedBuilder(
                          animation: rowAnim,
                          builder: (context, child) {
                            final t = _query.isNotEmpty ? 1.0 : rowAnim.value;
                            return Opacity(
                              opacity: t,
                              child: Transform.translate(
                                offset: Offset(
                                  0,
                                  reduced ? 0.0 : 8.0 * (1.0 - t),
                                ),
                                child: child,
                              ),
                            );
                          },
                          child: ApplePressable(
                            onTap: () => widget.onSelectStop(idx),
                            scale: 0.98,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              decoration: ShapeDecoration(
                                color: focused
                                    ? AppleColors.lime.withValues(
                                        alpha: AppleColors.isDark(context)
                                            ? 0.14
                                            : 0.24,
                                      )
                                    : AppleColors.subtleField(context),
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: focused
                                        ? (AppleColors.isDark(context)
                                            ? AppleColors.lime
                                                .withValues(alpha: 0.7)
                                            : AppleColors.obsidian
                                                .withValues(alpha: 0.2))
                                        : Colors.transparent,
                                    width: 1.1,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: focused
                                          ? AppleColors.lime
                                          : AppleColors.obsidian,
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${idx + 1}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: focused
                                              ? AppleColors.obsidian
                                              : Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          stop.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        Text(
                                          '${stop.startTime} · ${stop.address ?? widget.trip.destinationName}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatVndCompact(
                                      stop.estimatedCost,
                                      isVi: widget.isVi,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            LimePrimaryButton(
              icon: RoamlyIcons.sparkle,
              label: widget.isVi
                  ? 'Mở lịch trình chi tiết & AI Co-pilot'
                  : 'Open Full Itinerary & AI Co-pilot',
              onPressed: widget.onOpenFullDetail,
            ),
          ],
        ),
      ),
    );
  }
}

class _MapGlassPill extends StatelessWidget {
  const _MapGlassPill({
    required this.isDarkMap,
    required this.child,
    this.padding,
    this.borderRadius = 999,
  });

  final bool isDarkMap;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: isDarkMap
                ? const Color(0xFF151820).withValues(alpha: 0.82)
                : Colors.white.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: isDarkMap
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.94),
              width: 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDarkMap ? 0.34 : 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _MapGlassIconBtn extends StatelessWidget {
  const _MapGlassIconBtn({
    required this.icon,
    required this.isDarkMap,
    required this.onTap,
    this.iconColor,
  });

  final RoamlyIconData icon;
  final bool isDarkMap;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      onTap: onTap,
      scale: 0.88,
      child: SizedBox(
        width: 38,
        height: 38,
        child: Center(
          child: AppIcon(
            icon: icon,
            size: 18,
            style: AppIconStyle.duotone,
            color: iconColor ??
                (isDarkMap ? Colors.white : AppleColors.obsidian),
          ),
        ),
      ),
    );
  }
}

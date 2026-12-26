import 'package:dio/dio.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

class RouteLegMetric {
  const RouteLegMetric({
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final double distanceMeters;
  final double durationSeconds;

  String formatEta({required bool isVi}) {
    final mins = (durationSeconds / 60).round().clamp(1, 999);
    final km = (distanceMeters / 1000);
    final kmStr = km < 10 ? km.toStringAsFixed(1) : km.round().toString();
    if (isVi) return '$mins phút · $kmStr km';
    return '$mins min · $kmStr km';
  }
}

class DrivingRouteResult {
  const DrivingRouteResult({
    required this.polyline,
    required this.legs,
    required this.isRealRoad,
  });

  final List<LatLng> polyline;
  final List<RouteLegMetric> legs;
  final bool isRealRoad;
}

/// Fetches real turn-by-turn road geometry + travel ETA from public OSRM
/// with in-memory caching and graceful fallback when offline.
class MapRouteService {
  MapRouteService._();
  static final MapRouteService instance = MapRouteService._();

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 6),
    ),
  );

  final Map<String, DrivingRouteResult> _cache = {};

  Future<DrivingRouteResult> fetchDayRoute(List<LatLng> stops) async {
    if (stops.length < 2) {
      return DrivingRouteResult(
        polyline: stops,
        legs: const [],
        isRealRoad: false,
      );
    }

    final key = stops
        .map((p) => '${p.longitude.toStringAsFixed(4)},${p.latitude.toStringAsFixed(4)}')
        .join(';');

    final cached = _cache[key];
    if (cached != null) return cached;

    try {
      final url =
          'https://router.project-osrm.org/route/v1/driving/$key?overview=full&geometries=geojson';
      final resp = await _dio.get<Map<String, dynamic>>(url);
      final data = resp.data;
      if (data != null && data['code'] == 'Ok') {
        final routes = data['routes'] as List<dynamic>?;
        if (routes != null && routes.isNotEmpty) {
          final first = routes.first as Map<String, dynamic>;
          final geom = first['geometry'] as Map<String, dynamic>;
          final rawCoords = geom['coordinates'] as List<dynamic>;
          final polyline = rawCoords
              .map(
                (pair) => LatLng(
                  ((pair as List<dynamic>)[1] as num).toDouble(),
                  (pair[0] as num).toDouble(),
                ),
              )
              .toList();

          final rawLegs = (first['legs'] as List<dynamic>? ?? const []);
          final legs = rawLegs
              .map(
                (leg) => RouteLegMetric(
                  distanceMeters:
                      ((leg as Map<String, dynamic>)['distance'] as num? ?? 0)
                          .toDouble(),
                  durationSeconds: (leg['duration'] as num? ?? 0).toDouble(),
                ),
              )
              .toList();

          final result = DrivingRouteResult(
            polyline: polyline,
            legs: legs,
            isRealRoad: true,
          );
          _cache[key] = result;
          return result;
        }
      }
    } catch (_) {
      // Offline or rate-limited — gracefully fall back to direct stops
    }

    return DrivingRouteResult(
      polyline: stops,
      legs: const [],
      isRealRoad: false,
    );
  }
}

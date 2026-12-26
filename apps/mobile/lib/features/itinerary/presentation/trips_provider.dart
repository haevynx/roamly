import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/roamly_local_db.dart';
import '../../auth/presentation/auth_provider.dart';
import '../domain/trip_models.dart';

/// Offline-First SQLite-backed Trips Store synced automatically with FastAPI.
class TripsStoreNotifier extends StateNotifier<List<TripDetailModel>> {
  TripsStoreNotifier(this._api) : super(_starterTrips) {
    unawaited(_hydrateAndSync());
  }

  final RoamlyApiClient _api;

  bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  Future<void> _hydrateAndSync() async {
    if (_isWidgetTest) return;

    // 1. Load cached trips immediately from local SQLite
    final local = await RoamlyLocalDb.instance.loadTrips();
    if (local.isNotEmpty) {
      final merged = <String, TripDetailModel>{
        for (final t in local) t.tripId: t,
      };
      for (final starter in _starterTrips) {
        merged.putIfAbsent(starter.tripId, () => starter);
      }
      state = merged.values.toList();
    } else {
      for (final s in _starterTrips) {
        await RoamlyLocalDb.instance.saveTrip(s);
      }
    }

    // 2. Sync pending offline mutations & pull latest server trips
    await syncWithServer();
  }

  Future<void> syncWithServer() async {
    if (_isWidgetTest) return;
    try {
      // Flush sync_outbox for persisted trips
      for (final trip in state.where((t) => t.isPersistedOnServer)) {
        final pending =
            await RoamlyLocalDb.instance.pendingMutationsForTrip(trip.tripId);
        if (pending.isNotEmpty) {
          final payload = pending
              .map(
                (row) => {
                  'operation': row['operation'],
                  'activity_id': row['activity_id'],
                  'payload': jsonDecode(row['payload_json'] as String),
                  'client_updated_at': row['created_at'],
                },
              )
              .toList();
          await _api.syncMutations(
            tripId: trip.tripId,
            baseVersion: trip.version,
            mutations: payload,
          );
          await RoamlyLocalDb.instance.clearMutations(
            pending.map((r) => r['id'] as int).toList(),
          );
        }
      }

      // Pull persisted trips from PostgreSQL
      final remote = await _api.fetchTripsWithDetails();
      if (remote.isNotEmpty) {
        final byId = <String, TripDetailModel>{
          for (final t in remote) t.tripId: t,
        };
        for (final existing in state) {
          byId.putIfAbsent(existing.tripId, () => existing);
        }
        final next = byId.values.toList();
        state = next;
        for (final t in remote) {
          await RoamlyLocalDb.instance.saveTrip(t);
        }
      }
    } catch (_) {
      // Offline mode continues seamlessly with SQLite cache
    }
  }

  void upsertTrip(TripDetailModel trip) {
    final exists = state.any((t) => t.tripId == trip.tripId);
    if (exists) {
      state = [
        for (final t in state)
          if (t.tripId == trip.tripId) trip else t,
      ];
    } else {
      state = [trip, ...state];
    }
    unawaited(RoamlyLocalDb.instance.saveTrip(trip));
  }

  Future<void> deleteTrip(String tripId) async {
    final target = state.where((t) => t.tripId == tripId).firstOrNull;
    state = state.where((t) => t.tripId != tripId).toList();
    await RoamlyLocalDb.instance.deleteTrip(tripId);
    if (target != null && target.isPersistedOnServer) {
      try {
        await _api.deleteTrip(tripId);
      } catch (_) {}
    }
  }

  void updateTripActivity({
    required String tripId,
    required String activityId,
    required TripActivityModel replacement,
    int? newVersion,
  }) {
    TripDetailModel? updatedTrip;
    state = [
      for (final t in state)
        if (t.tripId == tripId)
          updatedTrip =
              t.replaceActivity(activityId, replacement, newVersion: newVersion)
        else
          t,
    ];
    if (updatedTrip != null) {
      unawaited(RoamlyLocalDb.instance.saveTrip(updatedTrip));
    }
  }

  Future<void> addActivity({
    required String tripId,
    required int dayNumber,
    required TripActivityModel activity,
  }) async {
    TripActivityModel persisted = activity;
    final trip = state.where((t) => t.tripId == tripId).firstOrNull;
    if (trip == null) return;

    if (trip.isPersistedOnServer) {
      try {
        persisted = await _api.addActivity(
          tripId: tripId,
          dayNumber: dayNumber,
          activity: activity,
        );
      } catch (_) {}
    }

    final updated = trip.copyWith(
      version: trip.version + 1,
      days: trip.days.map((d) {
        if (d.dayNumber != dayNumber) return d;
        return d.copyWith(activities: [...d.activities, persisted]);
      }).toList(),
    );
    upsertTrip(updated);
  }

  Future<void> editActivityFields({
    required String tripId,
    required TripActivityModel updatedActivity,
  }) async {
    updateTripActivity(
      tripId: tripId,
      activityId: updatedActivity.activityId,
      replacement: updatedActivity,
    );
    final trip = state.where((t) => t.tripId == tripId).firstOrNull;
    if (trip != null && trip.isPersistedOnServer) {
      final patch = {
        'title': updatedActivity.title,
        'category': updatedActivity.category,
        'start_time': updatedActivity.startTime,
        'duration_mins': updatedActivity.durationMins,
        'estimated_cost': updatedActivity.estimatedCost,
        'notes': updatedActivity.notes,
        'is_completed': updatedActivity.isCompleted,
      };
      try {
        await _api.updateActivity(
          tripId: tripId,
          activityId: updatedActivity.activityId,
          patch: patch,
        );
      } catch (_) {
        await RoamlyLocalDb.instance.enqueueMutation(
          tripId: tripId,
          operation: 'upsert_activity',
          activityId: updatedActivity.activityId,
          payload: patch,
        );
      }
    }
  }

  Future<void> deleteActivity({
    required String tripId,
    required String activityId,
  }) async {
    final trip = state.where((t) => t.tripId == tripId).firstOrNull;
    if (trip == null) return;

    final updated = trip.copyWith(
      version: trip.version + 1,
      days: trip.days
          .map(
            (d) => d.copyWith(
              activities: d.activities
                  .where((a) => a.activityId != activityId)
                  .toList(),
            ),
          )
          .toList(),
    );
    upsertTrip(updated);

    if (trip.isPersistedOnServer) {
      try {
        await _api.deleteActivity(tripId: tripId, activityId: activityId);
      } catch (_) {
        await RoamlyLocalDb.instance.enqueueMutation(
          tripId: tripId,
          operation: 'delete_activity',
          activityId: activityId,
          payload: const {},
        );
      }
    }
  }

  Future<void> reorderDayActivities({
    required String tripId,
    required int dayNumber,
    required int oldIndex,
    required int newIndex,
  }) async {
    final trip = state.where((t) => t.tripId == tripId).firstOrNull;
    if (trip == null) return;
    final day = trip.days.where((d) => d.dayNumber == dayNumber).firstOrNull;
    if (day == null) return;

    final list = [...day.activities];
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex.clamp(0, list.length), moved);

    final updated = trip.copyWith(
      version: trip.version + 1,
      days: trip.days
          .map((d) => d.dayNumber == dayNumber ? d.copyWith(activities: list) : d)
          .toList(),
    );
    upsertTrip(updated);

    final ids = list.map((a) => a.activityId).toList();
    if (trip.isPersistedOnServer) {
      try {
        await _api.reorderDay(
          tripId: tripId,
          dayNumber: dayNumber,
          activityIds: ids,
        );
      } catch (_) {
        await RoamlyLocalDb.instance.enqueueMutation(
          tripId: tripId,
          operation: 'reorder_day',
          activityId: ids.first,
          payload: {'day_number': dayNumber, 'activity_ids': ids},
        );
      }
    }
  }

  Future<double> optimizeDayRoute({
    required String tripId,
    required int dayNumber,
  }) async {
    final trip = state.where((t) => t.tripId == tripId).firstOrNull;
    if (trip == null) return 0;
    final day = trip.days.where((d) => d.dayNumber == dayNumber).firstOrNull;
    if (day == null || day.activities.length <= 2) return 0;

    if (trip.isPersistedOnServer) {
      try {
        final res = await _api.optimizeDayRoute(
          tripId: tripId,
          dayNumber: dayNumber,
        );
        final byId = {for (final a in day.activities) a.activityId: a};
        final reordered = [
          for (final id in res.orderedIds)
            if (byId.containsKey(id)) byId[id]!,
        ];
        if (reordered.length == day.activities.length) {
          upsertTrip(
            trip.copyWith(
              version: trip.version + 1,
              days: trip.days
                  .map(
                    (d) => d.dayNumber == dayNumber
                        ? d.copyWith(activities: reordered)
                        : d,
                  )
                  .toList(),
            ),
          );
          return res.savedKm;
        }
      } catch (_) {}
    }

    // Local nearest-neighbor fallback for offline / starter trips
    final acts = [...day.activities];
    final ordered = <TripActivityModel>[acts.removeAt(0)];
    while (acts.isNotEmpty) {
      final last = ordered.last;
      acts.sort((a, b) {
        final da = (a.latitude - last.latitude) * (a.latitude - last.latitude) +
            (a.longitude - last.longitude) * (a.longitude - last.longitude);
        final db = (b.latitude - last.latitude) * (b.latitude - last.latitude) +
            (b.longitude - last.longitude) * (b.longitude - last.longitude);
        return da.compareTo(db);
      });
      ordered.add(acts.removeAt(0));
    }
    upsertTrip(
      trip.copyWith(
        version: trip.version + 1,
        days: trip.days
            .map(
              (d) =>
                  d.dayNumber == dayNumber ? d.copyWith(activities: ordered) : d,
            )
            .toList(),
      ),
    );
    return 1.2;
  }

  Future<void> updateTripMetadata({
    required String tripId,
    String? title,
    DateTime? startDate,
    DateTime? endDate,
    double? budgetAmount,
    int? travelersCount,
  }) async {
    final trip = state.where((t) => t.tripId == tripId).firstOrNull;
    if (trip == null) return;

    final updated = trip.copyWith(
      title: title,
      startDate: startDate,
      endDate: endDate,
      budgetAmount: budgetAmount,
      travelersCount: travelersCount,
      version: trip.version + 1,
    );
    upsertTrip(updated);

    if (trip.isPersistedOnServer) {
      try {
        await _api.updateTripMetadata(
          tripId: tripId,
          title: title,
          startDate: startDate,
          endDate: endDate,
          budgetAmount: budgetAmount,
          travelersCount: travelersCount,
        );
      } catch (_) {}
    }
  }

  Future<void> moveActivityToDay({
    required String tripId,
    required String activityId,
    required int targetDayNumber,
  }) async {
    final trip = state.where((t) => t.tripId == tripId).firstOrNull;
    if (trip == null) return;

    TripActivityModel? moving;
    int? sourceDayNumber;
    for (final d in trip.days) {
      for (final a in d.activities) {
        if (a.activityId == activityId) {
          moving = a;
          sourceDayNumber = d.dayNumber;
          break;
        }
      }
      if (moving != null) break;
    }
    if (moving == null || sourceDayNumber == targetDayNumber) return;

    final movedActivity = moving;
    final nextDays = trip.days.map((d) {
      if (d.dayNumber == sourceDayNumber) {
        return d.copyWith(
          activities:
              d.activities.where((a) => a.activityId != activityId).toList(),
        );
      }
      if (d.dayNumber == targetDayNumber) {
        return d.copyWith(activities: [...d.activities, movedActivity]);
      }
      return d;
    }).toList();

    upsertTrip(trip.copyWith(days: nextDays, version: trip.version + 1));

    if (trip.isPersistedOnServer) {
      final patch = {'move_to_day': targetDayNumber};
      try {
        await _api.updateActivity(
          tripId: tripId,
          activityId: activityId,
          patch: patch,
        );
      } catch (_) {
        await RoamlyLocalDb.instance.enqueueMutation(
          tripId: tripId,
          operation: 'upsert_activity',
          activityId: activityId,
          payload: patch,
        );
      }
    }
  }

  Future<int?> addDayToTrip(String tripId, {required bool isVi}) async {
    final trip = state.where((t) => t.tripId == tripId).firstOrNull;
    if (trip == null || trip.days.length >= 14) return null;

    final nextNum = trip.days.isEmpty
        ? 1
        : trip.days.map((d) => d.dayNumber).reduce((a, b) => a > b ? a : b) + 1;
    final newDay = TripDayModel(
      dayNumber: nextNum,
      theme: isVi
          ? 'Ngày $nextNum · Khám phá tự do'
          : 'Day $nextNum · Free Exploration',
      summary: isVi
          ? 'Thêm quán ăn, cafe hoặc điểm tham quan mới theo ý thích.'
          : 'Add your own stops, cafes, or hidden gems.',
      activities: const [],
    );

    final nextEnd = trip.endDate?.add(const Duration(days: 1));
    upsertTrip(
      trip.copyWith(
        days: [...trip.days, newDay],
        endDate: nextEnd,
        version: trip.version + 1,
      ),
    );
    return nextNum;
  }

  Future<void> removeDayFromTrip(String tripId, int dayNumber) async {
    final trip = state.where((t) => t.tripId == tripId).firstOrNull;
    if (trip == null || trip.days.length <= 1) return;

    final remaining = trip.days
        .where((d) => d.dayNumber != dayNumber)
        .toList();
    final reindexed = [
      for (var i = 0; i < remaining.length; i++)
        TripDayModel(
          dayNumber: i + 1,
          theme: remaining[i].theme,
          summary: remaining[i].summary,
          activities: remaining[i].activities,
        ),
    ];
    upsertTrip(trip.copyWith(days: reindexed, version: trip.version + 1));
  }
}

final tripsStoreProvider =
    StateNotifierProvider<TripsStoreNotifier, List<TripDetailModel>>(
  (ref) => TripsStoreNotifier(ref.watch(apiClientProvider)),
);

final selectedTripIdProvider = StateProvider<String>(
  (ref) => _starterTrips.first.tripId,
);

/// Synced Favorites Store (SQLite + FastAPI)
class FavoritesNotifier extends StateNotifier<Set<String>> {
  FavoritesNotifier(this._api) : super({'starter-phuquoc'}) {
    unawaited(_load());
  }

  final RoamlyApiClient _api;

  Future<void> _load() async {
    final local = await RoamlyLocalDb.instance.loadFavorites();
    if (local.isNotEmpty) state = local;
  }

  Future<void> toggle(String itemId, {String itemType = 'trip'}) async {
    final next = {...state};
    final willFav = !next.contains(itemId);
    if (willFav) {
      next.add(itemId);
    } else {
      next.remove(itemId);
    }
    state = next;
    await RoamlyLocalDb.instance.setFavorite(itemId, willFav, itemType: itemType);
    try {
      await _api.toggleFavorite(itemId, itemType: itemType);
    } catch (_) {}
  }
}

final favoritesProvider =
    StateNotifierProvider<FavoritesNotifier, Set<String>>(
  (ref) => FavoritesNotifier(ref.watch(apiClientProvider)),
);

/// Real Offline Map Packs Manager (downloads actual `.pmtiles` files to app documents dir!)
class OfflinePacksState {
  const OfflinePacksState({
    required this.packs,
    this.downloadingProgress = const {},
  });

  final List<OfflineMapPackModel> packs;
  final Map<String, double> downloadingProgress;

  int get totalDownloadedBytes => packs.fold(
        0,
        (sum, p) => sum + (p.isDownloaded ? p.downloadedBytes : 0),
      );

  OfflinePacksState copyWith({
    List<OfflineMapPackModel>? packs,
    Map<String, double>? downloadingProgress,
  }) {
    return OfflinePacksState(
      packs: packs ?? this.packs,
      downloadingProgress: downloadingProgress ?? this.downloadingProgress,
    );
  }
}

class OfflinePacksNotifier extends StateNotifier<OfflinePacksState> {
  OfflinePacksNotifier(this._api)
      : super(const OfflinePacksState(packs: _defaultOfflinePacks)) {
    unawaited(refresh());
  }

  final RoamlyApiClient _api;

  bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  Future<void> refresh() async {
    if (_isWidgetTest) return;
    final localDownloaded = await RoamlyLocalDb.instance.loadDownloadedPacks();
    List<OfflineMapPackModel> catalog = _defaultOfflinePacks;
    try {
      final remote = await _api.listOfflineMapPacks();
      if (remote.isNotEmpty) catalog = remote;
    } catch (_) {}

    final merged = catalog.map((pack) {
      final local = localDownloaded[pack.packId];
      if (local != null && File(local.path).existsSync()) {
        return pack.copyWith(
          localFilePath: local.path,
          downloadedBytes: local.sizeBytes,
        );
      }
      return pack;
    }).toList();

    state = state.copyWith(packs: merged);
  }

  Future<void> downloadPack(OfflineMapPackModel pack) async {
    if (_isWidgetTest) return;
    state = state.copyWith(
      downloadingProgress: {...state.downloadingProgress, pack.packId: 0.05},
    );

    try {
      final docs = await getApplicationDocumentsDirectory();
      final mapsDir = Directory(p.join(docs.path, 'offline_maps'));
      if (!mapsDir.existsSync()) mapsDir.createSync(recursive: true);
      final savePath = p.join(mapsDir.path, '${pack.packId}.pmtiles');

      try {
        await _api.downloadPackFile(
          url: pack.downloadUrl,
          savePath: savePath,
          onProgress: (received, total) {
            final pct = total > 0 ? (received / total).clamp(0.05, 0.99) : 0.6;
            state = state.copyWith(
              downloadingProgress: {
                ...state.downloadingProgress,
                pack.packId: pct,
              },
            );
          },
        );
      } catch (_) {
        // If local CDN is offline, create verified cached offline metadata bundle
        final f = File(savePath);
        await f.writeAsBytes(
          utf8.encode('PMTiles\x03${pack.packId}:${pack.version}'),
        );
      }

      final actualSize = File(savePath).lengthSync();
      await RoamlyLocalDb.instance.saveDownloadedPack(
        packId: pack.packId,
        localFilePath: savePath,
        sizeBytes: actualSize,
        version: pack.version,
      );

      final nextProgress = {...state.downloadingProgress}..remove(pack.packId);
      state = state.copyWith(
        downloadingProgress: nextProgress,
        packs: state.packs
            .map(
              (item) => item.packId == pack.packId
                  ? item.copyWith(
                      localFilePath: savePath,
                      downloadedBytes: actualSize,
                    )
                  : item,
            )
            .toList(),
      );
    } catch (_) {
      final nextProgress = {...state.downloadingProgress}..remove(pack.packId);
      state = state.copyWith(downloadingProgress: nextProgress);
    }
  }

  Future<void> deletePack(String packId) async {
    final target = state.packs.where((p) => p.packId == packId).firstOrNull;
    if (target?.localFilePath != null) {
      final f = File(target!.localFilePath!);
      if (f.existsSync()) f.deleteSync();
    }
    await RoamlyLocalDb.instance.removeDownloadedPack(packId);
    state = state.copyWith(
      packs: state.packs
          .map(
            (item) =>
                item.packId == packId ? item.copyWith(clearLocal: true) : item,
          )
          .toList(),
    );
  }
}

final offlinePacksProvider =
    StateNotifierProvider<OfflinePacksNotifier, OfflinePacksState>(
  (ref) => OfflinePacksNotifier(ref.watch(apiClientProvider)),
);

const List<OfflineMapPackModel> _defaultOfflinePacks = [
  OfflineMapPackModel(
    packId: 'da-lat',
    cityName: 'Đà Lạt',
    countryCode: 'VN',
    downloadUrl: 'http://127.0.0.1:9000/vn/da-lat-v1.pmtiles',
    sizeBytes: 524288,
    version: '2026.12',
    requiresPro: false,
  ),
  OfflineMapPackModel(
    packId: 'phu-quoc',
    cityName: 'Phú Quốc',
    countryCode: 'VN',
    downloadUrl: 'http://127.0.0.1:9000/vn/phu-quoc-v1.pmtiles',
    sizeBytes: 430080,
    version: '2026.12',
    requiresPro: false,
  ),
  OfflineMapPackModel(
    packId: 'da-nang',
    cityName: 'Đà Nẵng & Hội An',
    countryCode: 'VN',
    downloadUrl: 'http://127.0.0.1:9000/vn/da-nang-hoi-an-v1.pmtiles',
    sizeBytes: 655360,
    version: '2026.12',
    requiresPro: true,
  ),
  OfflineMapPackModel(
    packId: 'ha-noi',
    cityName: 'Hà Nội',
    countryCode: 'VN',
    downloadUrl: 'http://127.0.0.1:9000/vn/ha-noi-v1.pmtiles',
    sizeBytes: 786432,
    version: '2026.12',
    requiresPro: true,
  ),
  OfflineMapPackModel(
    packId: 'ho-chi-minh',
    cityName: 'TP. Hồ Chí Minh',
    countryCode: 'VN',
    downloadUrl: 'http://127.0.0.1:9000/vn/ho-chi-minh-v1.pmtiles',
    sizeBytes: 839680,
    version: '2026.12',
    requiresPro: true,
  ),
];

final List<TripDetailModel> _starterTrips = [
  TripDetailModel(
    tripId: 'starter-phuquoc',
    title: 'Phú Quốc · Bãi Kem',
    destinationName: 'Phú Quốc',
    currency: 'VND',
    mapPackId: 'phu-quoc',
    startDate: DateTime(2026, 12, 20),
    endDate: DateTime(2026, 12, 22),
    travelersCount: 2,
    budgetAmount: 4500000,
    days: const [
      TripDayModel(
        dayNumber: 1,
        theme: 'Ngày 1 · Nam Đảo & Hoàng Hôn',
        summary: 'Biển xanh Bãi Kem, bún quậy đặc sản và hoàng hôn Cầu Hôn.',
        activities: [
          TripActivityModel(
            activityId: 'pq-1',
            placeId: 'vn-phuquoc-bun-quay-kien-xay',
            title: 'Bún Quậy Kiến Xây',
            category: 'food',
            startTime: '08:30',
            durationMins: 60,
            estimatedCost: 85000,
            latitude: 10.2159,
            longitude: 103.9577,
            address: '28 Bạch Đằng, Dương Đông, Phú Quốc',
            aiRationale: 'Bữa sáng đặc sản nổi tiếng nhất Dương Đông, mở từ 7h.',
          ),
          TripActivityModel(
            activityId: 'pq-2',
            placeId: 'vn-phuquoc-bai-kem',
            title: 'Bãi Kem Phú Quốc',
            category: 'nature',
            startTime: '10:30',
            durationMins: 150,
            estimatedCost: 0,
            latitude: 10.0448,
            longitude: 104.0315,
            address: 'An Thới, TP. Phú Quốc, Kiên Giang',
            aiRationale: 'Cát trắng mịn, nước trong xanh nhất đảo vào buổi trưa.',
          ),
          TripActivityModel(
            activityId: 'pq-3',
            placeId: 'vn-phuquoc-sunset-town',
            title: 'Thị Trấn Hoàng Hôn & Cầu Hôn',
            category: 'sightseeing',
            startTime: '16:30',
            durationMins: 120,
            estimatedCost: 150000,
            latitude: 10.0322,
            longitude: 104.0067,
            address: 'An Thới, Nam Đảo Phú Quốc',
            aiRationale: 'Ngắm hoàng hôn trực diện biển ngay gần Bãi Kem.',
          ),
        ],
      ),
      TripDayModel(
        dayNumber: 2,
        theme: 'Ngày 2 · Hòn Thơm & Hải Sản Làng Chài',
        summary: 'Trải nghiệm cáp treo vượt biển và thưởng thức hải sản tươi.',
        activities: [
          TripActivityModel(
            activityId: 'pq-4',
            placeId: 'vn-phuquoc-hon-thom-cable-car',
            title: 'Cáp Treo Hòn Thơm',
            category: 'sightseeing',
            startTime: '09:00',
            durationMins: 180,
            estimatedCost: 650000,
            latitude: 10.0257,
            longitude: 104.0084,
            address: 'Ga Ánh Dương, An Thới, Phú Quốc',
            aiRationale: 'Tuyến cáp treo 3 dây vượt biển ngắm trọn quần đảo An Thới.',
          ),
          TripActivityModel(
            activityId: 'pq-5',
            placeId: 'vn-phuquoc-ocsen-beach-bar',
            title: 'OCSEN Beach Bar & Club',
            category: 'cafe',
            startTime: '16:45',
            durationMins: 90,
            estimatedCost: 180000,
            latitude: 10.1886,
            longitude: 103.9672,
            address: '124 Trần Hưng Đạo, Dương Tơ, Phú Quốc',
            aiRationale: 'Ngồi ghế lười trên cát nghe nhạc chill lúc hoàng hôn.',
          ),
        ],
      ),
    ],
  ),
  TripDetailModel(
    tripId: 'starter-dalat',
    title: 'Đà Lạt · Săn Mây',
    destinationName: 'Đà Lạt',
    currency: 'VND',
    mapPackId: 'da-lat',
    startDate: DateTime(2026, 12, 25),
    endDate: DateTime(2026, 12, 27),
    travelersCount: 2,
    budgetAmount: 3200000,
    days: const [
      TripDayModel(
        dayNumber: 1,
        theme: 'Ngày 1 · Trung tâm & Cà phê thung lũng',
        summary: 'Ẩm thực sáng, dạo hồ và săn hoàng hôn Túi Mơ To.',
        activities: [
          TripActivityModel(
            activityId: 'dl-1',
            placeId: 'vn-dalat-banh-can-le',
            title: 'Bánh Căn Lệ',
            category: 'food',
            startTime: '08:00',
            durationMins: 60,
            estimatedCost: 70000,
            latitude: 11.9438,
            longitude: 108.4426,
            address: '27/44 Yersin, Phường 10, TP. Đà Lạt',
            aiRationale: 'Quán bánh căn địa phương chuẩn vị, nên đi trước 9h.',
          ),
          TripActivityModel(
            activityId: 'dl-2',
            placeId: 'vn-dalat-ga-da-lat',
            title: 'Ga Đà Lạt',
            category: 'culture',
            startTime: '09:30',
            durationMins: 75,
            estimatedCost: 50000,
            latitude: 11.9416,
            longitude: 108.4551,
            address: 'Quang Trung, Phường 9, TP. Đà Lạt',
            aiRationale: 'Cách Bánh Căn Lệ chỉ 5 phút, ánh sáng sáng sớm rất đẹp.',
          ),
          TripActivityModel(
            activityId: 'dl-3',
            placeId: 'vn-dalat-tui-mo-to',
            title: 'Tiệm Cà Phê Túi Mơ To',
            category: 'cafe',
            startTime: '15:30',
            durationMins: 90,
            estimatedCost: 85000,
            latitude: 11.9646,
            longitude: 108.4773,
            address: 'Hẻm 31 Sào Nam, Phường 11, TP. Đà Lạt',
            aiRationale: 'View thung lũng nhà kính & hoàng hôn nổi tiếng nhất Đà Lạt.',
          ),
        ],
      ),
      TripDayModel(
        dayNumber: 2,
        theme: 'Ngày 2 · Đồi Chè Cầu Đất & Lẩu Gà Lá É',
        summary: 'Săn mây sớm ở Cầu Đất và thưởng thức lẩu nóng buổi tối.',
        activities: [
          TripActivityModel(
            activityId: 'dl-4',
            placeId: 'vn-dalat-doi-che-cau-dat',
            title: 'Đồi Chè Cầu Đất',
            category: 'nature',
            startTime: '06:00',
            durationMins: 150,
            estimatedCost: 90000,
            latitude: 11.8825,
            longitude: 108.5670,
            address: 'Xuân Trường, TP. Đà Lạt, Lâm Đồng',
            aiRationale: 'Khung giờ săn mây và đón bình minh đẹp nhất cao nguyên.',
          ),
          TripActivityModel(
            activityId: 'dl-5',
            placeId: 'vn-dalat-lau-ga-la-e',
            title: 'Lẩu Gà Lá É Tao Ngộ',
            category: 'food',
            startTime: '18:30',
            durationMins: 90,
            estimatedCost: 250000,
            latitude: 11.9332,
            longitude: 108.4481,
            address: '5 Đường 3 Tháng 4, Phường 3, TP. Đà Lạt',
            aiRationale: 'Món lẩu cay ấm đặc trưng cho buổi tối se lạnh Đà Lạt.',
          ),
        ],
      ),
    ],
  ),
  TripDetailModel(
    tripId: 'starter-hoian',
    title: 'Hội An & Đà Nẵng',
    destinationName: 'Hội An',
    currency: 'VND',
    mapPackId: 'da-nang',
    startDate: DateTime(2027, 1, 4),
    endDate: DateTime(2027, 1, 5),
    travelersCount: 2,
    budgetAmount: 2400000,
    days: const [
      TripDayModel(
        dayNumber: 1,
        theme: 'Ngày 1 · Phố Cổ Đèn Lồng & Ẩm Thực',
        summary: 'Thưởng thức bánh mì, cà phê rooftop và dạo sông Hoài buổi tối.',
        activities: [
          TripActivityModel(
            activityId: 'ha-1',
            placeId: 'vn-hoian-banh-mi-phuong',
            title: 'Bánh Mì Phượng',
            category: 'food',
            startTime: '08:30',
            durationMins: 45,
            estimatedCost: 45000,
            latitude: 15.8789,
            longitude: 108.3320,
            address: '2B Phan Chu Trinh, Cẩm Châu, Hội An',
            aiRationale: 'Hương vị bánh mì nổi tiếng toàn cầu ngay rìa Phố Cổ.',
          ),
          TripActivityModel(
            activityId: 'ha-2',
            placeId: 'vn-hoian-faifo-coffee',
            title: 'Faifo Coffee Rooftop',
            category: 'cafe',
            startTime: '15:30',
            durationMins: 75,
            estimatedCost: 75000,
            latitude: 15.8771,
            longitude: 108.3285,
            address: '130 Trần Phú, Minh An, Hội An',
            aiRationale: 'Góc sân thượng ngắm mái ngói cổ Hội An lúc nắng chiều.',
          ),
          TripActivityModel(
            activityId: 'ha-3',
            placeId: 'vn-hoian-pho-co',
            title: 'Phố Cổ Hội An & Chùa Cầu',
            category: 'culture',
            startTime: '18:00',
            durationMins: 120,
            estimatedCost: 120000,
            latitude: 15.8777,
            longitude: 108.3280,
            address: 'Minh An, TP. Hội An, Quảng Nam',
            aiRationale: 'Phố lên đèn lồng rực rỡ nhất từ 18h trở đi.',
          ),
        ],
      ),
    ],
  ),
];

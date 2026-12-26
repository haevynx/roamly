import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../features/itinerary/domain/trip_models.dart';

/// Real SQLite Offline-First Persistence Engine (`sqflite`) for Roamly:
/// Stores trips, expenses, packing checklists, bookings, favorites, downloaded
/// offline map packs, sync outbox mutations, and key-value flags locally on device.
class RoamlyLocalDb {
  RoamlyLocalDb._();
  static final RoamlyLocalDb instance = RoamlyLocalDb._();

  Database? _db;

  bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  Future<Database?> _open() async {
    if (_isWidgetTest) return null;
    if (_db != null && _db!.isOpen) return _db;

    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, 'roamly_offline_v1.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE local_trips (
            trip_id TEXT PRIMARY KEY,
            payload_json TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE local_expenses (
            id TEXT PRIMARY KEY,
            trip_id TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE local_packing (
            id TEXT PRIMARY KEY,
            trip_id TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            sort_order INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE local_bookings (
            id TEXT PRIMARY KEY,
            trip_id TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE local_favorites (
            item_id TEXT PRIMARY KEY,
            item_type TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE local_offline_packs (
            pack_id TEXT PRIMARY KEY,
            local_file_path TEXT NOT NULL,
            size_bytes INTEGER NOT NULL,
            version TEXT NOT NULL,
            downloaded_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_outbox (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            trip_id TEXT NOT NULL,
            operation TEXT NOT NULL,
            activity_id TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE kv_store (
            k TEXT PRIMARY KEY,
            v TEXT NOT NULL
          )
        ''');
      },
    );
    return _db;
  }

  // --- Key-Value Settings / Onboarding ---
  Future<String?> getKv(String key) async {
    final db = await _open();
    if (db == null) return null;
    final rows = await db.query('kv_store', where: 'k = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['v'] as String?;
  }

  Future<void> setKv(String key, String value) async {
    final db = await _open();
    if (db == null) return;
    await db.insert(
      'kv_store',
      {'k': key, 'v': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- Trips ---
  Future<List<TripDetailModel>> loadTrips() async {
    final db = await _open();
    if (db == null) return const [];
    final rows = await db.query('local_trips', orderBy: 'updated_at DESC');
    return rows.map((r) {
      final map = jsonDecode(r['payload_json'] as String) as Map<String, dynamic>;
      return TripDetailModel.fromJson(map);
    }).toList();
  }

  Future<void> saveTrip(TripDetailModel trip) async {
    final db = await _open();
    if (db == null) return;
    await db.insert(
      'local_trips',
      {
        'trip_id': trip.tripId,
        'payload_json': jsonEncode(trip.toJson()),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteTrip(String tripId) async {
    final db = await _open();
    if (db == null) return;
    await db.delete('local_trips', where: 'trip_id = ?', whereArgs: [tripId]);
  }

  // --- Expenses ---
  Future<List<ExpenseItemModel>> loadExpenses(String tripId) async {
    final db = await _open();
    if (db == null) return const [];
    final rows = await db.query(
      'local_expenses',
      where: 'trip_id = ?',
      whereArgs: [tripId],
      orderBy: 'created_at DESC',
    );
    return rows
        .map(
          (r) => ExpenseItemModel.fromJson(
            jsonDecode(r['payload_json'] as String) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Future<void> saveExpense(ExpenseItemModel item) async {
    final db = await _open();
    if (db == null) return;
    await db.insert(
      'local_expenses',
      {
        'id': item.id,
        'trip_id': item.tripId,
        'payload_json': jsonEncode(item.toJson()),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteExpense(String id) async {
    final db = await _open();
    if (db == null) return;
    await db.delete('local_expenses', where: 'id = ?', whereArgs: [id]);
  }

  // --- Packing ---
  Future<List<PackingItemModel>> loadPacking(String tripId) async {
    final db = await _open();
    if (db == null) return const [];
    final rows = await db.query(
      'local_packing',
      where: 'trip_id = ?',
      whereArgs: [tripId],
      orderBy: 'sort_order ASC',
    );
    return rows
        .map(
          (r) => PackingItemModel.fromJson(
            jsonDecode(r['payload_json'] as String) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Future<void> replacePackingForTrip(
    String tripId,
    List<PackingItemModel> items,
  ) async {
    final db = await _open();
    if (db == null) return;
    await db.transaction((txn) async {
      await txn.delete(
        'local_packing',
        where: 'trip_id = ?',
        whereArgs: [tripId],
      );
      for (var i = 0; i < items.length; i++) {
        await txn.insert(
          'local_packing',
          {
            'id': items[i].id,
            'trip_id': tripId,
            'payload_json': jsonEncode(items[i].toJson()),
            'sort_order': i,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  // --- Bookings ---
  Future<List<BookingItemModel>> loadBookings(String tripId) async {
    final db = await _open();
    if (db == null) return const [];
    final rows = await db.query(
      'local_bookings',
      where: 'trip_id = ?',
      whereArgs: [tripId],
      orderBy: 'created_at DESC',
    );
    return rows
        .map(
          (r) => BookingItemModel.fromJson(
            jsonDecode(r['payload_json'] as String) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Future<void> saveBooking(BookingItemModel item) async {
    final db = await _open();
    if (db == null) return;
    await db.insert(
      'local_bookings',
      {
        'id': item.id,
        'trip_id': item.tripId,
        'payload_json': jsonEncode(item.toJson()),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBooking(String id) async {
    final db = await _open();
    if (db == null) return;
    await db.delete('local_bookings', where: 'id = ?', whereArgs: [id]);
  }

  // --- Favorites ---
  Future<Set<String>> loadFavorites() async {
    final db = await _open();
    if (db == null) return {};
    final rows = await db.query('local_favorites');
    return rows.map((r) => r['item_id'] as String).toSet();
  }

  Future<void> setFavorite(String itemId, bool favorited,
      {String itemType = 'trip'}) async {
    final db = await _open();
    if (db == null) return;
    if (favorited) {
      await db.insert(
        'local_favorites',
        {'item_id': itemId, 'item_type': itemType},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await db.delete(
        'local_favorites',
        where: 'item_id = ?',
        whereArgs: [itemId],
      );
    }
  }

  // --- Offline Map Packs ---
  Future<Map<String, ({String path, int sizeBytes})>>
      loadDownloadedPacks() async {
    final db = await _open();
    if (db == null) return {};
    final rows = await db.query('local_offline_packs');
    return {
      for (final r in rows)
        r['pack_id'] as String: (
          path: r['local_file_path'] as String,
          sizeBytes: r['size_bytes'] as int,
        ),
    };
  }

  Future<void> saveDownloadedPack({
    required String packId,
    required String localFilePath,
    required int sizeBytes,
    required String version,
  }) async {
    final db = await _open();
    if (db == null) return;
    await db.insert(
      'local_offline_packs',
      {
        'pack_id': packId,
        'local_file_path': localFilePath,
        'size_bytes': sizeBytes,
        'version': version,
        'downloaded_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeDownloadedPack(String packId) async {
    final db = await _open();
    if (db == null) return;
    await db.delete(
      'local_offline_packs',
      where: 'pack_id = ?',
      whereArgs: [packId],
    );
  }

  // --- Sync Outbox ---
  Future<void> enqueueMutation({
    required String tripId,
    required String operation,
    required String activityId,
    required Map<String, dynamic> payload,
  }) async {
    final db = await _open();
    if (db == null) return;
    await db.insert('sync_outbox', {
      'trip_id': tripId,
      'operation': operation,
      'activity_id': activityId,
      'payload_json': jsonEncode(payload),
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> pendingMutationsForTrip(
    String tripId,
  ) async {
    final db = await _open();
    if (db == null) return const [];
    return db.query(
      'sync_outbox',
      where: 'trip_id = ?',
      whereArgs: [tripId],
      orderBy: 'id ASC',
    );
  }

  Future<void> clearMutations(List<int> ids) async {
    if (ids.isEmpty) return;
    final db = await _open();
    if (db == null) return;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.delete('sync_outbox', where: 'id IN ($placeholders)', whereArgs: ids);
  }
}

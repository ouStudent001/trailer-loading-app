import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:trailer_loading_app/database/app_repository.dart';
import 'package:trailer_loading_app/models/app_models.dart';

class DatabaseHelper implements AppRepository {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static const String databaseName = 'trailer_loading.db';
  static const int databaseVersion = 3;
  static const String deliveredStatus = 'delivered';

  Future<Database>? _databaseFuture;

  Future<Database> get database => _databaseFuture ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final databasePath = path.join(await getDatabasesPath(), databaseName);

    return openDatabase(
      databasePath,
      version: databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE pallets ADD COLUMN side TEXT NOT NULL "
            "DEFAULT 'Driver Side'",
          );
          await db.execute(
            "ALTER TABLE pallets ADD COLUMN position TEXT NOT NULL "
            "DEFAULT 'Tail'",
          );
          await db.execute(
            'ALTER TABLE pallets ADD COLUMN stack_level INTEGER',
          );
          await db.execute(
            'ALTER TABLE pallets ADD COLUMN pallet_number INTEGER NOT NULL '
            'DEFAULT 0',
          );
          await db.execute('''
            UPDATE pallets
            SET pallet_number = (
              SELECT COUNT(*)
              FROM pallets AS earlier_pallet
              INNER JOIN delivery_stops AS earlier_stop
                ON earlier_stop.stop_id = earlier_pallet.stop_id
              INNER JOIN delivery_stops AS current_stop
                ON current_stop.stop_id = pallets.stop_id
              WHERE earlier_stop.trailer_id = current_stop.trailer_id
                AND earlier_pallet.pallet_id <= pallets.pallet_id
            )
          ''');
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE tractor_units (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              registration TEXT NOT NULL COLLATE NOCASE UNIQUE,
              status TEXT NOT NULL DEFAULT 'Available',
              is_archived INTEGER NOT NULL DEFAULT 0,
              is_deleted INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute(
            'ALTER TABLE trailers ADD COLUMN tractor_unit_id INTEGER',
          );
          await db.execute(
            'ALTER TABLE trailers ADD COLUMN is_archived INTEGER NOT NULL '
            'DEFAULT 0',
          );
          await db.execute(
            'ALTER TABLE trailers ADD COLUMN is_deleted INTEGER NOT NULL '
            'DEFAULT 0',
          );
          await db.execute(
            'ALTER TABLE pallets ADD COLUMN is_archived INTEGER NOT NULL '
            'DEFAULT 0',
          );
          await db.execute(
            'ALTER TABLE pallets ADD COLUMN is_deleted INTEGER NOT NULL '
            'DEFAULT 0',
          );
          await _createHistoryTables(db);
          await db.execute('''
            INSERT INTO pallet_history (
              pallet_id, trailer_id, trailer_name, tractor_unit_id,
              tractor_registration, pallet_status, event_type, occurred_at
            )
            SELECT
              p.pallet_id, t.id, t.trailer_name, t.tractor_unit_id,
              u.registration, p.status, 'record_imported',
              p.last_updated_date
            FROM pallets AS p
            INNER JOIN delivery_stops AS s ON s.stop_id = p.stop_id
            INNER JOIN trailers AS t ON t.id = s.trailer_id
            LEFT JOIN tractor_units AS u ON u.id = t.tractor_unit_id
          ''');
        }
      },
    );
  }

  Future<int> insertTrailer(Trailer trailer) async {
    return (await database).insert('trailers', trailer.toMap());
  }

  Future<void> initialize() async {
    final db = await database;
    await db.transaction((transaction) async {
      for (final trailer in _defaultTrailers) {
        await transaction.insert(
          'trailers',
          trailer.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  static const List<Trailer> _defaultTrailers = [
    Trailer(
      id: 4,
      trailerName: 'Trailer 04',
      defaultRun: false,
      currentLocation: '',
    ),
    Trailer(
      id: 12,
      trailerName: 'Trailer 12',
      defaultRun: false,
      currentLocation: '',
    ),
  ];

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE trailers (
        id INTEGER PRIMARY KEY,
        trailer_name TEXT NOT NULL,
        default_run INTEGER NOT NULL CHECK (default_run IN (0, 1)),
        current_location TEXT NOT NULL,
        tractor_unit_id INTEGER,
        is_archived INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE tractor_units (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        registration TEXT NOT NULL COLLATE NOCASE UNIQUE,
        status TEXT NOT NULL DEFAULT 'Available',
        is_archived INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE delivery_stops (
        stop_id INTEGER PRIMARY KEY,
        trailer_id INTEGER NOT NULL,
        address TEXT NOT NULL,
        status TEXT NOT NULL,
        FOREIGN KEY (trailer_id) REFERENCES trailers (id)
          ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE pallets (
        pallet_id INTEGER PRIMARY KEY,
        stop_id INTEGER NOT NULL,
        status TEXT NOT NULL,
        last_updated_date TEXT NOT NULL,
        side TEXT NOT NULL DEFAULT 'Driver Side',
        position TEXT NOT NULL DEFAULT 'Tail',
        stack_level INTEGER,
        pallet_number INTEGER NOT NULL DEFAULT 0,
        is_archived INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (stop_id) REFERENCES delivery_stops (stop_id)
          ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX delivery_stops_trailer_id '
      'ON delivery_stops (trailer_id)',
    );
    await db.execute('CREATE INDEX pallets_stop_id ON pallets (stop_id)');
    await _createHistoryTables(db);

    for (final trailer in _defaultTrailers) {
      await db.insert('trailers', trailer.toMap());
    }

    final now = DateTime.now().toIso8601String();
    for (final trailer in _defaultTrailers) {
      var palletNumber = 0;
      for (var stopNumber = 1; stopNumber <= 2; stopNumber++) {
        final stopId = await db.insert('delivery_stops', {
          'trailer_id': trailer.id,
          'address': '${trailer.trailerName} - Delivery Stop $stopNumber',
          'status': 'pending',
        });

        for (var palletIndex = 0; palletIndex < 2; palletIndex++) {
          palletNumber++;
          final palletId = await db.insert('pallets', {
            'stop_id': stopId,
            'status': 'undelivered',
            'last_updated_date': now,
            'side': 'Driver Side',
            'position': 'Bulkhead',
            'stack_level': 1,
            'pallet_number': palletNumber,
          });
          await db.insert('pallet_history', {
            'pallet_id': palletId,
            'trailer_id': trailer.id,
            'trailer_name': trailer.trailerName,
            'tractor_unit_id': null,
            'tractor_registration': null,
            'pallet_status': 'undelivered',
            'event_type': 'pallet_created',
            'occurred_at': now,
          });
        }
      }
    }
  }

  static Future<void> _createHistoryTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pallet_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pallet_id INTEGER NOT NULL,
        trailer_id INTEGER,
        trailer_name TEXT NOT NULL,
        tractor_unit_id INTEGER,
        tractor_registration TEXT,
        pallet_status TEXT NOT NULL,
        event_type TEXT NOT NULL,
        occurred_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS pallet_history_pallet_id '
      'ON pallet_history (pallet_id, occurred_at, id)',
    );
  }

  Future<int> insertDeliveryStop(DeliveryStop stop) async {
    return (await database).insert('delivery_stops', stop.toMap());
  }

  Future<int> insertPallet(Pallet pallet) async {
    final db = await database;
    return db.transaction((transaction) async {
      final id = await transaction.insert('pallets', pallet.toMap());
      await _recordPalletHistory(
        transaction,
        palletId: pallet.palletId,
        eventType: 'pallet_inserted',
        occurredAt: pallet.lastUpdatedDate,
      );
      return id;
    });
  }

  @override
  Future<int> createTrailer({
    required String trailerName,
    required bool defaultRun,
    required String currentLocation,
  }) async {
    return (await database).insert('trailers', {
      'trailer_name': trailerName.trim(),
      'default_run': defaultRun ? 1 : 0,
      'current_location': currentLocation,
    });
  }

  @override
  Future<void> createPallet({
    required int trailerId,
    required int palletId,
    required String address,
    required String status,
    required DateTime lastUpdatedDate,
  }) async {
    final db = await database;
    await db.transaction((transaction) async {
      final trailers = await transaction.query(
        'trailers',
        columns: ['id'],
        where: 'id = ? AND is_archived = 0 AND is_deleted = 0',
        whereArgs: [trailerId],
        limit: 1,
      );
      if (trailers.isEmpty) {
        throw StateError('Trailer $trailerId does not exist or is inactive.');
      }
      final stops = await transaction.query(
        'delivery_stops',
        columns: ['stop_id'],
        where: 'trailer_id = ? AND address = ?',
        whereArgs: [trailerId, address],
        limit: 1,
      );
      final stopId = stops.isNotEmpty
          ? stops.first['stop_id'] as int
          : await transaction.insert('delivery_stops', {
              'trailer_id': trailerId,
              'address': address,
              'status': 'pending',
            });
      final sequenceRows = await transaction.rawQuery(
        '''
        SELECT COALESCE(MAX(p.pallet_number), 0) + 1 AS next_pallet_number
        FROM pallets AS p
        INNER JOIN delivery_stops AS s ON s.stop_id = p.stop_id
        WHERE s.trailer_id = ?
        ''',
        [trailerId],
      );

      await transaction.insert('pallets', {
        'pallet_id': palletId,
        'stop_id': stopId,
        'status': status,
        'last_updated_date': lastUpdatedDate.toIso8601String(),
        'side': 'Driver Side',
        'position': 'Tail',
        'stack_level': null,
        'pallet_number': sequenceRows.first['next_pallet_number'] as int,
      });
      await _recordPalletHistory(
        transaction,
        palletId: palletId,
        eventType: 'pallet_created',
        occurredAt: lastUpdatedDate,
      );
    });
  }

  @override
  Future<List<Trailer>> getTrailers({bool includeInactive = false}) async {
    final rows = await (await database).query(
      'trailers',
      where: includeInactive ? null : 'is_archived = 0 AND is_deleted = 0',
      orderBy: 'trailer_name COLLATE NOCASE',
    );
    return rows.map(Trailer.fromMap).toList();
  }

  @override
  Future<void> setTrailerTractorUnit({
    required int trailerId,
    required int? tractorUnitId,
    required DateTime changedAt,
  }) async {
    final db = await database;
    await db.transaction((transaction) async {
      if (tractorUnitId != null) {
        final units = await transaction.query(
          'tractor_units',
          columns: ['id'],
          where: 'id = ? AND is_archived = 0 AND is_deleted = 0',
          whereArgs: [tractorUnitId],
          limit: 1,
        );
        if (units.isEmpty) {
          throw StateError(
            'Tractor unit $tractorUnitId does not exist or is inactive.',
          );
        }
      }
      final updated = await transaction.update(
        'trailers',
        {'tractor_unit_id': tractorUnitId},
        where: 'id = ? AND is_archived = 0 AND is_deleted = 0',
        whereArgs: [trailerId],
      );
      if (updated == 0) throw StateError('Trailer $trailerId is inactive.');
      await _recordTrailerPalletHistory(
        transaction,
        trailerId: trailerId,
        eventType: 'tractor_assignment_changed',
        occurredAt: changedAt,
      );
    });
  }

  @override
  Future<void> archiveTrailer(int trailerId) =>
      _setTrailerLifecycle(trailerId, archived: true);

  @override
  Future<void> deleteTrailer(int trailerId) =>
      _setTrailerLifecycle(trailerId, deleted: true);

  @override
  Future<void> restoreTrailer(int trailerId) =>
      _setTrailerLifecycle(trailerId, archived: false, deleted: false);

  Future<void> _setTrailerLifecycle(
    int trailerId, {
    bool archived = false,
    bool deleted = false,
  }) async {
    final db = await database;
    await db.transaction((transaction) async {
      final updated = await transaction.update(
        'trailers',
        {'is_archived': archived ? 1 : 0, 'is_deleted': deleted ? 1 : 0},
        where: 'id = ?',
        whereArgs: [trailerId],
      );
      if (updated == 0) throw StateError('Trailer $trailerId does not exist.');
      await _recordTrailerPalletHistory(
        transaction,
        trailerId: trailerId,
        eventType: deleted
            ? 'trailer_deleted'
            : archived
            ? 'trailer_archived'
            : 'trailer_restored',
        occurredAt: DateTime.now(),
      );
    });
  }

  @override
  Future<List<TractorUnit>> getTractorUnits({
    bool includeInactive = false,
  }) async {
    final rows = await (await database).query(
      'tractor_units',
      where: includeInactive ? null : 'is_archived = 0 AND is_deleted = 0',
      orderBy: 'registration COLLATE NOCASE',
    );
    return rows.map(TractorUnit.fromMap).toList();
  }

  @override
  Future<int> createTractorUnit({
    required String registration,
    required String status,
  }) async {
    final value = registration.trim();
    if (value.isEmpty) {
      throw ArgumentError.value(
        registration,
        'registration',
        'Must not be empty.',
      );
    }
    if (status.trim().isEmpty) {
      throw ArgumentError.value(status, 'status', 'Must not be empty.');
    }
    return (await database).insert('tractor_units', {
      'registration': value,
      'status': status.trim(),
    });
  }

  @override
  Future<int> updateTractorUnit({
    required int tractorUnitId,
    required String registration,
    required String status,
    required DateTime changedAt,
  }) async {
    final value = registration.trim();
    if (value.isEmpty) {
      throw ArgumentError.value(
        registration,
        'registration',
        'Must not be empty.',
      );
    }
    if (status.trim().isEmpty) {
      throw ArgumentError.value(status, 'status', 'Must not be empty.');
    }
    final db = await database;
    return db.transaction((transaction) async {
      final updated = await transaction.update(
        'tractor_units',
        {'registration': value, 'status': status.trim()},
        where: 'id = ? AND is_archived = 0 AND is_deleted = 0',
        whereArgs: [tractorUnitId],
      );
      if (updated > 0) {
        await _recordTractorPalletHistory(
          transaction,
          tractorUnitId: tractorUnitId,
          eventType: 'tractor_unit_updated',
          occurredAt: changedAt,
        );
      } else {
        throw StateError(
          'Tractor unit $tractorUnitId does not exist or is inactive.',
        );
      }
      return updated;
    });
  }

  @override
  Future<void> archiveTractorUnit(int tractorUnitId) =>
      _setTractorLifecycle(tractorUnitId, archived: true);

  @override
  Future<void> deleteTractorUnit(int tractorUnitId) =>
      _setTractorLifecycle(tractorUnitId, deleted: true);

  @override
  Future<void> restoreTractorUnit(int tractorUnitId) =>
      _setTractorLifecycle(tractorUnitId, archived: false, deleted: false);

  Future<void> _setTractorLifecycle(
    int tractorUnitId, {
    bool archived = false,
    bool deleted = false,
  }) async {
    final db = await database;
    await db.transaction((transaction) async {
      final assignedTrailers = await transaction.query(
        'trailers',
        columns: ['id'],
        where: 'tractor_unit_id = ?',
        whereArgs: [tractorUnitId],
      );
      await _recordTractorPalletHistory(
        transaction,
        tractorUnitId: tractorUnitId,
        eventType: deleted
            ? 'tractor_unit_deleted'
            : archived
            ? 'tractor_unit_archived'
            : 'tractor_unit_restored',
        occurredAt: DateTime.now(),
      );
      final updated = await transaction.update(
        'tractor_units',
        {'is_archived': archived ? 1 : 0, 'is_deleted': deleted ? 1 : 0},
        where: 'id = ?',
        whereArgs: [tractorUnitId],
      );
      if (updated == 0) {
        throw StateError('Tractor unit $tractorUnitId does not exist.');
      }
      if (archived || deleted) {
        await transaction.update(
          'trailers',
          {'tractor_unit_id': null},
          where: 'tractor_unit_id = ?',
          whereArgs: [tractorUnitId],
        );
        for (final trailer in assignedTrailers) {
          await _recordTrailerPalletHistory(
            transaction,
            trailerId: trailer['id'] as int,
            eventType: 'tractor_unassigned',
            occurredAt: DateTime.now(),
          );
        }
      }
    });
  }

  Future<List<DeliveryStop>> getDeliveryStops({int? trailerId}) async {
    final rows = await (await database).query(
      'delivery_stops',
      where: trailerId == null ? null : 'trailer_id = ?',
      whereArgs: trailerId == null ? null : [trailerId],
    );
    return rows.map(DeliveryStop.fromMap).toList();
  }

  @override
  Future<List<DeliveryStopWithPallets>> getDeliveryStopsWithPallets(
    int trailerId,
  ) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT
        s.stop_id AS stop_id,
        s.trailer_id AS trailer_id,
        s.address AS address,
        s.status AS stop_status,
        p.pallet_id AS pallet_id,
        p.stop_id AS pallet_stop_id,
        p.status AS pallet_status,
        p.last_updated_date AS last_updated_date,
        p.side AS side,
        p.position AS position,
        p.stack_level AS stack_level,
        p.pallet_number AS pallet_number,
        p.is_archived AS is_archived,
        p.is_deleted AS is_deleted
      FROM delivery_stops AS s
      INNER JOIN trailers AS t ON t.id = s.trailer_id
      LEFT JOIN pallets AS p
        ON p.stop_id = s.stop_id
        AND p.is_archived = 0 AND p.is_deleted = 0
      WHERE s.trailer_id = ?
        AND t.is_archived = 0 AND t.is_deleted = 0
      ORDER BY s.stop_id, p.pallet_number, p.pallet_id
      ''',
      [trailerId],
    );

    final grouped = <int, DeliveryStopWithPallets>{};
    for (final row in rows) {
      final stopId = row['stop_id'] as int;
      final existing = grouped[stopId];
      final stop =
          existing?.stop ??
          DeliveryStop(
            stopId: stopId,
            trailerId: row['trailer_id'] as int,
            address: row['address'] as String,
            status: row['stop_status'] as String,
          );
      final pallets = existing?.pallets ?? <Pallet>[];

      if (row['pallet_id'] != null) {
        pallets.add(
          Pallet(
            palletId: row['pallet_id'] as int,
            stopId: row['pallet_stop_id'] as int,
            status: row['pallet_status'] as String,
            lastUpdatedDate: DateTime.parse(row['last_updated_date'] as String),
            side: row['side'] as String,
            position: row['position'] as String,
            stackLevel: row['stack_level'] as int?,
            palletNumber: row['pallet_number'] as int,
            isArchived: row['is_archived'] == 1,
            isDeleted: row['is_deleted'] == 1,
          ),
        );
      }

      grouped[stopId] = DeliveryStopWithPallets(stop: stop, pallets: pallets);
    }

    return grouped.values.toList();
  }

  @override
  Future<List<PalletWithTrailer>> getLeftoverPallets() async {
    final rows = await (await database).rawQuery('''
      SELECT
        p.pallet_id,
        p.stop_id,
        p.status,
        p.last_updated_date,
        p.side,
        p.position,
        p.stack_level,
        p.pallet_number,
        s.address,
        t.id AS trailer_id,
        t.trailer_name
      FROM pallets AS p
      INNER JOIN delivery_stops AS s ON s.stop_id = p.stop_id
      INNER JOIN trailers AS t ON t.id = s.trailer_id
      WHERE LOWER(p.status) IN ('returned', 'undelivered')
        AND p.is_archived = 0 AND p.is_deleted = 0
        AND t.is_archived = 0 AND t.is_deleted = 0
      ORDER BY
        t.trailer_name,
        s.stop_id,
        p.pallet_number,
        p.pallet_id
      ''');

    return rows
        .map(
          (row) => PalletWithTrailer(
            pallet: Pallet.fromMap(row),
            address: row['address'] as String,
            trailerId: row['trailer_id'] as int,
            trailerName: row['trailer_name'] as String,
          ),
        )
        .toList();
  }

  @override
  Future<List<PalletWithTrailer>> getManagedPallets({
    bool includeInactive = false,
  }) async {
    final rows = await (await database).rawQuery('''
      SELECT
        p.pallet_id, p.stop_id, p.status, p.last_updated_date,
        p.side, p.position, p.stack_level, p.pallet_number,
        p.is_archived, p.is_deleted,
        s.address, t.id AS trailer_id, t.trailer_name,
        (t.is_archived != 0 OR t.is_deleted != 0) AS trailer_inactive
      FROM pallets AS p
      INNER JOIN delivery_stops AS s ON s.stop_id = p.stop_id
      INNER JOIN trailers AS t ON t.id = s.trailer_id
      ${includeInactive ? '' : '''
        WHERE p.is_archived = 0 AND p.is_deleted = 0
          AND t.is_archived = 0 AND t.is_deleted = 0
      '''}
      ORDER BY t.trailer_name COLLATE NOCASE, p.pallet_number, p.pallet_id
    ''');
    return rows
        .map(
          (row) => PalletWithTrailer(
            pallet: Pallet.fromMap(row),
            address: row['address'] as String,
            trailerId: row['trailer_id'] as int,
            trailerName: row['trailer_name'] as String,
            isTrailerInactive: row['trailer_inactive'] == 1,
          ),
        )
        .toList();
  }

  @override
  Future<void> archivePallets(List<int> palletIds) =>
      _setPalletLifecycle(palletIds, archived: true);

  @override
  Future<void> deletePallets(List<int> palletIds) =>
      _setPalletLifecycle(palletIds, deleted: true);

  @override
  Future<void> restorePallets(List<int> palletIds) =>
      _setPalletLifecycle(palletIds, archived: false, deleted: false);

  Future<void> _setPalletLifecycle(
    List<int> palletIds, {
    bool archived = false,
    bool deleted = false,
  }) async {
    if (palletIds.isEmpty) return;
    final ids = palletIds.toSet().toList();
    final placeholders = List.filled(ids.length, '?').join(', ');
    final db = await database;
    await db.transaction((transaction) async {
      final rows = await transaction.rawQuery(
        'SELECT pallet_id FROM pallets WHERE pallet_id IN ($placeholders)',
        ids,
      );
      if (rows.length != ids.length) {
        throw StateError('One or more selected pallets do not exist.');
      }
      await transaction.update(
        'pallets',
        {'is_archived': archived ? 1 : 0, 'is_deleted': deleted ? 1 : 0},
        where: 'pallet_id IN ($placeholders)',
        whereArgs: ids,
      );
      final eventType = deleted
          ? 'pallet_deleted'
          : archived
          ? 'pallet_archived'
          : 'pallet_restored';
      for (final id in ids) {
        await _recordPalletHistory(
          transaction,
          palletId: id,
          eventType: eventType,
          occurredAt: DateTime.now(),
        );
      }
    });
  }

  @override
  Future<List<PalletHistoryEvent>> getPalletHistory(int palletId) async {
    final rows = await (await database).query(
      'pallet_history',
      where: 'pallet_id = ?',
      whereArgs: [palletId],
      orderBy: 'occurred_at DESC, id DESC',
    );
    return rows.map(PalletHistoryEvent.fromMap).toList();
  }

  Future<void> _recordPalletHistory(
    DatabaseExecutor transaction, {
    required int palletId,
    required String eventType,
    required DateTime occurredAt,
  }) async {
    final rows = await transaction.rawQuery(
      '''
      SELECT
        t.id AS trailer_id, t.trailer_name, t.tractor_unit_id,
        u.registration AS tractor_registration, p.status AS pallet_status
      FROM pallets AS p
      INNER JOIN delivery_stops AS s ON s.stop_id = p.stop_id
      INNER JOIN trailers AS t ON t.id = s.trailer_id
      LEFT JOIN tractor_units AS u ON u.id = t.tractor_unit_id
      WHERE p.pallet_id = ?
      ''',
      [palletId],
    );
    if (rows.isEmpty) {
      throw StateError('Pallet $palletId does not exist.');
    }
    final row = rows.first;
    await transaction.insert('pallet_history', {
      'pallet_id': palletId,
      'trailer_id': row['trailer_id'],
      'trailer_name': row['trailer_name'],
      'tractor_unit_id': row['tractor_unit_id'],
      'tractor_registration': row['tractor_registration'],
      'pallet_status': row['pallet_status'],
      'event_type': eventType,
      'occurred_at': occurredAt.toIso8601String(),
    });
  }

  Future<void> _recordTrailerPalletHistory(
    DatabaseExecutor transaction, {
    required int trailerId,
    required String eventType,
    required DateTime occurredAt,
  }) async {
    final rows = await transaction.rawQuery(
      '''
      SELECT p.pallet_id
      FROM pallets AS p
      INNER JOIN delivery_stops AS s ON s.stop_id = p.stop_id
      WHERE s.trailer_id = ?
      ''',
      [trailerId],
    );
    for (final row in rows) {
      await _recordPalletHistory(
        transaction,
        palletId: row['pallet_id'] as int,
        eventType: eventType,
        occurredAt: occurredAt,
      );
    }
  }

  Future<void> _recordTractorPalletHistory(
    DatabaseExecutor transaction, {
    required int tractorUnitId,
    required String eventType,
    required DateTime occurredAt,
  }) async {
    final rows = await transaction.rawQuery(
      '''
      SELECT p.pallet_id
      FROM pallets AS p
      INNER JOIN delivery_stops AS s ON s.stop_id = p.stop_id
      INNER JOIN trailers AS t ON t.id = s.trailer_id
      WHERE t.tractor_unit_id = ?
      ''',
      [tractorUnitId],
    );
    for (final row in rows) {
      await _recordPalletHistory(
        transaction,
        palletId: row['pallet_id'] as int,
        eventType: eventType,
        occurredAt: occurredAt,
      );
    }
  }

  Future<List<Pallet>> getUndeliveredPallets({int? trailerId}) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT
        p.pallet_id,
        p.stop_id,
        p.status,
        p.last_updated_date,
        p.side,
        p.position,
        p.stack_level,
        p.pallet_number
      FROM pallets AS p
      INNER JOIN delivery_stops AS s ON s.stop_id = p.stop_id
      INNER JOIN trailers AS t ON t.id = s.trailer_id
      WHERE LOWER(p.status) != ?
        AND p.is_archived = 0 AND p.is_deleted = 0
        AND t.is_archived = 0 AND t.is_deleted = 0
      ${trailerId == null ? '' : 'AND s.trailer_id = ?'}
      ORDER BY p.pallet_number, p.pallet_id
      ''',
      trailerId == null ? [deliveredStatus] : [deliveredStatus, trailerId],
    );
    return rows.map(Pallet.fromMap).toList();
  }

  @override
  Future<int> updatePalletStatus({
    required int palletId,
    required String status,
    required DateTime lastUpdatedDate,
  }) async {
    final db = await database;
    return db.transaction((transaction) async {
      final changed = await transaction.update(
        'pallets',
        {
          'status': status,
          'last_updated_date': lastUpdatedDate.toIso8601String(),
        },
        where: 'pallet_id = ? AND is_archived = 0 AND is_deleted = 0',
        whereArgs: [palletId],
      );
      if (changed > 0) {
        await _recordPalletHistory(
          transaction,
          palletId: palletId,
          eventType: 'status_changed',
          occurredAt: lastUpdatedDate,
        );
      }
      return changed;
    });
  }

  @override
  Future<int> updatePalletLayout({
    required int palletId,
    required String side,
    required String position,
    required int? stackLevel,
    required int palletNumber,
  }) async {
    final db = await database;
    return db.transaction((transaction) async {
      final changed = await transaction.update(
        'pallets',
        {
          'side': side,
          'position': position,
          'stack_level': stackLevel,
          'pallet_number': palletNumber,
        },
        where: 'pallet_id = ? AND is_archived = 0 AND is_deleted = 0',
        whereArgs: [palletId],
      );
      if (changed > 0) {
        final rows = await transaction.query(
          'pallets',
          columns: ['last_updated_date'],
          where: 'pallet_id = ?',
          whereArgs: [palletId],
        );
        await _recordPalletHistory(
          transaction,
          palletId: palletId,
          eventType: 'layout_updated',
          occurredAt: DateTime.parse(rows.first['last_updated_date'] as String),
        );
      }
      return changed;
    });
  }

  @override
  Future<int> updateTrailerSettings({
    required int trailerId,
    required bool defaultRun,
    required String currentLocation,
  }) async {
    return (await database).update(
      'trailers',
      {'default_run': defaultRun ? 1 : 0, 'current_location': currentLocation},
      where: 'id = ?',
      whereArgs: [trailerId],
    );
  }

  Future<int> rolloverUndeliveredPallets({
    required int fromTrailerId,
    required int toTrailerId,
  }) async {
    if (fromTrailerId == toTrailerId) {
      throw ArgumentError.value(
        toTrailerId,
        'toTrailerId',
        'Must differ from fromTrailerId.',
      );
    }

    final db = await database;
    return db.transaction((transaction) async {
      final targetTrailer = await transaction.query(
        'trailers',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [toTrailerId],
        limit: 1,
      );
      if (targetTrailer.isEmpty) {
        throw StateError('Target trailer $toTrailerId does not exist.');
      }

      final sourceStops = await transaction.rawQuery(
        '''
        SELECT DISTINCT s.stop_id, s.address, s.status
        FROM delivery_stops AS s
        INNER JOIN pallets AS p ON p.stop_id = s.stop_id
        WHERE s.trailer_id = ? AND LOWER(p.status) != ?
        ORDER BY s.stop_id
        ''',
        [fromTrailerId, deliveredStatus],
      );

      var transferredPalletCount = 0;
      for (final stop in sourceStops) {
        final palletRows = await transaction.query(
          'pallets',
          columns: ['pallet_id'],
          where: 'stop_id = ? AND LOWER(status) != ?',
          whereArgs: [stop['stop_id'], deliveredStatus],
        );
        final newStopId = await transaction.insert('delivery_stops', {
          'trailer_id': toTrailerId,
          'address': stop['address'],
          'status': stop['status'],
        });

        transferredPalletCount += await transaction.update(
          'pallets',
          {'stop_id': newStopId},
          where: 'stop_id = ? AND LOWER(status) != ?',
          whereArgs: [stop['stop_id'], deliveredStatus],
        );
        for (final row in palletRows) {
          await _recordPalletHistory(
            transaction,
            palletId: row['pallet_id'] as int,
            eventType: 'trailer_assignment_changed',
            occurredAt: DateTime.now(),
          );
        }
      }

      return transferredPalletCount;
    });
  }

  @override
  Future<int> rolloverPallets({
    required List<int> palletIds,
    int? targetTrailerId,
    String? newTrailerName,
    bool newTrailerDefaultRun = false,
    String newTrailerLocation = '',
    required DateTime lastUpdatedDate,
  }) async {
    if (palletIds.isEmpty) {
      throw ArgumentError.value(palletIds, 'palletIds', 'Must not be empty.');
    }
    if ((targetTrailerId == null) == (newTrailerName == null)) {
      throw ArgumentError(
        'Specify exactly one of targetTrailerId or newTrailerName.',
      );
    }
    if (newTrailerName != null && newTrailerName.trim().isEmpty) {
      throw ArgumentError.value(
        newTrailerName,
        'newTrailerName',
        'Must not be empty.',
      );
    }

    final uniquePalletIds = palletIds.toSet().toList();
    final db = await database;
    return db.transaction((transaction) async {
      final int resolvedTargetTrailerId;
      if (newTrailerName != null) {
        resolvedTargetTrailerId = await transaction.insert('trailers', {
          'trailer_name': newTrailerName.trim(),
          'default_run': newTrailerDefaultRun ? 1 : 0,
          'current_location': newTrailerLocation,
        });
      } else {
        final targetTrailer = await transaction.query(
          'trailers',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [targetTrailerId],
          limit: 1,
        );
        if (targetTrailer.isEmpty) {
          throw StateError('Target trailer $targetTrailerId does not exist.');
        }
        resolvedTargetTrailerId = targetTrailerId!;
      }

      final placeholders = List.filled(uniquePalletIds.length, '?').join(', ');
      final eligibleRows = await transaction.rawQuery('''
        SELECT p.pallet_id, p.stop_id, s.address, s.status AS stop_status
        FROM pallets AS p
        INNER JOIN delivery_stops AS s ON s.stop_id = p.stop_id
        WHERE p.pallet_id IN ($placeholders)
          AND LOWER(p.status) IN ('returned', 'undelivered')
        ''', uniquePalletIds);

      if (eligibleRows.length != uniquePalletIds.length) {
        throw StateError(
          'One or more selected pallets no longer exist or are not eligible '
          'for rollover.',
        );
      }

      final palletsByStop = <int, List<Map<String, Object?>>>{};
      for (final row in eligibleRows) {
        final sourceStopId = row['stop_id'] as int;
        palletsByStop.putIfAbsent(sourceStopId, () => []).add(row);
      }

      for (final entry in palletsByStop.entries) {
        final firstPallet = entry.value.first;
        final targetStopId = await transaction.insert('delivery_stops', {
          'trailer_id': resolvedTargetTrailerId,
          'address': firstPallet['address'],
          'status': firstPallet['stop_status'],
        });

        for (final row in entry.value) {
          await transaction.update(
            'pallets',
            {
              'stop_id': targetStopId,
              'last_updated_date': lastUpdatedDate.toIso8601String(),
            },
            where: 'pallet_id = ?',
            whereArgs: [row['pallet_id']],
          );
          await _recordPalletHistory(
            transaction,
            palletId: row['pallet_id'] as int,
            eventType: 'trailer_assignment_changed',
            occurredAt: lastUpdatedDate,
          );
        }
      }

      return resolvedTargetTrailerId;
    });
  }

  Future<void> close() async {
    final dbFuture = _databaseFuture;
    if (dbFuture == null) {
      return;
    }

    final db = await dbFuture;
    await db.close();
    _databaseFuture = null;
  }
}

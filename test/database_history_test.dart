import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:trailer_loading_app/database/database_helper.dart';
import 'package:trailer_loading_app/models/app_models.dart';

void main() {
  final repository = DatabaseHelper.instance;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await repository.close();
    await deleteDatabase(
      path.join(await getDatabasesPath(), DatabaseHelper.databaseName),
    );
    await repository.initialize();
  });

  tearDown(() => repository.close());

  test('records baseline history for newly seeded pallets', () async {
    final events = await repository.getPalletHistory(1);
    expect(events, hasLength(1));
    expect(events.single.eventType, 'pallet_created');
    expect(events.single.trailerName, 'Trailer 04');
    expect(events.single.palletStatus, 'undelivered');
  });

  test(
    'supports direct record insertion and trailer setting updates',
    () async {
      final trailerId = await repository.insertTrailer(
        const Trailer(
          id: 89,
          trailerName: 'Extra Trailer',
          defaultRun: false,
          currentLocation: '',
        ),
      );
      expect(trailerId, 89);
      expect(
        await repository.updateTrailerSettings(
          trailerId: 89,
          defaultRun: true,
          currentLocation: 'Yard C',
        ),
        1,
      );
      final extraTrailer = (await repository.getTrailers()).singleWhere(
        (item) => item.id == 89,
      );
      expect(extraTrailer.defaultRun, true);
      expect(extraTrailer.currentLocation, 'Yard C');

      await repository.insertDeliveryStop(
        const DeliveryStop(
          stopId: 890,
          trailerId: 89,
          address: 'Extra Stop',
          status: 'pending',
        ),
      );
      await repository.insertPallet(
        Pallet(
          palletId: 891,
          stopId: 890,
          status: 'returned',
          lastUpdatedDate: DateTime.utc(2026),
        ),
      );
      expect(
        (await repository.getDeliveryStops(trailerId: 89)).single.stopId,
        890,
      );
      expect(
        (await repository.getLeftoverPallets())
            .singleWhere((item) => item.pallet.palletId == 891)
            .trailerName,
        'Extra Trailer',
      );
      expect(
        (await repository.getUndeliveredPallets(trailerId: 89)).single.palletId,
        891,
      );
      expect(
        (await repository.getPalletHistory(891)).single.eventType,
        'pallet_inserted',
      );
    },
  );

  test(
    'tracks pallet creation, status, layout and tractor assignment history',
    () async {
      final tractorId = await repository.createTractorUnit(
        registration: 'TR-001',
        status: 'Available',
      );
      final now = DateTime.utc(2026, 11, 16, 5);
      await repository.setTrailerTractorUnit(
        trailerId: 4,
        tractorUnitId: tractorId,
        changedAt: now,
      );
      await repository.createPallet(
        trailerId: 4,
        palletId: 901,
        address: '20 Main Street',
        status: 'undelivered',
        lastUpdatedDate: now,
      );

      await repository.updatePalletStatus(
        palletId: 901,
        status: 'returned',
        lastUpdatedDate: now.add(const Duration(minutes: 1)),
      );
      await repository.updatePalletLayout(
        palletId: 901,
        side: 'Passenger Side',
        position: 'Belly',
        stackLevel: 2,
        palletNumber: 3,
      );

      final history = await repository.getPalletHistory(901);
      expect(
        history.map((event) => event.eventType),
        containsAll(['pallet_created', 'status_changed', 'layout_updated']),
      );
      expect(history.first.trailerName, 'Trailer 04');
      expect(history.first.tractorUnitId, tractorId);
      expect(history.first.tractorRegistration, 'TR-001');
      expect(history.first.palletStatus, 'returned');
      final stops = await repository.getDeliveryStopsWithPallets(4);
      final pallet = stops
          .expand((stop) => stop.pallets)
          .singleWhere((item) => item.palletId == 901);
      expect(pallet.status, 'returned');
      expect(pallet.side, 'Passenger Side');
      expect(pallet.position, 'Belly');
      expect(pallet.stackLevel, 2);
    },
  );

  test(
    'supports unique tractor registrations, editing, and lifecycle restore',
    () async {
      final id = await repository.createTractorUnit(
        registration: 'TR-002',
        status: 'Available',
      );
      await expectLater(
        repository.createTractorUnit(
          registration: 'tr-002',
          status: 'Available',
        ),
        throwsA(isA<DatabaseException>()),
      );

      expect(
        await repository.updateTractorUnit(
          tractorUnitId: id,
          registration: 'TR-003',
          status: 'In service',
          changedAt: DateTime.utc(2026),
        ),
        1,
      );
      expect(
        (await repository.getTractorUnits()).single.registration,
        'TR-003',
      );

      await repository.archiveTractorUnit(id);
      expect(await repository.getTractorUnits(), isEmpty);
      expect(
        (await repository.getTractorUnits(
          includeInactive: true,
        )).single.isArchived,
        true,
      );
      await repository.restoreTractorUnit(id);
      await repository.deleteTractorUnit(id);
      expect(
        (await repository.getTractorUnits(
          includeInactive: true,
        )).single.isDeleted,
        true,
      );
      await repository.restoreTractorUnit(id);
      expect((await repository.getTractorUnits()).single.isDeleted, false);
    },
  );

  test(
    'archives, deletes, and restores individual and multiple pallets',
    () async {
      final now = DateTime.utc(2026);
      for (final id in [911, 912]) {
        await repository.createPallet(
          trailerId: 4,
          palletId: id,
          address: 'Stop $id',
          status: 'undelivered',
          lastUpdatedDate: now,
        );
      }

      await repository.archivePallets([911]);
      expect(
        (await repository.getManagedPallets()).any(
          (item) => item.pallet.palletId == 911,
        ),
        false,
      );
      expect(
        (await repository.getManagedPallets(
          includeInactive: true,
        )).singleWhere((item) => item.pallet.palletId == 911).pallet.isArchived,
        true,
      );
      await repository.restorePallets([911]);
      await repository.deletePallets([911, 912]);
      expect(
        (await repository.getManagedPallets(includeInactive: true))
            .where((item) => [911, 912].contains(item.pallet.palletId))
            .every((item) => item.pallet.isDeleted),
        true,
      );
      await repository.restorePallets([911, 912]);
      expect(
        (await repository.getManagedPallets())
            .where((item) => [911, 912].contains(item.pallet.palletId))
            .length,
        2,
      );
      expect(
        (await repository.getPalletHistory(
          911,
        )).map((event) => event.eventType),
        containsAll(['pallet_archived', 'pallet_deleted', 'pallet_restored']),
      );
    },
  );

  test(
    'preserves pallet records and assignment snapshots when trailer is inactive',
    () async {
      await repository.createPallet(
        trailerId: 4,
        palletId: 921,
        address: 'Preserved stop',
        status: 'undelivered',
        lastUpdatedDate: DateTime.utc(2026),
      );

      await repository.archiveTrailer(4);
      expect(
        (await repository.getTrailers()).any((trailer) => trailer.id == 4),
        false,
      );
      expect(
        (await repository.getManagedPallets()).any(
          (item) => item.pallet.palletId == 921,
        ),
        false,
      );
      expect(
        (await repository.getManagedPallets(
          includeInactive: true,
        )).singleWhere((item) => item.pallet.palletId == 921).isTrailerInactive,
        true,
      );
      expect(
        (await repository.getPalletHistory(
          921,
        )).map((event) => event.eventType),
        contains('trailer_archived'),
      );

      await repository.deleteTrailer(4);
      expect(
        (await repository.getTrailers(
          includeInactive: true,
        )).singleWhere((trailer) => trailer.id == 4).isDeleted,
        true,
      );
      await repository.restoreTrailer(4);
      expect(
        (await repository.getTrailers()).any((trailer) => trailer.id == 4),
        true,
      );
    },
  );

  test(
    'records new trailer assignments when pallets are rolled over',
    () async {
      await repository.createPallet(
        trailerId: 4,
        palletId: 931,
        address: 'Rollover stop',
        status: 'returned',
        lastUpdatedDate: DateTime.utc(2026),
      );
      final targetId = await repository.rolloverPallets(
        palletIds: [931],
        newTrailerName: 'Trailer New',
        lastUpdatedDate: DateTime.utc(2026, 11, 16, 6),
      );

      final history = await repository.getPalletHistory(931);
      expect(history.first.eventType, 'trailer_assignment_changed');
      expect(history.first.trailerId, targetId);
      expect(history.first.trailerName, 'Trailer New');
      final activePallet = (await repository.getManagedPallets()).singleWhere(
        (item) => item.pallet.palletId == 931,
      );
      expect(activePallet.trailerId, targetId);
    },
  );

  test('records assignments during the legacy rollover operation', () async {
    expect(
      await repository.rolloverUndeliveredPallets(
        fromTrailerId: 4,
        toTrailerId: 12,
      ),
      4,
    );
    final history = await repository.getPalletHistory(1);
    expect(history.first.eventType, 'trailer_assignment_changed');
    expect(history.first.trailerId, 12);
    expect(history.first.trailerName, 'Trailer 12');
  });

  test('migrates existing version-two pallets into history', () async {
    await repository.close();
    final databasePath = path.join(
      await getDatabasesPath(),
      DatabaseHelper.databaseName,
    );
    await deleteDatabase(databasePath);
    final oldDatabase = await databaseFactory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE trailers (
              id INTEGER PRIMARY KEY,
              trailer_name TEXT NOT NULL,
              default_run INTEGER NOT NULL,
              current_location TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE delivery_stops (
              stop_id INTEGER PRIMARY KEY,
              trailer_id INTEGER NOT NULL,
              address TEXT NOT NULL,
              status TEXT NOT NULL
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
              pallet_number INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.insert('trailers', {
            'id': 88,
            'trailer_name': 'Legacy Trailer',
            'default_run': 0,
            'current_location': 'Old Yard',
          });
          await db.insert('delivery_stops', {
            'stop_id': 880,
            'trailer_id': 88,
            'address': 'Legacy Stop',
            'status': 'pending',
          });
          await db.insert('pallets', {
            'pallet_id': 881,
            'stop_id': 880,
            'status': 'returned',
            'last_updated_date': '2026-01-01T00:00:00.000Z',
            'side': 'Driver Side',
            'position': 'Tail',
            'stack_level': null,
            'pallet_number': 1,
          });
        },
      ),
    );
    await oldDatabase.close();

    final history = await repository.getPalletHistory(881);
    expect(history, hasLength(1));
    expect(history.single.eventType, 'record_imported');
    expect(history.single.trailerName, 'Legacy Trailer');
    expect(history.single.palletStatus, 'returned');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailer_loading_app/models/app_models.dart';
import 'package:trailer_loading_app/screens/fleet_history_screen.dart';

import 'fake_app_repository.dart';

PalletWithTrailer managedPallet(int id) => PalletWithTrailer(
  pallet: Pallet(
    palletId: id,
    stopId: id,
    status: 'undelivered',
    lastUpdatedDate: DateTime.utc(2026, 1, 1),
    palletNumber: id,
  ),
  address: 'Stop $id',
  trailerId: 7,
  trailerName: 'Trailer Alpha',
);

void main() {
  testWidgets('bulk deletes pallets and restores them from history', (
    tester,
  ) async {
    final repository = FakeAppRepository()
      ..leftoverPallets = [managedPallet(101), managedPallet(102)]
      ..palletHistory[101] = [
        PalletHistoryEvent(
          id: 1,
          palletId: 101,
          trailerId: 7,
          trailerName: 'Trailer Alpha',
          tractorUnitId: 55,
          tractorRegistration: 'TR-055',
          palletStatus: 'undelivered',
          eventType: 'pallet_created',
          occurredAt: DateTime.utc(2026, 1, 1),
        ),
      ];
    await tester.pumpWidget(
      MaterialApp(home: FleetHistoryScreen(repository: repository)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pallets'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pallet-history-101')));
    await tester.pumpAndSettle();
    expect(find.text('pallet created'), findsOneWidget);
    expect(find.textContaining('TR-055'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('select-pallet-101')));
    await tester.tap(find.byKey(const Key('select-pallet-102')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Pallet 101'), findsNothing);
    expect(
      repository.palletHistory[101]!.map((event) => event.eventType),
      contains('pallet_deleted'),
    );

    await tester.tap(find.byKey(const Key('historical-records-toggle')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pallet 101'), findsOneWidget);
    await tester.tap(find.byTooltip('Restore pallet').first);
    await tester.pumpAndSettle();
    expect(find.text('Pallet restored.'), findsOneWidget);
    expect(repository.leftoverPallets.first.pallet.isDeleted, isFalse);
    expect(repository.palletHistory[101]!.last.eventType, 'pallet_restored');
  });

  testWidgets('creates and edits a uniquely tracked tractor unit', (
    tester,
  ) async {
    final repository = FakeAppRepository();
    await tester.pumpWidget(
      MaterialApp(home: FleetHistoryScreen(repository: repository)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tractors'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-tractor-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'TR-001');
    await tester.enterText(find.byType(TextField).at(1), 'Available');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repository.tractorUnits.single.registration, 'TR-001');
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'TR-002');
    await tester.enterText(find.byType(TextField).at(1), 'In service');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repository.tractorUnits.single.registration, 'TR-002');
    expect(repository.tractorUnits.single.status, 'In service');
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(repository.tractorUnits.single.isArchived, isTrue);
    await tester.tap(find.byKey(const Key('historical-records-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('TR-002'), findsOneWidget);
    await tester.tap(find.byTooltip('Restore tractor unit'));
    await tester.pumpAndSettle();
    expect(repository.tractorUnits.single.isArchived, isFalse);
  });

  testWidgets('archives a trailer and restores it from historical records', (
    tester,
  ) async {
    final repository = FakeAppRepository()
      ..trailers = [
        const Trailer(
          id: 7,
          trailerName: 'Trailer Alpha',
          defaultRun: false,
          currentLocation: 'Yard A',
        ),
      ];
    await tester.pumpWidget(
      MaterialApp(home: FleetHistoryScreen(repository: repository)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Trailer archived.'), findsOneWidget);
    expect(repository.trailers.single.isArchived, isTrue);
    expect(find.text('Trailer Alpha'), findsNothing);

    await tester.tap(find.byKey(const Key('historical-records-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Trailer Alpha'), findsOneWidget);
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(repository.trailers.single.isArchived, isFalse);
  });

  testWidgets('assigns a tractor unit to a trailer from the fleet screen', (
    tester,
  ) async {
    final repository = FakeAppRepository()
      ..trailers = [
        const Trailer(
          id: 7,
          trailerName: 'Trailer Alpha',
          defaultRun: false,
          currentLocation: 'Yard A',
        ),
      ]
      ..tractorUnits = [
        const TractorUnit(id: 55, registration: 'TR-055', status: 'Available'),
      ];
    await tester.pumpWidget(
      MaterialApp(home: FleetHistoryScreen(repository: repository)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('trailer-tractor-7')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TR-055').last);
    await tester.pumpAndSettle();

    expect(repository.trailers.single.tractorUnitId, 55);
  });

  testWidgets('archives a pallet and restores it from history', (tester) async {
    final repository = FakeAppRepository()
      ..leftoverPallets = [managedPallet(111)];
    await tester.pumpWidget(
      MaterialApp(home: FleetHistoryScreen(repository: repository)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pallets'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('select-pallet-111')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(repository.leftoverPallets.single.pallet.isArchived, isTrue);

    await tester.tap(find.byKey(const Key('historical-records-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Restore pallet'));
    await tester.pumpAndSettle();
    expect(repository.leftoverPallets.single.pallet.isArchived, isFalse);
  });
}

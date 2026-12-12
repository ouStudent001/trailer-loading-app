import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailer_loading_app/models/app_models.dart';
import 'package:trailer_loading_app/screens/pallet_layout_screen.dart';

import 'fake_app_repository.dart';

void main() {
  testWidgets('assigns layout fields and saves LIFO loading order', (
    tester,
  ) async {
    final firstPallet = Pallet(
      palletId: 11,
      stopId: 1,
      status: 'undelivered',
      lastUpdatedDate: DateTime.utc(2025),
      palletNumber: 1,
    );
    final secondPallet = Pallet(
      palletId: 12,
      stopId: 1,
      status: 'undelivered',
      lastUpdatedDate: DateTime.utc(2025),
      palletNumber: 2,
    );
    final repository = FakeAppRepository()
      ..stops = [
        DeliveryStopWithPallets(
          stop: const DeliveryStop(
            stopId: 1,
            trailerId: 7,
            address: '123 Main Street',
            status: 'pending',
          ),
          pallets: [firstPallet, secondPallet],
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        home: PalletLayoutScreen(trailerId: 7, repository: repository),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Load sequence 1 is loaded first; the highest number unloads first (LIFO).',
      ),
      findsOneWidget,
    );
    expect(find.text('Load #1 · Pallet 11'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Belly').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Passenger Side').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Level 2').last);
    await tester.pumpAndSettle();

    await tester.tap(
      find.widgetWithIcon(IconButton, Icons.arrow_downward).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Load #1 · Pallet 12'), findsOneWidget);

    await tester.tap(find.text('Save Layout'));
    await tester.pumpAndSettle();

    final savedFirstPallet = repository.stops.single.pallets.singleWhere(
      (pallet) => pallet.palletId == 11,
    );
    final savedSecondPallet = repository.stops.single.pallets.singleWhere(
      (pallet) => pallet.palletId == 12,
    );
    expect(savedFirstPallet.position, 'Belly');
    expect(savedFirstPallet.side, 'Passenger Side');
    expect(savedFirstPallet.stackLevel, 2);
    expect(savedFirstPallet.palletNumber, 2);
    expect(savedSecondPallet.palletNumber, 1);
    expect(find.text('Pallet layout saved.'), findsOneWidget);
  });
}

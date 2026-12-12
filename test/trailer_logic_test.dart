import 'package:flutter_test/flutter_test.dart';
import 'package:trailer_loading_app/models/app_models.dart';

void main() {
  group('pallet layout', () {
    test('stores and retrieves side, zone, stack level, and pallet number', () {
      final expected = Pallet(
        palletId: 31,
        stopId: 4,
        status: 'undelivered',
        lastUpdatedDate: DateTime.utc(2025, 3, 1),
        side: 'Passenger Side',
        position: 'Belly',
        stackLevel: 2,
        palletNumber: 5,
      );

      final actual = Pallet.fromMap(expected.toMap());

      expect(actual.side, 'Passenger Side');
      expect(actual.position, 'Belly');
      expect(actual.stackLevel, 2);
      expect(actual.palletNumber, 5);
    });

    test('orders pallets for loading and LIFO offload by pallet number', () {
      final pallets = [
        pallet(id: 30, number: 3),
        pallet(id: 10, number: 1),
        pallet(id: 20, number: 2),
      ];

      expect(Pallet.orderForLoading(pallets).map((item) => item.palletId), [
        10,
        20,
        30,
      ]);
      expect(Pallet.orderForLifoOffload(pallets).map((item) => item.palletId), [
        30,
        20,
        10,
      ]);
    });
  });

  test(
    'filters partially offloaded pallets for rollover without losing metadata',
    () {
      final eligiblePallets = [
        palletWithTrailer(
          id: 21,
          status: 'undelivered',
          side: 'Passenger Side',
          position: 'Bulkhead',
          stackLevel: 3,
          number: 8,
        ),
        palletWithTrailer(
          id: 22,
          status: 'returned',
          side: 'Driver Side',
          position: 'Belly',
          number: 9,
        ),
      ];
      final deliveredPallet = palletWithTrailer(id: 23, status: 'delivered');

      final pool = filterRolloverPool([...eligiblePallets, deliveredPallet]);

      expect(pool, eligiblePallets);
      expect(pool.first.pallet.side, 'Passenger Side');
      expect(pool.first.pallet.position, 'Bulkhead');
      expect(pool.first.pallet.stackLevel, 3);
      expect(pool.first.pallet.palletNumber, 8);
      expect(pool.first.address, '123 Main Street');
      expect(pool.first.trailerId, 7);
      expect(pool.first.trailerName, 'Trailer Alpha');
      expect(pool[1].pallet.side, 'Driver Side');
      expect(pool[1].pallet.position, 'Belly');
      expect(pool[1].pallet.palletNumber, 9);
    },
  );
}

Pallet pallet({required int id, required int number}) {
  return Pallet(
    palletId: id,
    stopId: 1,
    status: 'undelivered',
    lastUpdatedDate: DateTime.utc(2025),
    palletNumber: number,
  );
}

PalletWithTrailer palletWithTrailer({
  required int id,
  String status = 'undelivered',
  String side = 'Driver Side',
  String position = 'Tail',
  int? stackLevel,
  int number = 1,
}) {
  return PalletWithTrailer(
    pallet: Pallet(
      palletId: id,
      stopId: 4,
      status: status,
      lastUpdatedDate: DateTime.utc(2025, 3, 1),
      side: side,
      position: position,
      stackLevel: stackLevel,
      palletNumber: number,
    ),
    address: '123 Main Street',
    trailerId: 7,
    trailerName: 'Trailer Alpha',
  );
}

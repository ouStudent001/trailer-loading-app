import 'package:flutter_test/flutter_test.dart';
import 'package:trailer_loading_app/models/app_models.dart';

void main() {
  group('Trailer', () {
    test('toMap converts defaultRun to SQLite integer values', () {
      const enabledTrailer = Trailer(
        id: 1,
        trailerName: 'Trailer A',
        defaultRun: true,
        currentLocation: 'Dock 1',
      );
      const disabledTrailer = Trailer(
        id: 0,
        trailerName: '',
        defaultRun: false,
        currentLocation: '',
      );

      expect(enabledTrailer.toMap(), {
        'id': 1,
        'trailer_name': 'Trailer A',
        'default_run': 1,
        'current_location': 'Dock 1',
        'tractor_unit_id': null,
        'is_archived': 0,
        'is_deleted': 0,
      });
      expect(disabledTrailer.toMap(), {
        'id': 0,
        'trailer_name': '',
        'default_run': 0,
        'current_location': '',
        'tractor_unit_id': null,
        'is_archived': 0,
        'is_deleted': 0,
      });
    });

    test('fromMap accepts SQLite and boolean defaultRun values', () {
      final integerTrue = Trailer.fromMap({
        'id': 1,
        'trailer_name': 'Trailer A',
        'default_run': 1,
        'current_location': 'Dock 1',
      });
      final booleanTrue = Trailer.fromMap({
        'id': 2,
        'trailer_name': 'Trailer B',
        'default_run': true,
        'current_location': 'Dock 2',
      });
      final integerFalse = Trailer.fromMap({
        'id': 3,
        'trailer_name': 'Trailer C',
        'default_run': 0,
        'current_location': 'Dock 3',
      });
      final booleanFalse = Trailer.fromMap({
        'id': 4,
        'trailer_name': 'Trailer D',
        'default_run': false,
        'current_location': 'Dock 4',
      });
      final unexpectedInteger = Trailer.fromMap({
        'id': 5,
        'trailer_name': 'Trailer E',
        'default_run': 2,
        'current_location': 'Dock 5',
      });

      expect(integerTrue.defaultRun, isTrue);
      expect(booleanTrue.defaultRun, isTrue);
      expect(integerFalse.defaultRun, isFalse);
      expect(booleanFalse.defaultRun, isFalse);
      expect(unexpectedInteger.defaultRun, isFalse);
    });

    test('fromMap throws for missing or wrongly typed required values', () {
      expect(
        () => Trailer.fromMap({
          'trailer_name': 'Trailer A',
          'default_run': 1,
          'current_location': 'Dock 1',
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => Trailer.fromMap({
          'id': '1',
          'trailer_name': 'Trailer A',
          'default_run': 1,
          'current_location': 'Dock 1',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('DeliveryStop', () {
    test(
      'toMap preserves required values, including empty text and zero IDs',
      () {
        const stop = DeliveryStop(
          stopId: 0,
          trailerId: 0,
          address: '',
          status: '',
        );

        expect(stop.toMap(), {
          'stop_id': 0,
          'trailer_id': 0,
          'address': '',
          'status': '',
        });
      },
    );

    test('fromMap round-trips required values', () {
      const expected = DeliveryStop(
        stopId: 9,
        trailerId: 3,
        address: '123 Main St',
        status: 'pending',
      );

      final actual = DeliveryStop.fromMap(expected.toMap());

      expect(actual.stopId, expected.stopId);
      expect(actual.trailerId, expected.trailerId);
      expect(actual.address, expected.address);
      expect(actual.status, expected.status);
    });

    test('fromMap throws for missing or wrongly typed required values', () {
      expect(
        () => DeliveryStop.fromMap({
          'trailer_id': 3,
          'address': '123 Main St',
          'status': 'pending',
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => DeliveryStop.fromMap({
          'stop_id': 9,
          'trailer_id': 3,
          'address': 123,
          'status': 'pending',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('Pallet', () {
    test('toMap serializes the date and preserves boundary values', () {
      final date = DateTime.utc(2024, 2, 29, 23, 59, 59, 999, 999);
      final pallet = Pallet(
        palletId: 0,
        stopId: 0,
        status: '',
        lastUpdatedDate: date,
        side: 'Passenger Side',
        position: 'Bulkhead',
        stackLevel: 2,
        palletNumber: 7,
      );

      expect(pallet.toMap(), {
        'pallet_id': 0,
        'stop_id': 0,
        'status': '',
        'last_updated_date': date.toIso8601String(),
        'side': 'Passenger Side',
        'position': 'Bulkhead',
        'stack_level': 2,
        'pallet_number': 7,
        'is_archived': 0,
        'is_deleted': 0,
      });
    });

    test('fromMap round-trips UTC dates with sub-second precision', () {
      final expected = Pallet(
        palletId: 12,
        stopId: 9,
        status: 'returned',
        lastUpdatedDate: DateTime.utc(2024, 2, 29, 23, 59, 59, 999, 999),
        side: 'Passenger Side',
        position: 'Belly',
        stackLevel: 1,
        palletNumber: 4,
      );

      final actual = Pallet.fromMap(expected.toMap());

      expect(actual.palletId, expected.palletId);
      expect(actual.stopId, expected.stopId);
      expect(actual.status, expected.status);
      expect(actual.lastUpdatedDate, expected.lastUpdatedDate);
      expect(actual.lastUpdatedDate.isUtc, isTrue);
      expect(actual.side, expected.side);
      expect(actual.position, expected.position);
      expect(actual.stackLevel, expected.stackLevel);
      expect(actual.palletNumber, expected.palletNumber);
    });

    test(
      'fromMap throws for missing fields, invalid types, and invalid dates',
      () {
        expect(
          () => Pallet.fromMap({
            'stop_id': 9,
            'status': 'returned',
            'last_updated_date': '2024-02-29T23:59:59.999999Z',
          }),
          throwsA(isA<TypeError>()),
        );
        expect(
          () => Pallet.fromMap({
            'pallet_id': 12,
            'stop_id': 9,
            'status': 'returned',
            'last_updated_date': 'not-a-date',
          }),
          throwsFormatException,
        );
      },
    );
  });

  test(
    'DeliveryStopWithPallets retains the supplied stop and empty pallet list',
    () {
      const stop = DeliveryStop(
        stopId: 1,
        trailerId: 2,
        address: '123 Main St',
        status: 'pending',
      );
      const group = DeliveryStopWithPallets(stop: stop, pallets: []);

      expect(group.stop, same(stop));
      expect(group.pallets, isEmpty);
    },
  );

  test('PalletWithTrailer retains supplied pallet and trailer details', () {
    final pallet = Pallet(
      palletId: 4,
      stopId: 1,
      status: 'returned',
      lastUpdatedDate: DateTime.utc(2024),
    );
    final item = PalletWithTrailer(
      pallet: pallet,
      address: '',
      trailerId: 0,
      trailerName: '',
    );

    expect(item.pallet, same(pallet));
    expect(item.address, isEmpty);
    expect(item.trailerId, 0);
    expect(item.trailerName, isEmpty);
  });
}

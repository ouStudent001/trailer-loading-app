import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailer_loading_app/main.dart';
import 'package:trailer_loading_app/models/app_models.dart';
import 'package:trailer_loading_app/screens/delivery_stops_screen.dart';
import 'package:trailer_loading_app/screens/rollover_screen.dart';
import 'package:trailer_loading_app/screens/trailer_selection_screen.dart';

import 'fake_app_repository.dart';

Trailer trailer({
  int id = 7,
  String name = 'Trailer Alpha',
  bool defaultRun = false,
  String location = 'Dock A',
}) {
  return Trailer(
    id: id,
    trailerName: name,
    defaultRun: defaultRun,
    currentLocation: location,
  );
}

DeliveryStopWithPallets stopWithPallets({
  int stopId = 1,
  String address = '123 Main Street',
  List<Pallet>? pallets,
}) {
  return DeliveryStopWithPallets(
    stop: DeliveryStop(
      stopId: stopId,
      trailerId: 7,
      address: address,
      status: 'pending',
    ),
    pallets: pallets ?? [],
  );
}

Pallet pallet({int id = 11, int stopId = 1, String status = 'delivered'}) {
  return Pallet(
    palletId: id,
    stopId: stopId,
    status: status,
    lastUpdatedDate: DateTime.utc(2025, 1, 2),
  );
}

PalletWithTrailer leftoverPallet({int id = 11, String status = 'returned'}) {
  return PalletWithTrailer(
    pallet: pallet(id: id, status: status),
    address: '123 Main Street',
    trailerId: 7,
    trailerName: 'Trailer Alpha',
  );
}

Widget wrap(Widget child) => MaterialApp(home: child);

Future<void> scrollRolloverTo(WidgetTester tester, Finder finder) async {
  final list = find.byType(ListView);
  await tester.dragUntilVisible(finder, list, const Offset(0, -300));
  await tester.drag(list, const Offset(0, -300));
  await tester.pumpAndSettle();
}

void main() {
  group('TrailerSelectionScreen state', () {
    testWidgets('shows loading state until trailer loading completes', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..trailerLoadCompleter = Completer<List<Trailer>>();
      await tester.pumpWidget(
        wrap(TrailerSelectionScreen(repository: repository, onProceed: (_) {})),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      repository.trailerLoadCompleter!.complete([trailer()]);
      await tester.pumpAndSettle();
      expect(find.text('Trailer Alpha'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets(
      'shows empty state and disables proceed when no trailers exist',
      (tester) async {
        await tester.pumpWidget(
          wrap(
            TrailerSelectionScreen(
              repository: FakeAppRepository(),
              onProceed: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('No trailers available.'), findsOneWidget);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
      },
    );

    testWidgets('load failure can be retried successfully', (tester) async {
      final repository = FakeAppRepository()
        ..trailerLoadError = StateError('load failed');
      await tester.pumpWidget(
        wrap(TrailerSelectionScreen(repository: repository, onProceed: (_) {})),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Could not load trailers'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      repository
        ..trailerLoadError = null
        ..trailers = [trailer()];
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Trailer Alpha'), findsOneWidget);
    });

    testWidgets('selection updates settings and proceed saves and navigates', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..trailers = [
          trailer(),
          trailer(
            id: 8,
            name: 'Trailer Beta',
            defaultRun: true,
            location: 'Dock B',
          ),
        ]
        ..stops = [stopWithPallets()];
      await tester.pumpWidget(MyApp(repository: repository));
      await tester.pumpAndSettle();

      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.tap(find.text('Trailer Beta'));
      await tester.pumpAndSettle();
      expect(find.text('Dock B'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );

      await tester.tap(find.text('Default run'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Yard 9');
      await tester.tap(find.text('Proceed to Stops'));
      await tester.pumpAndSettle();

      expect(repository.updatedTrailerId, 8);
      expect(repository.updatedDefaultRun, isFalse);
      expect(repository.updatedLocation, 'Yard 9');
      expect(find.text('Delivery Stops - Trailer 8'), findsOneWidget);
      expect(repository.requestedStopsTrailerId, 8);
    });

    testWidgets('switching trailers replaces location with selected value', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..trailers = [
          trailer(location: 'First Yard'),
          trailer(id: 8, name: 'Trailer Beta', location: 'Second Yard'),
        ];
      await tester.pumpWidget(
        wrap(TrailerSelectionScreen(repository: repository, onProceed: (_) {})),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Trailer Alpha'));
      await tester.pumpAndSettle();
      var locationField = tester.widget<TextField>(find.byType(TextField));
      expect(locationField.controller!.text, 'First Yard');
      await tester.enterText(find.byType(TextField), 'Unsaved edit');

      await tester.tap(find.text('Trailer Beta'));
      await tester.pumpAndSettle();
      locationField = tester.widget<TextField>(find.byType(TextField));
      expect(locationField.controller!.text, 'Second Yard');
    });

    testWidgets('empty and whitespace locations are saved as entered', (
      tester,
    ) async {
      final repository = FakeAppRepository()..trailers = [trailer()];
      await tester.pumpWidget(
        wrap(TrailerSelectionScreen(repository: repository, onProceed: (_) {})),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trailer Alpha'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.text('Proceed to Stops'));
      await tester.pumpAndSettle();
      expect(repository.updatedLocation, isEmpty);

      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('Proceed to Stops'));
      await tester.pumpAndSettle();
      expect(repository.updatedLocation, '   ');
    });

    testWidgets('save failure reports error and does not call onProceed', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..trailers = [trailer()]
        ..trailerUpdateError = StateError('save failed');
      var proceeded = false;
      await tester.pumpWidget(
        wrap(
          TrailerSelectionScreen(
            repository: repository,
            onProceed: (_) => proceeded = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trailer Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Proceed to Stops'));
      await tester.pumpAndSettle();

      expect(proceeded, isFalse);
      expect(
        find.textContaining('Could not save trailer settings'),
        findsOneWidget,
      );
      expect(find.text('Select Trailer'), findsOneWidget);
    });
  });

  group('DeliveryStopsScreen state', () {
    testWidgets('shows loading, then the empty state', (tester) async {
      final repository = FakeAppRepository()
        ..stopsLoadCompleter = Completer<List<DeliveryStopWithPallets>>();
      await tester.pumpWidget(
        wrap(DeliveryStopsScreen(trailerId: 7, repository: repository)),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      repository.stopsLoadCompleter!.complete([]);
      await tester.pumpAndSettle();
      expect(find.text('No delivery stops for this trailer.'), findsOneWidget);
      expect(repository.requestedStopsTrailerId, 7);
    });

    testWidgets('shows empty stops and lets a pallet status update', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..stops = [
          stopWithPallets(),
          stopWithPallets(
            stopId: 2,
            address: '456 Oak Street',
            pallets: [pallet()],
          ),
        ];
      await tester.pumpWidget(
        wrap(DeliveryStopsScreen(trailerId: 7, repository: repository)),
      );
      await tester.pumpAndSettle();

      expect(find.text('123 Main Street'), findsOneWidget);
      expect(find.text('0 pallets'), findsOneWidget);
      await tester.tap(find.text('123 Main Street'));
      await tester.pumpAndSettle();
      expect(find.text('No pallets at this stop.'), findsOneWidget);

      await tester.tap(find.text('456 Oak Street'));
      await tester.pumpAndSettle();
      expect(find.text('Pallet 11'), findsOneWidget);
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Returned').last);
      await tester.pumpAndSettle();

      expect(repository.updatedPalletId, 11);
      expect(repository.updatedPalletStatus, 'Returned');
      expect(find.text('Returned'), findsOneWidget);
    });

    testWidgets('load failure can be retried', (tester) async {
      final repository = FakeAppRepository()
        ..stopsLoadError = StateError('stop load failed');
      await tester.pumpWidget(
        wrap(DeliveryStopsScreen(trailerId: 7, repository: repository)),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Could not load delivery stops'),
        findsOneWidget,
      );
      repository
        ..stopsLoadError = null
        ..stops = [stopWithPallets()];
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('123 Main Street'), findsOneWidget);
    });

    testWidgets('pallet update failure is shown and leaves status unchanged', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..stops = [
          stopWithPallets(pallets: [pallet()]),
        ]
        ..palletUpdateError = StateError('update failed');
      await tester.pumpWidget(
        wrap(DeliveryStopsScreen(trailerId: 7, repository: repository)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('123 Main Street'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Returned').last);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Could not update pallet status'),
        findsOneWidget,
      );
      expect(repository.stops.single.pallets.single.status, 'delivered');
      expect(find.text('Updating...'), findsNothing);
    });
  });

  group('RolloverScreen state', () {
    testWidgets('add pallet form controls are mounted only once', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(RolloverScreen(repository: FakeAppRepository())),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a pallet'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pallet-trailer')), findsOneWidget);
      expect(find.byKey(const Key('pallet-id')), findsOneWidget);
      expect(find.byKey(const Key('pallet-address')), findsOneWidget);
      expect(find.byKey(const Key('add-pallet-button')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows no-leftovers state and disables confirm', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(RolloverScreen(repository: FakeAppRepository())),
      );
      await tester.pumpAndSettle();

      await scrollRolloverTo(
        tester,
        find.text('No returned or undelivered pallets.'),
      );
      expect(find.text('No returned or undelivered pallets.'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    });

    testWidgets('creates trailer first, adds a pallet, and enables rollover', (
      tester,
    ) async {
      final repository = FakeAppRepository();
      await tester.pumpWidget(wrap(RolloverScreen(repository: repository)));
      await tester.pumpAndSettle();

      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.tap(find.text('Create a trailer'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('create-trailer-name')),
        '  New Trailer  ',
      );
      await tester.enterText(
        find.byKey(const Key('create-trailer-location')),
        '  Yard 5  ',
      );
      await tester.tap(find.text('Create Trailer'));
      await tester.pumpAndSettle();

      expect(repository.createdTrailerName, 'New Trailer');
      expect(repository.createdTrailerLocation, 'Yard 5');
      expect(find.text('Trailer New Trailer created.'), findsOneWidget);
      expect(repository.trailers.single.trailerName, 'New Trailer');

      await tester.tap(find.text('Add a pallet'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('pallet-id')));
      await tester.enterText(find.byKey(const Key('pallet-id')), '543');
      await tester.ensureVisible(find.byKey(const Key('pallet-address')));
      await tester.enterText(
        find.byKey(const Key('pallet-address')),
        '  99 Sample Road  ',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await scrollRolloverTo(
        tester,
        find.byKey(const Key('add-pallet-button')),
      );
      await tester.tap(find.byKey(const Key('add-pallet-button')));
      await tester.pumpAndSettle();

      expect(repository.createdPalletTrailerId, repository.createdTrailerId);
      expect(repository.createdPalletId, 543);
      expect(repository.createdPalletAddress, '99 Sample Road');
      expect(repository.createdPalletStatus, 'undelivered');
      expect(repository.createdPalletTimestamp, isNotNull);
      await scrollRolloverTo(tester, find.text('Pallet 543 - undelivered'));
      expect(find.text('Pallet 543 - undelivered'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );

      await tester.tap(find.text('Pallet 543 - undelivered'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
    });

    testWidgets('rejects invalid pallet ID and blank address', (tester) async {
      final repository = FakeAppRepository()..trailers = [trailer()];
      await tester.pumpWidget(wrap(RolloverScreen(repository: repository)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a pallet'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('pallet-id')));

      await tester.enterText(find.byKey(const Key('pallet-id')), '0');
      await tester.enterText(find.byKey(const Key('pallet-address')), '   ');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await scrollRolloverTo(
        tester,
        find.byKey(const Key('add-pallet-button')),
      );
      await tester.tap(find.byKey(const Key('add-pallet-button')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a positive numeric pallet ID.'), findsOneWidget);
      expect(repository.createdPalletId, isNull);

      await tester.enterText(find.byKey(const Key('pallet-id')), '123');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await scrollRolloverTo(
        tester,
        find.byKey(const Key('add-pallet-button')),
      );
      await tester.tap(find.byKey(const Key('add-pallet-button')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a delivery stop address.'), findsOneWidget);
      expect(repository.createdPalletId, isNull);
    });

    testWidgets('created trailer appears in selection after returning', (
      tester,
    ) async {
      final repository = FakeAppRepository()..trailers = [trailer()];
      await tester.pumpWidget(MyApp(repository: repository));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Manage leftover pallets'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create a trailer'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('create-trailer-name')),
        'Trailer Delta',
      );
      await tester.tap(find.text('Create Trailer'));
      await tester.pumpAndSettle();
      expect(repository.trailers.map((item) => item.trailerName), [
        'Trailer Alpha',
        'Trailer Delta',
      ]);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Trailer Delta'), findsOneWidget);
    });

    testWidgets('requires a nonempty new trailer name before rollover', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..leftoverPallets = [leftoverPallet()];
      await tester.pumpWidget(wrap(RolloverScreen(repository: repository)));
      await tester.pumpAndSettle();
      await scrollRolloverTo(tester, find.text('Pallet 11 - returned'));
      await tester.tap(find.text('Pallet 11 - returned'));
      final createTrailerOption = find.byKey(
        const Key('rollover-create-trailer-option'),
      );
      await tester.ensureVisible(createTrailerOption);
      await tester.pumpAndSettle();
      await tester.tap(createTrailerOption);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Rollover'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a name for the new trailer.'), findsOneWidget);
      expect(repository.rolledOverPalletIds, isNull);
    });

    testWidgets('creates a trailer and refreshes after successful rollover', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..leftoverPallets = [leftoverPallet(), leftoverPallet(id: 12)];
      await tester.pumpWidget(wrap(RolloverScreen(repository: repository)));
      await tester.pumpAndSettle();
      await scrollRolloverTo(tester, find.text('Pallet 11 - returned'));
      await tester.tap(find.text('Pallet 11 - returned'));
      await scrollRolloverTo(
        tester,
        find.byKey(const Key('rollover-create-trailer-option')),
      );
      await tester.tap(find.byKey(const Key('rollover-create-trailer-option')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('rollover-trailer-name')),
      );
      await tester.enterText(
        find.byKey(const Key('rollover-trailer-name')),
        '  New Trailer  ',
      );
      await tester.ensureVisible(
        find.byKey(const Key('rollover-trailer-location')),
      );
      await tester.enterText(
        find.byKey(const Key('rollover-trailer-location')),
        '  Yard 2  ',
      );
      await tester.tap(find.byKey(const Key('rollover-default-run')));
      await tester.pump();
      await tester.tap(find.text('Confirm Rollover'));
      await tester.pumpAndSettle();

      expect(repository.rolledOverPalletIds, [11]);
      expect(repository.rolloverNewTrailerName, 'New Trailer');
      expect(repository.rolloverNewTrailerLocation, 'Yard 2');
      expect(repository.rolloverNewTrailerDefaultRun, isTrue);
      expect(repository.rolloverTimestamp, isNotNull);
      expect(find.text('Pallet 11 - returned'), findsNothing);
      expect(
        find.textContaining('Pallets rolled over to trailer 99'),
        findsOneWidget,
      );
      expect(find.text('Pallet 12 - returned'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );

      ScaffoldMessenger.of(
        tester.element(find.byType(RolloverScreen)),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await scrollRolloverTo(tester, find.text('Pallet 12 - returned'));
      await tester.tap(find.text('Pallet 12 - returned'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );

      await scrollRolloverTo(tester, find.text('Existing trailer'));
      await tester.tap(find.text('Existing trailer'));
      await tester.pumpAndSettle();
      final destinationDropdown = find.byType(DropdownButtonFormField<int>);
      expect(destinationDropdown, findsOneWidget);
      await scrollRolloverTo(tester, destinationDropdown);
      await tester.tap(destinationDropdown);
      await tester.pumpAndSettle();
      expect(find.text('New Trailer').last, findsOneWidget);
      await tester.tap(find.text('New Trailer').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Confirm Rollover'));
      await tester.pumpAndSettle();
      expect(repository.rolloverTargetTrailerId, 99);
      expect(repository.rolloverNewTrailerName, isNull);
      expect(find.text('Pallet 12 - returned'), findsNothing);

      ScaffoldMessenger.of(
        tester.element(find.byType(RolloverScreen)),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();
      final createTrailerOption = find.text('Create a new trailer');
      await tester.ensureVisible(createTrailerOption);
      await tester.pumpAndSettle();
      await tester.tap(createTrailerOption);
      await tester.pumpAndSettle();
      final fields = tester.widgetList<TextField>(
        find.byKey(const Key('rollover-trailer-name')),
      );
      expect(fields.single.controller!.text, isEmpty);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const Key('rollover-trailer-location')),
            )
            .controller!
            .text,
        isEmpty,
      );
      final rolloverDefaultRun = find.byKey(const Key('rollover-default-run'));
      await scrollRolloverTo(tester, rolloverDefaultRun);
      expect(tester.widget<SwitchListTile>(rolloverDefaultRun).value, isFalse);
    });

    testWidgets('whitespace-only name is rejected without submitting', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..leftoverPallets = [leftoverPallet()];
      await tester.pumpWidget(wrap(RolloverScreen(repository: repository)));
      await tester.pumpAndSettle();
      await scrollRolloverTo(tester, find.text('Pallet 11 - returned'));
      await tester.tap(find.text('Pallet 11 - returned'));
      await scrollRolloverTo(
        tester,
        find.byKey(const Key('rollover-create-trailer-option')),
      );
      await tester.tap(find.byKey(const Key('rollover-create-trailer-option')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('rollover-trailer-name')),
        '   \t  ',
      );
      await tester.tap(find.text('Confirm Rollover'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a name for the new trailer.'), findsOneWidget);
      expect(repository.rolledOverPalletIds, isNull);
    });

    testWidgets('rollover failure keeps selection available for retry', (
      tester,
    ) async {
      final repository = FakeAppRepository()
        ..leftoverPallets = [leftoverPallet()]
        ..trailers = [trailer()]
        ..rolloverError = StateError('rollover failed');
      await tester.pumpWidget(wrap(RolloverScreen(repository: repository)));
      await tester.pumpAndSettle();
      await scrollRolloverTo(tester, find.text('Pallet 11 - returned'));
      await tester.tap(find.text('Pallet 11 - returned'));
      await scrollRolloverTo(tester, find.byType(DropdownButtonFormField<int>));
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trailer Alpha').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Rollover'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Could not confirm rollover'), findsOneWidget);
      expect(find.text('Pallet 11 - returned'), findsOneWidget);
      expect(find.text('Confirm Rollover'), findsOneWidget);
    });
  });
}

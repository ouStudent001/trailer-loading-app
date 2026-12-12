import 'dart:async';

import 'package:trailer_loading_app/database/app_repository.dart';
import 'package:trailer_loading_app/models/app_models.dart';

class FakeAppRepository implements AppRepository {
  List<Trailer> trailers = [];
  List<TractorUnit> tractorUnits = [];
  List<DeliveryStopWithPallets> stops = [];
  List<PalletWithTrailer> leftoverPallets = [];
  final Map<int, List<PalletHistoryEvent>> palletHistory = {};

  Object? trailerLoadError;
  Object? stopsLoadError;
  Object? leftoverLoadError;
  Object? trailerUpdateError;
  Object? palletUpdateError;
  Object? rolloverError;

  Completer<List<Trailer>>? trailerLoadCompleter;
  Completer<List<DeliveryStopWithPallets>>? stopsLoadCompleter;

  int nextTrailerId = 100;
  Object? trailerCreateError;
  Object? palletCreateError;
  int? createdTrailerId;
  String? createdTrailerName;
  bool? createdTrailerDefaultRun;
  String? createdTrailerLocation;
  int? createdPalletTrailerId;
  int? createdPalletId;
  String? createdPalletAddress;
  String? createdPalletStatus;
  DateTime? createdPalletTimestamp;

  int? requestedStopsTrailerId;
  int? updatedTrailerId;
  bool? updatedDefaultRun;
  String? updatedLocation;
  int? updatedPalletId;
  String? updatedPalletStatus;
  List<int>? rolledOverPalletIds;
  int? rolloverTargetTrailerId;
  String? rolloverNewTrailerName;
  bool? rolloverNewTrailerDefaultRun;
  String? rolloverNewTrailerLocation;
  DateTime? rolloverTimestamp;
  int nextTractorUnitId = 200;

  @override
  Future<List<Trailer>> getTrailers({bool includeInactive = false}) {
    if (trailerLoadError != null) {
      return Future.error(trailerLoadError!);
    }
    final visible = includeInactive
        ? trailers
        : trailers.where((item) => !item.isArchived && !item.isDeleted);
    return trailerLoadCompleter?.future ?? Future.value(visible.toList());
  }

  @override
  Future<void> setTrailerTractorUnit({
    required int trailerId,
    required int? tractorUnitId,
    required DateTime changedAt,
  }) async {
    final index = trailers.indexWhere((item) => item.id == trailerId);
    if (index == -1) throw StateError('Trailer $trailerId does not exist.');
    final trailer = trailers[index];
    trailers[index] = Trailer(
      id: trailer.id,
      trailerName: trailer.trailerName,
      defaultRun: trailer.defaultRun,
      currentLocation: trailer.currentLocation,
      tractorUnitId: tractorUnitId,
      isArchived: trailer.isArchived,
      isDeleted: trailer.isDeleted,
    );
    for (final item in leftoverPallets.where(
      (item) => item.trailerId == trailerId,
    )) {
      _appendHistory(item.pallet, 'tractor_assignment_changed', changedAt);
    }
  }

  @override
  Future<void> archiveTrailer(int trailerId) =>
      _changeTrailerLifecycle(trailerId, archived: true);

  @override
  Future<void> deleteTrailer(int trailerId) =>
      _changeTrailerLifecycle(trailerId, deleted: true);

  @override
  Future<void> restoreTrailer(int trailerId) =>
      _changeTrailerLifecycle(trailerId);

  Future<void> _changeTrailerLifecycle(
    int trailerId, {
    bool archived = false,
    bool deleted = false,
  }) async {
    final index = trailers.indexWhere((item) => item.id == trailerId);
    if (index == -1) throw StateError('Trailer $trailerId does not exist.');
    final trailer = trailers[index];
    trailers[index] = Trailer(
      id: trailer.id,
      trailerName: trailer.trailerName,
      defaultRun: trailer.defaultRun,
      currentLocation: trailer.currentLocation,
      tractorUnitId: trailer.tractorUnitId,
      isArchived: archived,
      isDeleted: deleted,
    );
    for (final item in leftoverPallets.where(
      (item) => item.trailerId == trailerId,
    )) {
      _appendHistory(
        item.pallet,
        deleted
            ? 'trailer_deleted'
            : archived
            ? 'trailer_archived'
            : 'trailer_restored',
        DateTime.now(),
      );
    }
  }

  @override
  Future<List<TractorUnit>> getTractorUnits({
    bool includeInactive = false,
  }) async {
    return includeInactive
        ? List.of(tractorUnits)
        : tractorUnits
              .where((item) => !item.isArchived && !item.isDeleted)
              .toList();
  }

  @override
  Future<int> createTractorUnit({
    required String registration,
    required String status,
  }) async {
    final id = nextTractorUnitId++;
    tractorUnits = [
      ...tractorUnits,
      TractorUnit(id: id, registration: registration, status: status),
    ];
    return id;
  }

  @override
  Future<int> updateTractorUnit({
    required int tractorUnitId,
    required String registration,
    required String status,
    required DateTime changedAt,
  }) async {
    final index = tractorUnits.indexWhere((item) => item.id == tractorUnitId);
    if (index == -1) return 0;
    final unit = tractorUnits[index];
    tractorUnits[index] = TractorUnit(
      id: tractorUnitId,
      registration: registration,
      status: status,
      isArchived: unit.isArchived,
      isDeleted: unit.isDeleted,
    );
    return 1;
  }

  @override
  Future<void> archiveTractorUnit(int tractorUnitId) =>
      _changeTractorLifecycle(tractorUnitId, archived: true);

  @override
  Future<void> deleteTractorUnit(int tractorUnitId) =>
      _changeTractorLifecycle(tractorUnitId, deleted: true);

  @override
  Future<void> restoreTractorUnit(int tractorUnitId) =>
      _changeTractorLifecycle(tractorUnitId);

  Future<void> _changeTractorLifecycle(
    int tractorUnitId, {
    bool archived = false,
    bool deleted = false,
  }) async {
    final index = tractorUnits.indexWhere((item) => item.id == tractorUnitId);
    if (index == -1) {
      throw StateError('Tractor unit $tractorUnitId does not exist.');
    }
    final unit = tractorUnits[index];
    tractorUnits[index] = TractorUnit(
      id: unit.id,
      registration: unit.registration,
      status: unit.status,
      isArchived: archived,
      isDeleted: deleted,
    );
  }

  @override
  Future<List<PalletWithTrailer>> getManagedPallets({
    bool includeInactive = false,
  }) async {
    return includeInactive
        ? List.of(leftoverPallets)
        : leftoverPallets
              .where(
                (item) => !item.pallet.isArchived && !item.pallet.isDeleted,
              )
              .toList();
  }

  @override
  Future<void> archivePallets(List<int> palletIds) =>
      _changePalletLifecycle(palletIds, archived: true);

  @override
  Future<void> deletePallets(List<int> palletIds) =>
      _changePalletLifecycle(palletIds, deleted: true);

  @override
  Future<void> restorePallets(List<int> palletIds) =>
      _changePalletLifecycle(palletIds);

  Future<void> _changePalletLifecycle(
    List<int> palletIds, {
    bool archived = false,
    bool deleted = false,
  }) async {
    leftoverPallets = leftoverPallets.map((item) {
      if (!palletIds.contains(item.pallet.palletId)) return item;
      final pallet = item.pallet;
      final updated = Pallet(
        palletId: pallet.palletId,
        stopId: pallet.stopId,
        status: pallet.status,
        lastUpdatedDate: pallet.lastUpdatedDate,
        side: pallet.side,
        position: pallet.position,
        stackLevel: pallet.stackLevel,
        palletNumber: pallet.palletNumber,
        isArchived: archived,
        isDeleted: deleted,
      );
      _appendHistory(
        updated,
        deleted
            ? 'pallet_deleted'
            : archived
            ? 'pallet_archived'
            : 'pallet_restored',
        DateTime.now(),
      );
      return PalletWithTrailer(
        pallet: updated,
        address: item.address,
        trailerId: item.trailerId,
        trailerName: item.trailerName,
      );
    }).toList();
  }

  @override
  Future<List<PalletHistoryEvent>> getPalletHistory(int palletId) async =>
      List.of(palletHistory[palletId] ?? const []);

  void _appendHistory(Pallet pallet, String eventType, DateTime occurredAt) {
    final events = palletHistory.putIfAbsent(pallet.palletId, () => []);
    events.add(
      PalletHistoryEvent(
        id: events.length + 1,
        palletId: pallet.palletId,
        trailerId: null,
        trailerName: '',
        tractorUnitId: null,
        tractorRegistration: null,
        palletStatus: pallet.status,
        eventType: eventType,
        occurredAt: occurredAt,
      ),
    );
  }

  @override
  Future<int> createTrailer({
    required String trailerName,
    required bool defaultRun,
    required String currentLocation,
  }) async {
    if (trailerCreateError != null) throw trailerCreateError!;
    final id = nextTrailerId++;
    createdTrailerId = id;
    createdTrailerName = trailerName;
    createdTrailerDefaultRun = defaultRun;
    createdTrailerLocation = currentLocation;
    trailers = [
      ...trailers,
      Trailer(
        id: id,
        trailerName: trailerName,
        defaultRun: defaultRun,
        currentLocation: currentLocation,
      ),
    ];
    return id;
  }

  @override
  Future<void> createPallet({
    required int trailerId,
    required int palletId,
    required String address,
    required String status,
    required DateTime lastUpdatedDate,
  }) async {
    if (palletCreateError != null) throw palletCreateError!;
    createdPalletTrailerId = trailerId;
    createdPalletId = palletId;
    createdPalletAddress = address;
    createdPalletStatus = status;
    createdPalletTimestamp = lastUpdatedDate;
    final targetTrailer = trailers.singleWhere((item) => item.id == trailerId);
    leftoverPallets = [
      ...leftoverPallets,
      PalletWithTrailer(
        pallet: Pallet(
          palletId: palletId,
          stopId: 500 + palletId,
          status: status,
          lastUpdatedDate: lastUpdatedDate,
          palletNumber: leftoverPallets.length + 1,
        ),
        address: address,
        trailerId: trailerId,
        trailerName: targetTrailer.trailerName,
      ),
    ];
  }

  @override
  Future<int> updateTrailerSettings({
    required int trailerId,
    required bool defaultRun,
    required String currentLocation,
  }) async {
    if (trailerUpdateError != null) throw trailerUpdateError!;
    updatedTrailerId = trailerId;
    updatedDefaultRun = defaultRun;
    updatedLocation = currentLocation;
    return 1;
  }

  @override
  Future<List<DeliveryStopWithPallets>> getDeliveryStopsWithPallets(
    int trailerId,
  ) {
    requestedStopsTrailerId = trailerId;
    if (stopsLoadError != null) return Future.error(stopsLoadError!);
    return stopsLoadCompleter?.future ?? Future.value(stops);
  }

  @override
  Future<int> updatePalletStatus({
    required int palletId,
    required String status,
    required DateTime lastUpdatedDate,
  }) async {
    if (palletUpdateError != null) throw palletUpdateError!;
    updatedPalletId = palletId;
    updatedPalletStatus = status;
    for (final stop in stops) {
      final index = stop.pallets.indexWhere(
        (item) => item.palletId == palletId,
      );
      if (index != -1) {
        final pallet = stop.pallets[index];
        stop.pallets[index] = Pallet(
          palletId: palletId,
          stopId: pallet.stopId,
          status: status,
          lastUpdatedDate: lastUpdatedDate,
          side: pallet.side,
          position: pallet.position,
          stackLevel: pallet.stackLevel,
          palletNumber: pallet.palletNumber,
        );
      }
    }
    return 1;
  }

  @override
  Future<int> updatePalletLayout({
    required int palletId,
    required String side,
    required String position,
    required int? stackLevel,
    required int palletNumber,
  }) async {
    for (final stop in stops) {
      final index = stop.pallets.indexWhere(
        (item) => item.palletId == palletId,
      );
      if (index != -1) {
        final pallet = stop.pallets[index];
        stop.pallets[index] = Pallet(
          palletId: pallet.palletId,
          stopId: pallet.stopId,
          status: pallet.status,
          lastUpdatedDate: pallet.lastUpdatedDate,
          side: side,
          position: position,
          stackLevel: stackLevel,
          palletNumber: palletNumber,
        );
        return 1;
      }
    }
    return 0;
  }

  @override
  Future<List<PalletWithTrailer>> getLeftoverPallets() {
    if (leftoverLoadError != null) return Future.error(leftoverLoadError!);
    return Future.value(leftoverPallets);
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
    if (rolloverError != null) throw rolloverError!;
    rolledOverPalletIds = List.of(palletIds);
    rolloverTargetTrailerId = targetTrailerId;
    rolloverNewTrailerName = newTrailerName;
    rolloverNewTrailerDefaultRun = newTrailerDefaultRun;
    rolloverNewTrailerLocation = newTrailerLocation;
    rolloverTimestamp = lastUpdatedDate;
    final resolvedTargetId = targetTrailerId ?? 99;
    if (newTrailerName != null) {
      trailers = [
        ...trailers,
        Trailer(
          id: resolvedTargetId,
          trailerName: newTrailerName,
          defaultRun: newTrailerDefaultRun,
          currentLocation: newTrailerLocation,
        ),
      ];
    }
    leftoverPallets.removeWhere(
      (item) => palletIds.contains(item.pallet.palletId),
    );
    return resolvedTargetId;
  }
}

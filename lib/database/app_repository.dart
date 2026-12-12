import 'package:trailer_loading_app/models/app_models.dart';

abstract interface class AppRepository {
  Future<List<Trailer>> getTrailers({bool includeInactive = false});

  Future<int> createTrailer({
    required String trailerName,
    required bool defaultRun,
    required String currentLocation,
  });

  Future<void> setTrailerTractorUnit({
    required int trailerId,
    required int? tractorUnitId,
    required DateTime changedAt,
  });

  Future<void> archiveTrailer(int trailerId);

  Future<void> deleteTrailer(int trailerId);

  Future<void> restoreTrailer(int trailerId);

  Future<List<TractorUnit>> getTractorUnits({bool includeInactive = false});

  Future<int> createTractorUnit({
    required String registration,
    required String status,
  });

  Future<int> updateTractorUnit({
    required int tractorUnitId,
    required String registration,
    required String status,
    required DateTime changedAt,
  });

  Future<void> archiveTractorUnit(int tractorUnitId);

  Future<void> deleteTractorUnit(int tractorUnitId);

  Future<void> restoreTractorUnit(int tractorUnitId);

  Future<List<PalletWithTrailer>> getManagedPallets({
    bool includeInactive = false,
  });

  Future<void> archivePallets(List<int> palletIds);

  Future<void> deletePallets(List<int> palletIds);

  Future<void> restorePallets(List<int> palletIds);

  Future<List<PalletHistoryEvent>> getPalletHistory(int palletId);

  Future<void> createPallet({
    required int trailerId,
    required int palletId,
    required String address,
    required String status,
    required DateTime lastUpdatedDate,
  });

  Future<int> updateTrailerSettings({
    required int trailerId,
    required bool defaultRun,
    required String currentLocation,
  });

  Future<List<DeliveryStopWithPallets>> getDeliveryStopsWithPallets(
    int trailerId,
  );

  Future<int> updatePalletStatus({
    required int palletId,
    required String status,
    required DateTime lastUpdatedDate,
  });

  Future<int> updatePalletLayout({
    required int palletId,
    required String side,
    required String position,
    required int? stackLevel,
    required int palletNumber,
  });

  Future<List<PalletWithTrailer>> getLeftoverPallets();

  Future<int> rolloverPallets({
    required List<int> palletIds,
    int? targetTrailerId,
    String? newTrailerName,
    bool newTrailerDefaultRun = false,
    String newTrailerLocation = '',
    required DateTime lastUpdatedDate,
  });
}

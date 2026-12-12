class Trailer {
  const Trailer({
    required this.id,
    required this.trailerName,
    required this.defaultRun,
    required this.currentLocation,
    this.tractorUnitId,
    this.isArchived = false,
    this.isDeleted = false,
  });

  final int id;
  final String trailerName;
  final bool defaultRun;
  final String currentLocation;
  final int? tractorUnitId;
  final bool isArchived;
  final bool isDeleted;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'trailer_name': trailerName,
      'default_run': defaultRun ? 1 : 0,
      'current_location': currentLocation,
      'tractor_unit_id': tractorUnitId,
      'is_archived': isArchived ? 1 : 0,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  factory Trailer.fromMap(Map<String, Object?> map) {
    return Trailer(
      id: map['id'] as int,
      trailerName: map['trailer_name'] as String,
      defaultRun: map['default_run'] == 1 || map['default_run'] == true,
      currentLocation: map['current_location'] as String,
      tractorUnitId: map['tractor_unit_id'] as int?,
      isArchived: map['is_archived'] == 1 || map['is_archived'] == true,
      isDeleted: map['is_deleted'] == 1 || map['is_deleted'] == true,
    );
  }
}

class TractorUnit {
  const TractorUnit({
    required this.id,
    required this.registration,
    required this.status,
    this.isArchived = false,
    this.isDeleted = false,
  });

  final int id;
  final String registration;
  final String status;
  final bool isArchived;
  final bool isDeleted;

  Map<String, Object?> toMap() => {
    'id': id,
    'registration': registration,
    'status': status,
    'is_archived': isArchived ? 1 : 0,
    'is_deleted': isDeleted ? 1 : 0,
  };

  factory TractorUnit.fromMap(Map<String, Object?> map) => TractorUnit(
    id: map['id'] as int,
    registration: map['registration'] as String,
    status: map['status'] as String,
    isArchived: map['is_archived'] == 1 || map['is_archived'] == true,
    isDeleted: map['is_deleted'] == 1 || map['is_deleted'] == true,
  );
}

class DeliveryStop {
  const DeliveryStop({
    required this.stopId,
    required this.trailerId,
    required this.address,
    required this.status,
  });

  final int stopId;
  final int trailerId;
  final String address;
  final String status;

  Map<String, Object?> toMap() {
    return {
      'stop_id': stopId,
      'trailer_id': trailerId,
      'address': address,
      'status': status,
    };
  }

  factory DeliveryStop.fromMap(Map<String, Object?> map) {
    return DeliveryStop(
      stopId: map['stop_id'] as int,
      trailerId: map['trailer_id'] as int,
      address: map['address'] as String,
      status: map['status'] as String,
    );
  }
}

class Pallet {
  const Pallet({
    required this.palletId,
    required this.stopId,
    required this.status,
    required this.lastUpdatedDate,
    this.side = 'Driver Side',
    this.position = 'Tail',
    this.stackLevel,
    this.palletNumber = 0,
    this.isArchived = false,
    this.isDeleted = false,
  });

  final int palletId;
  final int stopId;
  final String status;
  final DateTime lastUpdatedDate;
  final String side;
  final String position;
  final int? stackLevel;
  final int palletNumber;
  final bool isArchived;
  final bool isDeleted;

  bool get isRolloverEligible =>
      status.toLowerCase() == 'returned' ||
      status.toLowerCase() == 'undelivered';

  static List<Pallet> orderForLoading(Iterable<Pallet> pallets) {
    final ordered = List<Pallet>.of(pallets);
    ordered.sort((first, second) {
      final sequenceComparison = first.palletNumber.compareTo(
        second.palletNumber,
      );
      return sequenceComparison != 0
          ? sequenceComparison
          : first.palletId.compareTo(second.palletId);
    });
    return ordered;
  }

  static List<Pallet> orderForLifoOffload(Iterable<Pallet> pallets) =>
      orderForLoading(pallets).reversed.toList();

  Map<String, Object?> toMap() {
    return {
      'pallet_id': palletId,
      'stop_id': stopId,
      'status': status,
      'last_updated_date': lastUpdatedDate.toIso8601String(),
      'side': side,
      'position': position,
      'stack_level': stackLevel,
      'pallet_number': palletNumber,
      'is_archived': isArchived ? 1 : 0,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  factory Pallet.fromMap(Map<String, Object?> map) {
    return Pallet(
      palletId: map['pallet_id'] as int,
      stopId: map['stop_id'] as int,
      status: map['status'] as String,
      lastUpdatedDate: DateTime.parse(map['last_updated_date'] as String),
      side: map['side'] as String,
      position: map['position'] as String,
      stackLevel: map['stack_level'] as int?,
      palletNumber: map['pallet_number'] as int,
      isArchived: map['is_archived'] == 1 || map['is_archived'] == true,
      isDeleted: map['is_deleted'] == 1 || map['is_deleted'] == true,
    );
  }
}

class DeliveryStopWithPallets {
  const DeliveryStopWithPallets({required this.stop, required this.pallets});

  final DeliveryStop stop;
  final List<Pallet> pallets;
}

class PalletWithTrailer {
  const PalletWithTrailer({
    required this.pallet,
    required this.address,
    required this.trailerId,
    required this.trailerName,
    this.isTrailerInactive = false,
  });

  final Pallet pallet;
  final String address;
  final int trailerId;
  final String trailerName;
  final bool isTrailerInactive;
}

class PalletHistoryEvent {
  const PalletHistoryEvent({
    required this.id,
    required this.palletId,
    required this.trailerId,
    required this.trailerName,
    required this.tractorUnitId,
    required this.tractorRegistration,
    required this.palletStatus,
    required this.eventType,
    required this.occurredAt,
  });

  final int id;
  final int palletId;
  final int? trailerId;
  final String trailerName;
  final int? tractorUnitId;
  final String? tractorRegistration;
  final String palletStatus;
  final String eventType;
  final DateTime occurredAt;

  factory PalletHistoryEvent.fromMap(Map<String, Object?> map) =>
      PalletHistoryEvent(
        id: map['id'] as int,
        palletId: map['pallet_id'] as int,
        trailerId: map['trailer_id'] as int?,
        trailerName: map['trailer_name'] as String,
        tractorUnitId: map['tractor_unit_id'] as int?,
        tractorRegistration: map['tractor_registration'] as String?,
        palletStatus: map['pallet_status'] as String,
        eventType: map['event_type'] as String,
        occurredAt: DateTime.parse(map['occurred_at'] as String),
      );
}

List<PalletWithTrailer> filterRolloverPool(
  Iterable<PalletWithTrailer> pallets,
) {
  return pallets.where((item) => item.pallet.isRolloverEligible).toList();
}

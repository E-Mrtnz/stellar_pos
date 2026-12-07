/// Lifecycle state used by the future synchronization engine.
enum SyncState { pending, synced, updated, deleted }

/// Metadata shared by every persisted entity.
class SyncMetadata {
  final DateTime createdAt;
  final DateTime updatedAt;
  final int version;
  final int schemaVersion;
  final SyncState syncState;
  final DateTime? lastSyncedAt;
  final DateTime? deletedAt;
  final String? deviceId;
  final String? storeId;

  const SyncMetadata({
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.schemaVersion = 1,
    this.syncState = SyncState.pending,
    this.lastSyncedAt,
    this.deletedAt,
    this.deviceId,
    this.storeId,
  });

  factory SyncMetadata.initial({String? deviceId, String? storeId}) {
    final now = DateTime.now().toUtc();
    return SyncMetadata(createdAt: now, updatedAt: now, deviceId: deviceId, storeId: storeId);
  }

  SyncMetadata touch({SyncState? syncState, DateTime? now, bool deleted = false}) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    return SyncMetadata(
      createdAt: createdAt,
      updatedAt: timestamp,
      version: version + 1,
      schemaVersion: schemaVersion,
      syncState: deleted ? SyncState.deleted : (syncState ?? SyncState.updated),
      lastSyncedAt: lastSyncedAt,
      deletedAt: deleted ? timestamp : deletedAt,
      deviceId: deviceId,
      storeId: storeId,
    );
  }

  /// Returns the same lifecycle metadata explicitly bound to [ownerStoreId].
  ///
  /// This does not infer ownership: callers must obtain the store ID from an
  /// already-authorized active-store context.
  SyncMetadata withStoreId(String ownerStoreId) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}
    final timestamp = (at ?? DateTime.now()).toUtc();
    return SyncMetadata(
      createdAt: createdAt,
      updatedAt: updatedAt,
      version: version,
      schemaVersion: schemaVersion,
      syncState: SyncState.synced,
      lastSyncedAt: timestamp,
      deletedAt: deletedAt,
      deviceId: deviceId,
      storeId: storeId,
    );
  }

  Map<String, dynamic> toMap() => {
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'version': version,
        'schemaVersion': schemaVersion,
        'syncState': syncState.name,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
        'deletedAt': deletedAt?.toIso8601String(),
        'deviceId': deviceId,
        'storeId': storeId,
      };

  factory SyncMetadata.fromMap(Map<String, dynamic> map) {
    final created = _dateTime(map['createdAt']) ?? DateTime.now().toUtc();
    final updated = _dateTime(map['updatedAt']) ?? created;
    return SyncMetadata(
      createdAt: created,
      updatedAt: updated,
      version: _int(map['version'], fallback: 1),
      schemaVersion: _int(map['schemaVersion'], fallback: 1),
      syncState: _syncState(map['syncState']),
      lastSyncedAt: _dateTime(map['lastSyncedAt']),
      deletedAt: _dateTime(map['deletedAt']),
      deviceId: map['deviceId']?.toString(),
      storeId: map['storeId']?.toString(),
    );
  }

  static DateTime? _dateTime(dynamic value) {
    if (value is DateTime) return value.toUtc();
    return DateTime.tryParse(value?.toString() ?? '')?.toUtc();
  }

  static int _int(dynamic value, {required int fallback}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static SyncState _syncState(dynamic value) {
    final text = value?.toString();
    return SyncState.values.firstWhere((state) => state.name == text, orElse: () => SyncState.pending);
  }
}

/// Common contract for records persisted as serialized maps.
abstract interface class SyncableEntity {
  String get id;
  SyncMetadata get metadata;
  Map<String, dynamic> toMap();
}
).hasMatch(ownerStoreId)) {
      throw ArgumentError.value(
        ownerStoreId,
        'ownerStoreId',
        'Identificador de tienda inválido.',
      );
    }
    if (storeId != null && storeId != ownerStoreId) {
      throw StateError('El registro ya pertenece a otra tienda.');
    }
    return SyncMetadata(
      createdAt: createdAt,
      updatedAt: updatedAt,
      version: version,
      schemaVersion: schemaVersion,
      syncState: syncState,
      lastSyncedAt: lastSyncedAt,
      deletedAt: deletedAt,
      deviceId: deviceId,
      storeId: ownerStoreId,
    );
  }

  SyncMetadata markSynced({DateTime? at}) {
    final timestamp = (at ?? DateTime.now()).toUtc();
    return SyncMetadata(
      createdAt: createdAt,
      updatedAt: updatedAt,
      version: version,
      schemaVersion: schemaVersion,
      syncState: SyncState.synced,
      lastSyncedAt: timestamp,
      deletedAt: deletedAt,
      deviceId: deviceId,
      storeId: storeId,
    );
  }

  Map<String, dynamic> toMap() => {
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'version': version,
        'schemaVersion': schemaVersion,
        'syncState': syncState.name,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
        'deletedAt': deletedAt?.toIso8601String(),
        'deviceId': deviceId,
        'storeId': storeId,
      };

  factory SyncMetadata.fromMap(Map<String, dynamic> map) {
    final created = _dateTime(map['createdAt']) ?? DateTime.now().toUtc();
    final updated = _dateTime(map['updatedAt']) ?? created;
    return SyncMetadata(
      createdAt: created,
      updatedAt: updated,
      version: _int(map['version'], fallback: 1),
      schemaVersion: _int(map['schemaVersion'], fallback: 1),
      syncState: _syncState(map['syncState']),
      lastSyncedAt: _dateTime(map['lastSyncedAt']),
      deletedAt: _dateTime(map['deletedAt']),
      deviceId: map['deviceId']?.toString(),
      storeId: map['storeId']?.toString(),
    );
  }

  static DateTime? _dateTime(dynamic value) {
    if (value is DateTime) return value.toUtc();
    return DateTime.tryParse(value?.toString() ?? '')?.toUtc();
  }

  static int _int(dynamic value, {required int fallback}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static SyncState _syncState(dynamic value) {
    final text = value?.toString();
    return SyncState.values.firstWhere((state) => state.name == text, orElse: () => SyncState.pending);
  }
}

/// Common contract for records persisted as serialized maps.
abstract interface class SyncableEntity {
  String get id;
  SyncMetadata get metadata;
  Map<String, dynamic> toMap();
}

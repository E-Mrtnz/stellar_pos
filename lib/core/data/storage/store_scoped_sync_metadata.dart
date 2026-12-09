import 'package:stellar_pos/core/data/storage/store_data_scope.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

/// Creates or preserves entity metadata for the currently resolved data scope.
///
/// Local mode deliberately keeps legacy ownership unset. Cloud mode binds new
/// records to the already-authorized store and rejects attempts to move records
/// between stores. This helper never resolves or authorizes a store itself.
class StoreScopedSyncMetadata {
  const StoreScopedSyncMetadata._();

  static SyncMetadata initialFor(
    StoreDataScope scope, {
    String? deviceId,
  }) {
    if (scope.isLocal) {
      return SyncMetadata.initial(deviceId: deviceId);
    }
    return SyncMetadata.initial(
      deviceId: deviceId,
      storeId: scope.requiredStoreId,
    );
  }

  static SyncMetadata preserveFor(
    StoreDataScope scope,
    SyncMetadata metadata,
  ) {
    if (scope.isLocal) return metadata;
    return metadata.withStoreId(scope.requiredStoreId);
  }
}

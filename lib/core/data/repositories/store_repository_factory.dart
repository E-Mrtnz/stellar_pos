import 'package:stellar_pos/core/data/datasources/data_source.dart';
import 'package:stellar_pos/core/data/repositories/store_scoped_hive_repository.dart';
import 'package:stellar_pos/core/data/storage/store_data_scope.dart';
import 'package:stellar_pos/core/domain/repositories/repository.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

/// Builds repositories for one already-resolved application data scope.
///
/// Local mode delegates to the existing repository implementation unchanged.
/// Cloud mode uses the store-specific Hive namespace and rejects entities
/// without matching ownership metadata. New cloud entities must be created
/// with SyncMetadata.initial(storeId: scope.requiredStoreId).
class StoreRepositoryFactory {
  const StoreRepositoryFactory(this.scope);

  final StoreDataScope scope;

  Repository<T> create<T extends SyncableEntity>({
    required Repository<T> Function() localRepository,
    required String legacyBoxName,
    required T Function(Map<String, dynamic> map) fromMap,
    LocalDataSource<T>? cloudDataSource,
    Iterable<SyncableEntity> Function(T entity)? relatedEntities,
  }) {
    if (scope.isLocal) return localRepository();

    return StoreScopedHiveRepository<T>(
      storeId: scope.requiredStoreId,
      legacyBoxName: legacyBoxName,
      fromMap: fromMap,
      dataSource: cloudDataSource,
      relatedEntities: relatedEntities,
    );
  }
}

import 'package:stellar_pos/core/data/datasources/data_source.dart';
import 'package:stellar_pos/core/data/repositories/store_scoped_hive_repository.dart';
import 'package:stellar_pos/core/data/storage/store_data_scope.dart';
import 'package:stellar_pos/core/domain/repositories/repository.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

/// Builds repositories for one already-resolved application data scope.
///
/// Local mode delegates to the existing repository implementation unchanged.
/// Cloud mode always uses the store-specific Hive namespace and validates
/// entity ownership. This factory does not migrate or claim legacy records.
class StoreRepositoryFactory {
  const StoreRepositoryFactory(this.scope);

  final StoreDataScope scope;

  Repository<T> create<T extends SyncableEntity>({
    required Repository<T> Function() localRepository,
    required String legacyBoxName,
    required T Function(Map<String, dynamic> map) fromMap,
    required T Function(T entity, String storeId) prepareForStore,
    LocalDataSource<T>? cloudDataSource,
  }) {
    if (scope.isLocal) return localRepository();

    return StoreScopedHiveRepository<T>(
      storeId: scope.requiredStoreId,
      legacyBoxName: legacyBoxName,
      fromMap: fromMap,
      prepareForStore: prepareForStore,
      dataSource: cloudDataSource,
    );
  }
}

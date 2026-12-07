import 'package:stellar_pos/core/data/datasources/data_source.dart';
import 'package:stellar_pos/core/data/datasources/hive_data_source.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_entity_validator.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_storage_boxes.dart';
import 'package:stellar_pos/core/domain/repositories/repository.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

/// Hive repository whose namespace and every entity are bound to one store.
///
/// [prepareForStore] must return a copy carrying this repository's storeId.
/// It is deliberately explicit because entity models expose different copy
/// APIs, and silently claiming legacy records would risk cross-store leakage.
class StoreScopedHiveRepository<T extends SyncableEntity>
    implements Repository<T> {
  StoreScopedHiveRepository({
    required String storeId,
    required String legacyBoxName,
    required T Function(Map<String, dynamic> map) fromMap,
    required T Function(T entity, String storeId) prepareForStore,
    LocalDataSource<T>? dataSource,
  })  : storeId = storeId,
        _prepareForStore = prepareForStore,
        _validator = StoreScopedEntityValidator(storeId),
        _local = dataSource ??
            HiveDataSource<T>(
              boxName: StoreScopedStorageBoxes.forStore(
                storeId: storeId,
                legacyBoxName: legacyBoxName,
              ),
              fromMap: fromMap,
            );

  final String storeId;
  final T Function(T entity, String storeId) _prepareForStore;
  final StoreScopedEntityValidator _validator;
  final LocalDataSource<T> _local;

  @override
  Future<List<T>> getAll() async {
    final entities = await _local.getAll();
    _validator.validateAll(entities);
    return entities;
  }

  @override
  Future<T?> getById(String id) async {
    final entity = await _local.getById(id);
    if (entity != null) _validator.validate(entity);
    return entity;
  }

  @override
  Future<void> save(T entity) async {
    final prepared = _prepareForStore(entity, storeId);
    _validator.validate(prepared);
    await _local.save(prepared);
  }

  @override
  Future<void> delete(String id) async {
    final existing = await _local.getById(id);
    if (existing == null) return;
    _validator.validate(existing);
    await _local.delete(id);
  }
}

import 'package:stellar_pos/core/data/datasources/data_source.dart';
import 'package:stellar_pos/core/data/datasources/hive_data_source.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_entity_validator.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_storage_boxes.dart';
import 'package:stellar_pos/core/domain/repositories/repository.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

/// Hive repository whose namespace and every entity are bound to one store.
///
/// Ownership must already be present on a new entity before save. This
/// repository never stamps an unowned record, because doing so could silently
/// claim legacy data when a caller passes an object from local mode.
class StoreScopedHiveRepository<T extends SyncableEntity>
    implements Repository<T> {
  StoreScopedHiveRepository({
    required this.storeId,
    required String legacyBoxName,
    required T Function(Map<String, dynamic> map) fromMap,
    LocalDataSource<T>? dataSource,
    Iterable<SyncableEntity> Function(T entity)? relatedEntities,
  })  : _validator = StoreScopedEntityValidator(storeId),
        _relatedEntities = relatedEntities,
        _local = dataSource ??
            HiveDataSource<T>(
              boxName: StoreScopedStorageBoxes.forStore(
                storeId: storeId,
                legacyBoxName: legacyBoxName,
              ),
              fromMap: fromMap,
            );

  final String storeId;
  final StoreScopedEntityValidator _validator;
  final Iterable<SyncableEntity> Function(T entity)? _relatedEntities;
  final LocalDataSource<T> _local;

  @override
  Future<List<T>> getAll() async {
    final entities = await _local.getAll();
    for (final entity in entities) {
      _validateGraph(entity);
    }
    return entities;
  }

  @override
  Future<T?> getById(String id) async {
    final entity = await _local.getById(id);
    if (entity != null) _validateGraph(entity);
    return entity;
  }

  @override
  Future<void> save(T entity) async {
    _validateGraph(entity);
    await _local.save(entity);
  }

  void _validateGraph(T entity) {
    _validator.validateGraph(entity, relatedEntities: _relatedEntities);
  }

  @override
  Future<void> delete(String id) async {
    final existing = await _local.getById(id);
    if (existing == null) return;
    _validateGraph(existing);
    await _local.delete(id);
  }
}

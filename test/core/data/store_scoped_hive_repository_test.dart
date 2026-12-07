import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/data/datasources/data_source.dart';
import 'package:stellar_pos/core/data/repositories/store_scoped_hive_repository.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

class _Entity implements SyncableEntity {
  _Entity(this.id, this.metadata);

  @override
  final String id;
  @override
  final SyncMetadata metadata;

  @override
  Map<String, dynamic> toMap() => {'id': id, 'metadata': metadata.toMap()};
}

class _MemorySource implements LocalDataSource<_Entity> {
  final Map<String, _Entity> values = {};

  @override
  Future<List<_Entity>> getAll() async => values.values.toList();

  @override
  Future<_Entity?> getById(String id) async => values[id];

  @override
  Future<void> save(_Entity entity) async => values[entity.id] = entity;

  @override
  Future<void> delete(String id) async => values.remove(id);
}

SyncMetadata _metadata(String? storeId) => SyncMetadata(
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      storeId: storeId,
    );

void main() {
  group('StoreScopedHiveRepository', () {
    late _MemorySource source;
    late StoreScopedHiveRepository<_Entity> repository;

    setUp(() {
      source = _MemorySource();
      repository = StoreScopedHiveRepository<_Entity>(
        storeId: 'store-a',
        legacyBoxName: 'products',
        fromMap: (_) => throw UnimplementedError(),
        prepareForStore: (entity, storeId) => _Entity(
          entity.id,
          SyncMetadata(
            createdAt: entity.metadata.createdAt,
            updatedAt: entity.metadata.updatedAt,
            version: entity.metadata.version,
            schemaVersion: entity.metadata.schemaVersion,
            syncState: entity.metadata.syncState,
            lastSyncedAt: entity.metadata.lastSyncedAt,
            deletedAt: entity.metadata.deletedAt,
            deviceId: entity.metadata.deviceId,
            storeId: storeId,
          ),
        ),
        dataSource: source,
      );
    });

    test('stamps ownership before saving new records', () async {
      await repository.save(_Entity('p1', _metadata(null)));
      expect(source.values['p1']!.metadata.storeId, 'store-a');
    });

    test('rejects a prepared entity with a different owner', () async {
      final invalid = StoreScopedHiveRepository<_Entity>(
        storeId: 'store-a',
        legacyBoxName: 'products',
        fromMap: (_) => throw UnimplementedError(),
        prepareForStore: (entity, _) => entity,
        dataSource: source,
      );
      await expectLater(
        invalid.save(_Entity('p2', _metadata('store-b'))),
        throwsStateError,
      );
    });

    test('rejects legacy records when reading a store namespace', () async {
      source.values['legacy'] = _Entity('legacy', _metadata(null));
      await expectLater(repository.getAll(), throwsStateError);
      await expectLater(repository.getById('legacy'), throwsStateError);
    });

    test('does not delete a record with mismatched ownership', () async {
      source.values['foreign'] = _Entity('foreign', _metadata('store-b'));
      await expectLater(repository.delete('foreign'), throwsStateError);
      expect(source.values.containsKey('foreign'), isTrue);
    });

    test('reads records owned by its store', () async {
      source.values['p1'] = _Entity('p1', _metadata('store-a'));
      expect((await repository.getAll()).single.id, 'p1');
      expect((await repository.getById('p1'))?.id, 'p1');
    });
  });
}

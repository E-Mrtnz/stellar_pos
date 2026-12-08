import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/cloud_active_store_context.dart';
import 'package:stellar_pos/core/cloud_active_store_selection.dart';
import 'package:stellar_pos/core/cloud_sync_worker.dart';
import 'package:stellar_pos/core/data/datasources/data_source.dart';
import 'package:stellar_pos/core/data/repositories/store_repository_factory.dart';
import 'package:stellar_pos/core/data/storage/store_data_scope.dart';
import 'package:stellar_pos/core/domain/repositories/repository.dart';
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

class _Repository implements Repository<_Entity> {
  @override
  Future<List<_Entity>> getAll() async => [];
  @override
  Future<_Entity?> getById(String id) async => null;
  @override
  Future<void> save(_Entity entity) async {}
  @override
  Future<void> delete(String id) async {}
}

class _Source implements LocalDataSource<_Entity> {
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

class _Selection implements ActiveCloudStoreSelection {
  @override
  Future<String?> read(String userId) async => 'store-a';
  @override
  Future<void> write(String userId, String storeId) async {}
  @override
  Future<void> clear(String userId) async {}
}

class _Gate implements CloudSyncSessionGate {
  @override
  Future<bool> canSyncStore(String storeId) async => storeId == 'store-a';
}

Future<StoreDataScope> _cloudScope() => StoreDataScopeResolver(
      ActiveCloudStoreContextResolver(
        selection: _Selection(),
        sessionGate: _Gate(),
      ),
    ).resolveForUser('user-a');

SyncMetadata _metadata(String? storeId) => SyncMetadata(
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      storeId: storeId,
    );

void main() {
  group('StoreRepositoryFactory', () {
    test('local mode returns the existing repository unchanged', () {
      final local = _Repository();
      final factory = StoreRepositoryFactory(StoreDataScope.local);

      final result = factory.create<_Entity>(
        localRepository: () => local,
        legacyBoxName: 'products',
        fromMap: (_) => throw UnimplementedError(),
        prepareForStore: (entity, _) => entity,
      );

      expect(identical(result, local), isTrue);
    });

    test('cloud mode stamps ownership and persists through scoped source', () async {
      final source = _Source();
      final factory = StoreRepositoryFactory(await _cloudScope());

      final repository = factory.create<_Entity>(
        localRepository: _Repository.new,
        legacyBoxName: 'products',
        fromMap: (_) => throw UnimplementedError(),
        prepareForStore: (entity, storeId) => _Entity(
          entity.id,
          entity.metadata.withStoreId(storeId),
        ),
        cloudDataSource: source,
      );

      await repository.save(_Entity('product-1', _metadata(null)));

      expect(source.values['product-1']?.metadata.storeId, 'store-a');
      expect((await repository.getAll()).single.id, 'product-1');
    });

    test('cloud mode rejects legacy records rather than claiming them', () async {
      final source = _Source()
        ..values['legacy'] = _Entity('legacy', _metadata(null));
      final factory = StoreRepositoryFactory(await _cloudScope());
      final repository = factory.create<_Entity>(
        localRepository: _Repository.new,
        legacyBoxName: 'products',
        fromMap: (_) => throw UnimplementedError(),
        prepareForStore: (entity, storeId) =>
            _Entity(entity.id, entity.metadata.withStoreId(storeId)),
        cloudDataSource: source,
      );

      await expectLater(repository.getAll(), throwsStateError);
      await expectLater(repository.getById('legacy'), throwsStateError);
    });
  });
}

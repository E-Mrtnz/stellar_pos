import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/data/datasources/data_source.dart';
import 'package:stellar_pos/core/data/repositories/store_scoped_hive_repository.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

class _Entity implements SyncableEntity {
  _Entity(this.id, this.metadata, {this.children = const []});
  @override
  final String id;
  @override
  final SyncMetadata metadata;
  final List<_Entity> children;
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
        dataSource: source,
        relatedEntities: (entity) => entity.children,
      );
    });

    test('persists entities explicitly owned by its store', () async {
      final entity = _Entity('p1', _metadata('store-a'));
      await repository.save(entity);
      expect(source.values['p1']?.metadata.storeId, 'store-a');
    });

    test('rejects unowned entities instead of claiming legacy data', () async {
      await expectLater(
        repository.save(_Entity('legacy', _metadata(null))),
        throwsStateError,
      );
      expect(source.values, isEmpty);
    });

    test('rejects an aggregate containing an unowned child', () async {
      final aggregate = _Entity(
        'sale-1',
        _metadata('store-a'),
        children: [_Entity('sale-item-1', _metadata(null))],
      );

      await expectLater(repository.save(aggregate), throwsStateError);
      expect(source.values, isEmpty);
    });

    test('rejects an aggregate containing a child from another store', () async {
      final aggregate = _Entity(
        'sale-2',
        _metadata('store-a'),
        children: [_Entity('sale-item-2', _metadata('store-b'))],
      );

      await expectLater(repository.save(aggregate), throwsStateError);
      expect(source.values, isEmpty);
    });

    test('rejects entities owned by another store', () async {
      await expectLater(
        repository.save(_Entity('foreign', _metadata('store-b'))),
        throwsStateError,
      );
      expect(source.values, isEmpty);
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

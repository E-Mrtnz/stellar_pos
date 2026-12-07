import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_entity_validator.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

class _Entity implements SyncableEntity {
  _Entity(this.id, this.metadata);

  @override
  final String id;

  @override
  final SyncMetadata metadata;

  @override
  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'metadata': metadata.toMap(),
      };
}

SyncMetadata _metadata({String? storeId}) => SyncMetadata(
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      storeId: storeId,
    );

void main() {
  group('StoreScopedEntityValidator', () {
    test('accepts an entity owned by the requested store', () {
      final validator = StoreScopedEntityValidator('store-a');
      expect(
        () => validator.validate(_Entity('product-1', _metadata(storeId: 'store-a'))),
        returnsNormally,
      );
    });

    test('rejects legacy entities without an explicit owner', () {
      final validator = StoreScopedEntityValidator('store-a');
      expect(
        () => validator.validate(_Entity('legacy-product', _metadata())),
        throwsStateError,
      );
    });

    test('rejects entities owned by a different store', () {
      final validator = StoreScopedEntityValidator('store-a');
      expect(
        () => validator.validate(_Entity('product-b', _metadata(storeId: 'store-b'))),
        throwsStateError,
      );
    });

    test('validates every entity in a batch', () {
      final validator = StoreScopedEntityValidator('store-a');
      final entities = <_Entity>[
        _Entity('product-1', _metadata(storeId: 'store-a')),
        _Entity('product-2', _metadata(storeId: 'store-b')),
      ];
      expect(() => validator.validateAll(entities), throwsStateError);
    });

    test('rejects malformed store identifiers', () {
      expect(() => StoreScopedEntityValidator('bad/store'), throwsArgumentError);
    });
  });
}

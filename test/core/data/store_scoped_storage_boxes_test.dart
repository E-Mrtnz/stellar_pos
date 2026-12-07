import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/data/storage/storage_boxes.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_storage_boxes.dart';

void main() {
  group('StoreScopedStorageBoxes', () {
    test('creates deterministic names scoped to each store', () {
      final first = StoreScopedStorageBoxes.forStore(
        storeId: 'store-a',
        legacyBoxName: StorageBoxes.products,
      );
      final second = StoreScopedStorageBoxes.forStore(
        storeId: 'store-b',
        legacyBoxName: StorageBoxes.products,
      );

      expect(first, 'store_v1_store-a__products');
      expect(second, 'store_v1_store-b__products');
      expect(first, isNot(second));
    });

    test('keeps each business collection separate', () {
      final products = StoreScopedStorageBoxes.forStore(
        storeId: 'store-a',
        legacyBoxName: StorageBoxes.products,
      );
      final sales = StoreScopedStorageBoxes.forStore(
        storeId: 'store-a',
        legacyBoxName: StorageBoxes.sales,
      );

      expect(products, isNot(sales));
    });

    test('rejects malformed store identifiers', () {
      for (final storeId in <String>['', 'store/a', '../store', 'store a']) {
        expect(
          () => StoreScopedStorageBoxes.forStore(
            storeId: storeId,
            legacyBoxName: StorageBoxes.products,
          ),
          throwsArgumentError,
        );
      }
    });

    test('does not allow metadata or arbitrary boxes to be store scoped', () {
      for (final boxName in <String>[
        StorageBoxes.storageMetadata,
        'cloud_sync_outbox',
        'unknown',
      ]) {
        expect(
          () => StoreScopedStorageBoxes.forStore(
            storeId: 'store-a',
            legacyBoxName: boxName,
          ),
          throwsArgumentError,
        );
      }
    });

    test('does not rename legacy boxes', () {
      expect(StorageBoxes.products, 'products');
      expect(StorageBoxes.sales, 'sales');
      expect(StorageBoxes.purchases, 'purchases');
    });
  });
}

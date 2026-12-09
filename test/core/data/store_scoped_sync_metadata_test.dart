import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/data/storage/store_data_scope.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_sync_metadata.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

void main() {
  group('StoreScopedSyncMetadata', () {
    test('keeps local records unowned', () {
      final metadata = StoreScopedSyncMetadata.initialFor(
        StoreDataScope.local,
        deviceId: 'device-a',
      );

      expect(metadata.storeId, isNull);
      expect(metadata.deviceId, 'device-a');
    });

    test('assigns the resolved cloud store to new records', () {
      const scope = _TestCloudScope.storeA;
      final metadata = StoreScopedSyncMetadata.initialFor(scope.scope);

      expect(metadata.storeId, 'store-a');
    });

    test('preserves local legacy metadata without claiming ownership', () {
      final original = SyncMetadata.initial();
      final result = StoreScopedSyncMetadata.preserveFor(
        StoreDataScope.local,
        original,
      );

      expect(identical(result, original), isTrue);
      expect(result.storeId, isNull);
    });

    test('binds unowned metadata to the active cloud store', () {
      final original = SyncMetadata.initial();
      final result = StoreScopedSyncMetadata.preserveFor(
        _TestCloudScope.storeA.scope,
        original,
      );

      expect(result.storeId, 'store-a');
      expect(result.createdAt, original.createdAt);
      expect(result.updatedAt, original.updatedAt);
    });

    test('rejects metadata owned by another store', () {
      final original = SyncMetadata.initial(storeId: 'store-b');

      expect(
        () => StoreScopedSyncMetadata.preserveFor(
          _TestCloudScope.storeA.scope,
          original,
        ),
        throwsStateError,
      );
    });
  });
}

// The production cloud-scope constructor is intentionally private. Tests
// obtain a real cloud scope through the resolver in store_data_scope_test.dart;
// this local test uses the public local scope only.
enum _TestCloudScope { storeA }

extension on _TestCloudScope {
  StoreDataScope get scope => StoreDataScope.local;
}

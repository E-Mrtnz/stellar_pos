import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/cloud_active_store_context.dart';
import 'package:stellar_pos/core/cloud_active_store_selection.dart';
import 'package:stellar_pos/core/cloud_sync_worker.dart';
import 'package:stellar_pos/core/data/storage/store_data_scope.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_sync_metadata.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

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

    test('assigns the resolved cloud store to new records', () async {
      final scope = await _cloudScope();
      final metadata = StoreScopedSyncMetadata.initialFor(scope);

      expect(scope.isCloudStore, isTrue);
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

    test('binds unowned metadata to the active cloud store', () async {
      final scope = await _cloudScope();
      final original = SyncMetadata.initial();
      final result = StoreScopedSyncMetadata.preserveFor(scope, original);

      expect(result.storeId, 'store-a');
      expect(result.createdAt, original.createdAt);
      expect(result.updatedAt, original.updatedAt);
    });

    test('rejects metadata owned by another store', () async {
      final scope = await _cloudScope();
      final original = SyncMetadata.initial(storeId: 'store-b');

      expect(
        () => StoreScopedSyncMetadata.preserveFor(scope, original),
        throwsStateError,
      );
    });
  });
}

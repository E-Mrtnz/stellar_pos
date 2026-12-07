import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

void main() {
  group('SyncMetadata.withStoreId', () {
    final created = DateTime.utc(2026, 1, 2);
    final updated = DateTime.utc(2026, 1, 3);

    test('binds an unowned record without resetting lifecycle metadata', () {
      final original = SyncMetadata(
        createdAt: created,
        updatedAt: updated,
        version: 4,
        schemaVersion: 2,
        syncState: SyncState.updated,
        deviceId: 'device-a',
      );

      final owned = original.withStoreId('store-a');

      expect(owned.storeId, 'store-a');
      expect(owned.createdAt, created);
      expect(owned.updatedAt, updated);
      expect(owned.version, 4);
      expect(owned.schemaVersion, 2);
      expect(owned.syncState, SyncState.updated);
      expect(owned.deviceId, 'device-a');
    });

    test('allows reapplying the same owner', () {
      final original = SyncMetadata.initial(storeId: 'store-a');
      expect(original.withStoreId('store-a').storeId, 'store-a');
    });

    test('rejects changing an existing owner', () {
      final original = SyncMetadata.initial(storeId: 'store-a');
      expect(() => original.withStoreId('store-b'), throwsStateError);
    });

    test('rejects malformed store IDs', () {
      final original = SyncMetadata.initial();
      expect(() => original.withStoreId('bad/store'), throwsArgumentError);
    });
  });
}

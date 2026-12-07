import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/cloud_active_store_context.dart';
import 'package:stellar_pos/core/data/storage/store_data_scope.dart';

void main() {
  group('StoreDataScope', () {
    test('local scope is explicit and has no store ID', () {
      const scope = StoreDataScope.local;

      expect(scope.isLocal, isTrue);
      expect(scope.isCloudStore, isFalse);
      expect(scope.storeId, isNull);
      expect(() => scope.requiredStoreId, throwsStateError);
    });

    test('cloud scope carries the authorized context store ID', () {
      final scope = StoreDataScope.fromAuthorizedContext(
        const ActiveCloudStoreContext(
          userId: 'user-1',
          storeId: 'STORE_01',
        ),
      );

      expect(scope.isCloudStore, isTrue);
      expect(scope.isLocal, isFalse);
      expect(scope.requiredStoreId, 'STORE_01');
    });

    test('rejects malformed user identity', () {
      expect(
        () => StoreDataScope.fromAuthorizedContext(
          const ActiveCloudStoreContext(userId: 'bad/user', storeId: 'store-1'),
        ),
        throwsArgumentError,
      );
    });

    test('rejects malformed store identity', () {
      expect(
        () => StoreDataScope.fromAuthorizedContext(
          const ActiveCloudStoreContext(userId: 'user-1', storeId: 'bad/store'),
        ),
        throwsArgumentError,
      );
    });

    test('scopes compare by mode and store identity', () {
      final first = StoreDataScope.fromAuthorizedContext(
        const ActiveCloudStoreContext(userId: 'user-1', storeId: 'store-1'),
      );
      final sameStore = StoreDataScope.fromAuthorizedContext(
        const ActiveCloudStoreContext(userId: 'user-2', storeId: 'store-1'),
      );
      final otherStore = StoreDataScope.fromAuthorizedContext(
        const ActiveCloudStoreContext(userId: 'user-1', storeId: 'store-2'),
      );

      expect(first, sameStore);
      expect(first.hashCode, sameStore.hashCode);
      expect(first, isNot(otherStore));
      expect(first, isNot(const StoreDataScope.local));
    });
  });
}

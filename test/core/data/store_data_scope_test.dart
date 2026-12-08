import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/cloud_active_store_context.dart';
import 'package:stellar_pos/core/cloud_active_store_selection.dart';
import 'package:stellar_pos/core/cloud_sync_worker.dart';
import 'package:stellar_pos/core/data/storage/store_data_scope.dart';

class _Selection implements ActiveCloudStoreSelection {
  _Selection(this.value);
  final String? value;

  @override
  Future<String?> read(String userId) async => value;
  @override
  Future<void> write(String userId, String storeId) async {}
  @override
  Future<void> clear(String userId) async {}
}

class _Gate implements CloudSyncSessionGate {
  _Gate(this.allowed);
  final bool allowed;
  int checks = 0;

  @override
  Future<bool> canSyncStore(String storeId) async {
    checks++;
    return allowed;
  }
}

void main() {
  group('StoreDataScope', () {
    test('local scope is explicit and has no store ID', () {
      final scope = StoreDataScope.local;
      expect(scope.isLocal, isTrue);
      expect(scope.isCloudStore, isFalse);
      expect(scope.storeId, isNull);
      expect(() => scope.requiredStoreId, throwsStateError);
    });

    test('creates cloud scope only after membership is verified', () async {
      final gate = _Gate(true);
      final activeResolver = ActiveCloudStoreContextResolver(
        selection: _Selection('STORE_01'),
        sessionGate: gate,
      );
      final resolver = StoreDataScopeResolver(activeResolver);

      final scope = await resolver.resolveForUser('user-1');

      expect(gate.checks, 1);
      expect(scope.isCloudStore, isTrue);
      expect(scope.requiredStoreId, 'STORE_01');
    });

    test('falls back to local when membership is not authorized', () async {
      final gate = _Gate(false);
      final resolver = StoreDataScopeResolver(
        ActiveCloudStoreContextResolver(
          selection: _Selection('STORE_01'),
          sessionGate: gate,
        ),
      );

      final scope = await resolver.resolveForUser('user-1');

      expect(gate.checks, 1);
      expect(scope, StoreDataScope.local);
    });

    test('uses local scope when no store is selected', () async {
      final gate = _Gate(true);
      final resolver = StoreDataScopeResolver(
        ActiveCloudStoreContextResolver(
          selection: _Selection(null),
          sessionGate: gate,
        ),
      );

      expect(await resolver.resolveForUser('user-1'), StoreDataScope.local);
      expect(gate.checks, 0);
    });

    test('propagates membership transport failures', () async {
      final resolver = StoreDataScopeResolver(
        ActiveCloudStoreContextResolver(
          selection: _Selection('STORE_01'),
          sessionGate: _FailingGate(),
        ),
      );

      await expectLater(
        resolver.resolveForUser('user-1'),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects malformed user identity before resolving a scope', () async {
      final resolver = StoreDataScopeResolver(
        ActiveCloudStoreContextResolver(
          selection: _Selection('STORE_01'),
          sessionGate: _Gate(true),
        ),
      );

      await expectLater(
        resolver.resolveForUser('bad/user'),
        throwsArgumentError,
      );
    });
  });
}

class _FailingGate implements CloudSyncSessionGate {
  @override
  Future<bool> canSyncStore(String storeId) =>
      Future<bool>.error(StateError('network unavailable'));
}

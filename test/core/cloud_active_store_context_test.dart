import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/cloud_active_store_context.dart';
import 'package:stellar_pos/core/cloud_active_store_selection.dart';
import 'package:stellar_pos/core/cloud_sync_worker.dart';

class _MemorySelection implements ActiveCloudStoreSelection {
  final Map<String, String> values = <String, String>{};

  @override
  Future<void> clear(String userId) async => values.remove(userId);

  @override
  Future<String?> read(String userId) async => values[userId];

  @override
  Future<void> write(String userId, String storeId) async {
    values[userId] = storeId;
  }
}

class _SessionGate implements CloudSyncSessionGate {
  _SessionGate(this.allowedStores);

  final Set<String> allowedStores;
  final List<String> checkedStores = <String>[];

  @override
  Future<bool> canSyncStore(String storeId) async {
    checkedStores.add(storeId);
    return allowedStores.contains(storeId);
  }
}

class _FailingSessionGate implements CloudSyncSessionGate {
  @override
  Future<bool> canSyncStore(String storeId) =>
      Future<bool>.error(StateError('network unavailable'));
}

void main() {
  test('resolves a saved selection only after membership is verified', () async {
    final selection = _MemorySelection()..values['user-a'] = 'store-a';
    final gate = _SessionGate(<String>{'store-a'});
    final resolver = ActiveCloudStoreContextResolver(
      selection: selection,
      sessionGate: gate,
    );

    final context = await resolver.resolveForUser('user-a');

    expect(context?.userId, 'user-a');
    expect(context?.storeId, 'store-a');
    expect(gate.checkedStores, <String>['store-a']);
  });

  test('does not resolve a store when membership is inactive or absent', () async {
    final selection = _MemorySelection()..values['user-a'] = 'store-a';
    final resolver = ActiveCloudStoreContextResolver(
      selection: selection,
      sessionGate: _SessionGate(<String>{}),
    );

    expect(await resolver.resolveForUser('user-a'), isNull);
    // A failed authorization check must not silently erase the user's choice.
    expect(selection.values['user-a'], 'store-a');
  });

  test('does not resolve a store when no selection exists', () async {
    final gate = _SessionGate(<String>{'store-a'});
    final resolver = ActiveCloudStoreContextResolver(
      selection: _MemorySelection(),
      sessionGate: gate,
    );

    expect(await resolver.resolveForUser('user-a'), isNull);
    expect(gate.checkedStores, isEmpty);
  });

  test('propagates membership transport failures instead of treating them as revocation', () async {
    final selection = _MemorySelection()..values['user-a'] = 'store-a';
    final resolver = ActiveCloudStoreContextResolver(
      selection: selection,
      sessionGate: _FailingSessionGate(),
    );

    await expectLater(
      resolver.resolveForUser('user-a'),
      throwsA(isA<StateError>()),
    );
    expect(selection.values['user-a'], 'store-a');
  });

  test('rejects malformed user identity before reading a selection', () async {
    final selection = _MemorySelection();
    final resolver = ActiveCloudStoreContextResolver(
      selection: selection,
      sessionGate: _SessionGate(<String>{}),
    );

    await expectLater(
      resolver.resolveForUser('bad/user'),
      throwsArgumentError,
    );
    expect(selection.values, isEmpty);
  });
}

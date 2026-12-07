import 'package:stellar_pos/core/cloud_active_store_selection.dart';
import 'package:stellar_pos/core/cloud_sync_worker.dart';

/// A store context is usable only after the current user's membership check.
class ActiveCloudStoreContext {
  const ActiveCloudStoreContext({
    required this.userId,
    required this.storeId,
  });

  final String userId;
  final String storeId;
}

/// Resolves the explicit device preference into an authorized store context.
///
/// A saved selection is only a hint. It never grants access by itself. The
/// membership gate is checked on every resolution, and transport errors are
/// allowed to propagate so an offline/network failure is not mistaken for a
/// revoked membership.
class ActiveCloudStoreContextResolver {
  const ActiveCloudStoreContextResolver({
    required ActiveCloudStoreSelection selection,
    required CloudSyncSessionGate sessionGate,
  })  : _selection = selection,
        _sessionGate = sessionGate;

  final ActiveCloudStoreSelection _selection;
  final CloudSyncSessionGate _sessionGate;

  Future<ActiveCloudStoreContext?> resolveForUser(String userId) async {
    if (userId.trim().isEmpty || userId.contains('/')) {
      throw ArgumentError.value(
        userId,
        'userId',
        'Identificador de usuario inválido.',
      );
    }

    final storeId = await _selection.read(userId);
    if (storeId == null) return null;

    if (!await _sessionGate.canSyncStore(storeId)) return null;

    return ActiveCloudStoreContext(userId: userId, storeId: storeId);
  }
}

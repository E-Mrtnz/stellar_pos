import 'package:stellar_pos/core/cloud_active_store_context.dart';

/// Selects the local data boundary used by an application instance.
///
/// Local mode intentionally keeps using the existing global repositories so
/// current installations retain access to their existing data. Cloud mode can
/// only be produced by [StoreDataScopeResolver], which asks the active-store
/// resolver to verify the current user's membership first.
enum StoreDataScopeType { local, cloudStore }

class StoreDataScope {
  const StoreDataScope._({required this.type, this.storeId});

  static const StoreDataScope local = StoreDataScope._(
    type: StoreDataScopeType.local,
  );

  final StoreDataScopeType type;
  final String? storeId;

  bool get isLocal => type == StoreDataScopeType.local;
  bool get isCloudStore => type == StoreDataScopeType.cloudStore;

  String get requiredStoreId {
    final value = storeId;
    if (!isCloudStore || value == null) {
      throw StateError('El alcance local no tiene una tienda asociada.');
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is StoreDataScope &&
      other.type == type &&
      other.storeId == storeId;

  @override
  int get hashCode => Object.hash(type, storeId);

  @override
  String toString() =>
      isLocal ? 'StoreDataScope.local' : 'StoreDataScope.cloudStore($storeId)';
}

/// The only public path for resolving a cloud data scope.
///
/// A saved store selection is not sufficient: [ActiveCloudStoreContextResolver]
/// verifies membership before this class creates a cloud scope. A missing or
/// unauthorized selection deliberately resolves to local mode.
class StoreDataScopeResolver {
  const StoreDataScopeResolver(this._activeStoreResolver);

  final ActiveCloudStoreContextResolver _activeStoreResolver;

  Future<StoreDataScope> resolveForUser(String userId) async {
    final context = await _activeStoreResolver.resolveForUser(userId);
    if (context == null) return StoreDataScope.local;

    final storeId = context.storeId.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(storeId)) {
      throw ArgumentError.value(
        context.storeId,
        'context.storeId',
        'El identificador de tienda no es válido.',
      );
    }
    if (context.userId.trim().isEmpty || context.userId.contains('/')) {
      throw ArgumentError.value(
        context.userId,
        'context.userId',
        'El contexto de usuario no es válido.',
      );
    }

    return StoreDataScope._(
      type: StoreDataScopeType.cloudStore,
      storeId: storeId,
    );
  }
}

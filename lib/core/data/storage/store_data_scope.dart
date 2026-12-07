import 'package:stellar_pos/core/cloud_active_store_context.dart';

/// Selects the local data boundary used by an application instance.
///
/// Local mode intentionally keeps using the existing global repositories so
/// current installations retain access to their existing data. Cloud mode
/// carries only a store ID obtained from an authorized active-store context;
/// it never reads the user's saved store preference itself.
enum StoreDataScopeType { local, cloudStore }

class StoreDataScope {
  const StoreDataScope._({
    required this.type,
    this.storeId,
  });

  static const StoreDataScope local = StoreDataScope._(
    type: StoreDataScopeType.local,
  );

  factory StoreDataScope.fromAuthorizedContext(
    ActiveCloudStoreContext context,
  ) {
    final userId = context.userId.trim();
    final storeId = context.storeId.trim();

    if (userId.isEmpty || userId.contains('/')) {
      throw ArgumentError.value(
        context.userId,
        'context.userId',
        'El contexto de usuario no es válido.',
      );
    }
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(storeId)) {
      throw ArgumentError.value(
        context.storeId,
        'context.storeId',
        'El identificador de tienda no es válido.',
      );
    }

    return StoreDataScope._(
      type: StoreDataScopeType.cloudStore,
      storeId: storeId,
    );
  }

  final StoreDataScopeType type;
  final String? storeId;

  bool get isLocal => type == StoreDataScopeType.local;
  bool get isCloudStore => type == StoreDataScopeType.cloudStore;

  /// Prevents accidentally using a local scope where a cloud store is needed.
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
  String toString() => isLocal ? 'StoreDataScope.local' : 'StoreDataScope.cloudStore($storeId)';
}

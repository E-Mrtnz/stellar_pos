import 'package:stellar_pos/core/models/sync_metadata.dart';

/// Enforces ownership at the boundary of a store-scoped local repository.
///
/// A store namespace is not sufficient on its own: every entity entering or
/// leaving that namespace must carry the same store identity. Legacy records
/// without a storeId are deliberately rejected rather than implicitly claimed.
class StoreScopedEntityValidator {
  StoreScopedEntityValidator(this.storeId) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(storeId)) {
      throw ArgumentError.value(
        storeId,
        'storeId',
        'Identificador de tienda inválido.',
      );
    }
  }

  final String storeId;

  void validate(SyncableEntity entity) {
    final entityStoreId = entity.metadata.storeId;
    if (entityStoreId == null || entityStoreId.isEmpty) {
      throw StateError(
        'El registro ${entity.id} no tiene una tienda propietaria asignada.',
      );
    }
    if (entityStoreId != storeId) {
      throw StateError(
        'El registro ${entity.id} pertenece a otra tienda.',
      );
    }
  }

  void validateGraph(
    SyncableEntity root, {
    Iterable<SyncableEntity> Function(SyncableEntity entity)? relatedEntities,
  }) {
    validate(root);
    if (relatedEntities == null) return;
    validateAll(relatedEntities(root));
  }

  void validateAll(Iterable<SyncableEntity> entities) {
    for (final entity in entities) {
      validate(entity);
    }
  }
}

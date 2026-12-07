import 'package:stellar_pos/core/data/storage/storage_boxes.dart';

/// Builds isolated Hive box names for a specific cloud store.
///
/// This is a naming primitive only. It deliberately does not redirect legacy
/// repositories or migrate existing records. Callers must first complete the
/// explicit legacy-data ownership decision before switching a repository to
/// one of these boxes.
class StoreScopedStorageBoxes {
  const StoreScopedStorageBoxes._();

  static const String _prefix = 'store_v1_';

  static const Set<String> _supportedLegacyBoxes = <String>{
    StorageBoxes.products,
    StorageBoxes.productImages,
    StorageBoxes.clients,
    StorageBoxes.providerRoutes,
    StorageBoxes.providerCatalog,
    StorageBoxes.sales,
    StorageBoxes.purchases,
    StorageBoxes.debtAccounts,
    StorageBoxes.debtMovements,
    StorageBoxes.clientGroups,
    StorageBoxes.electronicBalanceAccounts,
    StorageBoxes.electronicBalanceTransactions,
  };

  /// Returns a versioned, store-isolated box name for a known business box.
  ///
  /// Versioning the namespace allows future storage layout changes without
  /// renaming or overwriting the existing global boxes.
  static String forStore({
    required String storeId,
    required String legacyBoxName,
  }) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(storeId)) {
      throw ArgumentError.value(
        storeId,
        'storeId',
        'Identificador de tienda inválido.',
      );
    }
    if (!_supportedLegacyBoxes.contains(legacyBoxName)) {
      throw ArgumentError.value(
        legacyBoxName,
        'legacyBoxName',
        'La caja no está habilitada para aislamiento por tienda.',
      );
    }
    return '$_prefix${storeId}__${legacyBoxName}';
  }
}

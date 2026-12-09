import 'package:stellar_pos/core/models/electronic_balance.dart';
import 'package:stellar_pos/core/models/purchase.dart';
import 'package:stellar_pos/core/models/sale.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

/// Enumerates child records whose ownership must match their aggregate root.
///
/// These functions are supplied to StoreScopedHiveRepository's
/// `relatedEntities` callback. Keeping the graph explicit prevents a parent
/// record from hiding child records owned by another store.
class StoreScopedEntityGraph {
  const StoreScopedEntityGraph._();

  static Iterable<SyncableEntity> purchaseItems(PurchaseRecord purchase) =>
      purchase.items;

  static Iterable<SyncableEntity> electronicBalanceSaleOptions(
    ElectronicBalanceAccount account,
  ) => account.saleOptions;

  static Iterable<SyncableEntity> saleItems(SaleRecord sale) sync* {
    yield* sale.items;
    for (final operation in sale.operations) {
      yield* operation.itemsOut;
      yield* operation.itemsIn;
    }
  }
}

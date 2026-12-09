import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_entity_graph.dart';
import 'package:stellar_pos/core/data/storage/store_scoped_entity_validator.dart';
import 'package:stellar_pos/core/models/electronic_balance.dart';
import 'package:stellar_pos/core/models/purchase.dart';
import 'package:stellar_pos/core/models/sale.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';

SyncMetadata _owned(String storeId) =>
    SyncMetadata.initial(storeId: storeId);

SaleItemRecord _saleItem(String storeId) => SaleItemRecord(
  productId: 'product-1',
  productName: 'Product',
  unit: 'unidad',
  barcode: '',
  cost: 1,
  unitPrice: 2,
  quantity: 1,
  lineSubtotal: 2,
  discount: 0,
  lineTotal: 2,
  metadata: _owned(storeId),
);

void main() {
  group('StoreScopedEntityGraph', () {
    test('includes sale items and exchange/return operation items', () {
      final sale = SaleRecord(
        id: 'sale-1',
        ticketNumber: '',
        createdAt: DateTime.utc(2026, 1, 1),
        clientId: null,
        clientName: '',
        paymentMethod: 'Efectivo',
        items: [_saleItem('store-a')],
        subtotal: 2,
        discountPercent: 0,
        discountAmount: 0,
        cardFeeAmount: 0,
        total: 2,
        received: 2,
        change: 0,
        operations: [
          SaleOperationRecord(
            type: SaleOperationType.returnItem,
            createdAt: DateTime.utc(2026, 1, 2),
            itemsOut: [_saleItem('store-b')],
            amountDelta: 0,
          ),
        ],
        metadata: _owned('store-a'),
      );

      final validator = StoreScopedEntityValidator('store-a');
      expect(
        () => validator.validateGraph(
          sale,
          relatedEntities: StoreScopedEntityGraph.saleItems,
        ),
        throwsStateError,
      );
    });

    test('includes every purchase item in ownership validation', () {
      final purchase = PurchaseRecord(
        id: 'purchase-1',
        invoiceNumber: '',
        distributorName: 'Supplier',
        arrivalAt: DateTime.utc(2026, 1, 1),
        paymentMethod: 'Contado',
        items: [
          PurchaseItemRecord(
            productId: 'product-1',
            productName: 'Product',
            unit: 'unidad',
            barcode: '',
            unitCost: 1,
            quantity: 1,
            total: 1,
            metadata: _owned('store-b'),
          ),
        ],
        subtotal: 1,
        total: 1,
        metadata: _owned('store-a'),
      );

      expect(
        () => StoreScopedEntityValidator('store-a').validateGraph(
          purchase,
          relatedEntities: StoreScopedEntityGraph.purchaseItems,
        ),
        throwsStateError,
      );
    });

    test('includes electronic balance sale options in ownership validation', () {
      final account = ElectronicBalanceAccount(
        id: 'account-1',
        companyName: 'Company',
        commissionRate: 5,
        balance: 10,
        saleOptions: [
          ElectronicBalanceSaleOption(
            category: 'Internet',
            amount: 5,
            metadata: _owned('store-b'),
          ),
        ],
        metadata: _owned('store-a'),
      );

      expect(
        () => StoreScopedEntityValidator('store-a').validateGraph(
          account,
          relatedEntities:
              StoreScopedEntityGraph.electronicBalanceSaleOptions,
        ),
        throwsStateError,
      );
    });

    test('accepts a complete aggregate owned by the same store', () {
      final sale = SaleRecord(
        id: 'sale-2',
        ticketNumber: '',
        createdAt: DateTime.utc(2026, 1, 1),
        clientId: null,
        clientName: '',
        paymentMethod: 'Efectivo',
        items: [_saleItem('store-a')],
        subtotal: 2,
        discountPercent: 0,
        discountAmount: 0,
        cardFeeAmount: 0,
        total: 2,
        received: 2,
        change: 0,
        metadata: _owned('store-a'),
      );

      expect(
        () => StoreScopedEntityValidator('store-a').validateGraph(
          sale,
          relatedEntities: StoreScopedEntityGraph.saleItems,
        ),
        returnsNormally,
      );
    });
  });
}

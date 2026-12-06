import 'package:flutter_test/flutter_test.dart';

import 'package:stellar_pos/core/domain/services/sales_product_breakdown_service.dart';
import 'package:stellar_pos/core/models/debt.dart';
import 'package:stellar_pos/core/models/sale.dart';

SaleRecord _creditSale({
  String id = 'sale-1',
  DateTime? createdAt,
  double received = 0,
  double total = 100,
}) {
  final item = SaleItemRecord(
    id: 'item-$id',
    productId: 'product-1',
    productName: 'Producto',
    unit: 'unidad',
    barcode: '123',
    cost: 50,
    unitPrice: total,
    quantity: 1,
    lineSubtotal: total,
    discount: 0,
    lineTotal: total,
  );
  return SaleRecord(
    id: id,
    ticketNumber: id,
    createdAt: createdAt ?? DateTime(2026, 12, 5, 10),
    clientId: 'client-1',
    clientName: 'Alex',
    paymentMethod: 'Fiado',
    items: [item],
    subtotal: total,
    discountPercent: 0,
    discountAmount: 0,
    cardFeeAmount: 0,
    total: total,
    received: received,
    change: 0,
  );
}

DebtMovement _payment({
  required String id,
  required double amount,
  required DateTime createdAt,
  String? reference,
  bool initial = false,
}) => DebtMovement(
  id: id,
  clientId: 'client-1',
  clientName: 'Alex',
  type: DebtMovementType.payment,
  amount: amount,
  createdAt: createdAt,
  reference: reference,
  isInitialPayment: initial,
);

void main() {
  const service = SalesProductBreakdownService();
  final start = DateTime(2026, 12, 6);
  final end = DateTime(2026, 12, 7);
  final previousSaleDate = DateTime(2026, 12, 5, 10);

  test('allocates only a partial abono to its historical sale', () {
    final sale = _creditSale(createdAt: previousSaleDate);
    final result = service.collectedBySaleInRange(
      sales: [sale],
      movements: [
        _payment(
          id: 'payment-1',
          amount: 25,
          createdAt: DateTime(2026, 12, 6, 12),
          reference: sale.id,
        ),
      ],
      start: start,
      end: end,
    );

    expect(result[sale.id], 25);
  });

  test('caps payments at the full sale total', () {
    final sale = _creditSale(createdAt: previousSaleDate);
    final result = service.collectedBySaleInRange(
      sales: [sale],
      movements: [
        _payment(
          id: 'payment-1',
          amount: 125,
          createdAt: DateTime(2026, 12, 6, 12),
          reference: sale.id,
        ),
      ],
      start: start,
      end: end,
    );

    expect(result[sale.id], 100);
  });

  test('counts the initial amount on sale date and later abonos on payment date', () {
    final sale = _creditSale(received: 20);
    final result = service.collectedBySaleInRange(
      sales: [sale],
      movements: [
        _payment(
          id: 'initial',
          amount: 20,
          createdAt: sale.createdAt,
          reference: sale.id,
          initial: true,
        ),
        _payment(
          id: 'later',
          amount: 30,
          createdAt: DateTime(2026, 12, 6, 12),
          reference: sale.id,
        ),
      ],
      start: start,
      end: end,
    );

    expect(result[sale.id], 30);
  });

  test('allocates legacy payments without a reference using FIFO', () {
    final first = _creditSale(id: 'sale-1', createdAt: previousSaleDate);
    final second = _creditSale(
      id: 'sale-2',
      createdAt: DateTime(2026, 12, 5, 11),
    );
    final result = service.collectedBySaleInRange(
      sales: [first, second],
      movements: [
        _payment(
          id: 'payment-1',
          amount: 125,
          createdAt: DateTime(2026, 12, 6, 12),
        ),
      ],
      start: start,
      end: end,
    );

    expect(result[first.id], 100);
    expect(result[second.id], 25);
  });
}

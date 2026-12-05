import 'package:flutter_test/flutter_test.dart';

import 'package:stellar_pos/core/models/sale.dart';

void main() {
  test('SaleRecord preserves nested lines and payment data', () {
    final sale = SaleRecord(
      id: 'sale-1',
      ticketNumber: '#0001',
      createdAt: DateTime.utc(2026, 9, 8, 20, 30),
      clientId: 'client-1',
      clientName: 'Cliente',
      paymentMethod: 'Efectivo',
      items: [
        SaleItemRecord(
          id: 'line-1',
          productId: 'p1',
          productName: 'Bubbaloo',
          unit: 'unidad',
          brand: 'Bubbaloo',
          barcode: '123',
          cost: 0.05,
          unitPrice: 0.10,
          quantity: 5,
          lineSubtotal: 0.45,
          discount: 0,
          lineTotal: 0.45,
          hasGroupPricing: true,
        ),
      ],
      subtotal: 0.45,
      discountPercent: 0,
      discountAmount: 0,
      cardFeeAmount: 0,
      total: 0.45,
      received: 1,
      change: 0.55,
    );

    final restored = SaleRecord.fromMap(sale.toMap());

    expect(restored.id, sale.id);
    expect(restored.ticketNumber, sale.ticketNumber);
    expect(restored.createdAt, sale.createdAt);
    expect(restored.clientId, sale.clientId);
    expect(restored.received, 1);
    expect(restored.change, 0.55);
    expect(restored.items, hasLength(1));
    expect(restored.items.single.id, 'line-1');
    expect(restored.items.single.hasGroupPricing, isTrue);
    expect(restored.items.single.lineSubtotal, 0.45);
    expect(restored.metadata.version, sale.metadata.version);
  });

  test('prepared sale preserves preparation data and ticket uses base price plus extra', () {
    final sale = SaleRecord(
      id: 'sale-prepared',
      ticketNumber: '#0003',
      createdAt: DateTime.utc(2026, 9, 8, 20),
      clientId: null,
      clientName: 'Consumidor final',
      paymentMethod: 'Efectivo',
      items: [
        SaleItemRecord(
          id: 'line-prepared',
          productId: 'p3',
          productName: 'Sopa instantánea',
          unit: '64 g',
          barcode: '789',
          cost: 0.50,
          unitPrice: 1.50,
          quantity: 2,
          lineSubtotal: 3.00,
          discount: 0,
          lineTotal: 3.00,
          isPrepared: true,
          preparationExtra: 0.25,
        ),
      ],
      subtotal: 3.00,
      discountPercent: 0,
      discountAmount: 0,
      cardFeeAmount: 0,
      total: 3.00,
      received: 3.00,
      change: 0,
    );

    final restored = SaleRecord.fromMap(sale.toMap());
    final ticket = restored.toTicketData();

    expect(restored.items.single.isPrepared, isTrue);
    expect(restored.items.single.preparationExtra, 0.25);
    expect(ticket.items.single.unitPrice, 1.25);
    expect(ticket.items.single.preparationExtra, 0.25);
    expect(ticket.items.single.total, 3.00);
  });

  test('SaleRecord ticket data uses product unit and keeps grouped line total as displayed price', () {
    final sale = SaleRecord(
      id: 'sale-2',
      ticketNumber: '#0002',
      createdAt: DateTime.utc(2026, 9, 8, 20),
      clientId: null,
      clientName: 'Consumidor final',
      paymentMethod: 'Efectivo',
      items: [
        SaleItemRecord(
          id: 'line-2',
          productId: 'p2',
          productName: 'Coca-Cola',
          unit: '354 ml',
          barcode: '456',
          cost: 0.05,
          unitPrice: 0.10,
          quantity: 5,
          lineSubtotal: 0.45,
          discount: 0,
          lineTotal: 0.45,
          hasGroupPricing: true,
        ),
      ],
      subtotal: 0.45,
      discountPercent: 0,
      discountAmount: 0,
      cardFeeAmount: 0,
      total: 0.45,
      received: 0.45,
      change: 0,
    );

    final ticket = sale.toTicketData();

    expect(ticket.items.single.unit, '354 ml');
    expect(ticket.items.single.brand, isEmpty);
    expect(ticket.items.single.unitPrice, 0.45);
    expect(ticket.items.single.total, 0.45);
  });
  test('sale lines reference catalog images instead of duplicating image payloads', () {
    final sale = SaleRecord(
      id: 'sale-image-ref',
      ticketNumber: '#IMG',
      createdAt: DateTime.utc(2026, 12, 5),
      clientId: null,
      clientName: 'Consumidor final',
      paymentMethod: 'Efectivo',
      items: [
        SaleItemRecord(
          id: 'line-image-ref',
          productId: 'product-image-1',
          productName: 'Producto con imagen',
          unit: 'unidad',
          brand: '',
          barcode: '',
          cost: 1,
          unitPrice: 2,
          quantity: 1,
          lineSubtotal: 2,
          discount: 0,
          lineTotal: 2,
          imageData: '',
        ),
      ],
      subtotal: 2,
      discountPercent: 0,
      discountAmount: 0,
      cardFeeAmount: 0,
      total: 2,
      received: 2,
      change: 0,
    );

    final serialized = sale.toMap();
    final serializedLine = (serialized['items'] as List).single as Map;
    expect(serializedLine.containsKey('imageData'), isFalse);
    expect(SaleRecord.fromMap(serialized).items.single.productId, 'product-image-1');
  });

  test('legacy sale lines still read embedded image data', () {
    final restored = SaleItemRecord.fromMap({
      'productId': 'legacy-product',
      'productName': 'Producto antiguo',
      'imageData': 'LEGACY_BASE64',
    });
    expect(restored.imageData, 'LEGACY_BASE64');
    expect(SaleItemRecord.fromMap(restored.toMap()).imageData, 'LEGACY_BASE64');
  });

}

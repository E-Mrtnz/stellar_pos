import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:stellar_pos/core/models/sale.dart';
import 'package:stellar_pos/presentation/sales/widgets/sales_product_breakdown_panel.dart';

SaleRecord _sale({
  required List<SaleItemRecord> items,
  String id = 'sale-1',
  testWidgets('distribuye proporcionalmente los importes cobrados en un abono parcial', (tester) async {
    final sale = _sale(items: [
      _item(
        id: 'partial',
        productId: 'partial-product',
        unit: 'unidad',
        quantity: 1,
        cost: 50,
        lineTotal: 100,
      ),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 1100,
          height: 700,
          child: SalesProductBreakdownPanel(
            sales: [sale],
            collectedBySale: {'sale-1': 25},
          ),
        ),
      ),
    ));

    expect(find.text('0.25'), findsOneWidget);
    expect(find.text('\$25.00'), findsWidgets);
    expect(find.text('\$12.50'), findsWidgets);
  });

}) => SaleRecord(
  id: id,
  ticketNumber: id,
  createdAt: DateTime(2026, 12, 4, 10),
  clientId: null,
  clientName: 'Consumidor final',
  paymentMethod: 'Efectivo',
  items: items,
  subtotal: items.fold(0, (sum, item) => sum + item.lineSubtotal),
  discountPercent: 0,
  discountAmount: 0,
  cardFeeAmount: 0,
  total: items.fold(0, (sum, item) => sum + item.lineTotal),
  received: 0,
  change: 0,
);

SaleItemRecord _item({
  required String id,
  required String productId,
  required String unit,
  required int quantity,
  required double cost,
  required double lineTotal,
}) => SaleItemRecord(
  id: id,
  productId: productId,
  productName: 'Coca-Cola',
  unit: unit,
  barcode: id,
  cost: cost,
  unitPrice: lineTotal / quantity,
  quantity: quantity,
  lineSubtotal: lineTotal,
  discount: 0,
  lineTotal: lineTotal,
);

void main() {
  testWidgets('separa presentaciones y calcula reposición con costo histórico', (tester) async {
    final sale = _sale(items: [
      _item(id: 'can', productId: 'coke-can', unit: '355 ml', quantity: 12, cost: .70, lineTotal: 12),
      _item(id: 'bottle', productId: 'coke-bottle', unit: '1.25 L', quantity: 6, cost: 1, lineTotal: 9),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 1100,
          height: 700,
          child: SalesProductBreakdownPanel(
            sales: [sale],
            collectedBySale: {'sale-1': 21},
          ),
        ),
      ),
    ));

    expect(find.text('Coca-Cola · 355 ml'), findsOneWidget);
    expect(find.text('Coca-Cola · 1.25 L'), findsOneWidget);
    expect(find.text('\$8.40'), findsWidgets);
    expect(find.text('\$6.00'), findsWidgets);
    expect(find.text('\$3.60'), findsWidgets);
    expect(find.text('\$3.00'), findsWidgets);
  });

  testWidgets('no inventa ganancia cuando una línea no tiene costo válido', (tester) async {
    final sale = _sale(items: [
      _item(id: 'unknown', productId: 'unknown-cost', unit: 'unidad', quantity: 2, cost: 0, lineTotal: 5),
    ]);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 1100,
          height: 700,
          child: SalesProductBreakdownPanel(
            sales: [sale],
            collectedBySale: {'sale-1': 5},
          ),
        ),
      ),
    ));

    expect(find.text('Hay artículos sin costo de compra válido. Se muestran como desconocidos y se excluyen de la ganancia total.'), findsOneWidget);
    expect(find.text('—'), findsWidgets);
  });
}

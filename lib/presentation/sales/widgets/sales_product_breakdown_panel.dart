import 'package:flutter/material.dart';

import 'package:stellar_pos/core/constants/app_constants.dart';
import 'package:stellar_pos/core/models/sale.dart';
import 'package:stellar_pos/core/models/product.dart';

class _ProductBreakdown {
  _ProductBreakdown({required this.name, required this.unit, });
  final String name;
  final String unit;
  double quantity = 0;
  double revenue = 0;
  double replacementCost = 0;
  bool hasUnknownCost = false;

  void add(SaleItemRecord item, Product? product, int direction, double collectionRatio) {
    quantity += item.quantity * direction;
    revenue += item.lineTotal * direction * collectionRatio;
    if (product != null && product.cost > 0) {
      replacementCost += product.cost * item.quantity * direction * collectionRatio;
    } else if (collectionRatio > 0.005) {
      hasUnknownCost = true;
    }
  }
}

class SalesProductBreakdownPanel extends StatelessWidget {
  const SalesProductBreakdownPanel({
    super.key,
    required this.sales,
    required this.collectedBySale,
    required this.products,
  });
  final List<SaleRecord> sales;
  final Map<String, double> collectedBySale;
  final List<Product> products;
  String _money(double value) => '\$${value.toStringAsFixed(2)}';
  String _quantity(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(2);

  Map<String, _ProductBreakdown> _aggregate() {
    final result = <String, _ProductBreakdown>{};
    final catalog = <String, Product>{for (final product in products) product.id: product};
    void addItem(SaleItemRecord item, int direction, double collectionRatio) {
      if (item.isElectronicBalance) return;
      final key = [
        item.productId,
        item.unit.trim().toLowerCase(),
        item.productName.trim().toLowerCase(),
        item.isPrepared ? 'prepared' : 'normal',
        item.isPrepared ? item.preparationExtra.toStringAsFixed(4) : '',
      ].join('|');
      result.putIfAbsent(
        key,
        () => _ProductBreakdown(name: item.productName, unit: item.unit),
      ).add(item, catalog[item.productId], direction, collectionRatio);
    }

    for (final sale in sales) {
      if (sale.isAnnulled || sale.effectiveTotal <= 0.005) continue;
      final collected = (collectedBySale[sale.id] ?? 0)
          .clamp(0, sale.effectiveTotal)
          .toDouble();
      final collectionRatio = (collected / sale.effectiveTotal)
          .clamp(0, 1)
          .toDouble();
      if (collectionRatio <= 0.005) continue;
      for (final item in sale.items) {
        addItem(item, 1, collectionRatio);
      }
      for (final operation in sale.operations) {
        for (final item in operation.itemsOut) {
          addItem(item, -1, collectionRatio);
        }
        for (final item in operation.itemsIn) {
          addItem(item, 1, collectionRatio);
        }
      }
    }
    result.removeWhere((_, value) => value.quantity <= 0);
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _aggregate().values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final totalQuantity = rows.fold<double>(0, (sum, row) => sum + row.quantity);
    final totalRevenue = rows.fold<double>(0, (sum, row) => sum + row.revenue);
    final hasUnknownCosts = rows.any((row) => row.hasUnknownCost);
    final knownRows = rows.where((row) => !row.hasUnknownCost);
    final totalCost = knownRows.fold<double>(0, (sum, row) => sum + row.replacementCost);
    final totalProfit = knownRows.fold<double>(0, (sum, row) => sum + row.revenue - row.replacementCost);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Desglose de ganancias por producto', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Capital de reposición y ganancia bruta correspondientes a los importes efectivamente cobrados en el período seleccionado.', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Expanded(
              child: rows.isEmpty
                  ? const Center(
                      child: Text(
                        'No hay productos vendidos en este período.',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: constraints.maxWidth < 690 ? 690 : constraints.maxWidth,
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.fromLTRB(14, 10, 14, 9),
                                color: AppColors.inputBackground,
                                child: const Row(
                                  children: [
                                    Expanded(flex: 4, child: Text('Producto / presentación', style: AppTextStyles.ticketLabel)),
                                    SizedBox(width: 72, child: Text('Cant.', textAlign: TextAlign.right, style: AppTextStyles.ticketLabel)),
                                    SizedBox(width: 100, child: Text('Venta', textAlign: TextAlign.right, style: AppTextStyles.ticketLabel)),
                                    SizedBox(width: 110, child: Text('Reposición', textAlign: TextAlign.right, style: AppTextStyles.ticketLabel)),
                                    SizedBox(width: 105, child: Text('Ganancia', textAlign: TextAlign.right, style: AppTextStyles.ticketLabel)),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: ListView.separated(
                                  itemCount: rows.length,
                                  separatorBuilder: (_, __) => const Divider(height: 1, color: AppColors.border),
                                  itemBuilder: (context, index) {
                                    final row = rows[index];
                                    final label = row.unit.trim().isEmpty ? row.name : '${row.name} · ${row.unit}';
                                    final costKnown = !row.hasUnknownCost;
                                    return Container(
                                      color: costKnown ? AppColors.cardBackground : const Color(0xFFFFF8E5),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            flex: 4,
                                            child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                          ),
                                          SizedBox(width: 72, child: Text(_quantity(row.quantity), textAlign: TextAlign.right,
                                            style: const TextStyle(fontSize: 11))),
                                          SizedBox(width: 100, child: Text(_money(row.revenue), textAlign: TextAlign.right,
                                            style: const TextStyle(fontSize: 11))),
                                          SizedBox(width: 110, child: Text(costKnown ? _money(row.replacementCost) : '—',
                                            textAlign: TextAlign.right, style: const TextStyle(fontSize: 11))),
                                          SizedBox(width: 105, child: Text(costKnown ? _money(row.revenue - row.replacementCost) : '—',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                                              color: costKnown ? AppColors.successGreen : AppColors.textMuted))),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(
                color: AppColors.inputBackground,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(children: [
                  const Expanded(flex: 4, child: Text('TOTAL', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                  SizedBox(width: 72, child: Text(_quantity(totalQuantity), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                  SizedBox(width: 100, child: Text(_money(totalRevenue), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                  SizedBox(width: 110, child: Text(_money(totalCost), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                  SizedBox(width: 105, child: Text(_money(totalProfit), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.successGreen))),
                ]),
              ),
            ),
            if (hasUnknownCosts)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Hay artículos sin costo de compra válido. Se muestran como desconocidos y se excluyen de la ganancia total.', style: TextStyle(fontSize: 9, color: AppColors.warningOrange)),
              ),
          ],
        ),
      ),
    );
  }

}

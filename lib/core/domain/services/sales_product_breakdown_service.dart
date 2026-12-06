import 'package:stellar_pos/core/models/debt.dart';
import 'package:stellar_pos/core/models/sale.dart';

/// Allocates money collected during a selected period to the original sale
/// lines, following the debt ledger's referenced-sale and FIFO allocation.
class SalesProductBreakdownService {
  const SalesProductBreakdownService();

  Map<String, double> collectedBySaleInRange({
    required Iterable<SaleRecord> sales,
    required Iterable<DebtMovement> movements,
    required DateTime start,
    required DateTime end,
  }) {
    final activeSales = sales.where((sale) => !sale.isAnnulled).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final creditSales = activeSales
        .where((sale) => sale.paymentMethod == 'Fiado' && sale.clientId != null)
        .toList(growable: false);
    final paidBySale = <String, double>{
      for (final sale in creditSales)
        sale.id: sale.effectiveCollected.clamp(0, sale.effectiveTotal).toDouble(),
    };
    final collected = <String, double>{};

    bool inRange(DateTime date) =>
        !date.isBefore(start) && date.isBefore(end);

    for (final sale in activeSales) {
      if (!inRange(sale.createdAt)) continue;
      if (sale.paymentMethod == 'Fiado') {
        if (sale.effectiveCollected > 0.005) {
          collected[sale.id] = sale.effectiveCollected;
        }
      } else if (sale.effectiveTotal > 0.005) {
        collected[sale.id] = sale.effectiveTotal;
      }
    }

    final payments = movements
        .where(
          (movement) =>
              movement.type == DebtMovementType.payment &&
              !movement.isInitialPayment,
        )
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    for (final payment in payments) {
      if (payment.amount <= 0.005) continue;
      final clientSales = creditSales
          .where(
            (sale) =>
                sale.clientId == payment.clientId &&
                !sale.createdAt.isAfter(payment.createdAt),
          )
          .toList(growable: false);
      final reference = payment.reference?.trim();
      final candidates = reference != null && reference.isNotEmpty
          ? clientSales.where((sale) => sale.id == reference).toList()
          : clientSales;

      var remaining = payment.amount;
      for (final sale in candidates) {
        if (remaining <= 0.005) break;
        final alreadyPaid = paidBySale[sale.id] ?? 0;
        final outstanding = (sale.effectiveTotal - alreadyPaid)
            .clamp(0, double.infinity)
            .toDouble();
        if (outstanding <= 0.005) continue;
        final allocation = remaining > outstanding ? outstanding : remaining;
        paidBySale[sale.id] = alreadyPaid + allocation;
        if (inRange(payment.createdAt)) {
          collected[sale.id] = (collected[sale.id] ?? 0) + allocation;
        }
        remaining -= allocation;
      }
    }

    return Map.unmodifiable(collected);
  }
}

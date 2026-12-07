import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:stellar_pos/core/constants/app_constants.dart';
import 'package:stellar_pos/core/models/debt.dart';
import 'package:stellar_pos/core/models/sale.dart';
import 'package:stellar_pos/core/providers/debt_provider.dart';
import 'package:stellar_pos/core/providers/printer_provider.dart';
import 'package:stellar_pos/core/providers/product_provider.dart';
import 'package:stellar_pos/core/providers/sales_provider.dart';
import 'package:stellar_pos/presentation/dashboard/widgets/sale_detail_dialog.dart';
import 'package:stellar_pos/presentation/debts/debt_payment_actions.dart';
import 'package:stellar_pos/presentation/widgets/app_alert.dart';
import 'package:stellar_pos/presentation/widgets/history_table_panel.dart';
import 'package:stellar_pos/presentation/widgets/period_summary_panel.dart';
import 'package:stellar_pos/presentation/widgets/product_search_bar.dart';
import 'package:stellar_pos/core/domain/services/sales_product_breakdown_service.dart';
import 'package:stellar_pos/presentation/sales/widgets/sales_product_breakdown_panel.dart';

class SalesLayout extends StatefulWidget {
  const SalesLayout({super.key});
  @override
  State<SalesLayout> createState() => _SalesLayoutState();
}

enum _SalesPeriod { daily, weekly, monthly, yearly, custom }

enum _SalesPaymentFilter { all, cash, card, transfer, credit, payment }

enum _SalesTypeFilter { all, products, electronic }

enum _SalesContentView { history, productBreakdown }

class _SalesHistoryEntry {
  final SaleRecord? sale;
  final DebtMovement? payment;
  final DateTime createdAt;

  const _SalesHistoryEntry._({
    this.sale,
    this.payment,
    required this.createdAt,
  });

  factory _SalesHistoryEntry.sale(SaleRecord sale) =>
      _SalesHistoryEntry._(sale: sale, createdAt: sale.createdAt);

  factory _SalesHistoryEntry.payment(DebtMovement payment) =>
      _SalesHistoryEntry._(
        payment: payment,
        createdAt: payment.createdAt,
      );
}

class _SalesLayoutState extends State<SalesLayout> {
  final TextEditingController _searchController =
      TextEditingController();
  _SalesPeriod _period = _SalesPeriod.daily;
  _SalesPaymentFilter _paymentFilter = _SalesPaymentFilter.all;
  _SalesTypeFilter _typeFilter = _SalesTypeFilter.all;
  _SalesContentView _contentView = _SalesContentView.history;
  final SalesProductBreakdownService _breakdownService =
      const SalesProductBreakdownService();
  DateTime _anchorDate = DateTime.now();
  DateTime? _customStart;
  DateTime? _customEnd;
  @override
  void initState() {
    super.initState();
    _searchController.addListener(_refresh);
  }

  @override
  void dispose() {
    _searchController.removeListener(_refresh);
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});
  String _money(double value) => '\$${value.toStringAsFixed(2)}';
  String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
  DateTimeRange _range() {
    final day = DateTime(
      _anchorDate.year,
      _anchorDate.month,
      _anchorDate.day,
    );
    switch (_period) {
      case _SalesPeriod.daily:
        return DateTimeRange(
          start: day,
          end: day.add(const Duration(days: 1)),
        );
      case _SalesPeriod.weekly:
        final start = day.subtract(Duration(days: day.weekday - 1));
        return DateTimeRange(
          start: start,
          end: start.add(const Duration(days: 7)),
        );
      case _SalesPeriod.monthly:
        return DateTimeRange(
          start: DateTime(day.year, day.month),
          end: DateTime(day.year, day.month + 1),
        );
      case _SalesPeriod.yearly:
        return DateTimeRange(
          start: DateTime(day.year),
          end: DateTime(day.year + 1),
        );
      case _SalesPeriod.custom:
        final start = _customStart ?? day;
        final end = _customEnd ?? start;
        return DateTimeRange(
          start: DateTime(start.year, start.month, start.day),
          end: DateTime(
            end.year,
            end.month,
            end.day,
          ).add(const Duration(days: 1)),
        );
    }
  }

  String _periodLabel() {
    switch (_period) {
      case _SalesPeriod.daily:
        return 'Diario';
      case _SalesPeriod.weekly:
        return 'Semanal';
      case _SalesPeriod.monthly:
        return 'Mensual';
      case _SalesPeriod.yearly:
        return 'Anual';
      case _SalesPeriod.custom:
        return 'Rango personalizado';
    }
  }

  String _dateLabel() => _period == _SalesPeriod.monthly
      ? '${_anchorDate.month.toString().padLeft(2, '0')}/${_anchorDate.year}'
      : _date(_anchorDate);
  List<SaleRecord> _filterSales(List<SaleRecord> sales) {
    final range = _range();
    final query = _searchController.text.trim().toLowerCase();
    return sales.where((sale) {
      if (sale.createdAt.isBefore(range.start) ||
          !sale.createdAt.isBefore(range.end)) {
        return false;
      }
      if (!_paymentMatches(sale) || !_typeMatches(sale)) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      return sale.ticketNumber.toLowerCase().contains(query) ||
          sale.clientName.toLowerCase().contains(query) ||
          sale.items.any(
            (item) =>
                item.productName.toLowerCase().contains(query) ||
                item.barcode.toLowerCase().contains(query),
          );
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  List<DebtMovement> _filterPayments(List<DebtMovement> movements) {
    final range = _range();
    final query = _searchController.text.trim().toLowerCase();
    return movements.where((movement) {
      if (movement.type != DebtMovementType.payment ||
          movement.isInitialPayment) {
        return false;
      }
      if (movement.createdAt.isBefore(range.start) ||
          !movement.createdAt.isBefore(range.end)) {
        return false;
      }
      if (_typeFilter != _SalesTypeFilter.all) {
        return false;
      }
      if (_paymentFilter != _SalesPaymentFilter.all &&
          _paymentFilter != _SalesPaymentFilter.payment) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      return movement.clientName.toLowerCase().contains(query);
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  bool _paymentMatches(SaleRecord sale) {
    switch (_paymentFilter) {
      case _SalesPaymentFilter.all:
        return true;
      case _SalesPaymentFilter.cash:
        return sale.paymentMethod == AppStrings.cashPayment;
      case _SalesPaymentFilter.card:
        return sale.paymentMethod == AppStrings.cardPayment;
      case _SalesPaymentFilter.transfer:
        return sale.paymentMethod == AppStrings.transferPayment;
      case _SalesPaymentFilter.credit:
        return sale.paymentMethod == AppStrings.creditPayment;
      case _SalesPaymentFilter.payment:
        return false;
    }
  }

  bool _typeMatches(SaleRecord sale) {
    final hasElectronic = sale.items.any(
      (item) => item.isElectronicBalance,
    );
    final hasProducts = sale.items.any(
      (item) => !item.isElectronicBalance,
    );
    switch (_typeFilter) {
      case _SalesTypeFilter.all:
        return true;
      case _SalesTypeFilter.products:
        return hasProducts;
      case _SalesTypeFilter.electronic:
        return hasElectronic;
    }
  }

  Map<String, double> _paidBySale(
    List<SaleRecord> allSales,
    DebtProvider debtProvider,
  ) {
    final paid = <String, double>{};
    final clientIds = allSales
        .where((sale) =>
            sale.paymentMethod == AppStrings.creditPayment &&
            sale.clientId != null)
        .map((sale) => sale.clientId!)
        .toSet();
    for (final clientId in clientIds) {
      paid.addAll(debtProvider.paidBySaleForClient(clientId));
    }
    return paid;
  }

  double _collectedFromSale(SaleRecord sale) => sale.effectiveCollected;
  double _laterPayments(
    List<SaleRecord> sales,
    List<DebtMovement> movements,
    DateTimeRange range,
  ) {
    final activeCredits = sales
        .where(
          (sale) =>
              sale.paymentMethod == AppStrings.creditPayment &&
              sale.clientId != null &&
              !sale.isAnnulled,
        )
        .toList();
    final byId = <String, SaleRecord>{
      for (final sale in activeCredits) sale.id: sale,
    };
    final byClient = <String, List<SaleRecord>>{};
    for (final sale in activeCredits) {
      final clientId = sale.clientId;
      if (clientId != null) {
        byClient.putIfAbsent(clientId, () => []).add(sale);
      }
    }

    return movements
        .where(
          (movement) =>
              movement.type == DebtMovementType.payment &&
              !movement.isInitialPayment &&
              !movement.createdAt.isBefore(range.start) &&
              movement.createdAt.isBefore(range.end),
        )
        .fold(0.0, (sum, movement) {
          final reference = movement.reference?.trim();
          final valid = reference != null && reference.isNotEmpty
              ? byId[reference]?.clientId == movement.clientId
              : byClient[movement.clientId]?.any(
                      (sale) =>
                          !sale.createdAt.isAfter(movement.createdAt),
                    ) ??
                    false;
          return valid ? sum + movement.amount : sum;
        });
  }

  int _effectiveItemCount(SaleRecord sale) {
    if (sale.isAnnulled) {
      return 0;
    }
    var count = sale.items.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );
    for (final operation in sale.operations) {
      count -= operation.itemsOut.fold<int>(
        0,
        (sum, item) => sum + item.quantity,
      );
      count += operation.itemsIn.fold<int>(
        0,
        (sum, item) => sum + item.quantity,
      );
    }
    return count.clamp(0, 1 << 30);
  }

  @override
  Widget build(
    BuildContext context,
  ) => Consumer3<SalesProvider, DebtProvider, ProductProvider>(
    builder: (context, salesProvider, debtProvider, productProvider, _) {
      final sales = _filterSales(salesProvider.sales);
      final payments = _filterPayments(debtProvider.movements);
      final history = <_SalesHistoryEntry>[
        ...sales.map(_SalesHistoryEntry.sale),
        ...payments.map(_SalesHistoryEntry.payment),
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final paidBySale = _paidBySale(
        salesProvider.sales,
        debtProvider,
      );
      final range = _range();
      final breakdownCollectedBySale = _breakdownService.collectedBySaleInRange(
        sales: salesProvider.sales,
        movements: debtProvider.movements,
        start: range.start,
        end: range.end,
      );
      final breakdownSales = salesProvider.sales
          .where((sale) => (breakdownCollectedBySale[sale.id] ?? 0) > 0.005)
          .toList(growable: false);
      final totalSold = sales.fold(
        0.0,
        (sum, sale) => sum + sale.effectiveTotal,
      );
      final collected = sales.fold(
        0.0,
        (sum, sale) => sum + _collectedFromSale(sale),
      );
      final credit = sales
          .where(
            (sale) => sale.paymentMethod == AppStrings.creditPayment,
          )
          .fold(
            0.0,
            (sum, sale) =>
                sum + (sale.effectiveTotal - sale.effectiveCollected),
          );
      final laterPayments = _laterPayments(
        salesProvider.sales,
        debtProvider.movements,
        range,
      );
      final cashIn = collected + laterPayments;
      final profit = sales.fold(
        0.0,
        (sum, sale) => sum + sale.effectiveProfit,
      );
      final itemCount = sales.fold<int>(
        0,
        (sum, sale) => sum + _effectiveItemCount(sale),
      );
      final clientCount = sales
          .map((sale) => sale.clientId ?? sale.clientName.toLowerCase())
          .toSet()
          .length;
      final summaryMetrics = <PeriodSummaryMetric>[
        PeriodSummaryMetric('Total vendido', _money(totalSold)),
        PeriodSummaryMetric('Cobrado por ventas', _money(collected)),
        PeriodSummaryMetric(
          'Fiado pendiente',
          _money(credit),
          valueColor: AppColors.dangerRed,
        ),
        PeriodSummaryMetric(
          'Abonos cobrados',
          _money(laterPayments),
          valueColor: AppColors.warningOrange,
        ),
        PeriodSummaryMetric(
          'Total cobrado',
          _money(cashIn),
          valueColor: AppColors.successGreen,
        ),
        PeriodSummaryMetric(
          'Ganancia estimada',
          _money(profit),
          valueColor: AppColors.successGreen,
        ),
        PeriodSummaryMetric('Cantidad de ventas', '${sales.length}'),
        PeriodSummaryMetric('Artículos vendidos', '$itemCount'),
        PeriodSummaryMetric('Clientes', '$clientCount'),
      ];
      return Padding(
        padding: const EdgeInsets.all(AppDimensions.pagePadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 10),
            _buildMetrics(
              totalSold,
              collected,
              credit,
              laterPayments,
              cashIn,
            ),
            const SizedBox(height: 12),
            _buildFilters(),
            const SizedBox(height: 10),
            _buildContentSelector(),
            const SizedBox(height: 12),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final keyboardVisible =
                      MediaQuery.viewInsetsOf(context).bottom > 0;
                  final content = _contentView == _SalesContentView.history
                      ? _buildList(history, paidBySale)
                      : SalesProductBreakdownPanel(
                          sales: breakdownSales,
                          collectedBySale: breakdownCollectedBySale,
                          products: productProvider.products,
                        );
                  if (keyboardVisible) {
                    return content;
                  }
                  return Row(
                    children: [
                      Expanded(flex: 3, child: content),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PeriodSummaryPanel(
                          metrics: summaryMetrics,
                          rangeLabel:
                              '${_date(range.start)} → ${_date(range.end.subtract(const Duration(days: 1)))}',
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 7),
            Text(
              '${sales.length} venta${sales.length == 1 ? '' : 's'} · ${payments.length} abono${payments.length == 1 ? '' : 's'} en ${_periodLabel()}',
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _buildContentSelector() => Row(
    children: [
      Expanded(
        child: _contentViewButton(
          view: _SalesContentView.history,
          label: 'Historial de ventas',
          icon: Icons.receipt_long_outlined,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _contentViewButton(
          view: _SalesContentView.productBreakdown,
          label: 'Desglose por producto',
          icon: Icons.analytics_outlined,
        ),
      ),
    ],
  );

  Widget _contentViewButton({
    required _SalesContentView view,
    required String label,
    required IconData icon,
  }) {
    final selected = _contentView == view;
    return SizedBox(
      height: 40,
      child: selected
          ? FilledButton.icon(
              onPressed: () => setState(() => _contentView = view),
              icon: Icon(icon, size: 16),
              label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            )
          : OutlinedButton.icon(
              onPressed: () => setState(() => _contentView = view),
              icon: Icon(icon, size: 16),
              label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
    );
  }

  Widget _buildHeader() => Row(
    children: [
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ventas', style: AppTextStyles.brandTitle),
            SizedBox(height: 3),
            Text(
              'Historial y registro de las ventas realizadas.',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      OutlinedButton.icon(
        onPressed: _pickDate,
        icon: const Icon(Icons.calendar_today_outlined, size: 16),
        label: Text(
          _period == _SalesPeriod.custom
              ? 'Elegir rango'
              : _dateLabel(),
        ),
      ),
      const SizedBox(width: 8),
      PopupMenuButton<_SalesPeriod>(
        onSelected: (value) => value == _SalesPeriod.custom
            ? _pickRange()
            : setState(() => _period = value),
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: _SalesPeriod.daily,
            child: Text('Diario'),
          ),
          PopupMenuItem(
            value: _SalesPeriod.weekly,
            child: Text('Semanal'),
          ),
          PopupMenuItem(
            value: _SalesPeriod.monthly,
            child: Text('Mensual'),
          ),
          PopupMenuItem(
            value: _SalesPeriod.yearly,
            child: Text('Anual'),
          ),
          PopupMenuItem(
            value: _SalesPeriod.custom,
            child: Text('Rango personalizado'),
          ),
        ],
        child: _menuSurface(Icons.tune_outlined, _periodLabel()),
      ),
    ],
  );
  Future<void> _pickDate() async {
    if (_period == _SalesPeriod.custom) {
      return _pickRange();
    }
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: _anchorDate,
    );
    if (picked != null) {
      setState(() => _anchorDate = picked);
    }
  }

  Future<void> _pickRange() async {
    final start = _customStart ?? _anchorDate;
    final end = _customEnd ?? start;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(
        start: start,
        end: end.isBefore(start) ? start : end,
      ),
    );
    if (picked == null) {
      return;
    }
    setState(() {
      _period = _SalesPeriod.custom;
      _customStart = picked.start;
      _customEnd = picked.end;
      _anchorDate = picked.start;
    });
  }

  Widget _buildMetrics(
    double sold,
    double collected,
    double credit,
    double laterPayments,
    double cashIn,
  ) => Row(
    children: [
      Expanded(
        child: _metric(
          'Total vendido',
          sold,
          Icons.receipt_long_outlined,
          AppColors.primary,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _metric(
          'Fiado',
          credit,
          Icons.account_balance_wallet_outlined,
          AppColors.dangerRed,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _metric(
          'Cobrado por ventas',
          collected,
          Icons.payments_outlined,
          AppColors.successGreen,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _metric(
          'Abonos cobrados',
          laterPayments,
          Icons.savings_outlined,
          AppColors.warningOrange,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _metric(
          'En caja',
          cashIn,
          Icons.account_balance_wallet_outlined,
          AppColors.successGreen,
        ),
      ),
    ],
  );
  Widget _metric(
    String label,
    double amount,
    IconData icon,
    Color color,
  ) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
      border: Border.all(color: AppColors.border),
      boxShadow: const [
        BoxShadow(
          color: AppColors.shadowColor,
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _money(amount),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget _buildFilters() => Row(
    children: [
      Expanded(
        child: ProductSearchBar(
          controller: _searchController,
          hintText: 'Buscar venta, cliente, producto o código...',
          onChanged: (_) {},
        ),
      ),
      const SizedBox(width: 8),
      PopupMenuButton<_SalesTypeFilter>(
        onSelected: (value) => setState(() => _typeFilter = value),
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: _SalesTypeFilter.all,
            child: Text('Todas'),
          ),
          PopupMenuItem(
            value: _SalesTypeFilter.products,
            child: Text('Productos'),
          ),
          PopupMenuItem(
            value: _SalesTypeFilter.electronic,
            child: Text('Saldo electrónico'),
          ),
        ],
        child: _menuSurface(Icons.category_outlined, _typeLabel()),
      ),
      PopupMenuButton<_SalesPaymentFilter>(
        onSelected: (value) => setState(() => _paymentFilter = value),
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: _SalesPaymentFilter.all,
            child: Text('Todos'),
          ),
          PopupMenuItem(
            value: _SalesPaymentFilter.cash,
            child: Text('Efectivo'),
          ),
          PopupMenuItem(
            value: _SalesPaymentFilter.card,
            child: Text('Tarjeta'),
          ),
          PopupMenuItem(
            value: _SalesPaymentFilter.transfer,
            child: Text('Transferencia'),
          ),
          PopupMenuItem(
            value: _SalesPaymentFilter.credit,
            child: Text('Fiado'),
          ),
          PopupMenuItem(
            value: _SalesPaymentFilter.payment,
            child: Text('Abonos'),
          ),
        ],
        child: _menuSurface(Icons.filter_alt_outlined, _paymentLabel()),
      ),
    ],
  );
  String _typeLabel() {
    switch (_typeFilter) {
      case _SalesTypeFilter.all:
        return 'Todas';
      case _SalesTypeFilter.products:
        return 'Productos';
      case _SalesTypeFilter.electronic:
        return 'Saldo';
    }
  }

  String _paymentLabel() {
    switch (_paymentFilter) {
      case _SalesPaymentFilter.all:
        return 'Todos';
      case _SalesPaymentFilter.cash:
        return 'Efectivo';
      case _SalesPaymentFilter.card:
        return 'Tarjeta';
      case _SalesPaymentFilter.transfer:
        return 'Transferencia';
      case _SalesPaymentFilter.credit:
        return 'Fiado';
      case _SalesPaymentFilter.payment:
        return 'Abonos';
    }
  }

  Widget _menuSurface(IconData icon, String label) => Container(
    constraints: const BoxConstraints(minHeight: 42),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.border),
      boxShadow: const [
        BoxShadow(
          color: AppColors.shadowColor,
          blurRadius: 7,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: AppColors.textSecondary),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    ),
  );
  Widget _buildList(
    List<_SalesHistoryEntry> entries,
    Map<String, double> paidBySale,
  ) => HistoryTablePanel(
    title: 'Historial de ventas',
    icon: Icons.receipt_long_outlined,
    itemCount: entries.length,
    header: _buildListHeader(),
    emptyState: const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 40,
            color: AppColors.textMuted,
          ),
          SizedBox(height: 10),
          Text(
            'No hay ventas ni abonos en este período.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
    itemBuilder: (_, index) {
      final entry = entries[index];
      if (entry.payment != null) {
        return _paymentRow(entry.payment!);
      }
      final sale = entry.sale!;
      return _saleRow(
        sale,
        paidBySale[sale.id] ?? sale.effectiveCollected,
      );
    },
  );
  Widget _buildListHeader() => Container(
    padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
    decoration: const BoxDecoration(
      color: AppColors.inputBackground,
      border: Border(bottom: BorderSide(color: AppColors.border)),
    ),
    child: const Row(
      children: [
        Expanded(
          flex: 10,
          child: Text('Ticket', style: AppTextStyles.ticketLabel),
        ),
        Expanded(
          flex: 12,
          child: Text('Fecha / hora', style: AppTextStyles.ticketLabel),
        ),
        Expanded(
          flex: 18,
          child: Text('Cliente', style: AppTextStyles.ticketLabel),
        ),
        Expanded(
          flex: 10,
          child: Text('Artículos', style: AppTextStyles.ticketLabel),
        ),
        Expanded(
          flex: 10,
          child: Text('Pago', style: AppTextStyles.ticketLabel),
        ),
        Expanded(
          flex: 18,
          child: Text(
            'Estado / operación',
            style: AppTextStyles.ticketLabel,
          ),
        ),
        Expanded(
          flex: 10,
          child: Text(
            'Total',
            textAlign: TextAlign.right,
            style: AppTextStyles.ticketLabel,
          ),
        ),
        SizedBox(width: 44),
      ],
    ),
  );
  Widget _saleRow(SaleRecord sale, double paid) {
    final credit = sale.paymentMethod == AppStrings.creditPayment;
    final pending = credit
        ? (sale.effectiveTotal - paid)
              .clamp(0, double.infinity)
              .toDouble()
        : 0.0;
    final items = _effectiveItemCount(sale);
    final time =
        '${sale.createdAt.hour.toString().padLeft(2, '0')}:${sale.createdAt.minute.toString().padLeft(2, '0')}';
    return InkWell(
      onTap: () => _showDetails(sale, paid),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        child: Row(
          children: [
            Expanded(
              flex: 10,
              child: Text(
                '#${sale.ticketNumber}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                '${_date(sale.createdAt)}\n$time',
                style: const TextStyle(
                  fontSize: 9,
                  height: 1.25,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              flex: 18,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  sale.clientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 10,
              child: Text(
                '$items art.',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              flex: 10,
              child: _paymentBadge(sale.paymentMethod),
            ),
            Expanded(flex: 18, child: _statusOperationBadges(sale)),
            Expanded(
              flex: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _money(sale.effectiveTotal),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (credit)
                    Text(
                      pending <= .005
                          ? 'Pagada'
                          : 'Pend. ${_money(pending)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w600,
                        color: pending <= .005
                            ? AppColors.successGreen
                            : AppColors.dangerRed,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              width: 44,
              child: const Align(
                alignment: Alignment.centerRight,
                child: Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _paymentRow(DebtMovement movement) {
    final time =
        '${movement.createdAt.hour.toString().padLeft(2, '0')}:${movement.createdAt.minute.toString().padLeft(2, '0')}';
    return Container(
      decoration: BoxDecoration(
        color: AppColors.successGreen.withAlpha(7),
        border: const Border(
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        child: Row(
          children: [
            const Expanded(
              flex: 10,
              child: Text(
                '—',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                '${_date(movement.createdAt)}\n$time',
                style: const TextStyle(
                  fontSize: 9,
                  height: 1.25,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              flex: 18,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  movement.clientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const Expanded(
              flex: 10,
              child: Text(
                '—',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            Expanded(flex: 10, child: _paymentBadge('Abono')),
            const Expanded(
              flex: 18,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'COBRADO',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: AppColors.successGreen,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 10,
              child: Text(
                _money(movement.amount),
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.successGreen,
                ),
              ),
            ),
            SizedBox(
              width: 44,
              child: Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<String>(
                  tooltip: 'Acciones del abono',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  iconSize: 17,
                  onSelected: (action) {
                    if (action == 'edit') {
                      DebtPaymentActions.edit(context, movement);
                    } else if (action == 'delete') {
                      DebtPaymentActions.delete(context, movement);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: 10),
                          Text('Editar abono'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 18),
                          SizedBox(width: 10),
                          Text('Eliminar abono'),
                        ],
                      ),
                    ),
                  ],
                  icon: const Icon(Icons.more_vert),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusOperationBadges(SaleRecord sale) {
    final children = <Widget>[
      _saleBadge(
        sale.isAnnulled ? 'ANULADA' : 'COMPLETADA',
        sale.isAnnulled ? AppColors.dangerRed : AppColors.successGreen,
      ),
    ];
    final seen = <SaleOperationType>{};
    for (final operation in sale.operations) {
      if (seen.add(operation.type)) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '—',
              style: TextStyle(
                fontSize: 10,
                color: AppColors.textMuted,
              ),
            ),
          ),
        );
        children.add(
          _saleBadge(
            operation.label,
            operation.type == SaleOperationType.change
                ? AppColors.primary
                : AppColors.warningOrange,
          ),
        );
      }
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Widget _saleBadge(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      border: Border.all(color: color.withValues(alpha: .35)),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 9,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    ),
  );
  Widget _paymentBadge(String method) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.chipBackground,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        method,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.textDarkSecondary,
        ),
      ),
    ),
  );
  Future<void> _showDetails(SaleRecord sale, double paid) async =>
      SaleDetailDialog.show(
        context,
        sale: sale,
        paidAmount: paid,
        onPrint: () => _printSale(sale),
      );
  Future<void> _printSale(SaleRecord sale) async {
    final printer = context.read<PrinterProvider>();
    final printed = await printer.printSaleTicket(sale);
    if (!mounted) {
      return;
    }
    AppAlert.show(
      context,
      printed
          ? 'El ticket fue enviado a la impresora.'
          : (printer.errorMessage ?? 'No se pudo imprimir el ticket.'),
      title: printed ? 'Impresión completada' : 'No se pudo imprimir',
      type: printed ? AppAlertType.success : AppAlertType.warning,
    );
  }
}

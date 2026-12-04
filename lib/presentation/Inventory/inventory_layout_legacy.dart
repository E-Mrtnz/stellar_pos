import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:stellar_pos/core/constants/app_constants.dart';
import 'package:stellar_pos/core/models/product.dart';
import 'package:stellar_pos/core/providers/catalog_provider.dart';
import 'package:stellar_pos/core/providers/general_settings_provider.dart';
import 'package:stellar_pos/core/providers/product_provider.dart';
import 'package:stellar_pos/core/providers/providers_provider.dart';
import 'package:stellar_pos/core/services/inventory_file_service.dart';
import 'package:stellar_pos/core/utils/product_filter_utils.dart';
import 'package:stellar_pos/presentation/widgets/product_image.dart';
import 'package:stellar_pos/core/utils/product_utils.dart';
import 'package:stellar_pos/presentation/Inventory/widgets/create_product_dialog.dart';
import 'package:stellar_pos/presentation/dashboard/widgets/metric_card.dart';
import 'package:stellar_pos/presentation/Inventory/widgets/create_catalog_dialog.dart';
import 'package:stellar_pos/presentation/widgets/product_filter_bar.dart';
import 'package:stellar_pos/presentation/widgets/product_search_bar.dart';

class InventoryLayout extends StatefulWidget {
  const InventoryLayout({super.key});

  @override
  State<InventoryLayout> createState() => _InventoryLayoutState();
}

class _InventoryLayoutState extends State<InventoryLayout> {
  static const double _tableWidth = 1465;

  int _selectedTagIndex = 0;
  String? _selectedFilter = 'all';
  String _searchQuery = '';
  bool _isImporting = false;
  bool _isExporting = false;
  String _sortColumn = 'product';
  bool _sortAscending = true;
  List<Map<String, dynamic>>? _filteredProductsCache;
  int? _productsIdentity;
  String? _filterCacheKey;

  List<String> get _tags => context.watch<CatalogProvider>().tags;

  List<Map<String, dynamic>> _filterProducts(
    List<Map<String, dynamic>> products,
  ) {
    final productsIdentity = identityHashCode(products);
    final selectedTag = _selectedTagIndex >= 0 && _selectedTagIndex < _tags.length
        ? _tags[_selectedTagIndex]
        : '';
    final cacheKey =
        '$_searchQuery|${_selectedFilter ?? ''}|$_selectedTagIndex|$_sortColumn|$_sortAscending|$selectedTag';
    if (_filteredProductsCache != null &&
        _productsIdentity == productsIdentity &&
        _filterCacheKey == cacheKey) {
      return _filteredProductsCache!;
    }

    final filtered = ProductFilterUtils.apply(
      products: products,
      searchQuery: _searchQuery,
      selectedFilter: _selectedFilter,
      tags: _tags,
      selectedTagIndex: _selectedTagIndex,
    );
    final sorted = List<Map<String, dynamic>>.from(filtered)
      ..sort(_compareProducts);
    _productsIdentity = productsIdentity;
    _filterCacheKey = cacheKey;
    _filteredProductsCache = sorted;
    return sorted;
  }

  int _compareProducts(Map<String, dynamic> a, Map<String, dynamic> b) {
    dynamic value(Map<String, dynamic> product) {
      switch (_sortColumn) {
        case 'quantity':
          return ProductUtils.unit(product).toLowerCase();
        case 'distributor':
          return ProductUtils.department(product).toLowerCase();
        case 'brand':
          return ProductUtils.brand(product).toLowerCase();
        case 'category':
          return ProductUtils.asString(product['category']).toLowerCase();
        case 'cost':
          return ProductUtils.cost(product);
        case 'price':
          return ProductUtils.price(product);
        case 'stock':
          return ProductUtils.stock(product);
        case 'profit':
          return ProductUtils.profit(product);
        case 'percent':
          return ProductUtils.profitPercentage(product);
        case 'product':
        default:
          return ProductUtils.cleanName(product).toLowerCase();
      }
    }

    final first = value(a);
    final second = value(b);
    final result = first is num && second is num
        ? first.compareTo(second)
        : first.toString().compareTo(second.toString());
    return _sortAscending ? result : -result;
  }

  void _sortBy(String column) {
    setState(() {
      if (_sortColumn == column) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumn = column;
        _sortAscending = true;
      }
    });
  }

  Future<void> _createProduct() => CreateProductDialog.show(context);

  Future<void> _createCatalogItem() => CreateCatalogDialog.show(context);

  Future<void> _editProduct(Map<String, dynamic> product) =>
      CreateProductDialog.show(context, product: product);

  Future<void> _duplicateProduct(Map<String, dynamic> product) async {
    final productName = ProductUtils.cleanName(product);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Duplicar producto'),
        content: Text('¿Deseas duplicar "$productName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Duplicar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    final duplicate = Map<String, dynamic>.from(product)
      ..['id'] = ''
      ..['barcode'] = ''
      ..['stock'] = 0;

    await CreateProductDialog.show(context, product: duplicate);
  }

  Future<void> _importInventory() async {
    if (_isImporting) {
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'xlsm'],
      allowMultiple: false,
      withData: true,
    );
    if (result == null || result.files.isEmpty || !mounted) {
      return;
    }

    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      _showFileMessage('No se pudo leer el archivo seleccionado.', 'Importación');
      return;
    }

    setState(() => _isImporting = true);
    try {
      final parsed = await InventoryFileService.parseExcel(
        Uint8List.fromList(bytes),
        _fileExtension(file.name),
      );
      if (!mounted) {
        return;
      }
      if (parsed.products.isEmpty) {
        _showFileMessage(
          parsed.errors.isEmpty
              ? 'No se encontraron productos para importar.'
              : parsed.errors.join('\n'),
          'No se importó el inventario',
        );
        return;
      }

      final result = _applyImportedProducts(parsed.products);
      _showFileMessage(
        parsed.errors.isEmpty
            ? 'Todos los registros válidos fueron procesados correctamente.'
            : 'Filas omitidas:\n${parsed.errors.join('\n')}',
        parsed.errors.isEmpty
            ? 'Inventario importado'
            : 'Importación completada con avisos',
        added: result.added,
        updated: result.updated,
      );
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  _ImportCounters _applyImportedProducts(List<Product> imported) {
    final productProvider = context.read<ProductProvider>();
    final catalogProvider = context.read<CatalogProvider>();
    final providersProvider = context.read<ProvidersProvider>();
    final existing = List<Product>.from(productProvider.products);
    var added = 0;
    var updated = 0;

    for (final product in imported) {
      if (product.category.trim().isNotEmpty) {
        catalogProvider.addTag(product.category);
      }
      if (product.department.trim().isNotEmpty) {
        providersProvider.addDistributor(product.department);
      }

      final match = _findExistingProduct(existing, product);
      if (match == null) {
        if (productProvider.addProduct(product)) {
          existing.add(product);
          added++;
        }
      } else {
        final updatedProduct = product.copyWith(
          id: match.id,
          imageData: match.imageData,
        );
        if (productProvider.updateProduct(updatedProduct)) {
          final index = existing.indexWhere((item) => item.id == match.id);
          if (index >= 0) existing[index] = updatedProduct;
          updated++;
        }
      }
    }
    return _ImportCounters(added: added, updated: updated);
  }

  Product? _findExistingProduct(List<Product> products, Product incoming) {
    if (incoming.id.trim().isNotEmpty) {
      for (final product in products) {
        if (product.id == incoming.id.trim()) {
          return product;
        }
      }
    }
    final barcode = incoming.barcode.trim();
    if (barcode.isNotEmpty) {
      for (final product in products) {
        if (product.barcode.trim() == barcode) {
          return product;
        }
      }
    }
    final name = incoming.name.trim().toLowerCase();
    for (final product in products) {
      if (product.name.trim().toLowerCase() == name) {
        return product;
      }
    }
    return null;
  }

  Future<void> _exportExcel() async {
    if (_isExporting) {
      return;
    }
    setState(() => _isExporting = true);
    try {
      await InventoryFileService.saveExcel(context.read<ProductProvider>().products);
      if (mounted) {
        _showFileMessage(
          'El inventario se exportó correctamente en formato Excel.',
          'Exportación completada',
        );
      }
    } catch (error) {
      if (mounted) {
        _showFileMessage(
          'No se pudo exportar el inventario.\n$error',
          'Error al exportar',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _exportPdf() async {
    if (_isExporting) {
      return;
    }
    setState(() => _isExporting = true);
    try {
      await InventoryFileService.savePdf(context.read<ProductProvider>().products);
      if (mounted) {
        _showFileMessage(
        'El inventario se exportó correctamente en formato PDF.',
        'Exportación completada',
        );
      }
    } catch (error) {
      if (mounted) {
        _showFileMessage(
        'No se pudo exportar el inventario.\n$error',
        'Error al exportar',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  void _showFileMessage(
    String message,
    String title, {
    int? added,
    int? updated,
  }) {
    final isError = title.toLowerCase().contains('error') ||
        title.toLowerCase().contains('no se importó');
    final isImportResult = added != null && updated != null;
    final icon = isError
        ? Icons.error_outline_rounded
        : isImportResult
            ? Icons.inventory_2_outlined
            : Icons.check_circle_outline_rounded;
    final iconColor = isError ? AppColors.dangerRed : AppColors.successGreen;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 26, 28, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: iconColor, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (isImportResult) ...[
                  Row(
                    children: [
                      Expanded(child: _importStat('Agregados', '$added', AppColors.successGreen)),
                      const SizedBox(width: 10),
                      Expanded(child: _importStat('Actualizados', '$updated', AppColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 18),
                ],
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.chipBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    message,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Aceptar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _importStat(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.chipBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.inventory_2_outlined, color: color, size: 21),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }

  String _fileExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    return dot < 0 || dot == fileName.length - 1
        ? ''
        : fileName.substring(dot + 1).toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final products = productProvider.productMaps;
    final filteredProducts = _filterProducts(products);
    final totalInvestment = products.fold<double>(
      0,
      (total, product) => total + ProductUtils.cost(product) * ProductUtils.stock(product),
    );
    final totalSales = products.fold<double>(
      0,
      (total, product) => total + ProductUtils.price(product) * ProductUtils.stock(product),
    );
    final totalEstimatedProfit = products.fold<double>(
      0,
      (total, product) => ProductUtils.hasPurchaseCost(product)
          ? total + ProductUtils.profit(product) * ProductUtils.stock(product)
          : total,
    );

    if (isMobile) {
      return _buildMobileInventory(filteredProducts, totalInvestment, totalSales);
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppDimensions.pagePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopHeader(totalInvestment, totalSales, totalEstimatedProfit, products.length),
                const SizedBox(height: 10),
                _buildFileActions(),
                const SizedBox(height: 12),
                ProductFilterBar(
                  tags: _tags,
                  selectedFilter: _selectedFilter,
                  onFilterChanged: (filter) => setState(() => _selectedFilter = filter),
                  selectedTagIndex: _selectedTagIndex,
                  onTagSelected: (index) => setState(() => _selectedTagIndex = index),
                ),
                const SizedBox(height: 12),
                Expanded(child: _buildInventoryTable(filteredProducts)),
              ],
            ),
          ),
          if (productProvider.isLoading && products.isEmpty)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x66000000),
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Cargando inventario...'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          _buildFloatingActions(),
        ],
      ),
    );
  }

  Widget _buildMobileInventory(
    List<Map<String, dynamic>> products,
    double investment,
    double sales,
  ) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Inventario',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Nuevo producto',
                onPressed: _createProduct,
                icon: const Icon(Icons.add_box_outlined),
                color: AppColors.primary,
              ),
            ],
          ),
          ProductSearchBar(
            onChanged: (value) => setState(() => _searchQuery = value),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _mobileMetric('Productos', products.length.toString(), Icons.inventory_2_outlined)),
              const SizedBox(width: 8),
              Expanded(child: _mobileMetric('Inversión', ProductUtils.money(investment), Icons.payments_outlined)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _mobileMetric('Ingreso', ProductUtils.money(sales), Icons.trending_up_rounded)),
              const SizedBox(width: 8),
              Expanded(child: _mobileMetric('Ganancia', ProductUtils.money(sales - investment), Icons.account_balance_wallet_outlined)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _createProduct,
                  icon: const Icon(Icons.add),
                  label: const Text('Nuevo producto'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Importar inventario',
                onPressed: _isImporting || _isExporting ? null : _importInventory,
                icon: const Icon(Icons.upload_file_outlined),
              ),
              IconButton.filledTonal(
                tooltip: 'Exportar inventario',
                onPressed: _isImporting || _isExporting ? null : _exportExcel,
                icon: const Icon(Icons.download_outlined),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProductFilterBar(
            tags: _tags,
            selectedFilter: _selectedFilter,
            onFilterChanged: (filter) => setState(() => _selectedFilter = filter),
            selectedTagIndex: _selectedTagIndex,
            onTagSelected: (index) => setState(() => _selectedTagIndex = index),
          ),
          const SizedBox(height: 12),
          if (products.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 70),
              child: Center(
                child: Text(
                  AppStrings.inventoryEmptyMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            ...products.map(_mobileProductCard),
        ],
      ),
    );
  }

  Widget _mobileMetric(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobileProductCard(Map<String, dynamic> product) {
    final id = ProductUtils.asString(product['id']);
    final stock = ProductUtils.stock(product);
    final minStock = ProductUtils.minStock(product);
    final stockColor = _getStockColor(stock: stock, minStock: minStock);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _editProduct(product),
          onLongPress: () => _duplicateProduct(product),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(
              children: [
                ProductImage(
                  productId: id,
                  imageData: ProductUtils.asString(product['imageData']),
                  width: 58,
                  height: 58,
                  fit: BoxFit.contain,
                  borderRadius: BorderRadius.circular(10),
                  placeholderIcon: Icons.inventory_2_outlined,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ProductUtils.cleanName(product), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(ProductUtils.unit(product), style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      const SizedBox(height: 3),
                      Text(ProductUtils.money(ProductUtils.price(product)), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: stockColor.withAlpha(18),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: stockColor.withAlpha(80)),
                  ),
                  child: Text('$stock', style: TextStyle(fontWeight: FontWeight.w800, color: stockColor)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader(double investment, double sales, double profit, int count) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: ProductSearchBar(
            onChanged: (value) => setState(() => _searchQuery = value),
          ),
        ),
        const SizedBox(width: 12),
        MetricCard(amount: count.toString(), label: 'Productos', color: const Color(0xFFF59E0B), icon: Icons.inventory_2_outlined),
        const SizedBox(width: 8),
        MetricCard(amount: ProductUtils.money(investment), label: 'Inversión total', color: AppColors.dangerRed, icon: Icons.payment_outlined, iconRotation: 3.141592653589793, paymentArrow: true),
        const SizedBox(width: 8),
        MetricCard(amount: ProductUtils.money(sales), label: 'Ingreso estimado', color: AppColors.primary, icon: Icons.payment_outlined, paymentArrow: true),
        const SizedBox(width: 8),
        MetricCard(amount: ProductUtils.money(profit), label: 'Ganancia estimada', color: AppColors.successGreen, icon: Icons.account_balance_wallet_outlined),
      ],
    );
  }

  Widget _buildFileActions() {
    final settings = context.watch<GeneralSettingsProvider>();
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (settings.showInventoryImport)
          _InventoryActionButton(
            label: 'Subir inventario',
            icon: Icons.upload_file_outlined,
            loading: _isImporting,
            enabled: !_isImporting && !_isExporting,
            onPressed: _importInventory,
          ),
        if (settings.showInventoryImport && settings.showInventoryExport)
          const SizedBox(width: 8),
        if (settings.showInventoryExport)
          PopupMenuButton<String>(
            enabled: !_isImporting && !_isExporting,
            onSelected: (value) => value == 'excel' ? _exportExcel() : _exportPdf(),
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'excel',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.table_chart_outlined),
                  title: Text('Descargar Excel'),
                ),
              ),
              PopupMenuItem<String>(
                value: 'pdf',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Descargar PDF'),
                ),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
                boxShadow: const [BoxShadow(color: AppColors.shadowColor, blurRadius: 6, offset: Offset(0, 2))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _isExporting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.download_outlined, size: 18, color: AppColors.textPrimary),
                  const SizedBox(width: 8),
                  const Text('Descargar inventario', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildInventoryTable(List<Map<String, dynamic>> products) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: _tableWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTableHeader(),
              const Divider(height: 1, color: AppColors.border),
              Expanded(
                child: products.isEmpty
                    ? const Center(
                        child: Text(
                          AppStrings.inventoryEmptyMessage,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.zero,
                        itemCount: products.length,
                        itemBuilder: (context, index) =>
                            _buildInventoryRow(products[index]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTableHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const SizedBox(width: 40),
          const SizedBox(width: 12),
          _sortHeader('Producto', 'product', 245),
          _sortHeader('Cantidad', 'quantity', 125),
          _sortHeader('Distribuidora', 'distributor', 150),
          _sortHeader('Marca', 'brand', 125),
          _sortHeader('Categoría', 'category', 135),
          _sortHeader('P. Compra', 'cost', 110),
          _sortHeader('P. Venta', 'price', 110),
          _sortHeader('Cant. disponible', 'stock', 135),
          _sortHeader('Ganancia', 'profit', 110),
          _sortHeader('%', 'percent', 70),
        ],
      ),
    );
  }

  Widget _sortHeader(String label, String column, double width) {
    final active = _sortColumn == column;
    final icon = active
        ? (_sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
        : Icons.unfold_more;
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: () => _sortBy(column),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: AppTextStyles.inventoryHeader)),
              const SizedBox(width: 4),
              Icon(icon, size: 14, color: active ? AppColors.primary : AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInventoryRow(Map<String, dynamic> product) {
    final cost = ProductUtils.cost(product);
    final price = ProductUtils.price(product);
    final stock = ProductUtils.stock(product);
    final minStock = ProductUtils.minStock(product);
    final profit = ProductUtils.profit(product);
    final hasPurchaseCost = ProductUtils.hasPurchaseCost(product);
    final profitPercent = hasPurchaseCost
        ? '${ProductUtils.profitPercentage(product).toStringAsFixed(0)}%'
        : '—';
    final name = ProductUtils.cleanName(product);
    final unit = ProductUtils.unit(product);
    final distributor = ProductUtils.department(product);
    final brand = ProductUtils.brand(product);
    final category = ProductUtils.asString(product['category']);
    final imageData = ProductUtils.asString(product['imageData']);
    final stockColor = _getStockColor(stock: stock, minStock: minStock);

    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onLongPress: () => _duplicateProduct(product),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  _buildInventoryImage(
                    imageData,
                    productId: ProductUtils.asString(product['id']),
                  ),
                  const SizedBox(width: 12),
                  _buildProductNameCell(name, product, 245),
                  _textCell(unit, 125),
                  _textCell(distributor.isEmpty ? '—' : distributor, 150),
                  _textCell(brand.isEmpty ? '—' : brand, 125),
                  _textCell(category.isEmpty ? '—' : category, 135),
                  _textCell(ProductUtils.money(cost), 110),
                  _textCell(ProductUtils.money(price), 110, primary: true),
                  SizedBox(width: 135, child: _buildStockBadge(stock: stock, color: stockColor)),
                  _textCell(
                    hasPurchaseCost ? ProductUtils.money(profit) : '—',
                    110,
                    success: hasPurchaseCost,
                  ),
                  _textCell(profitPercent, 70),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.chipBackground),
      ],
    );
  }

  Widget _buildProductNameCell(String name, Map<String, dynamic> product, double width) {
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: () => _editProduct(product),
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationThickness: 1.1,
            ),
          ),
        ),
      ),
    );
  }

  Widget _textCell(String text, double width, {bool primary = false, bool success = false}) {
    return SizedBox(
      width: width,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: success
              ? AppColors.successGreen
              : primary
                  ? AppColors.textPrimary
                  : AppColors.textSecondary,
          fontWeight: success || primary ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _buildStockBadge({required int stock, required Color color}) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        height: AppDimensions.stockBadgeHeight,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: color.withAlpha(22),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withAlpha(100)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined, color: color, size: AppSizes.iconSmall),
            const SizedBox(width: 5),
            Text('$stock', style: TextStyle(color: color, fontSize: AppSizes.textMedium, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Color _getStockColor({required int stock, required int minStock}) {
    if (stock <= minStock) return AppColors.dangerRed;
    if (stock <= minStock * AppInventory.warningMultiplier) return AppColors.warningOrange;
    return AppColors.successGreen;
  }

  Widget _buildInventoryImage(
    String imageData, {
    required String productId,
  }) {
    if (imageData.trim().isEmpty) {
      return Container(
        width: AppDimensions.inventoryImageSize,
        height: AppDimensions.inventoryImageSize,
        decoration: BoxDecoration(
          color: AppColors.chipBackground,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(
          Icons.image_outlined,
          color: AppColors.textMuted,
        ),
      );
    }

    return ProductImage(
      productId: productId,
      imageData: imageData,
      width: AppDimensions.inventoryImageSize,
      height: AppDimensions.inventoryImageSize,
      fit: BoxFit.cover,
      borderRadius: BorderRadius.circular(8),
    );
  }

  Widget _buildFloatingActions() {
    return Positioned(
      right: 20,
      bottom: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildCircularFab(
            heroTag: 'fab_tags',
            tooltip: AppStrings.createTagsTooltip,
            icon: Icons.label_outlined,
            onPressed: _createCatalogItem,
          ),
          const SizedBox(height: 12),
          _buildCircularFab(
            heroTag: 'fab_products',
            tooltip: AppStrings.createProductsTooltip,
            icon: Icons.inventory_2_outlined,
            onPressed: _createProduct,
          ),
        ],
      ),
    );
  }

  Widget _buildCircularFab({
    required String heroTag,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return FloatingActionButton(
      heroTag: heroTag,
      tooltip: tooltip,
      onPressed: onPressed,
      elevation: AppDimensions.inventoryFabElevation,
      shape: const CircleBorder(),
      backgroundColor: AppColors.primary,
      child: Icon(icon, color: Colors.white, size: AppSizes.iconLarge),
    );
  }
}

class _ImportCounters {
  final int added;
  final int updated;
  const _ImportCounters({required this.added, required this.updated});
}

class _InventoryActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final bool enabled;
  final VoidCallback onPressed;

  const _InventoryActionButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
            boxShadow: const [BoxShadow(color: AppColors.shadowColor, blurRadius: 6, offset: Offset(0, 2))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              loading
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(icon, size: 18, color: AppColors.textPrimary),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }
}

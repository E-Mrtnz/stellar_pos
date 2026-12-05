import 'package:stellar_pos/core/data/datasources/hive_data_source.dart';
import 'package:stellar_pos/core/data/storage/storage_boxes.dart';
import 'package:stellar_pos/core/domain/repositories/repository.dart';
import 'package:stellar_pos/core/models/product_image_record.dart';

/// Local repository for product images retained by historical sales.
class ProductImageRepository implements Repository<ProductImageRecord> {
  final HiveDataSource<ProductImageRecord> _local =
      HiveDataSource<ProductImageRecord>(
    boxName: StorageBoxes.productImages,
    fromMap: ProductImageRecord.fromMap,
  );

  @override
  Future<List<ProductImageRecord>> getAll() => _local.getAll();

  @override
  Future<ProductImageRecord?> getById(String id) => _local.getById(id);

  @override
  Future<void> save(ProductImageRecord entity) => _local.save(entity);

  @override
  Future<void> delete(String id) => _local.delete(id);
}

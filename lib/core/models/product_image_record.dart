import 'package:stellar_pos/core/models/sync_metadata.dart';

/// Keeps a product image available to historical sales after its catalog
/// product is removed. The product ID is the stable archive key.
class ProductImageRecord implements SyncableEntity {
  @override
  final String id;
  final String imageData;
  @override
  final SyncMetadata metadata;

  ProductImageRecord({
    required this.id,
    required this.imageData,
    SyncMetadata? metadata,
  }) : metadata = metadata ?? SyncMetadata.initial();

  @override
  Map<String, dynamic> toMap() => {
        'id': id,
        'imageData': imageData,
        'metadata': metadata.toMap(),
      };

  factory ProductImageRecord.fromMap(Map<String, dynamic> map) =>
      ProductImageRecord(
        id: map['id']?.toString() ?? '',
        imageData: map['imageData']?.toString() ?? '',
        metadata: map['metadata'] is Map
            ? SyncMetadata.fromMap(
                Map<String, dynamic>.from(map['metadata']),
              )
            : SyncMetadata.initial(),
      );
}

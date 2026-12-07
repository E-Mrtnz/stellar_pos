import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const boxName = 'stellar_pos_web_indexeddb_validation';

  setUp(() async {
    await Hive.initFlutter();
    if (Hive.isBoxOpen(boxName)) {
      await Hive.box<dynamic>(boxName).clear();
    } else {
      final box = await Hive.openBox<dynamic>(boxName);
      await box.clear();
    }
  });

  tearDown(() async {
    await Hive.close();
  });

  test('Hive CE persists records in the browser IndexedDB backend', () async {
    final box = await Hive.openBox<dynamic>(boxName);
    await box.put('product-web-1', <String, Object?>{
      'id': 'product-web-1',
      'name': 'Producto de prueba',
      'stock': 12,
      'updatedAt': '2026-12-07T12:00:00.000Z',
    });
    await box.put('sync-cursor-store-a-device-a', <String, Object?>{
      'storeId': 'store-a',
      'deviceId': 'device-a',
      'version': 7,
    });
    await box.flush();

    await Hive.close();
    await Hive.initFlutter();
    final reopened = await Hive.openBox<dynamic>(boxName);

    expect(reopened.get('product-web-1'), <String, Object?>{
      'id': 'product-web-1',
      'name': 'Producto de prueba',
      'stock': 12,
      'updatedAt': '2026-12-07T12:00:00.000Z',
    });
    expect(reopened.get('sync-cursor-store-a-device-a'), <String, Object?>{
      'storeId': 'store-a',
      'deviceId': 'device-a',
      'version': 7,
    });
  });
}

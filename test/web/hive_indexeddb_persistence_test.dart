import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const boxName = 'stellar_pos_web_indexeddb_validation';
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  test('Hive CE persists records in the browser IndexedDB backend', () async {
    // The regular VM test suite also discovers this file. Only the dedicated
    // Chrome run can validate the browser IndexedDB implementation.
    if (!kIsWeb) return;

    // The browser test runner does not install the path_provider web plugin.
    // Hive CE requests its default directory during initFlutter; provide a
    // harmless test-only response. The web box backend remains IndexedDB.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') return '/';
      throw MissingPluginException(
        'Unexpected path_provider call: ${call.method}',
      );
    });

    try {
      await Hive.initFlutter();
      final box = await Hive.openBox<dynamic>(boxName);
      await box.clear();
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
    } finally {
      await Hive.close();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, null);
    }
  });
}

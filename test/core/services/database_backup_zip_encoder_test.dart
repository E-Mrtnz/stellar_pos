import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('iOS ZIP backup writer lifecycle', () {
    late Directory tempDirectory;

    setUp(() async {
      tempDirectory = await Directory.systemTemp.createTemp(
        'stellar_pos_backup_zip_test_',
      );
    });

    tearDown(() async {
      if (await tempDirectory.exists()) {
        await tempDirectory.delete(recursive: true);
      }
    });

    test('writes sequential entries with valid offsets and readable JSON',
        () async {
      final manifest = File('${tempDirectory.path}/manifest.json');
      final sales = File('${tempDirectory.path}/sales.json');
      final purchases = File('${tempDirectory.path}/purchases.json');
      final zip = File('${tempDirectory.path}/backup.zip');

      await manifest.writeAsString(
        jsonEncode(<String, Object>{
          'format': 'stellar_pos_backup',
          'version': 2,
          'boxes': <String>['sales', 'purchases'],
        }),
        flush: true,
      );
      await sales.writeAsString(
        jsonEncode(<String, Object>{
          'box': 'sales',
          'entries': <Object>[
            <String, Object>{'key': 'sale-1', 'value': 'synthetic-sale'},
          ],
        }),
        flush: true,
      );
      await purchases.writeAsString(
        jsonEncode(<String, Object>{
          'box': 'purchases',
          'entries': <Object>[
            <String, Object>{'key': 'purchase-1', 'value': 'synthetic-purchase'},
          ],
        }),
        flush: true,
      );

      final encoder = ZipFileEncoder();
      encoder.create(zip.path, level: 0);
      await encoder.addFile(manifest);
      await encoder.addFile(sales);
      await encoder.addFile(purchases);
      await encoder.close();

      final decoded = ZipDecoder().decodeBytes(
        await zip.readAsBytes(),
        verify: true,
      );
      expect(decoded.files.map((file) => file.name).toSet(), {
        'manifest.json',
        'sales.json',
        'purchases.json',
      });

      for (final file in decoded.files) {
        final payload = jsonDecode(utf8.decode(file.content));
        expect(payload, isA<Map<String, dynamic>>());
      }

      final decodedSales = decoded.files.singleWhere(
        (file) => file.name == 'sales.json',
      );
      expect(
        (jsonDecode(utf8.decode(decodedSales.content)) as Map)['entries'],
        hasLength(1),
      );
    });

    test('writes a valid non-empty JSON document for an empty box', () async {
      final emptyBox = File('${tempDirectory.path}/debt_accounts.json');
      final zip = File('${tempDirectory.path}/empty-box.zip');
      await emptyBox.writeAsString(
        jsonEncode(<String, Object>{
          'box': 'debt_accounts',
          'entries': <Object>[],
        }),
        flush: true,
      );

      final encoder = ZipFileEncoder();
      encoder.create(zip.path, level: 0);
      await encoder.addFile(emptyBox);
      await encoder.close();

      final decoded = ZipDecoder().decodeBytes(
        await zip.readAsBytes(),
        verify: true,
      );
      expect(decoded.files, hasLength(1));
      final payload = jsonDecode(utf8.decode(decoded.files.single.content));
      expect(payload['box'], 'debt_accounts');
      expect(payload['entries'], isEmpty);
    });
  });
}

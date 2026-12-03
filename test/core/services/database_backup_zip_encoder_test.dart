import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/services/backup_json_stream_writer.dart';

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
      final salesSink = sales.openWrite();
      await BackupJsonStreamWriter.writeBox(
        sink: salesSink,
        boxName: 'sales',
        keys: <String>['sale-1'],
        readValue: (_) => <String, Object>{
          'number': '000001',
          'customer': <String, Object>{'name': 'Synthetic customer'},
          'items': <Object>[
            <String, Object>{'product': 'Synthetic product', 'quantity': 2},
          ],
          'note': 'Unicode: áéíóú',
        },
        flushEvery: 1,
      );
      await salesSink.close();

      final purchasesSink = purchases.openWrite();
      await BackupJsonStreamWriter.writeBox(
        sink: purchasesSink,
        boxName: 'purchases',
        keys: <String>['purchase-1'],
        readValue: (_) => 'synthetic-purchase',
      );
      await purchasesSink.close();

      final encoder = ZipFileEncoder();
      encoder.create(zip.path, level: 0);
      await encoder.addFile(manifest, null, ZipFileEncoder.STORE);
      await encoder.addFile(sales, null, ZipFileEncoder.STORE);
      await encoder.addFile(purchases, null, ZipFileEncoder.STORE);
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

    test('streams many records and preserves nested values and dates', () async {
      final file = File('${tempDirectory.path}/large-box.json');
      final sink = file.openWrite();
      final keys = List<String>.generate(512, (index) => 'record-$index');

      final count = await BackupJsonStreamWriter.writeBox(
        sink: sink,
        boxName: 'sales',
        keys: keys,
        flushEvery: 16,
        readValue: (key) => <String, Object>{
          'id': key as String,
          'createdAt': DateTime.utc(2026, 12, 2),
          'lines': List<Object>.generate(
            8,
            (index) => <String, Object>{
              'sku': 'SKU-$index',
              'quantity': index + 1,
            },
          ),
        },
      );
      await sink.close();

      final payload = jsonDecode(await file.readAsString()) as Map;
      expect(count, 512);
      expect((payload['entries'] as List), hasLength(512));
      final firstValue = (payload['entries'] as List).first['value'] as Map;
      expect(firstValue['createdAt'], '2026-12-02T00:00:00.000Z');
      expect(firstValue['lines'], hasLength(8));
    });

    test('writes a valid non-empty JSON document for an empty box', () async {
      final emptyBox = File('${tempDirectory.path}/debt_accounts.json');
      final zip = File('${tempDirectory.path}/empty-box.zip');
      final emptySink = emptyBox.openWrite();
      final written = await BackupJsonStreamWriter.writeBox(
        sink: emptySink,
        boxName: 'debt_accounts',
        keys: const <String>[],
        readValue: (_) => throw StateError('No entries should be read.'),
      );
      await emptySink.close();
      expect(written, 0);

      final encoder = ZipFileEncoder();
      encoder.create(zip.path, level: 0);
      await encoder.addFile(emptyBox, null, ZipFileEncoder.STORE);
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

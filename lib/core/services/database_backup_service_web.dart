import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';

import 'package:stellar_pos/core/data/storage/local_storage.dart';
import 'package:stellar_pos/core/data/storage/storage_boxes.dart';
import 'package:stellar_pos/core/data/storage/storage_schema.dart';

class BackupResult {
  final String filePath;
  final int fileCount;
  final int sizeBytes;

  const BackupResult({
    required this.filePath,
    required this.fileCount,
    required this.sizeBytes,
  });
}

class RestoreResult {
  final String backupFilePath;
  final int fileCount;
  final int safetyBackupSizeBytes;

  const RestoreResult({
    required this.backupFilePath,
    required this.fileCount,
    required this.safetyBackupSizeBytes,
  });
}

class BackupFileSelection {
  final String name;
  final String? path;
  final Uint8List? bytes;

  const BackupFileSelection({
    required this.name,
    this.path,
    this.bytes,
  });
}

class _BackupData {
  final Map<String, Map<dynamic, dynamic>> boxes;
  final int fileCount;

  const _BackupData(this.boxes, this.fileCount);
}

/// Browser implementation. Business data remains in Hive CE (IndexedDB);
/// only the exported ZIP is held in memory while the browser downloads it.
class DatabaseBackupService {
  const DatabaseBackupService._();

  static const List<String> _boxNames = <String>[
    StorageBoxes.products,
    StorageBoxes.productImages,
    StorageBoxes.clients,
    StorageBoxes.providerRoutes,
    StorageBoxes.providerCatalog,
    StorageBoxes.sales,
    StorageBoxes.purchases,
    StorageBoxes.debtAccounts,
    StorageBoxes.debtMovements,
    StorageBoxes.clientGroups,
    StorageBoxes.electronicBalanceAccounts,
    StorageBoxes.electronicBalanceTransactions,
  ];

  static const String _format = 'stellar_pos_backup';
  static const int _formatVersion = 2;

  static Future<String?> selectDestinationDirectory() async => null;

  static Future<BackupFileSelection?> selectBackupFile() async {
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: 'Selecciona la copia de seguridad que deseas restaurar',
      type: FileType.custom,
      allowedExtensions: const ['zip'],
      allowMultiple: false,
      withData: true,
    );
    final file = result?.files.single;
    if (file == null) return null;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      throw StateError('No fue posible leer el backup seleccionado en el navegador.');
    }
    return BackupFileSelection(name: file.name, bytes: bytes);
  }

  static Future<BackupResult> createBackup({
    required String destinationDirectory,
    void Function(double progress)? onProgress,
  }) async {
    await LocalStorage.flush();
    onProgress?.call(0.04);

    // Build the ZIP archive as we visit each box. Keeping a separate map of
    // every encoded JSON payload and then copying those payloads into Archive
    // doubled the largest temporary memory footprint on browser devices.
    final archive = Archive();
    final manifestBytes = utf8.encode(jsonEncode(<String, dynamic>{
      'format': _format,
      'version': _formatVersion,
      'schemaVersion': StorageSchema.currentVersion,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'platform': 'web',
      'boxes': _boxNames,
      'compression': 'none',
    }));
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes)
        ..compress = false,
    );

    var fileCount = 0;
    for (var index = 0; index < _boxNames.length; index++) {
      final name = _boxNames[index];
      final box = await LocalStorage.openBox(name);
      final entries = <Map<String, dynamic>>[];
      for (final key in box.keys) {
        entries.add(<String, dynamic>{
          'key': _jsonSafeValue(key),
          'value': _jsonSafeValue(box.get(key)),
        });
      }
      fileCount += entries.length;
      final payload = utf8.encode(jsonEncode(<String, dynamic>{
        'box': name,
        'entries': entries,
      }));
      archive.addFile(
        ArchiveFile('$name.json', payload.length, payload)..compress = false,
      );
      onProgress?.call(0.08 + ((index + 1) / _boxNames.length) * 0.42);
      await Future<void>.delayed(Duration.zero);
    }
    final encoded = ZipEncoder().encode(archive);
    if (encoded == null || encoded.isEmpty) {
      throw StateError('No fue posible generar el archivo ZIP del backup.');
    }

    final bytes = encoded is Uint8List ? encoded : Uint8List.fromList(encoded);
    final fileName = 'stellar_pos_backup_${_backupStamp()}';
    await FileSaver.instance.saveFile(
      name: fileName,
      bytes: bytes,
      fileExtension: 'zip',
      mimeType: MimeType.other,
    );
    onProgress?.call(1);
    return BackupResult(
      filePath: '$fileName.zip',
      fileCount: fileCount,
      sizeBytes: bytes.length,
    );
  }

  static Future<RestoreResult> restoreBackup({
    required BackupFileSelection backupFile,
    void Function(double progress, String status)? onProgress,
  }) async {
    final bytes = backupFile.bytes;
    if (bytes == null || bytes.isEmpty) {
      throw StateError('El backup seleccionado no contiene datos que puedan restaurarse en Web.');
    }
    final data = _decode(bytes);
    onProgress?.call(0.42, 'Backup validado. Creando un punto de recuperación...');
    final safety = await _createSafetyBackup();
    try {
      await _apply(data, onProgress);
      await LocalStorage.flush();
      await StorageSchema.initialize();
      onProgress?.call(1, 'Restauración completada.');
      return RestoreResult(
        backupFilePath: backupFile.name,
        fileCount: data.fileCount,
        safetyBackupSizeBytes: safety.length,
      );
    } catch (error) {
      onProgress?.call(0.5, 'Ocurrió un error. Recuperando los datos anteriores...');
      try {
        await _apply(_decode(safety), null);
        await LocalStorage.flush();
      } catch (rollbackError) {
        throw StateError('Falló la restauración ($error) y también la recuperación automática ($rollbackError). No cierres esta instalación; solicita asistencia antes de continuar.');
      }
      throw StateError('No se pudo completar la restauración. Los datos anteriores fueron recuperados automáticamente. Error: $error');
    }
  }

  static Future<Uint8List> _createSafetyBackup() async {
    await LocalStorage.flush();
    // Keep the recovery archive construction incremental too, avoiding a
    // second full map of encoded payloads while the ZIP is assembled.
    final archive = Archive();
    final manifestBytes = utf8.encode(jsonEncode(<String, dynamic>{
      'format': _format,
      'version': _formatVersion,
      'schemaVersion': StorageSchema.currentVersion,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'platform': 'web',
      'boxes': _boxNames,
      'compression': 'none',
    }));
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes)
        ..compress = false,
    );
    for (final name in _boxNames) {
      final box = await LocalStorage.openBox(name);
      final entries = <Map<String, dynamic>>[
        for (final key in box.keys)
          <String, dynamic>{
            'key': _jsonSafeValue(key),
            'value': _jsonSafeValue(box.get(key)),
          },
      ];
      final payload = utf8.encode(jsonEncode(<String, dynamic>{
        'box': name,
        'entries': entries,
      }));
      archive.addFile(
        ArchiveFile('$name.json', payload.length, payload)..compress = false,
      );
      await Future<void>.delayed(Duration.zero);
    }
    final encoded = ZipEncoder().encode(archive);
    if (encoded == null || encoded.isEmpty) {
      throw StateError('No fue posible crear el punto de recuperación.');
    }
    return encoded is Uint8List ? encoded : Uint8List.fromList(encoded);
  }

  static _BackupData _decode(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes, verify: false);
    final manifestFile = archive.firstWhere(
      (entry) => entry.name == 'manifest.json' && entry.isFile,
      orElse: () => throw StateError('El backup no contiene un manifest.json válido.'),
    );
    final manifest = jsonDecode(utf8.decode(manifestFile.content));
    if (manifest is! Map ||
        manifest['format'] != _format ||
        manifest['version'] != _formatVersion) {
      throw StateError('En Web solo se pueden restaurar backups universales compatibles de STELLAR POS.');
    }
    final rawBoxes = manifest['boxes'];
    final currentBoxSet = _boxNames.toSet();
    final legacyBoxSet = _boxNames
        .where((name) => name != StorageBoxes.productImages)
        .toSet();
    final incomingBoxSet = rawBoxes is List ? rawBoxes.toSet() : <dynamic>{};
    final rawBoxCount = rawBoxes is List ? rawBoxes.length : -1;
    final hasCurrentBoxes = rawBoxCount == currentBoxSet.length &&
        incomingBoxSet.containsAll(currentBoxSet);
    final hasLegacyBoxes = rawBoxCount == legacyBoxSet.length &&
        incomingBoxSet.containsAll(legacyBoxSet);
    if (rawBoxes is! List || (!hasCurrentBoxes && !hasLegacyBoxes)) {
      throw StateError('El backup no contiene el conjunto de cajas esperado.');
    }
    final schema = manifest['schemaVersion'];
    if (schema is! num || schema.toInt() > StorageSchema.currentVersion) {
      throw StateError('El backup fue creado con una versión de almacenamiento más nueva o no válida.');
    }

    final restored = <String, Map<dynamic, dynamic>>{};
    var count = 0;
    for (final name in _boxNames) {
      final matchingFiles = archive.where(
        (entry) => entry.name == '$name.json' && entry.isFile,
      );
      if (matchingFiles.isEmpty && name == StorageBoxes.productImages &&
          hasLegacyBoxes) {
        restored[name] = <dynamic, dynamic>{};
        continue;
      }
      final file = matchingFiles.isEmpty
          ? throw StateError('El backup está incompleto: falta la caja $name.')
          : matchingFiles.first;
      final payload = jsonDecode(utf8.decode(file.content));
      if (payload is! Map || payload['box'] != name || payload['entries'] is! List) {
        throw StateError('El backup contiene datos inválidos para la caja $name.');
      }
      final values = <dynamic, dynamic>{};
      for (final item in payload['entries'] as List) {
        if (item is! Map || !item.containsKey('key') || !item.containsKey('value')) {
          throw StateError('El backup contiene un registro inválido en la caja $name.');
        }
        values[item['key']] = item['value'];
      }
      restored[name] = values;
      count += values.length;
    }
    return _BackupData(restored, count);
  }

  static Future<void> _apply(
    _BackupData data,
    void Function(double progress, String status)? onProgress,
  ) async {
    const batchSize = 25;
    for (var index = 0; index < _boxNames.length; index++) {
      final name = _boxNames[index];
      final box = await LocalStorage.openBox(name);
      await box.clear().timeout(
        const Duration(seconds: 120),
        onTimeout: () => throw StateError('La limpieza de la caja $name tardó demasiado.'),
      );
      final entries = data.boxes[name]!.entries.toList(growable: false);
      for (var start = 0; start < entries.length; start += batchSize) {
        final end = (start + batchSize).clamp(0, entries.length).toInt();
        await box.putAll(<dynamic, dynamic>{
          for (final entry in entries.sublist(start, end)) entry.key: entry.value,
        }).timeout(
          const Duration(seconds: 120),
          onTimeout: () => throw StateError('La escritura de la caja $name tardó demasiado.'),
        );
        final fraction = entries.isEmpty ? 1.0 : end / entries.length;
        onProgress?.call(
          ((index + fraction) / _boxNames.length) * 0.95,
          'Restaurando $name: $end de ${entries.length} registros...',
        );
        await Future<void>.delayed(Duration.zero);
      }
      if (entries.isEmpty) {
        onProgress?.call((index + 1) / _boxNames.length * 0.95, 'Restaurando $name...');
      }
    }
  }

  static dynamic _jsonSafeValue(dynamic value) {
    if (value == null || value is String || value is bool || value is num) return value;
    if (value is DateTime) return value.toUtc().toIso8601String();
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries) entry.key.toString(): _jsonSafeValue(entry.value),
      };
    }
    if (value is Iterable) return value.map(_jsonSafeValue).toList(growable: false);
    throw StateError('Tipo de dato no compatible con el formato universal de backup: ${value.runtimeType}.');
  }

  static String _backupStamp() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }
}

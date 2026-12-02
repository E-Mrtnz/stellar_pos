import 'dart:convert';
import 'dart:io';

/// Writes a universal-backup box as JSON without building a complete JSON
/// string or a second in-memory copy of each record.
///
/// Values are emitted recursively to the file sink. The sink is flushed
/// periodically so large boxes do not accumulate an unbounded write buffer.
class BackupJsonStreamWriter {
  const BackupJsonStreamWriter._();

  static Future<int> writeBox({
    required IOSink sink,
    required String boxName,
    required Iterable<dynamic> keys,
    required dynamic Function(dynamic key) readValue,
    int flushEvery = 64,
  }) async {
    if (flushEvery <= 0) {
      throw ArgumentError.value(flushEvery, 'flushEvery', 'Must be positive.');
    }

    sink.write('{"box":${jsonEncode(boxName)},"entries":[');
    var count = 0;
    for (final key in keys) {
      if (count > 0) sink.write(',');
      sink.write('{"key":');
      _writeValue(sink, key);
      sink.write(',"value":');
      _writeValue(sink, readValue(key));
      sink.write('}');
      count++;

      if (count % flushEvery == 0) {
        await sink.flush();
        await Future<void>.delayed(Duration.zero);
      }
    }
    sink.write(']}');
    await sink.flush();
    return count;
  }

  static void _writeValue(IOSink sink, dynamic value) {
    if (value == null || value is String || value is bool || value is num) {
      sink.write(jsonEncode(value));
      return;
    }
    if (value is DateTime) {
      sink.write(jsonEncode(value.toUtc().toIso8601String()));
      return;
    }
    if (value is Map) {
      sink.write('{');
      var first = true;
      for (final entry in value.entries) {
        if (!first) sink.write(',');
        first = false;
        sink.write(jsonEncode(entry.key.toString()));
        sink.write(':');
        _writeValue(sink, entry.value);
      }
      sink.write('}');
      return;
    }
    if (value is Iterable) {
      sink.write('[');
      var first = true;
      for (final item in value) {
        if (!first) sink.write(',');
        first = false;
        _writeValue(sink, item);
      }
      sink.write(']');
      return;
    }

    throw StateError(
      'Tipo de dato no compatible con el formato universal de backup: ${value.runtimeType}.',
    );
  }
}

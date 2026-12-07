import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('STELLAR POS Web app shell', () {
    test('install manifest exposes a landscape-capable standalone app', () async {
      final manifest = jsonDecode(
        await File('web/manifest.json').readAsString(),
      ) as Map<String, dynamic>;

      expect(manifest['name'], 'STELLAR POS');
      expect(manifest['lang'], 'es-SV');
      expect(manifest['start_url'], './');
      expect(manifest['scope'], './');
      expect(manifest['display'], 'standalone');
      expect(manifest['orientation'], 'any');
      expect(manifest['prefer_related_applications'], isFalse);

      final icons = manifest['icons'] as List<dynamic>;
      expect(
        icons.map((icon) => (icon as Map<String, dynamic>)['sizes']),
        containsAll(<String>['192x192', '512x512']),
      );
    });

    test('index registers the custom worker only in secure contexts', () async {
      final html = await File('web/index.html').readAsString();

      expect(html, contains('navigator.serviceWorker.register'));
      expect(html, contains('stellar_pos_sw.js'));
      expect(html, contains('window.isSecureContext'));
      expect(html, contains('flutter_bootstrap.js'));
    });

    test('service worker caches app resources but excludes remote APIs', () async {
      final worker = await File('web/stellar_pos_sw.js').readAsString();

      expect(worker, contains('CACHE_PREFIX'));
      expect(worker, contains('self.addEventListener(\'install\''));
      expect(worker, contains('self.addEventListener(\'activate\''));
      expect(worker, contains('self.addEventListener(\'fetch\''));
      expect(worker, contains('request.mode === \'navigate\''));
      expect(worker, contains("path.endsWith('/')"));
      expect(worker, contains('cache: \'no-store\''));
      expect(worker, contains('flutter.js'));
      expect(worker, contains('identitytoolkit'));
      expect(worker, contains('googleapis'));
      expect(worker, contains('url.origin !== self.location.origin'));
    });
  });
}

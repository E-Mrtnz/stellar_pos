import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/models/client.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';
import 'package:stellar_pos/core/providers/catalog_provider.dart';

void main() {
  test('external brand registrations are isolated per catalog instance', () {
    final first = CatalogProvider();
    final second = CatalogProvider();

    first.registerBrand('Marca exclusiva');

    expect(first.brands, contains('Marca exclusiva'));
    expect(second.brands, isNot(contains('Marca exclusiva')));
  });

  test('adding a brand to one catalog does not mutate another catalog', () {
    final first = CatalogProvider();
    final second = CatalogProvider();

    expect(first.addBrand('Marca A'), isTrue);
    expect(first.brands, contains('Marca A'));
    expect(second.brands, isNot(contains('Marca A')));
  });
}

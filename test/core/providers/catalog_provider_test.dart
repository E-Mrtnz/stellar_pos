import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/domain/repositories/repository.dart';
import 'package:stellar_pos/core/models/client.dart';
import 'package:stellar_pos/core/models/sync_metadata.dart';
import 'package:stellar_pos/core/providers/catalog_provider.dart';

void main() {
  test('external brand registrations are isolated per catalog instance', () {
    final first = CatalogProvider();
    final second = CatalogProvider();
    var notifications = 0;
    first.addListener(() => notifications++);

    first.registerBrand('Marca exclusiva');

    expect(notifications, 1);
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

  test('client update preserves stored creation metadata and increments version',
      () async {
    final createdAt = DateTime.utc(2025, 1, 2);
    final updatedAt = DateTime.utc(2025, 1, 3);
    final stored = Client(
      id: 'client-1',
      name: 'Cliente anterior',
      phone: '111',
      metadata: SyncMetadata(
        createdAt: createdAt,
        updatedAt: updatedAt,
        version: 4,
        storeId: 'store-a',
      ),
    );
    final repository = _FakeClientRepository([stored]);
    final provider = CatalogProvider(clientRepository: repository);

    await provider.loadClients();

    expect(
      provider.updateClient(
        Client(
          id: 'client-1',
          name: 'Cliente actualizado',
          phone: '222',
          metadata: SyncMetadata.initial(storeId: 'store-b'),
        ),
      ),
      isTrue,
    );
    await Future<void>.delayed(Duration.zero);

    final updated = repository.saved.single;
    expect(updated.name, 'Cliente actualizado');
    expect(updated.phone, '222');
    expect(updated.metadata.createdAt, createdAt);
    expect(updated.metadata.version, 5);
    expect(updated.metadata.storeId, 'store-a');
  });
}

class _FakeClientRepository implements Repository<Client> {
  _FakeClientRepository(this._clients);

  final List<Client> _clients;
  final List<Client> saved = [];

  @override
  Future<List<Client>> getAll() async => List<Client>.from(_clients);

  @override
  Future<Client?> getById(String id) async {
    for (final client in _clients) {
      if (client.id == id) return client;
    }
    return null;
  }

  @override
  Future<void> save(Client entity) async {
    saved.add(entity);
  }

  @override
  Future<void> delete(String id) async {}
}

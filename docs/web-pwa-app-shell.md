# STELLAR POS — Web app shell and offline cache

## Scope

This change prepares the Flutter Web app shell for installation and offline reopening. It does not change Hive boxes, business records, Firebase rules, Cloud Functions, or synchronization activation.

Business data remains in Hive CE. In supported browsers, Hive CE uses browser persistence (IndexedDB). Cache Storage is used only for same-origin application resources; it is not a replacement for the business database.

## Flutter 3.35 compatibility

The repository's validation toolchain is Flutter 3.35.0. This implementation intentionally does not use `--web-content-hash`: the current Flutter documentation describes that option as available in Flutter 3.50 and later. The app therefore uses a custom Service Worker with network-first revalidation and cached fallback rather than relying on generated content-hash manifests.

When the project upgrades to a Flutter version that supports content hashing, the cache strategy and build pipeline should be reviewed together before enabling it.

## Runtime behavior

- `web/manifest.json` describes STELLAR POS as an installable standalone application and allows portrait or landscape orientation.
- `web/index.html` registers `stellar_pos_sw.js` only in secure contexts (HTTPS or localhost). Registration failure does not block Flutter startup or local storage.
- The Service Worker pre-caches the application shell and icons during installation.
- Same-origin application resources use network-first behavior. A fresh response replaces the cached response; if the network is unavailable, the previous cached response is used.
- Navigation requests fall back to the cached `index.html`, allowing the app shell to reopen after a successful online visit.
- Firebase, Google APIs, authentication endpoints, non-GET requests, and cross-origin requests are not intercepted or cached.
- Old STELLAR POS app-shell cache versions are removed during activation. A new worker waits for existing controlled tabs to close before taking over, avoiding a mixed-version app session.

## Important limitations

- The first installation requires a successful online load so the app shell can be cached.
- Offline reopening does not imply that Firebase synchronization, authentication refresh, or remote data access works offline.
- The Service Worker does not cache user-specific business records. Those remain in Hive/IndexedDB and must be protected with backups.
- Camera access requires a secure browser context and user permission.
- Printing, cash-drawer control, and electronic-scale integrations remain subject to browser and device API support.
- Actual offline behavior must still be exercised in Safari/iPadOS and Chrome with representative data before production release.

## Hosting requirements before production

The repository currently has no Firebase Hosting target configured. Do not deploy this app until a hosting provider and deployment path are selected and reviewed.

For the selected host:
- Serve the app over HTTPS.
- Revalidate `index.html`, `flutter_bootstrap.js`, `manifest.json`, and `stellar_pos_sw.js` on each deployment (for example, `Cache-Control: no-cache` or `max-age=0, must-revalidate`).
- Do not give the Service Worker script a long-lived immutable cache policy; browsers must be able to discover updates.
- Preserve correct MIME types for JavaScript, JSON, icons, and Flutter assets.
- Configure SPA navigation fallback to `index.html` without rewriting missing static assets or API endpoints to HTML.

## Automated checks

`test/web_pwa_app_shell_test.dart` verifies the install manifest, secure-context registration, and the key cache/isolation rules in the Service Worker source. CI must also build the Flutter Web release artifact.

These automated checks do not replace browser-level validation of installation, offline reload, worker updates, IndexedDB persistence, or Safari/iPadOS behavior. CI also runs `tool/web_tests/hive_indexeddb_persistence_test.dart` in Chrome to verify that Hive CE records survive closing and reopening the Hive database within the same browser context. This is a browser-backed IndexedDB check, but it is not a substitute for a full page reload, browser restart, installed-PWA, storage-eviction, or Safari/iPadOS test.


## Persistencia y copias de seguridad Web

Hive CE usa IndexedDB como backend en Web. Los datos comerciales siguen almacenándose en Hive; Cache Storage se limita a los recursos de la aplicación y no es un sustituto de la base de datos.

La ruta de directorio local de `LocalStorage.databaseDirectoryPath()` es una API nativa y ahora falla explícitamente en Web, donde no existe una ruta de archivos equivalente. No se debe utilizar para localizar los datos de IndexedDB.

La generación de backups Web construye el archivo ZIP caja por caja y añade cada payload directamente al archivo, evitando mantener simultáneamente un mapa completo de todos los payloads JSON y la copia del archivo ZIP. La restauración aún requiere memoria para el ZIP seleccionado, el archivo descomprimido, los datos validados y el punto de recuperación. Por ello, esta mejora reduce duplicación temporal, pero **no elimina el límite de memoria del navegador**. Los backups grandes deben validarse con datos representativos en Safari/iPadOS y Chrome antes de considerarlos aptos para producción.

### Matriz manual pendiente en navegadores reales

- Abrir la aplicación online, crear registros sintéticos y confirmar que sobreviven a una recarga.
- Cerrar completamente el navegador o la PWA instalada, volver a abrirla y comprobar que los registros siguen presentes.
- Repetir con Safari en iPadOS y Chrome en escritorio/Android.
- Desconectar la red después de la primera carga satisfactoria y comprobar que la interfaz y los datos locales siguen disponibles.
- Volver a conectar la red y confirmar que la app no duplica ni elimina datos locales.
- Crear un backup, comprobar que el ZIP se puede abrir y restaurarlo en una instalación de prueba.
- Repetir con un volumen de datos similar al de una tienda real y observar memoria, duración y estabilidad.

Estas comprobaciones requieren ejecutar la app servida por HTTPS en dispositivos/navegadores reales; el build de CI no puede sustituirlas.

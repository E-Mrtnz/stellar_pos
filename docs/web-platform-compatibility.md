# Web platform compatibility baseline

This document records the platform boundaries used while preparing STELLAR POS for Flutter Web/PWA. It does not activate cloud synchronization or change the local storage schema.

## Active validation targets
- Flutter Web/PWA in supported desktop and mobile browsers.
- Flutter macOS desktop.
- Android and iOS project files remain preserved; iOS is outside active validation for now.

## Local data
- Hive CE remains the operational local database.
- On Web, Hive CE uses browser storage (IndexedDB); on native platforms it retains its platform storage.
- Firebase is optional during startup and is not a prerequisite for local sales or inventory.
- Do not rename existing boxes, alter their key/value contracts, or increment the storage schema as part of Web compatibility work without a separately reviewed migration plan.
- Browser storage can be cleared or evicted by the browser/user. A successful local write is not a substitute for an exported backup.

## Browser backup path
- Web backup export uses the universal JSON-in-ZIP format and downloads the generated archive through the browser.
- Web restore accepts universal backups only; legacy native .hive file restoration is not supported in a browser.
- Restore validates the archive and schema before replacing data, creates an in-memory safety backup, applies bounded batches, and attempts rollback on failure.
- The Web implementation uses the same eleven business-data boxes, backup format version, schema version, and JSON-safe value conversion as the native universal backup path. The internal storage metadata box is deliberately not part of the exported business-data set.
- Large backups necessarily consume browser memory during ZIP encoding/decoding. Large-store stress testing remains required before production use.

## Peripheral boundaries
| Capability | Web baseline |
|---|---|
| Camera barcode scanning | Browser camera permission over HTTPS; validate Safari/iPadOS and Chrome devices |
| Bluetooth thermal printing | Not supported by the current native Bluetooth plugin path |
| ESC/POS cash-drawer pulse | Not supported through the current Web printer path |
| USB/Bluetooth keyboard-wedge scanner | Expected to behave as keyboard input; validate real devices |
| Electronic scales | No generic support declared; protocol and browser API compatibility must be assessed per device |
| File import/export | Browser file picker/download flow; validate supported formats and large files |

## Synchronization safety
The existing cloud synchronization components are not a complete commercial-data synchronization pipeline. Do not enable automatic sales synchronization, deploy new production rules/functions, or treat synthetic receiver tests as proof of end-to-end sync. Authorization, atomic local mutation/outbox persistence, idempotency, conflict policy, and browser reconnection tests remain release gates.

## Automated validation
The GitHub Actions run for commit `85734c620e16613771c5b857d336a9fabc497261` completed successfully:
- Flutter Web release build.
- `flutter analyze`.
- `flutter test`.
- Firestore rules emulator tests.
- Synthetic receiver emulator tests.

This verifies compilation and the automated suites on the CI runner; it does not establish real-browser behavior or macOS runtime compatibility.

## Validation still required
- Real browser checks for IndexedDB persistence across reload/restart, offline startup, quota failures, Safari/iPadOS, Chrome, camera permissions, file import/export, and backup/restore with representative data volumes.
- Large-store backup/restore stress testing and failure/rollback testing in an actual browser.
- macOS regression validation.
- PWA service-worker/offline asset behavior and update lifecycle before declaring offline app-shell support complete.

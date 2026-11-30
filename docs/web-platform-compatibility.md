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

## Validation still required
- Flutter Web release build in CI.
- flutter analyze and flutter test.
- macOS regression validation.
- Real browser checks for IndexedDB persistence across reload/restart, offline startup, quota failures, Safari/iPadOS, Chrome, camera permissions, file import/export, and backup/restore with representative data volumes.
- PWA service-worker/offline asset behavior and update lifecycle before declaring offline app-shell support complete.

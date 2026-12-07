# Store-scoped local persistence

## Current state

The existing repositories still use the stable, global Hive boxes declared in
`StorageBoxes`. Existing records may have no `metadata.storeId`, so their
ownership cannot safely be inferred from the current schema. A cloud store
selection preference is not proof of ownership or membership.

## Store namespace primitive

`StoreScopedStorageBoxes.forStore` generates deterministic, versioned names
for approved business collections:

`store_v1_<storeId>__<legacyBoxName>`

The helper validates the store identifier and uses an allow-list of known
business boxes. It intentionally excludes global storage metadata, sync
outbox/journal, cursor and receipt boxes, which have their own identity and
partitioning rules.

This helper is not wired into production repositories yet. Merely adding it
does not migrate data, select an active store, authorize membership, or enable
sync. Legacy boxes remain unchanged and continue to be used by the current app.

## Required migration decision

Before switching any repository to a store-scoped box, the application must
determine ownership of legacy records. Records without a trustworthy store
identity must remain available in the legacy namespace until the user or a
validated single-store bootstrap flow explicitly assigns them. Never copy all
legacy data into whichever cloud store happens to be selected.

The migration must be resumable and idempotent, preserve stable record IDs,
verify destination counts/content before recording completion, and retain the
legacy source until a separately tested cleanup phase. Financial records,
sales, inventory, debts and electronic balances require coordinated ownership
because they reference one another.

## Synchronization integration order

1. Resolve authenticated user and verify active membership for the selected
   store through the existing session gate.
2. Resolve the store's local data namespace and reject missing/ambiguous
   ownership rather than falling back to a global box.
3. Route every local business mutation through a durable journal intent, apply
   the local write idempotently, then enqueue the event.
4. Keep the server receiver idempotent and validate the same store identity.
5. Apply remote events only to the matching store namespace; advance cursors
   only after durable application.
6. Enable an opt-in scheduler only after repository-level integration tests
   cover restart, retry, duplicate delivery, store switching and offline work.

## Safety constraints

- Do not enable the current generic repositories for multi-store use by merely
  changing their box names.
- Do not activate automatic sync while local mutations bypass the journal.
- Do not open direct commercial Firestore writes in client security rules.
- Do not deploy rules or Cloud Functions as part of local persistence work.
- Backup ZIP/restore Web work remains out of scope until the final phase.

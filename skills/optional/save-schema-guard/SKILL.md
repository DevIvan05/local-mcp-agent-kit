---
name: save-schema-guard
description: Engineering standards for game and app save/load systems, atomic file persistence, integrity checks, versioned schemas, and backward-compatible save migrations in C# (.NET/Godot) and JavaScript. Use whenever designing, modifying, refactoring, or debugging save files, serialization models, SchemaVersion upgrades, autosave/quicksave slots, or legacy save compatibility.
---
# save-schema-guard

Protects user progress and prevents save-breaking regressions by enforcing atomic disk writes, explicit schema versioning, idempotent chained migrations, and mandatory legacy-save fixture tests.

## When to Use

- Adding, renaming, or removing fields in any serialized save state (C# JSON/binary or JS localStorage/JSON saves).
- Implementing autosave, quicksave, manual slots, or settings persistence.
- Upgrading `SchemaVersion` (e.g., `v1 -> v2 -> v3`) or writing migration logic for existing user saves.
- Debugging corrupted save files, partial writes, null-reference exceptions on load, or migration drift.

## Steps

### 1. Enforce Explicit Schema Versioning and Safe Defaults

- Every persisted save file must carry a top-level integer `schemaVersion` (or `SchemaVersion`) field.
- Assign safe, deterministic default values to all newly added fields so partial or older payloads deserialize cleanly without `NullReferenceException` or `NaN` propagation.
- Keep serialization DTOs cleanly decoupled from live engine/UI nodes so save/load logic stays unit-testable headless.

### 2. Use Atomic Writes and Corruption Protection

- Never overwrite an existing save file directly in place. Always follow the atomic write sequence:
  1. Serialize to `<target>.tmp` using strict UTF-8 (`encoding='utf-8'` / `UTF8Encoding(false)`).
  2. Flush to disk before closing.
  3. Optionally compute and store/verify an integrity checksum (such as `SHA-256`) alongside or inside the envelope.
  4. Rotate the previous valid file to `<target>.bak` (if present) and atomically replace `<target>` with `<target>.tmp`.
- On load, validate schema version and integrity before mutating live state; if primary load fails, fall back cleanly to `.bak` or return a structured error without crashing or wiping the slot.

### 3. Implement Chained Idempotent Migrations

- Write migrations as small, single-step pure functions (`MigrateV1ToV2`, `MigrateV2ToV3`, ..., `MigrateVNToVNPlus1`) executed sequentially in a loop until reaching `CurrentSchemaVersion`.
- Never skip intermediate steps or mutate files in place before the full migration chain succeeds.
- Preserve unknown or forward fields carefully where appropriate, and reject saves with `schemaVersion > CurrentSchemaVersion` with a clear user-facing message instead of silently truncating data.

### 4. Require Legacy Fixture Round-Trip Tests

- Whenever the save schema changes, freeze a representative legacy save fixture for the previous version in the test suite.
- Verify automated round-trip tests pass for every supported historical version: `Load(legacyFixture) -> Migrate -> ValidateInvariants -> Save -> Reload` must produce `0` errors, preserve key progression/economy/world state, and match expected migrated defaults.

## Gotchas

- **Direct overwrite corruption:** Writing directly to `slot_1.json` destroys the save if the app crashes mid-write; always write `.tmp` then atomically replace.
- **One-shot giant migrators:** Writing direct `v1 -> v4` shortcuts duplicates logic and diverges from `v2 -> v4` and `v3 -> v4`; always chain single-step `vN -> vN+1` migrators.
- **Silent float/enum drift:** Renaming enum members serialized as strings breaks old saves immediately; map old string values explicitly inside the migration step.

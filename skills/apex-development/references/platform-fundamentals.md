# Salesforce Platform Fundamentals

The design references assume you already know these platform mechanics. This file makes them explicit. They are correctness/security/performance constraints — the **Non-negotiable platform rules** in `SKILL.md` are the must-enforce subset.

## Governor limits & bulkification

- **No SOQL or DML inside loops.** Query/collect first, operate on collections.
- **Every entry point accepts and processes collections.** Single-record overloads delegate to the bulk method. Triggers and batches fire in bulk (up to 200 per chunk).
- `Map<Id, SObject>` for ID-keyed lookups; `Map<Id, List<SObject>>` to group children by parent (built in one loop). `Set<Id>` for dedup/membership (`Set.contains` over `List.contains`).
- Relationship subqueries to fetch parent + children in one SOQL. `AggregateResult` + `GROUP BY` for rollups instead of counting in Apex.
- In bulk/batch flows prefer partial-success DML (`Database.update(records, false)`) and process `SaveResult`. Only DML records that actually changed (compare against `Trigger.oldMap`).
- Monitor with `Limits.getQueries()`, `Limits.getDmlStatements()`, `Limits.getCpuTime()` in complex transactions — and compare against `Limits.getLimit*()`, never hardcoded numbers.

## SOQL

- No `SELECT *` — list exact fields needed. Selective `WHERE` on indexed fields (`Id`, `Name`, `OwnerId`, lookups/master-detail, `ExternalId`, custom indexes). `LIMIT` to bound results, `ORDER BY` for determinism.
- For Custom Metadata Types (`__mdt`), use the built-in methods (`Type__mdt.getAll().values()`, `getInstance(name)`) — not SOQL.
- Move queries out of inline use into interceptable methods or a SOQL wrapper to keep them mockable (see `testing-and-mocking.md`).

## Security

- **Explicit sharing keyword on every class.** Default `with sharing`. Document any `without sharing`/`inherited sharing`; gate `without sharing` behind a Custom Permission and isolate it in a dedicated helper called from a `with sharing` entry point.
- **Enforce CRUD/FLS:** `WITH USER_MODE` in SOQL, `AccessLevel.USER_MODE` for `Database` DML, on user-driven paths.
- Bind all variables in dynamic SOQL; allowlist any dynamic field/operator names (or validate via `Schema.describe`).
- Named Credentials for all external credentials/keys — never hardcode secrets or record IDs.
- `AuraHandledException` for `@AuraEnabled` user-facing errors (no internal details). Never put PII in debug logs, error messages, or API responses; consider Platform Encryption for sensitive data at rest.

## Error handling

- Catch specific exceptions before generic `Exception`; include context. Wrap only code that can actually throw (DML, callouts, JSON, casts) — don't defensively wrap simple assignments/arithmetic.
- Preserve cause chains: `new DomainException('message', cause)` — don't flatten the stack trace into concatenated strings.
- Provide a custom exception per service domain where meaningful. Never swallow (catch + nothing). (Context-aware handling for trigger stacks: see `triggers-and-boundaries.md`.)

## Resilience & idempotency (Well-Architected)

Salesforce executes many things more than once: async retries, platform-event/CDC re-delivery, batch re-runs, and user double-submits. Design for it.

- **Make replayable operations idempotent.** Running the same logic twice must not create duplicates or double-apply effects. Guard with a state check or an idempotency key; prefer `upsert` on an External ID over a blind `insert`.
- **Design for partial failure.** Use partial-success DML (`Database.update(records, false)`) and process each `SaveResult`; isolate genuinely independent failures so one bad record/subprocess doesn't roll back unrelated work (see `triggers-and-boundaries.md`).
- **Degrade gracefully on external dependencies.** Set callout timeouts, handle non-2xx responses, and never let a third party's outage corrupt local data. Don't `try/catch` governor-limit exceptions — budget limits instead.
- **Re-query and re-validate in async** — there is no execution-time SLA; trigger-time state may be stale by the time the job runs.

## Async — decision matrix

| Scenario | Default | Notes |
| --- | --- | --- |
| Standard async work | **Queueable** | Job ID, chaining, non-primitive args, configurable delay (`AsyncOptions`, ≤10 min), dedup signatures |
| Very large datasets | **Batch Apex** | Chunked; max 5 concurrent; `QueryLocator` for large scopes |
| Modern batch alternative | **CursorStep** (`Database.Cursor`) | 2000-record chunks, higher throughput, no 5-job limit |
| Recurring schedule | **Scheduled Flow** (preferred) or **Schedulable** | Schedulable has a 100-job limit; use for chaining to Batch or complex Apex |
| Post-job cleanup | **Finalizer** (`System.Finalizer`) | Runs regardless of Queueable success/failure |
| Long-running callouts | **Continuation** | ≤3 per transaction, 3 parallel |
| Delays > 10 min | `System.scheduleBatch()` | Schedule a Batch at a future time |
| Legacy fire-and-forget | `@future` | **Do not use in new code** — can't chain, can't take sObjects, can't be called from Batch. Replace with Queueable + Finalizer. |

## Caching & constants

- Platform Cache (`Cache.Org`/`Cache.Session`) for hot, rarely-changed data — set a TTL and always handle a cache miss (eviction can happen anytime).
- `private static Map` fields as transaction-scoped caches to avoid duplicate queries within one execution; lazy-init on first access.
- Enums over string constants (`UPPER_SNAKE_CASE`). Extract repeated literals into `private static final` constants. `Label.` for user-facing strings. Custom Metadata for configurable values (thresholds, mappings, flags). Never emit HTML-escaped entities (`&#39;`) in Apex string literals — use `'`.

## Common platform gotchas

High-frequency traps that pass review by eye but fail at runtime:

- **`OwnerId` may be a Queue.** `Lead`/`Case` owners can be Queues, but `Task`/`Event` `OwnerId` rejects a Queue Id and the insert throws. Guard (skip or route to a user) before assigning an owner copied from another record.
- **Mixed DML.** Setup objects (`User`, `Group`, `PermissionSet`…) and non-setup objects can't be DML'd in the same transaction (`MIXED_DML_OPERATION`); isolate via async or `System.runAs` in tests.
- **Set fields on the triggering record in a `before` context** — no extra DML needed. Doing it in `after` requires another update (and risks recursion).
- **`LimitException` can't be caught/handled** — budget limits; never rely on `try/catch` around governor limits.
- **`SObjectException` on unqueried fields.** Reading a field not in the `SELECT` throws at access time — query exactly the fields you read.
- **Null vs empty from the platform:** `Map.get(missingKey)` returns `null`; SOQL returns an empty list (never `null`) when no rows match.

## Metadata files

Every class/trigger needs its `*-meta.xml`. Default API version `66.0` (or higher) unless the project specifies otherwise:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<ApexClass xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>66.0</apiVersion>
    <status>Active</status>
</ApexClass>
```

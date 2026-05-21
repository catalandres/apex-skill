# Class-Type Playbook

Per-type defaults for shaping a specific Apex artifact. These are platform conventions; apply the design principles (deep modules, single abstraction level, DI at boundaries, AWAF folder placement) on top. Choose the **smallest correct** type — don't add layers a requirement doesn't justify.

## Should this be Apex at all? (automation choice)

Decide this *before* picking a class type. The Salesforce Well-Architected guidance: prefer the lowest-code tool that **fully** meets the requirement, and reserve Apex for what declarative automation genuinely can't do well. Code is the most powerful and the most expensive-to-maintain option.

**Reach for Apex when:** complex logic, loops, or explicit transaction/rollback control; large-scale bulk processing; callouts needing real orchestration, retries, or complex parsing; logic Flow handles poorly (recursion, intricate rollups, heavy data transformation); performance-critical paths; or reusable `@InvocableMethod` logic you want to expose *to* Flow.

**Prefer Flow / declarative when:** simple field updates and record-triggered automation of moderate complexity, screen flows, approvals, and simple integrations — so an admin can maintain it.

**Anti-patterns:** rebuilding declarative capability in Apex "because I'm a developer"; running overlapping Flow *and* Apex automation on the same object/event (unpredictable order, hard to debug); more than one record-triggered automation strategy per object. Pick one tool per concern, document the choice, and consider who will maintain it. (This complements AWAF; it never overrides AWAF's code-design rules once Apex is the right call.)

## Naming patterns

| Type | Pattern | Example |
| --- | --- | --- |
| Service | `{SObject}Service` | `AccountService` |
| Selector | `{SObject}Selector` | `AccountSelector` |
| Domain (state-based, AWAF) | `{State}{Plural}` | `ClosedOpportunities` |
| Batch | `{Descriptive}Batch` | `AccountDeduplicationBatch` |
| Queueable | `{Descriptive}Queueable` | `ExternalSyncQueueable` |
| Schedulable | `{Descriptive}Schedulable` | `DailyCleanupSchedulable` |
| DTO / Wrapper | `{Descriptive}DTO` / `Wrapper` | `MergeRequestDTO` |
| Utility | `{Descriptive}Util` | `StringUtil` |
| Interface | `I{Descriptive}` | `INotificationService` |
| Abstract | `Abstract{Descriptive}` | `AbstractIntegrationService` |
| Exception | `{Descriptive}Exception` | `AccountServiceException` |
| REST Resource | `{SObject}RestResource` | `AccountRestResource` |
| Trigger | `{SObject}Trigger` | `AccountTrigger` |
| Trigger Action (TAF) | `TA_{SObject}_{Action}` | `TA_Account_SetDefaults` |

## Per-type guidance

**Service** — `with sharing`; stateless (no mutable instance state). Coordinates flow; delegates queries to selectors/SOQL wrapper and SObject behavior to domain classes. No inline SOQL/DML/HTTP. Wrap business errors in a domain exception. *AWAF note:* don't let it become a god class — prefer feature-scoped logic and state-based domain classes.

**Selector** — `inherited sharing`; returns `List<SObject>`/`Map<Id,SObject>`; shared base field list; `WITH USER_MODE`. *AWAF note:* a per-object selector tends to become a shallow module of hyper-specific methods — prefer a **SOQL wrapper** (deeper, cheaper to mock). Keep selectors only if the project already standardizes on them.

**Domain (AWAF state-based)** — `with sharing`; constructor filters to a meaningful state; encapsulates that state's rules, field defaults, derivations, validations. Operates on in-memory lists; no SOQL/DML. Prefer this over a single god domain class per object.

**Batch** — `with sharing`; `Database.Batchable<SObject>` (add `Database.Stateful` to track across chunks). `start()` = query, `execute()` = logic, `finish()` = logging/notify/chain. `QueryLocator` for large data; handle partial failures via `SaveResult`; filter params via constructor.

**Queueable** — `with sharing`; `Queueable` (+ `Database.AllowsCallouts` for HTTP). Data via constructor; chain-depth guard against infinite chains; optional `Finalizer` for recovery; `AsyncOptions` for delay/dedup. Preferred over `@future`.

**Schedulable** — `with sharing`; `execute()` delegates to a Queueable or Batch; provide CRON constants and a `scheduleDaily()` helper. (Prefer a Scheduled Flow when no complex Apex is needed.)

**DTO / Wrapper** — no sharing keyword (pure data); simple public properties; no-arg + parameterized constructors; `Comparable` when ordered; `@JsonAccess` on serialized inner DTOs.

**Utility** — no sharing keyword; all `public static`; `private` constructor; pure, side-effect-free; no SOQL/DML. Guard against becoming a junk-drawer (low cohesion).

**Interface** — small, focused contract (often one method); ApexDoc only if it's a shared/published library.

**Abstract** — `with sharing`; shared behavior via `protected virtual`/`protected abstract` extension points (Template Method). Use only with genuine shared-code + forced-contract needs.

**Custom Exception** — no sharing keyword; `extends Exception`; support `()`, `('msg')`, `(cause)`, `('msg', cause)` to preserve cause chains. One per service domain where meaningful.

**Trigger** — one trigger per object; **no logic** — delegate to a handler/TAF action. Include all relevant DML contexts. With TAF: `new MetadataTriggerHandler().run();`. *AWAF note:* the handler only routes; bulk logic lives in core classes independent of `Trigger.new`. Decide atomicity explicitly (`triggers-and-boundaries.md`).

**Trigger Action (TAF)** — one class per concern per context; implement `TriggerAction.{Context}`; register via `Trigger_Action__mdt` (inactive until registered). Prefer field-value comparison over static booleans for recursion control.

**Invocable (`@InvocableMethod`)** — `with sharing`; inner `Request`/`Response` with `@InvocableVariable`. Method must be `public static`, accept `List<Request>`, return `List<Response>`; bulkify. `label` is required (Flow Builder name); `callout=true` when it makes HTTP callouts. `@InvocableVariable` supports primitives, `Id`, `SObject`, `List<T>` only (no `Map`/`Set`/`Blob`). Return errors in the Response (`isSuccess`, `errorMessage`, `errorType`); throw only for unrecoverable failures (triggers the Flow Fault path).

**REST Resource (`@RestResource`)** — `global with sharing`; class and methods both `global`. Versioned URL (`urlMapping='/resource/v1/*'`). Correct HTTP status per branch (200/201/400/404/422/500) — never default everything to 500. Validate inputs (Id format via `Pattern.matches('[a-zA-Z0-9]{15,18}', v)`), bind all user input, `LIMIT`/`ORDER BY`/pagination. Thin controller delegating to a service; standardized response wrapper.

**`@AuraEnabled` controller** — `with sharing`; `WITH USER_MODE` in SOQL; `cacheable=true` only for read-only queries; catch and rethrow as `AuraHandledException` with a user-friendly message.

## Deliverables per artifact

- Class: `{Name}.cls` + `{Name}.cls-meta.xml` + `{Name}Test.cls` + `{Name}Test.cls-meta.xml`.
- Trigger: `{Name}.trigger` + `{Name}.trigger-meta.xml`.
- Default API version `66.0`+ unless the project specifies otherwise.

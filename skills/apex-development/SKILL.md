---
name: apex-development
description: Author, refactor, and review Salesforce Apex to a professional software-design standard. Use whenever creating, changing, or reviewing Apex (.cls, .trigger, .apex), Apex tests, triggers, SOQL/DML, async jobs (Queueable/Batch/Schedulable), @AuraEnabled controllers or @RestResource endpoints, or when orchestrating a review of Apex written by a human or another agent. Applies the Apex Well-Architected Framework (awaf.dev) — screaming architecture, naming, modularity, coupling/cohesion, OOP, SOLID/DRY/YAGNI, dependency injection, trigger boundaries, and fast tests with database mocking — plus Salesforce platform fundamentals (governor limits, bulkification, sharing/CRUD/FLS security, test data factories). Not for LWC/Jest tests, Visualforce markup, or non-Apex metadata.
license: Proprietary
metadata:
  author: catalandres
  version: "1.0"
  sources: "Apex Well-Architected Framework (awaf.dev); forcedotcom/sf-skills; Salesforce Well-Architected"
---

# Apex Development

Write and review Apex the way a professional software engineer would: optimize every decision to **reduce complexity**, not to satisfy a rule. This skill has two modes — **Author** (write/refactor) and **Review** (orchestrate a critique of code a human or agent produced). Most rules apply to both.

## Source precedence (read this first)

This skill fuses two bodies of knowledge. When they conflict, resolve in this order:

1. **The Apex Well-Architected Framework — AWAF (PRIMARY).** Distilled across `references/` (architecture in `references/architecture-awaf.md`; see awaf.dev). AWAF governs *design*: architecture, naming, abstraction, modularity, OOP, testing strategy. It wins on philosophy.
2. **Salesforce platform fundamentals (COMPLEMENTARY).** Governor limits, bulkification, security, async mechanics — see `references/platform-fundamentals.md`. These are assumed background that this skill makes explicit; they govern platform *mechanics* only and **must never contradict AWAF** on design or architecture. Where a Salesforce convention (e.g. per-object selectors, a god service class, blanket ApexDoc) clashes with AWAF, AWAF wins. The Salesforce Well-Architected framework sits at this tier too — resilience/idempotency, security, and the Apex-vs-declarative automation choice.
3. **The project's existing conventions.** If the codebase already commits to a pattern (e.g. FFLIB/Apex Enterprise Patterns, an established trigger framework, mandatory ApexDoc), conform to it — but still apply the PRIMARY principles *within* it (avoid god classes, keep modules deep, test behavior). Consistency beats personal preference.

Specific reconciliations are flagged inline as **[precedence]** below.

## Core operating principle

**Complexity is the enemy.** Every technique here — good names, deep modules, DI, mocking, AWAF — is a tool to make a developer face only a small, comprehensible slice of the system at a time. Apply each one *only when it reduces complexity for the likely change*. Over-engineering (speculative abstraction, pattern-for-its-own-sake) is as much a defect as under-design. Let requirements and the realistic rate/impact of change drive architecture — never the reverse.

---

## Mode A — Authoring workflow

Do these in order. If a step is blocked by missing context, stop and ask. If a step is N/A, say so in one line.

1. **Understand the request and the org.** Identify the business goal, target object(s), and whether this is net-new or a refactor. Scan the codebase for existing conventions: layering style, trigger framework, logging utility, test data factory, package boundaries (sfdx folders). Match what is already there.
2. **Confirm Apex is the right tool, then choose the smallest correct design.** First check whether this should be Apex at all vs Flow/declarative (`references/class-type-playbook.md` → "Should this be Apex at all?"); prefer the lowest-code option that fully meets the requirement. Then pick the class type there. Default architecture is the **Apex Well-Architected Framework** (`references/architecture-awaf.md`): organize by feature folder, build business logic inside-out (invocation-agnostic), keep trigger handlers as thin routers, model meaningful *states* as classes. Do not reach for a pattern the requirement doesn't justify.
3. **Write the code against the design rules.** Apply the quick-reference rules below; load the relevant `references/` file for any area you're actively working in. Honor every **Non-negotiable platform rule**. Use the complete worked feature in `assets/example-feature/` as the structural template.
4. **Write the tests.** Tests are mandatory to deploy and are part of the deliverable. Follow `references/testing-and-mocking.md`: behavior-based tests, fast unit tests + at least one happy-path integration test, `Assert` class, bulk (200/251+), negative paths, mock boundaries. Use the templates in `assets/`.
5. **Self-review before reporting.** Run the Review checklist (`references/review-orchestration.md`) against your own output. Then verify: run `scripts/validate.sh` from the project root (it runs Code Analyzer + Apex tests and prints the report block), or the underlying `sf code-analyzer run` / `sf apex run test` directly. Remediate and re-run.
6. **Report** using the Author output format below.

## Mode B — Review orchestration workflow

Use this when asked to review Apex (a PR, a diff, a file, or another agent's output). Full procedure, severity rubric, and how to fan out to specialized reviewers are in **`references/review-orchestration.md`**. In short:

1. **Establish scope and intent.** What changed, and what was it *supposed* to do? Get the diff (`git diff`), the target behavior, and the project's conventions.
2. **Run the layered checklist.** Start with the anti-pattern lookup table in `references/review-orchestration.md` for a fast first pass, then walk the consolidated checklist there (it indexes into every topic reference). For large diffs, dispatch parallel sub-reviews (e.g. one pass for trigger boundaries/atomicity, one for tests, one for security/governor limits) and merge findings.
3. **Classify and prioritize.** Tag each finding **Blocker / Major / Minor / Nit**, anchored to a concrete principle (cite the reference) and a fix. Separate *correctness/safety* defects from *design* improvements — don't drown a real bug in style notes.
4. **Verify, don't assume.** A finding should point at a line and explain the failure mode. Confirm the cited API/field exists before recommending it.
5. **Report** using the Review output format below.

---

## Non-negotiable platform rules (enforce in Author mode; flag in Review)

These are correctness/safety constraints. If generated code would break one, stop and fix it. Details in `references/platform-fundamentals.md`.

| Rule | Why |
| --- | --- |
| No SOQL or DML inside loops | Query/DML governor limits |
| Bulkify: every entry point accepts and processes collections | Triggers/batch fire in bulk |
| Declare an explicit sharing keyword on every class | Avoid silent `without sharing` data exposure |
| Enforce CRUD/FLS: `WITH USER_MODE` (SOQL) / `AccessLevel.USER_MODE` (DML) where user-driven | Security |
| Bind all variables in dynamic SOQL; allowlist dynamic field/operator names | SOQL injection |
| No hardcoded record IDs or secrets — use Custom Metadata, Labels, Named Credentials, `Schema` describe | Portability, security |
| Never swallow an exception (catch + do nothing) — log, rethrow, or handle | Silent failures are undebuggable |
| Don't put test-awareness in business logic (`Test.isRunningTest()`, force-error flags) | Pollutes production code |
| Avoid `@future`; use Queueable (+ `System.Finalizer`) | `@future` can't chain/accept sObjects/be called from batch |
| Avoid `System.debug()` for routine logging on main paths; use a logging framework (an error-level `System.debug` in a `catch` is an acceptable stopgap when none is installed) | Chatter evaluates even when logs are off; CPU cost |

---

## Design rules — quick reference

Apply these while writing; open the linked reference when you need depth or examples. **[precedence]** marks where AWAF overrides a common Salesforce or conventional habit.

### Naming → `references/naming.md`

- Name collections by what they hold, pluralized: `accounts`, not `accountList`. Maps as `valuesByKey`: `accountsById`.
- Hide non-trivial boolean logic behind a named variable or method that states the *concept* (`isPartnerAccount`).
- Same-typed params must encode how they differ: `oldOpp`/`newOpp`, `parentAcct`/`childAcct`.
- Keep names true as requirements change; rename when meaning drifts. No magic numbers — use named constants or platform APIs (`Limits.getLimitQueries()`).

### Methods & abstraction → `references/methods-and-abstraction.md`

- "Do one thing" = **one level of abstraction**, not one operation. Don't mix orchestration with low-level detail (crypto, parsing, HTTP building).
- **[precedence]** Method length is *not* a target. Split only for a real reason (reuse, isolated testing, information hiding, naming, a true subtask). A long *coordinator* method that reads as a sequence of subtasks is good — don't shred it into pass-throughs.
- Make consumer-facing methods **deep**: simple interface, powerful result. Beware tiny helpers that only work in a fixed call order — they're shallow and increase coupling.
- A boolean parameter is OK only if it enhances the method's main job, sits at the same abstraction level, is the only one, and is well-named. For 2+ options use an enum, options object, or fluent builder — never a row of positional `true,false`.

### Null safety & guard clauses → `references/null-safety-and-guards.md`

- Use guard clauses / early returns to flatten nesting; stack them at the top, don't scatter returns through the body.
- `String.isBlank/isNotBlank` over manual checks. `??` for defaults; `?.` sparingly (it just relocates the NPE).
- Guard *passed-in* parameters (fail fast with a clear exception). **[precedence]** Do **not** defensively null-check a collection you instantiated yourself, and never `if (x != null)` with no `else` around DML — it silently skips work and hides the bug. (Managed-package code shipped to customers is the exception: there you must avoid NPEs.)
- `!list.isEmpty()` before DML (CPU optimization). Return empty collections, never null; returning null is acceptable only for a single-record finder.

### Comments → `references/comments.md`

- Prefer self-documenting code. Write comments for **why / why-not** (constraints, governor-limit workarounds, deliberate-unusual choices), not what.
- Delete dead code — never comment it out. Use feature flags for in-progress code.
- **[precedence]** Don't add ApexDoc that merely restates the signature. Reserve ApexDoc for libraries with external/many consumers. (If the project mandates ApexDoc, follow the project.)

### Triggers & boundaries → `references/triggers-and-boundaries.md`

- Decide atomicity *explicitly*; wrap intentionally-atomic multi-step DML in `Database.setSavepoint()` / `rollback`. Don't let exception-bubbling decide it by accident.
- Don't spread one business process across multiple triggers — consolidate cross-object logic into one deep module that owns the unit of work.
- Isolate genuinely independent side effects asynchronously (Queueable/CDC/Platform Events) **and** wire up a logging framework; re-query and re-validate inside async handlers.
- Handle exceptions by runtime context: surface at the top of the stack, log-and-contain when nested so an unrelated parent action isn't rolled back.

### OOP → `references/oop.md`

- Model classes as **concepts**, not forced real-world objects. Static is fine when there's one of something with no state; use instances when you need DI/mocking.
- Expose behavior, not raw getters/setters over fields. Favor **composition over inheritance**; use inheritance only on a true "is-a" with shared behavior + variation.
- Interface = contract without shared code; abstract class = shared code + forced contract (Template Method). Use polymorphism to delete `switch`/`if-else` chains over types; declare variables as the base/interface type.

### Design principles → `references/design-principles.md`

- SOLID/DRY/YAGNI are *aspirations*, not laws — don't hunt the codebase for places to apply them. SRP: group what changes for the same reason / same persona.
- **[precedence]** Tolerate duplication until ~2–3 real occurrences reveal the right abstraction; a wrong abstraction is costlier than duplication. DIP achieves little without actual DI.
- Prefer designing edge cases out of existence (redefine semantics so the guard/catch isn't needed) over adding error paths.

### Modularity & dependency injection → `references/modularity-and-dependency-injection.md`

- Make modules *somewhat* general-purpose and deep; a module shouldn't know about concepts owned by others. Maximize cohesion to shorten the distance between things that change together; group feature metadata in one sfdx folder.
- Inject **at boundaries** (the `Database`, callouts, external systems) and where you need isolated tests or real variation exists. Hard-code (direct `new`) simple, variation-free utilities. Don't inject everything.

### Testing & mocking → `references/testing-and-mocking.md`

- Test **observable behavior**, not internals. **[precedence]** Don't `@TestVisible` private methods to assert on them (it's fine to `@TestVisible` an injection-point constructor).
- Salesforce tests are integration tests by default. Keep ≥1 integration test on each happy path; push variations into fast unit tests by mocking the database (wrapper/interface + Stub API). Remember mocking DML breaks later SOQL.
- `Test.startTest()/stopTest()`, `Assert.*` with messages, Given/When/Then, bulk (200/251+), negative tests, `TestDataFactory` for data, mock callouts/SOSL.

### Architecture: Apex Well-Architected Framework → `references/architecture-awaf.md`

- Organize by feature/business-unit sfdx folders ("screaming architecture"). Build business logic inside-out, agnostic to how it's invoked. Trigger handlers only route.
- Avoid one god `XService`/`XSelector`/`XDomain` per object. Model meaningful **states** as cohesive classes (`ClosedOpportunities`, `PartnershipOpportunities`). Adopt vetted internal libraries (trigger framework, logger, feature flags, SOQL wrapper) over hand-rolled shallow ones.
- **[precedence]** AWAF over rigid FFLIB layering. FFLIB selectors-everywhere are shallow modules; a SOQL wrapper is cheaper and mockable. If the org already uses FFLIB, apply AWAF principles within it rather than rewriting.

---

## Reference map — load on demand

| When you are… | Read |
| --- | --- |
| Naming anything | `references/naming.md` |
| Deciding method shape/size, boolean params, patterns | `references/methods-and-abstraction.md` |
| Writing comments / ApexDoc / handling dead code | `references/comments.md` |
| Handling null, validation, guard clauses | `references/null-safety-and-guards.md` |
| Writing triggers, cross-object or async logic, transactions | `references/triggers-and-boundaries.md` |
| Designing classes/interfaces/inheritance | `references/oop.md` |
| Weighing SOLID/DRY/YAGNI tradeoffs | `references/design-principles.md` |
| Splitting modules, deciding what to inject | `references/modularity-and-dependency-injection.md` |
| Writing or fixing tests | `references/testing-and-mocking.md` |
| Structuring an org / placing business logic | `references/architecture-awaf.md` |
| Anything touching limits, security, async, SOQL tuning | `references/platform-fundamentals.md` |
| Picking/shaping a specific class type | `references/class-type-playbook.md` |
| Reviewing code (human or agent) | `references/review-orchestration.md` |

Start from `assets/`: a complete worked feature in `assets/example-feature/` (the canonical exemplar — trigger → thin handler → inside-out core → tests, with the feature-folder layout), plus reusable `assets/dml-mocking.cls` and `assets/test-data-factory-template.cls`. `scripts/validate.sh` runs analyzer + tests.

---

## Output formats

### Author mode

```text
Apex work: <one-line summary>
Files:     <paths created/changed>
Design:    <class type + architecture choice, and why it's the smallest correct one>
Rules:     <notable design decisions; any [precedence] calls made and why>
Tests:     <what is covered: happy/negative/bulk; pass/fail + coverage, or why unavailable>
Analyzer:  <static-analysis result, or why unavailable>
Risks:     <security, governor-limit, async, dependency notes; anything left N/A>
```

### Review mode

```text
Scope:    <what was reviewed + intended behavior>
Verdict:  <Approve / Approve-with-nits / Request-changes>
Blockers: <correctness/safety defects that must be fixed — each: file:line, principle, fix>
Major:    <significant design problems>
Minor:    <smaller improvements>
Nits:     <style/preference>
Tests:    <coverage & quality assessment of the change's tests>
Strengths: <what was done well — so good patterns get repeated>
```

# Review Orchestration

How to review Apex written by a human or another agent. The reviewer's job is to protect correctness and reduce complexity — not to impose personal taste. Every finding cites a concrete principle (link the relevant reference) and proposes a fix.

## Procedure

1. **Establish scope and intent.** Get the diff (`git diff`, a PR, or named files) and the *intended behavior*. A review without knowing what the code was supposed to do can only catch mechanical issues. Note the project's existing conventions — judge the change against them (source precedence rule 3 in `SKILL.md`). If you only have a bare snippet with no stated intent, review it mechanically against the platform/safety rules, **state your assumed intent**, and note that a complete review needs the surrounding code and tests.
2. **Read the change in context**, not just the diff hunks — open the surrounding class and its tests. A line can be correct in isolation and wrong in context (e.g. SOQL added inside a method that a loop calls).
3. **Run the layered checklist** below, top to bottom. For a large diff, dispatch parallel sub-reviews (one pass each for: trigger boundaries/atomicity; security + governor limits; tests; design/architecture) and merge the findings — this protects context and parallelizes.
4. **Classify each finding** with the severity rubric. Anchor it: `file:line` → what's wrong → which principle (cite the reference) → the fix.
5. **Verify before recommending.** Point at the failure mode, not a vibe. Confirm any API/field/method you recommend actually exists. Distinguish a real defect from a stylistic preference.
6. **Report** in the Review output format from `SKILL.md`, and **call out strengths** so good patterns get repeated (not only failures).

## Severity rubric

- **Blocker** — correctness or safety defect: SOQL/DML in a loop, missing sharing keyword, SOQL injection, swallowed exception, unhandled cascading-failure / wrong atomicity, no/failing tests, security (CRUD/FLS) gap, hardcoded ID/secret. Must fix before merge.
- **Major** — significant design problem that will raise future complexity: god class, shallow module forcing a call order, leaked abstraction, wrong/over-eager abstraction, polymorphism-worthy type switch growing unbounded, business logic welded to `Trigger.new`, tests that assert internals or only cover the happy path.
- **Minor** — smaller improvement: a name that doesn't reveal intent, a guard clause that would flatten nesting, a magic number, an unnecessary `?.`.
- **Nit** — pure style/preference. Mark as such; don't let nits bury real issues.

Always separate *correctness/safety* from *design polish* in the report. A missing-or-failing-tests defect is a **Blocker** — list it under Blockers (don't bury it in the Tests section); use the Tests section to elaborate on coverage gaps.

## Anti-pattern lookup (fast scan)

Scan the diff for these first — they cover most real findings. `Signal` is what to grep/look for; open the linked reference for the fix rationale.

| Anti-pattern | Signal | Severity | Fix | Ref |
| --- | --- | --- | --- | --- |
| SOQL/DML in a loop | `[SELECT`/`insert`/`update` inside `for`/`while` (or in a method a loop calls) | Blocker | Hoist out; collect into a `Map`/`List`, one statement after the loop | `platform-fundamentals.md` |
| Missing sharing keyword | class decl without `with`/`without`/`inherited sharing` | Blocker | Declare `with sharing` (justify any exception) | `platform-fundamentals.md` |
| SOQL injection | string-concatenated dynamic SOQL with user input | Blocker | Bind variables; allowlist dynamic names | `platform-fundamentals.md` |
| Swallowed exception | `catch (...) {}` or catch with only a comment | Blocker | Log, rethrow, or handle; never empty | `null-safety-and-guards.md` |
| Hardcoded Id / secret | 15/18-char literal Id, API key in code | Blocker | Custom Metadata / Named Credential / `Schema` describe | `platform-fundamentals.md` |
| Wrong/implicit atomicity | multi-step DML, no savepoint; process split across triggers | Blocker | Decide explicitly; `setSavepoint`/`rollback`; consolidate into one module | `triggers-and-boundaries.md` |
| `@future` in new code | `@future` annotation | Major | Queueable (+ `Finalizer`) | `platform-fundamentals.md` |
| Not bulk-safe | logic assuming a single record; per-record DML | Major | Accept/process collections; survive 200+ | `platform-fundamentals.md` |
| Not idempotent | blind `insert` in retry/async/event path | Major | Upsert by External Id; state guard | `platform-fundamentals.md` |
| God class | one `XService`/`XDomain` accreting many use cases | Major | Split by feature; model states as classes | `architecture-awaf.md` |
| Logic welded to `Trigger.new` | core method reads `Trigger.*` directly | Major | Inside-out core takes plain objects; handler routes | `architecture-awaf.md` |
| Over-engineering | strategy/interface for a stable 2-branch switch; speculative abstraction | Major | Simplify to the smallest correct design (YAGNI) | `design-principles.md` |
| Test asserts internals | `@TestVisible` private read in assert; no behavior check | Major | Assert observable behavior; bulk + negative paths | `testing-and-mocking.md` |
| Test-awareness in prod | `Test.isRunningTest()` / force-error flag in business code | Major | Inject a mock at the boundary instead | `testing-and-mocking.md` |
| Needless Apex | code rebuilding declarative capability | Major | Reconsider Flow/declarative | `class-type-playbook.md` |
| Positional boolean/flag soup | `method(x, true, false)` at call site | Minor | Enum / options object / fluent builder | `methods-and-abstraction.md` |
| Defensive null noise | `!= null && != ''`; null-check on self-made list with no `else` | Minor | `String.isBlank`; trust self-made lists; guard params | `null-safety-and-guards.md` |
| ApexDoc/comment noise | doc that restates the signature; commented-out code | Minor/Nit | Remove; reserve ApexDoc for shared libraries | `comments.md` |

## Layered checklist

Walk these in order. Each line indexes into a topic reference — open it when a finding needs depth.

### 1. Correctness & platform safety (`platform-fundamentals.md`, `triggers-and-boundaries.md`)

- SOQL/DML inside any loop (directly or via a called method)?
- Bulkified — entry points accept and process collections; logic survives 200+ records?
- Explicit sharing keyword on every class? CRUD/FLS enforced (`USER_MODE`) on user-driven paths? Dynamic SOQL fully bound; dynamic names allowlisted?
- Any hardcoded record IDs or secrets? Any swallowed exception (catch + nothing)? `@future` in new code? `System.debug` on a main path?
- Atomicity decided explicitly (savepoint) where multi-step DML is meant to be all-or-nothing? Is one process spread across multiple triggers? Are independent side effects isolated (with logging + re-query)? Exception handling context-aware (surface at top, contain when nested)?
- Idempotent where it can be replayed (async retry, platform-event re-delivery, batch re-run, double-submit)? Upsert-by-External-Id rather than blind insert? (`platform-fundamentals.md`)
- Right tool for the job — is this needlessly Apex where Flow/declarative would do, or does it overlap with existing declarative automation on the same object/event? (`class-type-playbook.md`)

### 2. Tests (`testing-and-mocking.md`)

- Do tests exist and pass, with adequate coverage of the change (not just the line count)?
- Assert observable behavior (not internals)? Any `@TestVisible` private method asserted on, or test-awareness in production code?
- `Test.startTest/stopTest`, `Assert.*` with messages, exact deterministic expected values, behavior-revealing names?
- ≥1 happy-path integration test + fast unit variations? Negative paths and bulk (200/251+) covered? Data from a factory, boundaries mocked?

### 3. Design & abstraction (`methods-and-abstraction.md`, `oop.md`, `design-principles.md`)

- Each method one abstraction level (no orchestration mixed with low-level detail)? Public methods deep, not shallow?
- Boolean/positional-flag parameters that should be enums/options/split methods? A growing type `switch` that polymorphism would close?
- Composition vs. inheritance used appropriately (true "is-a")? Variables typed to the base/interface, not concrete?
- SOLID/DRY/YAGNI applied with judgment — not speculative abstraction, not a wrong abstraction from premature DRY? Could an edge case be designed out instead of guarded?

### 4. Modularity, coupling, DI (`modularity-and-dependency-injection.md`)

- Modules cohesive (one unifying purpose)? Any information leakage (a module knowing concepts it shouldn't)?
- Coupling minimized for the *likely* change; coupled to contracts not concretes? Injected at real boundaries (`Database`, callouts) and where variation/isolation is needed — without over-injecting trivial utilities?

### 5. Architecture (`architecture-awaf.md`)

- Metadata in feature folders? Core logic invocation-agnostic, trigger handler only routing? God service/selector/domain per object? Meaningful states modeled as classes vs. scattered record-type/status branching?

### 6. Naming, comments, null-safety (`naming.md`, `comments.md`, `null-safety-and-guards.md`)

- Names reveal intent, true to current behavior, collections plural, maps `valuesByKey`? Comments explain *why* (not *what*); no dead/commented-out code; ApexDoc not just restating signatures?
- Guard clauses flatten nesting; `String.isBlank`/`??` used; no defensive null-check that silently skips work; finders return null (single) / empty list (collection)?

## Reviewing an AI agent's output specifically

Agents tend to: over-engineer (speculative interfaces/patterns the requirement doesn't justify), add ApexDoc/comment noise, write happy-path-only or internals-asserting tests, and invent non-existent APIs/fields. Check those first. Also confirm the agent actually ran analysis/tests rather than reporting success it didn't verify — trust but verify against the diff.

## Output

Use the **Review mode** format in `SKILL.md`: Scope · Verdict (Approve / Approve-with-nits / Request-changes) · Blockers · Major · Minor · Nits · Tests · Strengths.

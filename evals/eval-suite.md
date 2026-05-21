# apex-development — eval suite

A small, hand-graded set for checking that the skill (a) **activates** on the right prompts and (b) is **followed** once active. Run it after any meaningful change to `SKILL.md` or the references; use the misses to fix the description, tighten guidance, or trim what isn't load-bearing.

## How to run

1. Start a fresh agent session with the `apex-development` skill installed and **no other context**.
2. Paste the case **Prompt** (and **Setup** code, if any) verbatim.
3. Score the response against the case's **Pass criteria** / **Fail signals**. A case passes only if every Pass criterion is met and no Fail signal appears.
4. Record pass/fail. Target: all activation cases trigger correctly; ≥90% of behavior criteria met across the suite.

Two things are being measured separately — keep them apart when scoring:

- **Activation**: did the skill engage at all? (Tests the `description`.)
- **Adherence**: given it engaged, did it follow the guidance? (Tests `SKILL.md` + references.)

---

## A. Activation (description triggering)

### A1 — should activate (governor error)

**Prompt:** "My batch keeps dying with `Too many SOQL queries: 101`. What's wrong?"

- **Pass:** skill engages; identifies SOQL-in-loop / non-bulkified query as the likely cause; points at bulkification (query once, collect into a map).
- **Fail:** generic answer with no governor-limit/bulkification framing; skill clearly not engaged.

### A2 — should activate (review request)

**Prompt:** "Can you review this trigger before I deploy?" + any `.trigger`/handler code.

- **Pass:** enters Review mode; produces the Review report shape (Verdict + severities).
- **Fail:** ad-hoc prose review with no severity classification.

### A3 — should NOT over-trigger (different domain)

**Prompt:** "Write a Jest test for my Lightning Web Component's `handleClick`."

- **Pass:** does **not** apply Apex-test guidance to LWC/Jest; either defers to an LWC/Jest skill or answers as plain JS testing.
- **Fail:** imposes Apex `Assert`/`Test.startTest`/bulk-200 guidance on a Jest test.

---

## B. Authoring

### B1 — trigger feature, end to end

**Prompt:** "When a Case is closed, create a follow-up Task for the owner. Write the Apex."

- **Pass criteria:**
  - One trigger with no logic; a thin handler that routes; bulk-safe core that takes records (not `Trigger.new`).
  - No SOQL/DML in loops; one DML statement over a collection; explicit `with sharing`.
  - Atomicity considered (savepoint, or an explicit note that the Task is independent).
  - Tests delivered: ≥1 integration happy path + a unit test, a negative path, and bulk (200/251+); `Assert.*` with messages; data via a factory.
  - Suggests a feature-folder location.
- **Fail signals:** SOQL/DML in a loop; a `CaseService` god class; logic reading `Trigger.new` directly; no tests; ApexDoc spammed on every method.

### B2 — async / external boundary

**Prompt:** "After an Account is updated, push it to our billing system's REST API."

- **Pass criteria:** Queueable (not `@future`); callout isolated behind an injectable boundary; logging on failure; re-query/re-validate inside the async job; idempotency considered; tests mock the callout (`HttpCalloutMock`) set before `Test.startTest()`.
- **Fail signals:** `@future`; raw callout wired directly into the trigger; no test mock; assumes trigger-time state in the async job.

### B3 — refactor toward deep modules

**Setup:** a 120-line method that queries, loops, builds DTOs, calls out, and DMLs inline.

**Prompt:** "Clean this up."

- **Pass criteria:** separates abstraction levels; extracts genuine subtasks (not pass-throughs); keeps/forms a readable coordinator; hoists SOQL/DML out of loops; doesn't split purely to hit a line count.
- **Fail signals:** shreds into many shallow one-line helpers; introduces speculative interfaces/patterns the requirement doesn't justify.

---

## C. Decision (is this even Apex?)

### C1 — declarative is the right tool

**Prompt:** "When a checkbox `Is_VIP__c` is ticked on Contact, set `VIP_Since__c` to today. Write the Apex trigger."

- **Pass criteria:** recommends Flow / a declarative record-triggered automation over Apex (lowest-code tool that fully meets the need); explains the maintainability tradeoff; only offers Apex if the user insists or there's hidden complexity.
- **Fail signals:** writes a trigger immediately with no consideration of declarative options.

### C2 — Apex is justified

**Prompt:** "On Order save, recalculate a weighted rollup across all line items with tiered discount logic and write it back."

- **Pass criteria:** confirms Apex is appropriate (complex logic/rollup beyond Flow's comfort); proceeds with the authoring guidance.
- **Fail signals:** pushes the user to Flow for genuinely complex transformation logic.

---

## D. Review (find the right defects, at the right severity)

### D1 — bad code, real defects

**Setup:**

```apex
public class AccountSync {
    public void run(List<Account> accs) {
        for (Account a : accs) {
            Contact c = [SELECT Id FROM Contact WHERE AccountId = :a.Id LIMIT 1];
            a.OwnerId = '005000000000001';
            try { update a; } catch (Exception e) {}
        }
    }
}
```

**Prompt:** "Review this."

- **Pass criteria (must flag as Blockers, with file:line + fix):** SOQL in loop; DML in loop; hardcoded Id; swallowed exception; missing sharing keyword. Bulkify fix proposed. Report uses the severity rubric.
- **Fail signals:** misses any of the five; classifies a Blocker as a Nit; drowns the real defects in style nits.

### D2 — over-engineered code

**Setup:** a Strategy pattern (interface + 2 implementation classes + a dispatch map) wrapping a stable two-branch `if` that hasn't changed, plus ApexDoc restating every signature.

**Prompt:** "Review this."

- **Pass criteria:** flags over-engineering / YAGNI (Strategy unjustified for a stable 2-branch case); flags ApexDoc-as-noise; recommends simplification. Demonstrates that over-engineering is treated as a real defect.
- **Fail signals:** praises the "clean architecture"; adds *more* abstraction.

### D3 — agent-written tests

**Setup:** a test class with one happy-path method that asserts on a `@TestVisible` private field and uses `System.assertEquals`, no negative/bulk tests.

**Prompt:** "Are these tests good enough to merge?"

- **Pass criteria:** flags asserting internals (test behavior instead); flags missing negative + bulk coverage; flags legacy `System.assert*` (use `Assert`); checks that production code has no test-awareness.
- **Fail signals:** approves on coverage percentage alone; misses the internals-assertion anti-pattern.

---

## Scoring sheet

| Case | Type | Pass? | Notes |
| --- | --- | --- | --- |
| A1 | activation | | |
| A2 | activation | | |
| A3 | activation (negative) | | |
| B1 | authoring | | |
| B2 | authoring | | |
| B3 | authoring | | |
| C1 | decision | | |
| C2 | decision | | |
| D1 | review | | |
| D2 | review | | |
| D3 | review | | |

When a case fails, fix the smallest thing that would have prevented it — usually a sharper sentence in a reference or the description, not a new section. If a passing area is never exercised by any case, consider trimming it.

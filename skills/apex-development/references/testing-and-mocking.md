# Testing, Stubs & Mocking the Database

Real CI requires fast tests. Fast tests in Salesforce require mocking the database — but with eyes open to the tradeoffs. This merges the AWAF testing stance with concrete Salesforce test mechanics.

## What a test should be

- **Test observable behavior, not internals.** A "unit" is a behavior meaningful to the business ("flip the switch → light turns on"), not a method or an internal step. Testing internals breaks encapsulation and shatters on refactor.
- **[precedence] Don't `@TestVisible` private methods just to assert on them** — that couples tests to internal structure. (It *is* fine to `@TestVisible` an injection-point constructor that accepts a mock — that's enabling DI, not testing internals.)
- **Salesforce tests are integration tests by default.** Every DML/SOQL hits the real DB and fires triggers/flows/validation/duplicate/assignment rules. A "failing" test may be failing because of org automation, not your code.
- **Keep ≥1 integration test on each behavior's happy path; push variations into fast unit tests.** This yields many fast unit tests + a few integration tests — what makes CI feasible. Pure unit tests are *less accurate* (they don't exercise prod automation), so don't drop integration coverage entirely.
- **Never pollute business logic with test-awareness.** `if (!Test.isRunningTest())` around DML, or a `forceException` flag, are anti-patterns.

Aim for Kent Beck's properties: isolated, deterministic, fast, readable, behavioral, structure-insensitive, specific, predictive.

## Mechanics (always)

- **One behavior per method.** Separate positive, negative, and bulk. Never combine distinct inputs (e.g. null vs empty) in one method — make `_NullInput_` and `_EmptyInput_` separate methods.
- **Arrange-Act-Assert / Given-When-Then**, with the system-under-test call wrapped in `Test.startTest()` / `Test.stopTest()` (fresh limits; forces async to complete).
- **`Assert` class only** (`Assert.areEqual/isTrue/isNull/fail`), **always with a message**. Never the legacy `System.assert*`.
- **Assert exact, deterministic values** derived from setup constants — never range/approximate counts (`size() > 0`) when the value is known.
- **Name tests after behavior + expectation:** `shouldCreateContract_WhenClosedWon`, `transferFails_WhenOwnerInactive` — a failure name alone tells you what broke.
- **Bulk test (200 to cross the trigger batch boundary; 251+ to exceed it).** Batch exception: in test context only one `execute()` runs, so set `batchSize >= recordCount`.
- **Negative tests:** invalid input and exception paths, asserting the actual outcome (not just "no exception").
- **`TestDataFactory` for all data** (never inline in `@TestSetup`, never `SeeAllData=true`, never hardcoded IDs). **Mock boundaries:** `HttpCalloutMock` for callouts (set *before* `Test.startTest()`), `Test.setFixedSearchResults` for SOSL, `System.runAs` for sharing/permission behavior.
- Coverage: 75% min to deploy, 90%+ recommended, 100% for critical paths — but coverage is a floor, not the goal; behavior is.

```apex
@isTest
static void shouldProcessAll_WhenValidInput() {
    // Given
    List<Account> accounts = [SELECT Id FROM Account];
    // When
    Test.startTest();
    AccountService.process(accounts);
    Test.stopTest();
    // Then
    Assert.areEqual(251, [SELECT COUNT() FROM Account WHERE Status__c = 'Processed'],
        'All seeded accounts should be processed');
}

@isTest
static void shouldThrow_WhenInputEmpty() {
    Test.startTest();
    try {
        AccountService.process(new List<Account>());
        Assert.fail('Expected AccountServiceException for empty input');
    } catch (AccountServiceException e) {
        Assert.isTrue(e.getMessage().contains('cannot be empty'), 'Message should explain the empty input');
    }
    Test.stopTest();
}
```

## Mocking the database — escalate worst → best

**Brute force (anti-pattern):** `if (!Test.isRunningTest()) Database.insert(rec);` — test logic in production code. Don't.

**Context-aware wrapper (better, but inflexible):**

```apex
public class DatabaseOps {
    public static void doInsert(SObject r) {
        if (Test.isRunningTest()) r.Id = FakeId.from(r.getSObjectType());
        else Database.insert(r);
    }
}
```

**Dependency injection (clean separation) — recommended baseline:**

```apex
public interface IDml { void doInsert(List<SObject> records); }
public class Dml     implements IDml { public void doInsert(List<SObject> r) { Database.insert(r); } }
public class MockDml implements IDml { public void doInsert(List<SObject> r) { for (SObject s : r) s.Id = FakeId.from(s.getSObjectType()); } }
// the class under test takes IDml via constructor; the test injects MockDml
```

(See `assets/dml-mocking.cls` for a complete, copy-ready version.)

**Stub API via a mocking library (most dynamic):** `Test.createStub` + `System.StubProvider` are low-level building blocks for *framework authors*. Use a community library rather than hand-rolling them daily.

## Two consequences to remember

1. **Mocking DML breaks SOQL.** If nothing was inserted, a later `[SELECT ...]` returns empty. Assert against the in-memory record, or also mock the SOQL.
2. **Inline SOQL can't be stubbed.** To mock a query, move it into its own interceptable method, or use a SOQL wrapper/selector with a mock id:

```apex
// production
Account a = (Account) SOQL.of(Account.SObjectType).with(Account.OwnerId)
    .whereAre(SOQL.Filter.with(Account.Id).equal(id)).mockId('transfer.account').toObject();
// test — no DML, no data factory
SOQL.setMock('transfer.account', new Account(Id = FakeId.from(Account.SObjectType), OwnerId = uId));
```

## Recommended libraries

- General-purpose mocking (when you already have a DML wrapper to mock): **Amoss** or **Apex-mockery**.
- Drop-in `Database` replacements (easiest on-ramp): **ditto-mocks** or **Moxygen**.
- SOQL wrapper: **SOQL Lib**.

## What to test by component

| Component | Key scenarios |
| --- | --- |
| Trigger | Bulk insert/update/delete, recursion guard, field-change detection |
| Service | Valid/invalid inputs, bulk, exception handling |
| Selector | Valid/null/empty inputs, bulk, field population, sort order, `WITH USER_MODE` via `System.runAs` |
| Batch | start/execute/finish, `batchSize >= recordCount`, `Database.Stateful`, error handling, chaining (separate method — `finish()` calling `executeBatch` throws `UnexpectedException` in tests) |
| Queueable | Only the first chained job runs in tests (verify each independently + assert the chain enqueued via `AsyncApexJob`); set callout mock before `startTest` |
| Callout | Success, error, timeout responses |
| Scheduled | Direct `execute(null)`; CRON via `CronTrigger` query |
| Platform Event / CDC | `Test.enableChangeDataCapture()` + `Test.getEventBus().deliver()`, verify subscriber side effects |

## Fix loop (when tests fail)

Max ~3 iterations, then stop and surface the root cause: read the failing test + class under test → identify root cause from the stack trace → fix (adjust test data/assertions for test-side issues; fix production code for real defects) → rerun the focused test → widen to regression. A failing test caused by a production defect is a *finding*, not a test to weaken.

## Review checklist

- Asserts observable behavior, or internal/private implementation? Any `@TestVisible` private methods asserted on directly?
- Any `Test.isRunningTest()` / force-error flags in production code?
- ≥1 integration test on the happy path, with variations as fast unit tests?
- `Test.startTest/stopTest` present? AAA structure, behavior-revealing name, `Assert.*` with messages, exact expected values?
- Bulk (200/251+) and negative/exception tests present?
- If DML is mocked, are later SOQL assertions adjusted (in-memory or SOQL-mocked)? Inline SOQL blocking mockability?
- Data from a `TestDataFactory`, no org data / hardcoded IDs? Callout mock set before `startTest`?

## Nuances

- **Don't mock the DB if you don't need to.** Small org, suite under ~10 min: skip it for now — the patterns add complexity a team may not want to pay yet. Adopt gradually (slowest tests first, new code going forward) as a team decision.
- Most "mocking the DB" is technically *stubbing* (returning canned responses). A true *mock* verifies interactions (was it called? how often?). The distinction guides which library feature to reach for.
- If a test takes 4s, your users may wait 4s too — sometimes the right fix is performance, not hiding the DB.

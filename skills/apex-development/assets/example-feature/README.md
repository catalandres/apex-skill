# Worked example — Closed Won → draft Contract

The canonical end-to-end feature this skill points to. Requirement: *when an Opportunity transitions to Closed Won, create a draft Contract for its Account.* Copy the shape, not the field names.

## Feature folder layout (screaming architecture)

Group all of a feature's metadata together, not by metadata type:

```text
force-app/main/sales/closed_won_contracts/
├── triggers/
│   ├── OpportunityTrigger.trigger
│   └── OpportunityTrigger.trigger-meta.xml
├── classes/
│   ├── OpportunityTriggerHandler.cls          (+ -meta.xml)
│   ├── ClosedOpportunities.cls                (+ -meta.xml)
│   └── ClosedOpportunitiesTest.cls            (+ -meta.xml)
└── ...                                         (fields, validation rules, LWC for this feature)
```

Shared infrastructure used by the feature lives in its own library folder, not duplicated per feature:

```text
force-app/main/shared/dml/
├── IDml.cls   Dml.cls   MockDml.cls   FakeId.cls   (see assets/dml-mocking.cls)
force-app/main/shared/testing/
└── TestDataFactory.cls                            (see assets/test-data-factory-template.cls)
```

## How each file embodies the rules

| File | Role | Principles shown |
| --- | --- | --- |
| `OpportunityTrigger.trigger` | one trigger per object, no logic | thin trigger → delegates to handler (`architecture-awaf.md`) |
| `OpportunityTriggerHandler.cls` | infrastructure: routing + transaction control | handler only routes; explicit atomicity via savepoint; surface-at-top exception handling (`triggers-and-boundaries.md`) |
| `ClosedOpportunities.cls` | inside-out core | no `Trigger.*`; filtering as a static method on the core; bulk-safe single DML; DI at the `Database` boundary; guard on input (`architecture-awaf.md`, `modularity-and-dependency-injection.md`) |
| `ClosedOpportunitiesTest.cls` | behavior tests | 1 integration happy path + fast unit tests (filtering + mocked core); bulk (251); negative path; `Assert.*` with messages (`testing-and-mocking.md`) |

## Every class/trigger needs a metadata file

Identical boilerplate per artifact (`*.cls-meta.xml` / `*.trigger-meta.xml`); bump `apiVersion` to the project default:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<ApexClass xmlns="http://soap.sforce.com/2006/04/metadata">
    <apiVersion>66.0</apiVersion>
    <status>Active</status>
</ApexClass>
```

## Two handler shapes — pick deliberately

This example's handler is the **atomic** shape: the contract creation shares the user's transaction, so on failure it rolls back and **rethrows** (the close fails too). Use it only when the side effect genuinely *belongs* to the triggering action.

Most after-trigger side effects are **independent** (a follow-up task, a notification, a sync). Those should be **contained**, not atomic — a failure must not roll back the user's action:

```apex
// Contained variant: the side effect is independent of the triggering action.
try {
    new ClosedOpportunities().createDraftContracts(targets);
} catch (Exception e) {
    // Log and CONTAIN — do not rethrow, or you'd roll back the user's update.
    // With a logging framework: Logger.error('...', e); Logger.saveLog();
    // Stopgap when no framework is installed (never an empty catch):
    System.debug(LoggingLevel.ERROR, 'Follow-up failed: ' + e.getMessage());
}
```

Decide which shape applies (see `triggers-and-boundaries.md`); under heavy bulk or true independence, escalate the contained variant to a Queueable with a logger and re-query.

## What to vary per real feature

- The **state** that matters (here, `StageName = 'Closed Won'`) — model other meaningful states as their own classes (`PartnershipOpportunities`, `ClosedCases`), constructor-filtered.
- Whether the side effect is **atomic** (rethrow) or **independent** (contain, or isolate asynchronously) — see the two shapes above and `triggers-and-boundaries.md`.
- Whether the work should be **Apex at all** vs Flow/declarative — see `class-type-playbook.md`.
- Platform traps for the fields you touch (e.g. `OwnerId` may be a Queue) — see "Common platform gotchas" in `platform-fundamentals.md`.

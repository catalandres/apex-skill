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

## What to vary per real feature

- The **state** that matters (here, `StageName = 'Closed Won'`) — model other meaningful states as their own classes (`PartnershipOpportunities`, `ClosedCases`), constructor-filtered.
- Whether the side effect is **atomic** with the trigger (savepoint here) or an **independent** process to isolate asynchronously — see `triggers-and-boundaries.md`.
- Whether the work should be **Apex at all** vs Flow/declarative — see `class-type-playbook.md`.

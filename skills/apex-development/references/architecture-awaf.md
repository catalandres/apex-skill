# Architecture: The Apex Well-Architected Framework (AWAF)

The capstone. AWAF is a **principles-based** framework (how to *think*), deliberately contrasted with implementation frameworks that tell you *where to put code "because the framework says so."* Two AWAF orgs may look completely different yet *feel* the same to work in. The goal is always the same: reduce complexity.

## Why not just FFLIB / Apex Enterprise Patterns? **[precedence]**

FFLIB is respected and works well in **managed-package** development (finite, package-owned objects; a cohesive team). In a typical enterprise org it strains:

- **"Separation of Concerns" isn't a switch.** It's an *emergent outcome* of modularity, coupling, and cohesion, on a spectrum (degree), not on/off — you don't "implement SoC."
- **Narrow platform view.** One object (e.g. Opportunity) serves marketing, sales, and support — each with different reasons to change. Cramming all of it into one `OpportunityService` / `Opportunities` / `OpportunitiesSelector` violates SRP.
- **Selectors are shallow modules.** Centralizing every query yields dozens of hyper-specific methods (`queryById`, `queryWithLineItems`, `queryWithBinds`…) — complex interface, little reuse, hard to name, risky to edit. The only real benefit (mockability) is achievable far more cheaply with a SOQL wrapper (see `testing-and-mocking.md`).
- **Over-engineering / not progressive.** Many interfaces and baggage, all-or-nothing. A good framework is *progressive* — start small, grow as complexity grows.
- **Not built for Salesforce.** It adapts 2002-era enterprise patterns for monolithic Java that fully owned business logic/state/flow — no validation rules undoing Apex, no governor limits, no declarative+programmatic mix, no multitenancy. The *patterns* aren't timeless; the underlying *principle* (modularity) is. Learn the principle, adapt to the platform.

**If the org already uses FFLIB, don't rewrite it.** Apply AWAF principles *within* it: avoid god classes, keep modules deep, model states, mock cheaply, test behavior.

## AWAF rules

1. **Express architecture with Salesforce DX source-format folders.** Organize by **feature / use case / business unit** (e.g. `force-app/main/customer_support/case_closure/...`), not by metadata type — co-locate the related Apex, fields, validation rules, and LWC. Aim for **screaming architecture** — structure that announces what the org *does*. Use DX source format exclusively (not the legacy Metadata API layout); migrate code that uses class-prefix conventions (e.g. `Oppty_Recalculation`) into folders with the `dxfolders` CLI plugin.
2. **With feature folders available, don't collapse use cases into one god service/domain class per object.** The historical reason for `CasesService` (keeping logic cohesive when folders didn't exist) is gone. One catch-all class per object is now an anti-pattern: SRP violation, merge-conflict magnet, painful to partially remove in UAT.
3. **Build business logic inside-out.** Model the core agnostic to *how* it's invoked (trigger, batch, platform event, LWC). The core accepts plain objects (an `Opportunity`), not `Trigger.new`. General-purpose = deeper = more reusable + testable.
4. **Define business logic precisely.** Business logic = what users care about ("when an Opp is Closed Won, create a default contract"). **Not** business logic: queueable retry logic, trigger bypass, governor-limit delegation, pure DML transaction plumbing (try/catch/retry/aggregation). Infrastructure is irrelevant to the business.
5. **Place business logic where its intent is obvious in the folder hierarchy, driven by cohesion** — not "in the Service layer because the framework says so." The Service-vs-Domain split is often artificial (two classes differing only by the word "Service"). Use the "better together or apart → does it reduce complexity?" heuristic from `modularity-and-dependency-injection.md`.
6. **Decouple business logic from infrastructure with plain DI** (e.g. inject a wrapper around `Database` so the core is unit-testable). But **reject the rigid imperative-shell/functional-core split as a structure** — the shell becomes a near-mirror of the core, creating high coupling and maintenance overhead. Keep the *idea* (inside-out), drop the duplicated two-class pattern.
7. **Trigger handlers are infrastructure** — they contain only the minimal logic to *route* records to the correct core class. Bulk logic lives in core classes independent of `Trigger.new`.
8. **Filtering logic may live in the trigger handler.** It's business logic inevitably tied to infrastructure (comparing `Trigger.new` vs `Trigger.old`). Default: leave it in the handler. If the resulting coupling-at-a-distance hurts cohesion (the core class silently depends on records being pre-filtered), move the filtering into a **static method on the same core class** to shorten the distance and make the dependency obvious. Don't do this reflexively for every case.
9. **Don't use one giant domain class per object** (god class, SRP violation, merge conflicts).
10. **Model meaningful *states* as classes, not one class per object.** Represent a business-meaningful state (record type, `Opportunity.StageName`, `Case.Status`) as its own class (`PartnershipOpportunities`, `ClosedCases`); let the constructor filter to the relevant records. This eliminates scattered `if (recordType == ...)` branching and keeps state logic cohesive. Only create a class for a state that's *meaningful to the business* (YAGNI) — not one per picklist value.
11. **Adopt vetted internal libraries** (they embody AWAF principles) — see below.
12. **Apply the cross-cutting principles** from the other references: deep public methods; one thing per method at one abstraction level; guard clauses over nested ifs; don't spread one process across triggers; handle exceptions at entry points (LWC controllers, trigger handlers), sometimes letting them bubble; OOP where it helps, functional where better; always balance coupling vs cohesion; test observable behavior.

## Patterns

```apex
// Inside-out core: agnostic to invocation context, trivially unit-testable
public class ClosedOpportunity {
    public enum Decision { CREATE_CONTRACT, DO_NOTHING }
    public Decision evaluate(Opportunity o) {
        return o.StageName == 'Closed Won' ? Decision.CREATE_CONTRACT : Decision.DO_NOTHING;
    }
}
```

```apex
// Filtering as a static method on the core class (no Trigger.* reference);
// the trigger handler just routes.
public with sharing class ClosedOpportunities {
    public static List<Opportunity> newlyClosedWon(Map<Id,Opportunity> news, Map<Id,Opportunity> olds) {
        List<Opportunity> result = new List<Opportunity>();
        for (Opportunity n : news.values())
            if (n.StageName == 'Closed Won' && olds.get(n.Id).StageName != 'Closed Won') result.add(n);
        return result;
    }
    public void createContracts(List<Opportunity> opps) { /* core logic */ }
}
// handler (infrastructure):
List<Opportunity> won = ClosedOpportunities.newlyClosedWon(Trigger.newMap, Trigger.oldMap);
if (!won.isEmpty()) new ClosedOpportunities().createContracts(won);
```

```apex
// State-based domain class instead of scattered record-type checks
public with sharing class PartnershipOpportunities {
    private final List<Opportunity> opps = new List<Opportunity>();
    public PartnershipOpportunities(List<Opportunity> all) {
        for (Opportunity o : all) if (o.RecordType.DeveloperName == 'Partnership') opps.add(o);
    }
    public void notifyNewOwner() { /* logic for partnership opps only */ }
}
new PartnershipOpportunities(opps).notifyNewOwner();
```

## Recommended internal libraries

| Concern | Library | Why |
| --- | --- | --- |
| Trigger handlers | **Trigger Actions Framework** (Mitch Spano) | Each action is a small class → easier tests, fewer merge conflicts, config-driven order; group action classes in feature folders to offset cohesion cost. |
| Logging / observability | **Nebula Logger** | `System.debug()` is fine for dev profiling but the worst for prod support; Nebula spans Apex, LWC, Flow, integrations. |
| Feature flags / continuous delivery | **feature-flags** | Keep the integration branch always deployable; hide unfinished features behind a CMDT/custom-permission toggle instead of commenting out or reverting. (Apex + LWC only — can't flag config metadata.) |
| Selectors / SOQL | **SOQL Lib** | A deep, general-purpose query API replacing shallow per-object selectors; cheapest way to mock queries. |
| General utilities | **Apex Libra** | Collections, picklist helpers, mocking, HTTP callouts. |

Treat libraries that embody AWAF principles as part of the framework itself. Adopt only those showing active, ongoing support, a responsive community, **multiple contributors** (avoids a single point of failure), and a production track record — and only when they align with these principles, not merely for convenience. External libraries carry real risk (maintainer abandonment, blocking bugs you can't fix) and enterprise approval is harder in this ecosystem, so adopt deliberately.

## Deploying Apex (continuous delivery)

- Use a **simple branching strategy** (Git Flow is a sufficient, lighter alternative to heavyweight DevOps-vendor models). Avoid strategies that cause a branch explosion that makes the repo a nightmare to manage.
- **Keep the integration branch always deployable.** Don't park unfinished or broken code there — hide work-in-progress behind feature flags (see the library table above) so it can deploy disabled and be removed at launch, instead of commenting code out or reverting.
- Apex tests are part of every deployment; the testing strategy in `testing-and-mocking.md` (fast unit tests + a few integration tests) is what makes a fast, reliable CI pipeline feasible.

## Review checklist

- Metadata organized by feature/business-unit folder (screaming architecture), or dumped in default per-type folders?
- A god `XService`/`XSelector`/`XDomain` accumulating multiple business units' logic for one object?
- Core logic invocation-agnostic (plain objects, no `Trigger.new`), or welded to trigger context? Trigger handler only routing, with bulk logic in core classes?
- Filtering causing hidden coupling-at-a-distance (core silently assumes pre-filtered input)? Should it move onto the core class?
- Meaningful states modeled as cohesive classes, or scattered `if`s? A class per trivial state nobody needs (YAGNI)?
- `System.debug` used for prod support (should be a logger)? Unfinished features hidden behind feature flags so the branch stays deployable?
- Exceptions handled at entry points; is letting some bubble acceptable here?

## Nuances

- AWAF is intentionally incomplete and non-prescriptive — principles, not "put it here." It complements FFLIB; it need not replace it.
- A single domain class per object is acceptable for a *very small* domain — the god-class problem only emerges with multiple use cases/business units.
- The functional-core/imperative-shell *structure* is rejected (shell mirrors core → high coupling); its inside-out *insight* is kept.

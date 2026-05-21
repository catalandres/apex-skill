# Software Design Principles (SOLID, DRY, YAGNI)

Principles are *aspirations and properties to design toward*, not laws — avoid the word "violation." Their creators were human and changed their minds over time. Hold them lightly; let the realistic rate and impact of change decide which apply. Do **not** scour the codebase looking for places to bolt them on.

## SOLID

**SRP — Single Responsibility.** Group code that changes for the *same reason* (or serves the *same persona/business unit*); separate code that changes for different reasons. Split a module only when it genuinely serves distinct contexts *and* is likely to change often. Premature splitting has its own cost.

**OCP — Open/Closed.** Design modules open to extension (add new code) and closed to modification (don't edit core logic) — *only where variation is genuinely likely*. Implement via polymorphism (strategy / template method): add a subclass rather than edit a switch. Do **not** apply OCP to stable logic — a 2-branch switch unchanged in 10 years should stay a switch. OCP mostly pays off for reusable library authors.

**LSP — Liskov Substitution.** Any implementation must be usable wherever its base type is expected without changing behavior. Treat the need for `instanceof` type-narrowing as an LSP smell — it means a subtype breaks the base contract. The fix is upstream (reconsider the inheritance or the base design), not papering over it with type checks (which also breaks OCP).

**ISP — Interface Segregation.** Keep interfaces small, specific, and where possible optional, so implementers don't depend on what they don't use. (Model after Apex batch: core `Database.Batchable` + optional `Database.Stateful` / `Database.RaisesPlatformEvents`.) Bundling unused methods leads to bypass logic, which then also breaks LSP.

**DIP — Dependency Inversion.** High-level policy must not depend on low-level detail; both depend on an abstraction. Define the interface from the *caller's (policy's) needs*, not as a mirror of an existing utility's methods. **DIP achieves little on its own — pair it with dependency injection** (constructor + interface). Without DI it's a cosmetic separation: the detail still defines *how* and can still break the policy. Don't over-apply it at the expense of genuinely reusable utilities.

```apex
// Bad — high-level policy depends directly on a low-level utility, and on `new`
public class CustomLeadConversion { private LeadConversionUtil utils = new LeadConversionUtil(); }

// Good — policy declares the contract IT needs; detail implements it; inject it
public class CustomLeadConversion {
    public interface IConversionRules { List<String> mappableFields(); }
    private final IConversionRules rules;
    public CustomLeadConversion(IConversionRules rules) { this.rules = rules; }
}
```

## DRY — but not too much **[precedence]**

Each piece of *knowledge* should have one authoritative representation. But **tolerate duplication until you've seen it ~2–3 times** and genuinely understand the abstraction. A *wrong* abstraction is far costlier to unwind than a little duplication, because it forces all clients into a contract they don't need. Beware that a pervasive shared helper (e.g. a `Collection` utility) couples to the entire codebase — weigh that.

## YAGNI

Don't build features or abstractions "just in case." Let concrete evidence of need drive design. YAGNI is DRY's counterweight: only deduplicate when you have real evidence of repeated need *and* understand the abstraction. Resolve the DRY/YAGNI tension with evidence, not anticipation.

## Design errors out of existence

Prefer redefining semantics so an edge case simply isn't one, over adding an error-handling path. Every catch block / guard clause interrupts the happy path and adds cognitive cost. Example: DML on an empty list is a platform no-op, so callers never need a size guard or try/catch around it. This lens is most powerful where *you* control the API's semantics.

## Review checklist

- **SRP:** Does this module serve multiple personas whose changes could break each other / change for different reasons?
- **OCP:** Is there real evidence this logic varies? If stable, is someone over-engineering a strategy pattern?
- **LSP:** Any `instanceof`/type-narrowing? Does a subtype break behavior expected of the base? Is inheritance even right here?
- **ISP:** Fat interface forcing unused methods?
- **DIP:** Does a high-level policy `new` up or directly reference a concrete low-level class? Is the abstraction shaped by the caller's needs? Is real DI present, or is DIP cosmetic?
- **DRY:** Is this deduplication based on ≥2–3 real occurrences and a clear abstraction, or speculative? How much does the shared module couple together?
- **YAGNI:** Built for an evidenced requirement, or "just in case"?
- **Errors out of existence:** Could this guard/catch be removed by redefining the API semantics?

## Nuances

- SRP is deliberately fuzzy (it's been redefined several times); the same class can be argued both ways depending on the definition you pick.
- SOLID's grouping is partly a memorable-acronym accident — arguably-important principles didn't make the cut. Don't over-privilege it.

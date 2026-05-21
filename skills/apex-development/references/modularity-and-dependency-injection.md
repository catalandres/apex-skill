# Modularity, Coupling, Cohesion & Dependency Injection

A "module" is any unit of logic: method, class, library, sfdx folder, or package. Modularity exists for one reason — **reduce complexity** so a developer faces only a fraction of the system at once.

## Modularity, coupling, cohesion

1. **Make modules *somewhat* general-purpose and deep.** General-purpose modules make few assumptions about callers, satisfy many uses, and keep a simple interface over powerful functionality. Special-purpose methods bloat the interface and deliver little (shallow). But don't over-generalize either — if a requirement is two functions, write the two functions. ("Somewhat" is deliberately fuzzy.)
2. **A module must not know too much about its surroundings.** If a method "knows" about concepts owned by other modules, that's information leakage. (A `Date` helper should never have `setFieldToToday('Processed__c')` — it would need to know your custom fields, FLS, field types exist.)
3. **Maximize cohesion: every element of a module serves one unifying purpose.** A cohesive module is hard to split sensibly. A generic `Utils` grab-bag is low cohesion = shallow.
4. **Use cohesion to shorten the distance between coupled elements.** Coupling *within* one module (close, obvious) is far better than coupling *across* modules (far, hidden). Cohesion limits the blast radius of the coupling that must exist.
5. **Minimize the *degree* of coupling — especially to things likely to change.** Some coupling is unavoidable and fine. It becomes dangerous only relative to the *rate, likelihood, and impact* of change. Coupling to a stable concept is fine; to a volatile one, dangerous. (`getOpptyId()` → `getOpportunityId()` is "tight" but a trivial find/replace; renaming a picklist value `Closed Won` is "tight" and catastrophic — judge by impact, not reference count.)
6. **Couple to interfaces/contracts, not concrete implementations**, so a new implementation needs no edits (Open/Closed).
7. **Split a module only if the split reduces overall complexity.** Splitting has real costs: more modules to find/own, glue code, hidden relationships, duplication. Keep behaviors together when they share data and are always used together, serve a similar purpose, or can't be understood apart.
8. **Treat sfdx folders as modules.** Group all of a feature's metadata (Apex, fields, validation rules, LWC) into one feature/business-unit folder, not the default per-type folders — this makes inevitable coupling *obvious* (high cohesion).
9. **Recognize invisible coupling.** Two classes with no metadata reference can still be coupled by a shared underlying abstraction — a requirement change forces both to change. (Kent Beck: two elements are coupled if changing one requires changing the other.)
10. **Mind the low-code cohesion tradeoff.** Spreading one requirement across fields + validation rules + flows + Apex maximizes coupling and minimizes cohesion (you learn things were related only when something breaks). One Apex class maximizes cohesion but can reduce admin flexibility. Balance consciously.

```apex
// Bad — special-purpose, knows about custom fields, shallow, leaks info
DateUtil.setFieldToToday(order, 'Processed_Date__c');
// Good — general-purpose, deep, no assumptions about caller intent
order.Processed_Date__c = Date.today();
```

## Dependency Injection

DI is simple; knowing *when* to use it is the hard part. DI removes a class's responsibility for creating the objects it depends on. It builds on interfaces, polymorphism, and Inversion of Control.

1. **A dependency is any object a class needs to do its job** — including subtle ones. An inline SOQL query depends on the query engine *and* on specific fields/objects (the class won't deploy if `Processed__c` doesn't exist).
2. **Inject via the constructor (or method) to remove knowledge-based coupling** — the consumer no longer needs to know how to construct the dependency.
3. **Hide it behind an interface to remove metadata-based coupling** — the consumer depends only on the contract, so the implementation can be swapped, mocked, or deployed in a separate package.
4. **DI does not eliminate all coupling.** Classes remain *conceptually* coupled by shared business purpose, and the consumer still depends on the *correctness* of whatever is supplied. Coupling is a spectrum.
5. **Distinguish infrastructure from domain-specific dependencies.** Infrastructure (logging, DML, async, callouts) is cross-cutting and changes for unrelated reasons → strong DI candidate. Domain-specific dependencies share the consumer's purpose → usually hard-code them.
6. **Inject at boundaries.** A boundary is where control hands off to another system/domain ("whatever happens, happens"): callouts, `Database` DML (it fires triggers/flows/validation/duplicate rules), external APIs. Mocking a boundary isolates *your* bug from *theirs*. Not every interaction is a boundary — `DateTime`/`System` collaborating on a calculation is simple collaboration; don't inject it.
7. **`Database` is always a DI candidate** (to enable fast tests — see `testing-and-mocking.md`).
8. **Prefer hard-coding (direct `new`) for simple, variation-free, easy-to-instantiate utilities.** "Hard-coding a dependency" is a legitimate design choice — distinct from the bad hard-coding of IDs/secrets/magic numbers.
9. **DI moves construction somewhere — decide where.** Either a designated core/orchestrator/trigger-handler owns the concrete instantiation (limiting coupling scope), or use late binding.
10. **Use late binding for maximum decoupling:** `Type.forName(name).newInstance()` builds a class from a string (from Custom Metadata, user pref, API), so concrete class names appear nowhere in code — enabling independently deployable packages and runtime swapping. **Validate the name first** (query `ApexTypeImplementor` to confirm it's a concrete class implementing the target interface) to avoid runtime exceptions.

### Inject when ANY holds

Real boundary (control handoff) · you want to test your logic in isolation with a dummy · variations exist or provably will · runtime swapping by config/user pref · splitting into separate sfdx packages · the dependency is `Database`.

### Hard-code when ALL hold

Simple utility, no variation · no concrete evidence a variation will ever exist (YAGNI) · simple to instantiate · simple interaction, no boundary.

```apex
// Bad — knowledge + metadata coupling; can't swap or mock
public class MassConversion { private Logger logger = new Logger(); }

// Good — depends on an interface, injected
public class MassConversion {
    private final ILogger logger;
    public MassConversion(ILogger logger) { this.logger = logger; }
}

// Good — inject a boundary (method injection) so tests supply a mock
public static void importContacts(IGitHubApi gh) { insert (List<Contact>) gh.fetch(URL); }
```

## Review checklist

- Does a method/class know about concepts owned by another module (leakage)?
- Is the interface simple while functionality is powerful (deep), or complex while doing little (shallow)?
- Would splitting/merging these two behaviors reduce or increase overall complexity? Are all elements serving one purpose?
- Is feature metadata grouped in one sfdx folder, or scattered?
- For each dependency: how likely and impactful is a change to the thing depended on? Coupled to a contract or a concrete class? Any hidden coupling via a shared abstraction?
- Is this dependency infrastructure (inject) or domain-specific (probably hard-code)? A real boundary, or mere collaboration?
- Injecting something trivial that should just be `new`'d (over-engineering)? For late binding, is the class name validated before `Type.forName`?

## Nuances

- Sometimes the right answer is *less* modularity — concise inline logic, move on.
- Injecting everything is over-engineering. DI doesn't decouple shared business purpose, nor guarantee a correct implementation. Late binding adds runtime-error risk — use only when you need maximum flexibility.
- DI, Inversion of Control, and late binding are independent ideas commonly combined. IoC = the consumer defines the interface it needs; you can do DI without IoC.

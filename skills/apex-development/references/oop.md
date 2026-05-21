# Object-Oriented Programming in Apex

OOP is one paradigm, not inherently superior to procedural or functional. Reject the dogma that every class must model a "real-life object." Think of a class as a **concept** that honors individuality, modularity, and encapsulation. Use OOP machinery (inheritance, interfaces, abstract classes) only when a real requirement demands it — don't scour the codebase for places to apply it.

## Rules

1. **Model classes as concepts, not necessarily real-world objects.** `Math`, `LeadConversion`, even a focused utility grouping are legitimate concepts. Forcing every operation onto a "real" entity produces unnatural designs.
2. **Static when there is conceptually one of something with no state; instances when you need DI or mocking.** There's one database, so `Database.insert(...)` is rightly static. Only injectable, instantiable objects can be swapped for test doubles.
3. **Encapsulate: hide internal state and helpers; expose the minimal interface.** A class that leaks its internals is a shallow / leaking abstraction.
4. **Expose behavior, not raw data.** Prefer meaningful operations over naive getter/setter pairs — get/set is *artificial* encapsulation: it still advertises the private field and lets callers read/write it freely. Use accessors only when you genuinely need logic on read/write.
5. **Favor composition ("has-a") over inheritance.** Composition makes dependencies explicit (constructor-injected) and swappable for mocks; inheritance forces the subclass to absorb the parent's entire surface and hides where behavior comes from.
6. **Use inheritance only on a true "is-a" with shared behavior AND specialized variation, fully in Apex.** If you can't honestly say "a B *is an* A," it's the wrong relationship. Inheritance's purpose is reuse + specialization + enabling polymorphism; absent variation, it's over-engineering.
7. **Interface = a contract without shared code.** Use it for polymorphism/strategy/DI/mocking. Keep interfaces tiny (often a single method).
8. **Abstract class = shared implementation + a forced subclass contract** (the union of a base class and an interface). This is the **Template Method** pattern: the base defines the overall algorithm and centralizes boilerplate (e.g. a governor-limit check); abstract methods let subclasses fill in the specific steps, so dozens of subclasses don't each copy the boilerplate.
9. **Use polymorphism to eliminate `if/else`/`switch` chains over types.** Each branch that is "a variation of one process" is a signal for an interface/abstract class with one subclass per branch.
10. **Declare variables/parameters as the base type or interface, not the concrete type** — concrete-type references defeat the point of polymorphism.

## Patterns

```apex
// Bad — artificial encapsulation: still leaks the field and allows arbitrary writes
public class BankTransaction {
    private Integer amount;
    public Integer getAmount() { return amount; }
    public void setAmount(Integer a) { this.amount = a; }
}
// Good — expose meaningful behavior
public class BankTransaction {
    private Integer amount;
    public void increase(Integer by) { this.amount += by; }
    public String formatted() { return '$' + amount; }
}
```

```apex
// Bad — inherits all of Logger's surface; behavior origin unclear
public class MassConversion extends Logger { public MassConversion() { super.log('start'); } }
// Good — "has-a" logger, injected; explicit, mockable
public class MassConversion {
    private final ILogger logger;
    public MassConversion(ILogger logger) { this.logger = logger; logger.log('start'); }
}
```

```apex
// Good — abstract class as Template Method: boilerplate once, specifics in subclasses
public abstract class AutoQueueable implements Queueable {
    public void execute(QueueableContext ctx) {
        doExecute(ctx);
        if (underLimit() && shouldRunAgain()) System.enqueueJob(this);
    }
    protected abstract void doExecute(QueueableContext ctx);
    protected abstract Boolean shouldRunAgain();
    private Boolean underLimit() { return Limits.getQueueableJobs() < Limits.getLimitQueueableJobs(); }
}
```

## Review checklist

- Is a class forced into a "real-world object" shape when it's really a concept or a group of functions?
- Static where it should be an instance (needs DI/mocking), or vice versa?
- Public getters/setters exposing raw fields where a behavioral method fits better?
- Inheritance where composition would make dependencies explicit and testing easier? Does it pass the "is-a" test, or is it just code reuse (composition's job)?
- Fat interface that should be split? A type `switch`/`if-else` where each branch is a process variation (polymorphism candidate)? Duplicated algorithm skeletons across siblings (abstract-class candidate)?
- Variables pinned to concrete classes instead of the base/interface type?
- Was OOP machinery added because a requirement demanded it, or to "use OOP"?

## Nuances

- A Salesforce object is both a DB table *and* an OOP object: every SObject inherits behavior (`clone`, `get/put`, `addError`, `toString`) and supports polymorphism — a free ORM other languages lack.
- Interfaces cannot share code — that's the deciding line vs. abstract classes. Need reuse + a contract → abstract class.
- Static classes are fine despite "everything is an object" dogma. Pragmatic utility groupings are legitimate, but guard against a `Utils` class becoming a dumping ground.

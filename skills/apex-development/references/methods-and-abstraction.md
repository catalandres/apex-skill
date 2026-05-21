# Methods & Abstraction

Covers "doing one thing", boolean parameters, design patterns, method length, deep modules, and subtasks.

## Doing one thing = one level of abstraction

"One thing" does **not** mean one operation. A method may run several steps as long as they all sit at the *same* level of abstraction. The defect is *mixing* levels — high-level orchestration sitting beside low-level detail (crypto, math, string parsing, HTTP request building).

Run new logic through three questions; "yes" to any means extract it:

1. Is this at a different level of abstraction than its surroundings?
2. Should this be reusable elsewhere?
3. Can I test this in isolation more easily if it stands alone?

```apex
// Bad — orchestration mixed with a low-level password algorithm
public static User createUser(String first, String last, String username) {
    User u = setDefaults(first, last, username);
    insert u;
    String chars = '12345abcdef...'; String pwd = '';
    while (pwd.length() < 8) { /* Crypto + Math indexing */ }
    System.setPassword(u.Id, pwd);
    return u;
}

// Good — the low-level concern lives behind its own deep API
public static User createUser(String first, String last, String username) {
    User u = setDefaults(first, last, username);
    insert u;
    System.setPassword(u.Id, Password.generate());
    return u;
}
```

## Method length is a side effect, not a goal **[precedence]**

Short methods *result* from good design; they are not the objective. Never split a method just to hit a line count — mechanical fragmentation can *raise* total cognitive load and scatter logic. (Treat any "max N lines / extract over 40 lines" guidance as a smell worth a second look, not a law.)

Split a method only when the split does real work:

- **Simplify the interface** callers depend on.
- **Hide information** callers shouldn't know.
- **Make room for a "why" comment** (a one-line method gives a signature-level comment space to breathe).
- **Give a repeated/ambiguous expression a name.**
- **Separate a true subtask** (see below) or **enable isolated testing**.

A **longer coordinator method is good** when its job is to sequence subtasks into one readable flow — it doubles as order-of-execution documentation. Don't shred it into pass-through one-liners.

## Deep vs. shallow modules

Make consumer-facing methods **deep**: a simple interface hiding powerful functionality (e.g. `Limits.getDmlStatements()`). **Shallow** modules force callers to wire several low-value calls together in a required order — that increases coupling and complexity. "Powerful" ≠ "does many things": a deep method can do exactly one thing and still deliver large value.

Internal helpers of a deep method may be small and private — that's fine. But beware extracting two helpers that only work when called together in a fixed order: each is shallow and the pair creates coupling. Sometimes inlining into one cohesive method is better.

```apex
// Bad — shallow: caller must know the ordering and call several pieces
QuotaTracker t = new QuotaTracker(QuotaType.DML);
t.start(); /* work */ t.stop();
Integer used = t.getValue();

// Good — deep: powerful result behind one call
Integer used = Limits.getDmlStatements();
```

## Subtasks should be separate methods — when they're truly subtasks

Extract a piece into its own method only if it is a genuine subtask: it stands on its own, is understandable from its signature, and needs no intimate knowledge of the parent. If you must flip between helper and parent to understand either, you split at the wrong boundary. Make subtasks general-purpose: pass in what they need, return a result — don't rely on state the parent happened to set up.

```apex
// Bad — helper secretly depends on parent context; can't be read alone
private static User setDefaults(String firstName, String lastName, String username) {
    User u = new User();           // parent expected a fresh User here
    u.FirstName = firstName; u.LastName = lastName;
    u.TimeZoneSidKey = 'America/Los_Angeles';
    return u;
}

// Good — takes what it needs, returns a result, readable in isolation
private static User addDefaultFieldValues(User user) {
    user.TimeZoneSidKey = 'America/Los_Angeles';
    user.LocaleSidKey = 'en_US';
    user.EmailEncodingKey = 'UTF-8';
    return user;
}
```

## Boolean parameters

A boolean parameter is acceptable **only when all hold**: (a) it enhances the method's main behavior, (b) it's at the same abstraction level, (c) it's the *only* boolean, and (d) it's clearly named. A boolean that introduces an unrelated concern (e.g. `insert(records, writeToLog)`) is wrong — logging is a different concern at a lower level.

- If a boolean only affects one method, prefer splitting into two named methods (`insertPartial` / `insertAtomic`) — *unless* that explodes an already-overloaded API surface (the platform `Database` class keeps `allOrNone` as a boolean for exactly this reason — a legitimate tradeoff).
- For 2+ options, never pass multiple positional booleans (`Database.insert(records, false, AccessLevel.USER_MODE)` is unreadable at the call site). Use an **enum**, an **options object**, or a **fluent builder**. An options object is fine even if its members are individually low-level — "options" sits at the method's abstraction level.
- Treat any parameter that selects between behaviors (including an enum) as boolean-like. Replace string mode flags with enums (typo-proof, no string-manipulation concern), and pair with `switch`.

```apex
// Bad — mystery call site
Database.insert(accounts, false, AccessLevel.USER_MODE);

// Good — fluent: each option is self-describing
new DML().records(accounts).allowPartialSuccess(false).asUser().insertRecords();
```

## Replacing a growing switch with Strategy

When a `switch`/`if-else` over a type or enum must be edited every time a case is added, consider the **Strategy pattern** (Open/Closed: open for extension, closed for modification). Apex has no first-class functions, so the idiom is an interface + one class per behavior + a `Map<Enum, Interface>` dispatch table. Don't apply Strategy to small, stable switches — that's over-engineering.

```apex
public interface DMLExecutable { void execute(List<SObject> records, Boolean allowPartial); }
public class InsertOperation implements DMLExecutable {
    public void execute(List<SObject> records, Boolean allowPartial) { Database.insert(records, allowPartial); }
}
Map<Operation, DMLExecutable> strategies = new Map<Operation, DMLExecutable>{
    Operation.INSERTS => new InsertOperation(), Operation.UPDATES => new UpdateOperation()
};
// adding an operation never edits execute()
strategies.get(this.operation)?.execute(this.records, this.allowPartialSuccess);
```

## Review checklist

- Does a method mix orchestration with low-level detail (crypto/parsing/HTTP/string-building)?
- Was a method split for a real reason, or just to be short? Are extracted helpers understandable from their signature alone, or do they secretly depend on parent state?
- Is a consumer-facing method deep (simple interface, powerful result) or shallow (caller wires pieces in a required order)?
- Any boolean parameter that fails the four conditions? Any row of positional `true,false`? Any string mode flag that should be an enum?
- Is a `switch` edited on every new case (Strategy candidate)? Conversely, is Strategy/builder machinery used where a plain `if` would do (over-engineering)?

## Nuances

- "Methods do one thing" is a guideline; in complex domains (e.g. DML) one thing legitimately requires many sub-things.
- Boolean parameters are not banned — the "never use them" orthodoxy is too rigid.
- Both failure modes are real: too few abstractions *and* too many. Let the complexity of the requirement set the structure.

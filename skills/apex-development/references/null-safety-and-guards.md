# Null, Validations & Guard Clauses

Many Apex validations exist only because of confusion between null and empty. Clear that up and most defensive code disappears.

- **Null** = no object / explicitly `null`. Calling any method on it throws an NPE.
- **Empty** = an allocated object containing nothing. Acting on it is safe (no NPE).

## Rules

1. **Use `?.` (safe navigation) sparingly.** It avoids one NPE but returns `null`, often just relocating the NPE a few lines down. It does nothing *useful* with null.
2. **A boolean `?.` expression needs explicit comparison.** `if (x?.contains('y') == true)` — because `if(null)` throws but `if(null == true)` is valid.
3. **Prefer a guard clause over `?.`.** Exit early on null so every line below is guaranteed non-null — this removes redundant checks instead of deferring them.
4. **Use `??` (null-coalescing) for defaults** — unlike `?.`, it does something useful with null. Combine them: `cont.MailingCity = acct?.BillingCity ?? 'Default';`.
5. **Validate strings with `String.isBlank` / `String.isNotBlank`** (covers null, empty, and whitespace), not `!= null && != ''`. (And use `&&`, not `&`.)
6. **Don't defensively null-check a generic Boolean.** An uninitialized `Boolean` is null and `if(nullBoolean)` throws — that's *desirable*: it surfaces a real bug. Swallowing it with `!= null` hides whether you took a branch because the value was false or because it was null. (DB-queried checkbox fields are always true/false — no check needed.)
7. **Check `containsKey` before `get` on a map you didn't build.** `get` on a missing key returns null; chaining a method on it throws. Exception: iterating a map's own `keySet()` (e.g. a map built from a SOQL result) — the key is guaranteed present.
8. **`!list.isEmpty()` before DML — for CPU, not correctness.** DML on an empty list is safe and free of DML limits, but letting Apex no-op it natively costs ~10x more CPU than checking yourself. Prefer `!list.isEmpty()` over `list.size() > 0` (reads as intent). Centralize this in a DML wrapper so it's consistent.
9. **Don't null-check a list you instantiated yourself** in the same method — it can't be null unless a bug made it so, and `if (x != null)` with no `else` would silently skip the DML and hide that bug. **[precedence]** Let the NPE surface so you can find the root cause. (Exception: managed packages shipped to customers — there you must avoid NPEs, so this flips.)
10. **Do guard a list/parameter passed *into* your method** — as early as possible, fail fast with a clear exception rather than running 15 lines and then hitting the problem.
11. **Use guard clauses to flatten nesting.** Invert each condition and `return` early. Stack guard clauses at the top; don't scatter returns through the body (scattered returns make exit points impossible to reason about).
12. **For pure validation predicates, prefer a single-return accumulator** (set a flag, return once) over many scattered `return false`.
13. **Return `null` for a single-record finder that finds nothing** (mirrors `Map.get`; not-found is usually not exceptional). **Return an empty list, never null, from collection methods** (mirrors SOQL). Throw only for genuinely exceptional conditions. Don't return a fake empty sObject to signal "not found" — it forces callers to mix abstraction levels and breaks when default field values load.
14. **Validate parameters in a separate method** — validation is a lower abstraction level; isolating it keeps the parent at one level.

## Patterns

```apex
// Bad — ?. relocates the NPE; needs awkward == true; verbose null defaulting
String name = user?.username;
if (name?.contains('@acme.io') == true) { }
if (acct != null && acct.BillingCity != null) cont.MailingCity = acct.BillingCity; else cont.MailingCity = 'NA';

// Good — guard clause makes everything below non-null; ?? for the default
if (user == null) return;
if (user.username.contains('@acme.io')) { }
cont.MailingCity = acct?.BillingCity ?? 'NA';
```

```apex
// Bad — null-check on a self-made list hides bugs; size()>0 is noise; no else = silent skip
List<Account> accts = [SELECT Id FROM Account];
if (accts != null && accts.size() > 0) update accts;

// Good — empty check for CPU; trust non-null (we made it); isEmpty() reads clearly
List<Account> accts = [SELECT Id FROM Account];
if (!accts.isEmpty()) update accts;

// Good — fail fast on a passed-in parameter
public void notifyOwners(List<Account> accounts) {
    if (accounts == null) throw new IllegalArgumentException('accounts cannot be null');
    /* ... */ update accounts;
}
```

```apex
// Bad — main logic buried 5 levels deep
if (a != null) { if (String.isNotBlank(a.Industry)) { if (a.AnnualRevenue > 100) { /* work */ } } }

// Good — stacked guard clauses, flat body
if (a == null) return;
if (String.isBlank(a.Industry)) return;
if (a.AnnualRevenue <= 100) return;
/* work */
```

## Review checklist

- Validation that exists only because of null-vs-empty confusion?
- `?.` that merely defers an NPE where a guard clause is cleaner? Boolean `?.` without `== true`?
- Manual `!= null && != ''` instead of `String.isBlank/isNotBlank`? Defensive null-check on a generic Boolean (hiding a bug)?
- `get` on a map without `containsKey` (and not iterating its own keySet)?
- Missing `!isEmpty()` before DML (CPU)? `size() > 0` instead of `!isEmpty()`?
- Null-check on a self-instantiated list (unneeded, hides bugs) vs. missing guard on a passed-in parameter (needed)? Any `if (x != null)` with no `else` that silently skips work?
- Nested ifs that should be guard clauses? Returns scattered through the body?
- Finder returns appropriate null (single) / empty list (collection)? Any fake empty sObject as a "not found" signal?

## Nuances

- `?.` is rarely the right tool (it just delays NPEs); `??` is genuinely useful.
- The "let the NPE happen" advice is for in-house code where a prod NPE is a chance to fix a root cause — it inverts for managed packages.
- The empty-list check is purely a CPU optimization; the aesthetic preference would be to skip it, but the measured ~10x cost at scale wins.

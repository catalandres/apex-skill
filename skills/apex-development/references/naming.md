# Naming

Good names are the cheapest readability win and a proxy for good design. Naming pain usually signals *design* pain — if you can't name it, the concept is probably muddled. Names matter, but don't spend more than an hour agonizing; team consistency beats the perfect word.

## Rules

1. **Name collections by what they hold, pluralized — not by their type.** `accountList`/`accountSet` → `accounts`. The List-vs-Set choice is an implementation detail; the name should survive a type change. (We don't write `isActiveBoolean`; same logic.)
2. **Maps are the one place type-in-name helps.** Use `valuesByKey`: `Map<Id, Account>` → `accountsById`. Nested: `Map<Id, Map<Id, Contact>>` → `contactsByIdByAccountId`. Singular vs plural (`accountById` vs `accountsById`) is a team call — pick one, be consistent.
3. **Distinguish multiple same-typed collections by meaning:** `partnerAccounts`, `inactiveAccounts`, `uniqueAccountIds` (a Set chosen for uniqueness).
4. **Hide non-trivial boolean logic behind a named concept** — a variable or method, the way a formula checkbox field hides its formula behind a label.
5. **Break large boolean expressions into named sub-booleans**, then combine, so the `if` reads like English.
6. **Name booleans as a question/assertion, consistently:** choose one team-wide form (`hasNameChanged` vs `nameHasChanged`) and use it everywhere.
7. **Make names reveal intent so comments become unnecessary:** `String cs = 'Active'; //conversion status` → `String conversionStatus = 'Active';`. Add lifecycle qualifiers when relevant: `initialConversionStatus`.
8. **Same-typed parameters must encode how they differ.** `o1, o2` → `oldOpp, newOpp` (trigger context) or `parentOpp, childOpp` (relationship). `opportunity1` is long *and* meaningless — that's worse, not better.
9. **Keep names true as requirements change.** If `allContacts` now holds only recent ones, rename to `recentContacts`. Stale names lie.
10. **Don't rely on cryptic suffixes or tribal knowledge** (`File_t` for "test stand-in"). Prefer self-explaining terms.
11. **PascalCase classes, camelCase variables/methods.** Methods start with a verb (`get`, `create`, `process`, `validate`, `is`, `has`, `can`).
12. **Never name a variable the same as its custom class type** — `TwilioAPI TwilioAPI = ...` breaks static-vs-instance resolution. Use `TwilioAPI api = new TwilioAPI();`.
13. **Use pronounceable, searchable names.** `crt`, `oliCrtDt` can't be said aloud in standup. Replace repeated literals with greppable named constants.
14. **Use the platform's established problem-domain names.** Trigger handler `afterUpdate(oldAccounts, newAccounts)`, not invented cleverness like `AccountRecordsProcessor.processAfterModification`.
15. **Scale naming effort to scope.** A loop `i` is correct and conventional. But name a short-lived variable carefully when its impact is large — a bare `Boolean a` passed to `Database.insert(records, a)` should be `allowPartialSuccess`.
16. **Eliminate magic numbers** with named constants or, better, platform APIs: `Limits.getQueries() < 100` → `Limits.getQueries() < Limits.getLimitQueries()` (adapts to sync/async limits).

## Patterns

```apex
// Bad — type baked in; arbitrary map name; opaque inline condition
List<Account> accountList;
Map<Id, Account> accountMap;
if ((!String.isBlank(a.Website) && a.IsActive) && (a.BillingCountry == 'US' || a.BillingCountry == 'CA')) { }

// Good — plural collection; valuesByKey map; named concepts read like English
List<Account> accounts;
Map<Id, Account> accountsById;
Boolean hasRequiredFields = !String.isBlank(a.Website) && a.IsActive;
Boolean isNorthAmerica    = a.BillingCountry == 'US' || a.BillingCountry == 'CA';
if (hasRequiredFields && isNorthAmerica) { }
```

```apex
// Bad — same-typed args give no clue; magic number
Boolean changed(Opportunity o1, Opportunity o2) { return o1.Amount != o2.Amount; }
if (Limits.getQueries() < 100) { }

// Good — names encode the relationship; intent-revealing, context-adaptive
Boolean amountChanged(Opportunity oldOpp, Opportunity newOpp) { return oldOpp.Amount != newOpp.Amount; }
if (Limits.getQueries() < Limits.getLimitQueries()) { }
```

## Review checklist

- Collection variables embed their type (`...List/...Set`)? Maps not named `valuesByKey`?
- Non-trivial boolean inline instead of behind a named variable/method? Boolean names inconsistent in form?
- Same-typed params/vars that don't say how they differ (old/new, parent/child)?
- Names that no longer match what the code holds? Cryptic abbreviations or tribal suffixes?
- Class PascalCase / variable camelCase respected? Any variable named identically to its class?
- Magic numbers that should be constants or `Limits.getLimit*()` calls?

## Nuances

- The singular/plural map debate is genuinely unsettled — both readings are defensible. Decide as a team.
- Plural sObject *class* names (`Accounts`, `Opportunities`, the FFLIB convention) read like list variables — avoid them for that visual collision.
- Bad names usually mean bad design — fixing the design often makes the good name obvious.

# Comments & ApexDoc

Both extremes are wrong. "Comments always lie" is false (any construct — names, params, logic — can drift; the fix is discipline). "Code is fully self-documenting" is also false (names can't convey project purpose, domain, platform constraints, or prior design decisions). Strive for self-documenting code, accept its limits, and keep comments in sync with the code they describe.

## Rules

1. **Prefer the "why" / "why-not" comment — the highest-value kind.** Explain a non-obvious decision driven by performance, governor limits, an Apex quirk, or a platform limitation. A "why-not" comment stops a future dev from "fixing" a deliberate, unusual choice.
2. **Use a reference comment (a link) instead of transcribing externally-imposed facts** (e.g. a Salesforce API limit). Point to the official doc.
3. **Add an "aha" comment when you finally decode hard logic** — write what you wish you'd known 15 minutes earlier. But if the code can be made clear and is well-tested, refactor instead.
4. **Delete dead code — never comment it out "just in case".** Version control is the history. Commenting out code is clutter and signals doubt in your own decision.
5. **Use feature flags, not commented-out blocks, for in-progress code** that ships alongside ready code — it deploys safely disabled and is removed at launch.
6. **Don't write ApexDoc that restates the signature** — `@param acc The account` over `insertAccount(Account acc)` is pure noise that drifts.
7. **Reserve ApexDoc for libraries with many/external consumers**, where IDE hover docs genuinely help. **[precedence]** This overrides the common "ApexDoc on every public method" rule — unless the project mandates it, in which case follow the project.
8. **Delete planning/scaffolding comments once the code is written** (unless one has become a legitimate why/reference comment).
9. **To-do comments are acceptable** for minor, evolving work — not everything needs a ticket. Keep them from rotting.
10. **A "this code hurts" comment is a useful signal** of a painful area — but prefer raising and refactoring it.
11. **Prefer in-context comments over external docs (Notion/Confluence) for implementation details;** reserve external docs for high-level architecture. Both drift; in-context is closer to the code.

```apex
// Bad — restates the signature; will drift
/** Inserts an account. @param acc the account @return the id */
public static Id insertAccount(Account acc) { insert acc; return acc.Id; }

// Good — explains a non-obvious WHY tied to a platform constraint
// MetadataComponentDependency doesn't return dependents for these types, so we query manually.
private static Boolean lacksDependencyApiSupport(String type) {
    return new Set<String>{'Flow','EmailTemplate','CustomField'}.contains(type);
}

// Good — reference comment instead of copying the limit's prose
// Platform cap, not ours: see developer.salesforce.com docs for readMetadata.
private static final Integer MAX_READMETADATA = 10;
```

## Review checklist

- Does the comment explain *why* (constraint, rationale, why-not), or just restate *what* the code already says?
- Any comment out of sync with the code (a lie)?
- Commented-out / dead code that should be deleted or feature-flagged?
- ApexDoc noise on internal code? (Reserve for shared libraries.)
- Leftover planning/scaffolding comments after implementation?
- Could a rename or extracted method replace the comment entirely?

## Nuances

- "Just use Git" is the right long-term answer to version-history comments — but such comments are tolerable temporarily for teams without VCS, or where they add real ticket/business context.
- Big comments are justified for genuinely complex algorithms (e.g. circular-reference handling) even years later — the "why" outlives your memory of the logic.

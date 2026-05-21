# Triggers & Cascading Failures at Boundaries

Apex exceptions propagate up the call stack until caught. Because triggers chain (DML in one trigger fires another), an exception thrown deep in an *unrelated* process can bubble to the top and roll back work that had nothing to do with it. The hard question is never "how do I catch this?" but **"where does one business process end and another begin, and should they share a fate?"**

## The two rollback rules (know cold)

- If you **catch** the exception: only the failing DML rolls back; DML that ran before it is committed (a partial commit — possibly inconsistent data).
- If you **don't catch**: every DML before the failure also rolls back.

## Rules

1. **Decide atomicity explicitly. Never let default exception-bubbling decide it for you.** Implicit atomicity is invisible to the next developer.
2. **Wrap an intentionally-atomic multi-step operation in `Database.setSavepoint()` / `Database.rollback(sp)`** so "all-or-nothing" is a documented decision, not an accident of where a `try/catch` happens to sit.
3. **Don't implement an atomic cross-object process by chaining multiple triggers.** Split across triggers, each step can fire independently, so by construction it is *not* a unit of work — atomicity is impossible to guarantee or even detect.
4. **Consolidate cross-object logic into one deep module** (a single class with a simple public entry point) that owns the savepoint and the unit of work.
5. **Before writing after-trigger logic that touches other records, ask: is this genuinely part of the triggering process, or merely coupled by Apex's execution model?** After-trigger side effects are the prime suspects for accidental coupling of independent processes.
6. **Isolate genuinely independent side effects asynchronously** (Queueable, Change Data Capture, or Platform Events) so their failure can't roll back the user's actual action.
7. **If you isolate asynchronously, you MUST wire up a logging framework and a process to review the logs** — otherwise isolated failures become silent failures.
8. **In async handlers, re-query the context records and re-check the original criteria** before acting — there's no SLA on async; the data may have changed since enqueue.
9. **Budget async governor limits before reaching for Queueable.** You can exhaust the allocation, and you cannot `try/catch` a governor-limit exception — that's worse than the cascading failure you were avoiding.
10. **Handle exceptions by runtime context, not statically.** The same code should behave differently at the top of the stack vs. nested several triggers deep.
11. **At the top of the stack, let the exception surface to the UI; nested, log-and-contain** so an unrelated parent operation isn't undone. Track trigger depth (a simple static stack) so a handler can tell whether it's the originating process.
12. **Never truly swallow an exception** (catch + do nothing). At minimum log it — via a logging framework (e.g. Nebula Logger) where one exists, or, when none is installed, an error-level `System.debug(LoggingLevel.ERROR, ...)` with a TODO is the accepted stopgap. A *contained* catch (log, don't rethrow) is the right shape for an independent side effect that must not roll back the user's action; an *atomic* catch rethrows after `rollback`.
13. **Let requirements drive the architecture** — don't force a process into triggers just because triggers are familiar.

## Patterns

```apex
// Bad — atomicity depends entirely on whether someone catches. Either way: a surprise.
insert acct; insert ctct; insert tsk;   // if tsk fails uncaught, acct+ctct silently roll back

// Good — intent documented; the three share one fate
Savepoint sp = Database.setSavepoint();
try {
    insert acct; insert ctct; insert tsk;
} catch (Exception e) {
    Database.rollback(sp);
    Logger.error(e); Logger.saveLog();
}
```

```apex
// Good — one deep module owns the whole cross-object process and its atomicity,
// instead of spreading it across Account -> Opportunity -> Task triggers.
public with sharing class AccountReassignment {
    public static void run(Map<Id, Id> newOwnerByAccountId) {
        Savepoint sp = Database.setSavepoint();
        try {
            reassignOpportunities(newOwnerByAccountId);
            createTasksForNewOwners(newOwnerByAccountId);
        } catch (Exception e) {
            Logger.error(e); Logger.saveLog();
            Database.rollback(sp);
        }
    }
}
```

```apex
// Good — context-aware handling via a trigger-depth stack
try {
    TaskTriggerHandler.afterInsert(Trigger.newMap);
} catch (Exception e) {
    if (TriggerStack.depth() == 1) throw e;          // originating action -> show in UI
    else { Logger.error(e); Logger.saveLog(); }      // nested -> protect parent work
}
```

## Review checklist

- Is a multi-step operation *meant* to be atomic? If so, is there an explicit savepoint/rollback, or is it relying on default bubbling?
- Is one business process spread across multiple triggers on different objects? (Then it can't be atomic — consolidate into a deep module.)
- Does after-trigger logic do DML on other objects? Same process, or an independent one to isolate?
- If async isolation is used: is a logger wired up with a review process? Does the async handler re-query and re-validate, or assume trigger-time state?
- Could this exhaust Queueable/async limits under bulk load?
- Any swallowed exception (caught, nothing done)? Does handling distinguish top-of-stack vs. nested so a manual UI action shows a usable error?
- With Platform Events/CDC — is the downstream process discoverable by the next developer, or invisibly decoupled?

## Nuances

- Determining atomicity after the fact is often genuinely impossible (logic accreted over years by different developers). That's exactly *why* consolidation + savepoints — making intent explicit — matters going forward.
- Spreading across triggers is *correct* when operations are truly independent — but then stop the default bubbling from silently re-coupling them.
- The async patterns are thinking tools, not copy-paste recipes. CDC is operationally heavy (licensing beyond 5 objects; runs as the Automated Process user). Platform Events/CDC can over-decouple: the parent ends with no visible sign downstream work will run — trade isolation against discoverability.
- Decision order: (1) Is this exception part of the main process or unrelated? (2) If unrelated, can/should it run on a separate thread? Only then pick the mechanism.

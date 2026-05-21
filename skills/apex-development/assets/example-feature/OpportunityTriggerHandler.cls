// OpportunityTriggerHandler.cls
// Infrastructure: routing only. No business rules live here — it filters via the core
// class's static method and hands the result to the core class. Atomicity is decided
// explicitly with a savepoint because contract creation must be all-or-nothing with the
// triggering update from the user's point of view.

public with sharing class OpportunityTriggerHandler {

    public void run() {
        if (Trigger.isAfter && Trigger.isUpdate) {
            afterUpdate(Trigger.newMap, Trigger.oldMap);
        }
    }

    private void afterUpdate(Map<Id, Opportunity> newOpps, Map<Id, Opportunity> oldOpps) {
        List<Opportunity> targets = ClosedOpportunities.newlyClosedWon(newOpps, oldOpps);
        if (targets.isEmpty()) {
            return;
        }
        Savepoint sp = Database.setSavepoint();
        try {
            new ClosedOpportunities().createDraftContracts(targets);
        } catch (Exception e) {
            Database.rollback(sp);
            // Replace with your logging framework (e.g. Nebula Logger).
            throw e; // top of stack: surface to the user
        }
    }
}

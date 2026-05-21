// trigger-and-handler.cls
// AWAF-aligned trigger pattern: one trigger per object with NO logic; a thin handler
// that only ROUTES; filtering as a static method on the core class; bulk business
// logic in invocation-agnostic core classes. Decide atomicity explicitly.
// See references/architecture-awaf.md and references/triggers-and-boundaries.md.

// ---- OpportunityTrigger.trigger ----
// trigger OpportunityTrigger on Opportunity (after update) {
//     new OpportunityTriggerHandler().run();
// }
// (If using a trigger framework like TAF, register actions instead of a hand-written handler.)

// ---- OpportunityTriggerHandler.cls ----  (infrastructure: routing only, no business rules)
public with sharing class OpportunityTriggerHandler {
    public void run() {
        if (Trigger.isAfter && Trigger.isUpdate) afterUpdate(Trigger.newMap, Trigger.oldMap);
    }

    private void afterUpdate(Map<Id, Opportunity> newOpps, Map<Id, Opportunity> oldOpps) {
        // Filtering lives close to the core class so the dependency is obvious.
        List<Opportunity> newlyClosedWon = ClosedOpportunities.newlyClosedWon(newOpps, oldOpps);
        if (!newlyClosedWon.isEmpty()) {
            new ClosedOpportunities().createDefaultContracts(newlyClosedWon);
        }
    }
}

// ---- ClosedOpportunities.cls ----  (core: bulk logic, agnostic to how it was invoked)
public with sharing class ClosedOpportunities {
    private final IDml dml;
    public ClosedOpportunities() { this(new Dml()); }
    @TestVisible private ClosedOpportunities(IDml dml) { this.dml = dml; }

    // Filtering as a static method: no reference to Trigger.*, fully unit-testable.
    public static List<Opportunity> newlyClosedWon(Map<Id, Opportunity> newOpps,
                                                   Map<Id, Opportunity> oldOpps) {
        List<Opportunity> result = new List<Opportunity>();
        for (Opportunity newOpp : newOpps.values()) {
            Opportunity oldOpp = oldOpps.get(newOpp.Id);
            if (newOpp.StageName == 'Closed Won' && oldOpp.StageName != 'Closed Won') {
                result.add(newOpp);
            }
        }
        return result;
    }

    public void createDefaultContracts(List<Opportunity> opportunities) {
        List<Contract> contracts = new List<Contract>();
        for (Opportunity opp : opportunities) {
            contracts.add(new Contract(AccountId = opp.AccountId, Status = 'Draft'));
        }
        dml.insertRecords(contracts);
    }
}

// ClosedOpportunities.cls
// Canonical AWAF core class for the example feature:
// "When an Opportunity becomes Closed Won, create a draft Contract for its Account."
//
// Demonstrates: inside-out core (no Trigger.* references), filtering as a static method
// on the core class, bulk-safe single-statement DML, DI at the database boundary,
// and an explicit atomicity decision. Shared infra (IDml/Dml/MockDml/FakeId) comes from
// assets/dml-mocking.cls.

public with sharing class ClosedOpportunities {

    private final IDml dml;

    public ClosedOpportunities() {
        this(new Dml());
    }

    @TestVisible
    private ClosedOpportunities(IDml dml) {
        this.dml = dml;
    }

    // Filtering lives next to the core logic and references no Trigger context,
    // so it is trivially unit-testable and the dependency is obvious to callers.
    public static List<Opportunity> newlyClosedWon(Map<Id, Opportunity> newOpps,
                                                   Map<Id, Opportunity> oldOpps) {
        List<Opportunity> result = new List<Opportunity>();
        for (Opportunity newOpp : newOpps.values()) {
            Opportunity oldOpp = oldOpps.get(newOpp.Id);
            if (isNewlyClosedWon(newOpp, oldOpp)) {
                result.add(newOpp);
            }
        }
        return result;
    }

    // Core behavior: bulk-safe, agnostic to how the records arrived.
    public void createDraftContracts(List<Opportunity> opportunities) {
        if (opportunities == null) {
            throw new IllegalArgumentException('opportunities cannot be null');
        }
        List<Contract> contracts = new List<Contract>();
        for (Opportunity opp : opportunities) {
            contracts.add(new Contract(AccountId = opp.AccountId, Status = 'Draft'));
        }
        dml.insertRecords(contracts); // one DML statement, empty-safe inside Dml
    }

    private static Boolean isNewlyClosedWon(Opportunity newOpp, Opportunity oldOpp) {
        return newOpp.StageName == 'Closed Won' && oldOpp.StageName != 'Closed Won';
    }
}

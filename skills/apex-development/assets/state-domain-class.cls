// state-domain-class.cls
// AWAF state-based domain class: model a business-MEANINGFUL state as its own cohesive
// class instead of one god domain class per object or scattered record-type/status `if`s.
// The constructor filters to the relevant records. Only create one per state that
// actually matters to the business (YAGNI). See references/architecture-awaf.md.

public with sharing class PartnershipOpportunities {

    private final List<Opportunity> opportunities = new List<Opportunity>();
    private final IDml dml;

    public PartnershipOpportunities(List<Opportunity> candidates) {
        this(candidates, new Dml());
    }

    @TestVisible
    private PartnershipOpportunities(List<Opportunity> candidates, IDml dml) {
        this.dml = dml;
        for (Opportunity opp : candidates) {
            if (isPartnership(opp)) {
                this.opportunities.add(opp);
            }
        }
    }

    public Boolean isEmpty() {
        return opportunities.isEmpty();
    }

    public void applyPartnerDiscount() {
        for (Opportunity opp : opportunities) {
            opp.Discount__c = 15;
        }
        dml.updateRecords(opportunities);
    }

    // The boolean concept is named once, here, and reused everywhere the state is checked.
    private static Boolean isPartnership(Opportunity opp) {
        return opp.RecordType?.DeveloperName == 'Partnership';
    }
}

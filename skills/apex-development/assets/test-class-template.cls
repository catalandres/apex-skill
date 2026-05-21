// test-class-template.cls
// Starting point for an Apex test class. Test observable BEHAVIOR (not internals).
// One behavior per method; Given/When/Then; Assert.* with messages and exact expected
// values; Test.startTest/stopTest; positive + negative + bulk. Data via TestDataFactory.
// Keep at least one happy-path INTEGRATION test; push variations to fast unit tests by
// injecting a mock (see assets/dml-mocking.cls). See references/testing-and-mocking.md.

@IsTest
private class ClosedOpportunitiesTest {

    @TestSetup
    static void setup() {
        TestDataFactory.createOpportunities(251, 'Prospecting', true);
    }

    // ---- Positive (integration: exercises real DML/automation on the happy path) ----
    @IsTest
    static void createsContract_WhenOpportunityClosedWon() {
        // Given
        List<Opportunity> opps = [SELECT Id, AccountId, StageName FROM Opportunity];
        for (Opportunity opp : opps) opp.StageName = 'Closed Won';

        // When
        Test.startTest();
        update opps; // fires the trigger -> handler -> ClosedOpportunities
        Test.stopTest();

        // Then
        Assert.areEqual(251, [SELECT COUNT() FROM Contract WHERE Status = 'Draft'],
            'One draft contract should be created per closed-won opportunity');
    }

    // ---- Unit (fast: filtering logic in isolation, no DML) ----
    @IsTest
    static void filtersOnlyNewlyClosedWon() {
        // Given
        Id oppId = FakeId.from(Opportunity.SObjectType);
        Map<Id, Opportunity> newOpps = new Map<Id, Opportunity>{
            oppId => new Opportunity(Id = oppId, StageName = 'Closed Won')
        };
        Map<Id, Opportunity> oldOpps = new Map<Id, Opportunity>{
            oppId => new Opportunity(Id = oppId, StageName = 'Prospecting')
        };

        // When
        List<Opportunity> result = ClosedOpportunities.newlyClosedWon(newOpps, oldOpps);

        // Then
        Assert.areEqual(1, result.size(), 'Stage transition into Closed Won should be detected');
    }

    @IsTest
    static void ignoresAlreadyClosedWon() {
        Id oppId = FakeId.from(Opportunity.SObjectType);
        Map<Id, Opportunity> newOpps = new Map<Id, Opportunity>{
            oppId => new Opportunity(Id = oppId, StageName = 'Closed Won')
        };
        Map<Id, Opportunity> oldOpps = new Map<Id, Opportunity>{
            oppId => new Opportunity(Id = oppId, StageName = 'Closed Won')
        };

        List<Opportunity> result = ClosedOpportunities.newlyClosedWon(newOpps, oldOpps);

        Assert.isTrue(result.isEmpty(), 'No transition means no records to act on');
    }

    // ---- Unit with injected mock (fast: core logic, no database) ----
    @IsTest
    static void buildsOneContractPerOpportunity_WithoutDml() {
        MockDml mock = new MockDml();
        Id accountId = FakeId.from(Account.SObjectType);
        List<Opportunity> opps = new List<Opportunity>{
            new Opportunity(Id = FakeId.from(Opportunity.SObjectType), AccountId = accountId)
        };

        new ClosedOpportunities(mock).createDefaultContracts(opps);

        Assert.areEqual(1, mock.inserted.size(), 'Exactly one contract should be inserted');
        Assert.areEqual(accountId, ((Contract) mock.inserted[0]).AccountId,
            'Contract should link to the opportunity account');
    }

    // ---- Negative (exception path) ----
    @IsTest
    static void throws_WhenInputIsNull() {
        Test.startTest();
        try {
            new ClosedOpportunities().createDefaultContracts(null);
            Assert.fail('Expected an exception for null input');
        } catch (Exception e) {
            Assert.isInstanceOfType(e, NullPointerException.class,
                'Null input should surface a clear failure, not be silently skipped');
        }
        Test.stopTest();
    }
}

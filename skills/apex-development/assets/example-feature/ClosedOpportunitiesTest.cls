// ClosedOpportunitiesTest.cls
// Canonical test exemplar: behavior-based, one behavior per method, Given/When/Then,
// Assert.* with messages and exact values, a happy-path INTEGRATION test plus fast UNIT
// tests (filtering in isolation and core logic via an injected mock), bulk, and a
// negative path. Data comes from TestDataFactory (see assets/test-data-factory-template.cls).

@IsTest
private class ClosedOpportunitiesTest {

    @TestSetup
    static void setup() {
        TestDataFactory.createOpportunities(251, 'Prospecting', true);
    }

    // Integration: real DML/automation on the happy path.
    @IsTest
    static void createsDraftContract_WhenOpportunityBecomesClosedWon() {
        // Given
        List<Opportunity> opps = [SELECT Id, AccountId, StageName FROM Opportunity];
        for (Opportunity opp : opps) {
            opp.StageName = 'Closed Won';
        }

        // When
        Test.startTest();
        update opps;
        Test.stopTest();

        // Then
        Assert.areEqual(
            251,
            [SELECT COUNT() FROM Contract WHERE Status = 'Draft'],
            'One draft contract should be created per newly closed-won opportunity'
        );
    }

    // Unit: filtering logic, no DML.
    @IsTest
    static void detectsTransitionIntoClosedWon() {
        Id oppId = FakeId.from(Opportunity.SObjectType);
        Map<Id, Opportunity> newOpps = new Map<Id, Opportunity>{
            oppId => new Opportunity(Id = oppId, StageName = 'Closed Won')
        };
        Map<Id, Opportunity> oldOpps = new Map<Id, Opportunity>{
            oppId => new Opportunity(Id = oppId, StageName = 'Prospecting')
        };

        List<Opportunity> result = ClosedOpportunities.newlyClosedWon(newOpps, oldOpps);

        Assert.areEqual(1, result.size(), 'A transition into Closed Won should be detected');
    }

    @IsTest
    static void ignoresOpportunitiesAlreadyClosedWon() {
        Id oppId = FakeId.from(Opportunity.SObjectType);
        Map<Id, Opportunity> newOpps = new Map<Id, Opportunity>{
            oppId => new Opportunity(Id = oppId, StageName = 'Closed Won')
        };
        Map<Id, Opportunity> oldOpps = new Map<Id, Opportunity>{
            oppId => new Opportunity(Id = oppId, StageName = 'Closed Won')
        };

        List<Opportunity> result = ClosedOpportunities.newlyClosedWon(newOpps, oldOpps);

        Assert.isTrue(result.isEmpty(), 'No transition means nothing to act on');
    }

    // Unit: core logic via injected mock, no database.
    @IsTest
    static void buildsOneDraftContractPerOpportunity_WithoutDml() {
        MockDml mock = new MockDml();
        Id accountId = FakeId.from(Account.SObjectType);
        List<Opportunity> opps = new List<Opportunity>{
            new Opportunity(Id = FakeId.from(Opportunity.SObjectType), AccountId = accountId)
        };

        new ClosedOpportunities(mock).createDraftContracts(opps);

        Assert.areEqual(1, mock.inserted.size(), 'Exactly one contract should be inserted');
        Contract created = (Contract) mock.inserted[0];
        Assert.areEqual(accountId, created.AccountId, 'Contract should link to the opportunity account');
        Assert.areEqual('Draft', created.Status, 'New contract should be Draft');
    }

    // Negative: null input fails fast rather than silently doing nothing.
    @IsTest
    static void throws_WhenInputIsNull() {
        try {
            new ClosedOpportunities().createDraftContracts(null);
            Assert.fail('Expected IllegalArgumentException for null input');
        } catch (IllegalArgumentException e) {
            Assert.isTrue(
                e.getMessage().contains('cannot be null'),
                'Message should explain the null input'
            );
        }
    }
}

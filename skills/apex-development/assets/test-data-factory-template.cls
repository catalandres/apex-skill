// test-data-factory-template.cls
// Central, reusable test data builder. Rules: accept a `doInsert` flag so callers can
// modify before insert; single-record methods delegate to bulk; return created records;
// set all required/validation fields; append the loop index to fields that participate
// in matching rules to avoid DUPLICATES_DETECTED. See references/testing-and-mocking.md.

@IsTest
public class TestDataFactory {

    // ---- Accounts ----
    public static Account createAccount(Boolean doInsert) {
        return createAccounts(1, doInsert)[0];
    }

    public static List<Account> createAccounts(Integer count, Boolean doInsert) {
        List<Account> accounts = new List<Account>();
        for (Integer i = 0; i < count; i++) {
            accounts.add(new Account(
                Name = 'Test Account ' + i,        // index keeps matching-rule fields unique
                Industry = 'Technology'
            ));
        }
        if (doInsert) insert accounts;
        return accounts;
    }

    // ---- Opportunities (linked to fresh accounts) ----
    public static List<Opportunity> createOpportunities(Integer count, String stage, Boolean doInsert) {
        List<Account> accounts = createAccounts(count, true);
        List<Opportunity> opportunities = new List<Opportunity>();
        for (Integer i = 0; i < count; i++) {
            opportunities.add(new Opportunity(
                Name = 'Test Opp ' + i,
                StageName = stage,
                CloseDate = Date.today().addDays(30),
                AccountId = accounts[i].Id
            ));
        }
        if (doInsert) insert opportunities;
        return opportunities;
    }

    // ---- Field-override variant: customize defaults without new factory methods ----
    public static Account createAccount(Map<String, Object> overrides, Boolean doInsert) {
        Account account = new Account(Name = 'Test Account', Industry = 'Technology');
        for (String field : overrides.keySet()) {
            account.put(field, overrides.get(field));
        }
        if (doInsert) insert account;
        return account;
    }

    // ---- Record-type variant ----
    public static Account createAccountByRecordType(String developerName, Boolean doInsert) {
        Id recordTypeId = Schema.SObjectType.Account
            .getRecordTypeInfosByDeveloperName()
            .get(developerName)
            .getRecordTypeId();
        Account account = new Account(Name = 'Test Account', RecordTypeId = recordTypeId);
        if (doInsert) insert account;
        return account;
    }
}

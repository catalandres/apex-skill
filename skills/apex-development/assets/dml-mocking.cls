// dml-mocking.cls
// Copy each type into its own .cls file (with a matching *-meta.xml).
// Pattern: inject IDml at a boundary so business logic can run without touching the
// database. In production, inject Dml; in tests, inject MockDml (no DML, fake Ids).
// See references/testing-and-mocking.md and references/modularity-and-dependency-injection.md.

// ---- IDml.cls ----
public interface IDml {
    void insertRecords(List<SObject> records);
    void updateRecords(List<SObject> records);
    void deleteRecords(List<SObject> records);
}

// ---- Dml.cls ----  (production implementation; the real boundary)
public with sharing class Dml implements IDml {
    public void insertRecords(List<SObject> records) {
        if (!records.isEmpty()) Database.insert(records, AccessLevel.USER_MODE);
    }
    public void updateRecords(List<SObject> records) {
        if (!records.isEmpty()) Database.update(records, AccessLevel.USER_MODE);
    }
    public void deleteRecords(List<SObject> records) {
        if (!records.isEmpty()) Database.delete(records, AccessLevel.USER_MODE);
    }
}

// ---- MockDml.cls ----  (test double; assigns fake Ids so downstream logic still works)
@IsTest
public class MockDml implements IDml {
    public List<SObject> inserted = new List<SObject>();
    public List<SObject> updated  = new List<SObject>();
    public List<SObject> deleted  = new List<SObject>();

    public void insertRecords(List<SObject> records) {
        for (SObject r : records) r.Id = FakeId.from(r.getSObjectType());
        inserted.addAll(records);
    }
    public void updateRecords(List<SObject> records) { updated.addAll(records); }
    public void deleteRecords(List<SObject> records) { deleted.addAll(records); }
}

// ---- FakeId.cls ----  (generates well-formed, unique Ids without DML)
public class FakeId {
    private static Integer counter = 1;
    public static Id from(Schema.SObjectType sobjectType) {
        String prefix = sobjectType.getDescribe().getKeyPrefix();
        String suffix = String.valueOf(counter++);
        return Id.valueOf(prefix + '0'.repeat(12 - suffix.length()) + suffix);
    }
}

// ---- Example consumer: business logic depends on the interface, not on Database ----
// public with sharing class ContactCreator {
//     private final IDml dml;
//     public ContactCreator() { this(new Dml()); }          // production default
//     @TestVisible private ContactCreator(IDml dml) { this.dml = dml; } // injection point
//     public void createFor(List<Account> accounts) {
//         List<Contact> contacts = new List<Contact>();
//         for (Account a : accounts) contacts.add(new Contact(LastName = a.Name, AccountId = a.Id));
//         dml.insertRecords(contacts);
//     }
// }
//
// Test: new ContactCreator(new MockDml()).createFor(accounts);  // no DML, fast, isolated

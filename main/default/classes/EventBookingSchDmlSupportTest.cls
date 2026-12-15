/**
 * @description Tests the user-mode save helpers in EventBookingSchDmlSupport and the field-access filter in
 *              FLSHelperSch that it uses for registrations.
 */
@IsTest
private class EventBookingSchDmlSupportTest {
    private static final String EVENT_NAME = 'Dml Support Test Event';

    @TestSetup
    static void setup() {
        insert new Event__c(
            Name = EVENT_NAME,
            Start_Date__c = System.now(),
            End_Date__c = System.now().addDays(1),
            Event_Status__c = 'Active'
        );
    }

    @IsTest
    static void shouldSaveContacts() {
        System.runAs(currentUser()) {
            Test.startTest();
            Contact single = new Contact(LastName = 'Single');
            EventBookingSchDmlSupport.insertContact(single);
            single.FirstName = 'Updated';
            EventBookingSchDmlSupport.upsertContact(single);
            EventBookingSchDmlSupport.upsertContactUserMode(new Contact(LastName = 'Upserted'));
            EventBookingSchDmlSupport.insertContacts(new List<Contact>{ new Contact(LastName = 'Listed') });
            EventBookingSchDmlSupport.upsertContacts(new List<Contact>{ new Contact(LastName = 'Bulk') });
            EventBookingSchDmlSupport.insertContacts(null);
            EventBookingSchDmlSupport.upsertContacts(null);
            Test.stopTest();

            Assert.areEqual(4, [SELECT COUNT() FROM Contact], 'Every contact passed in should be saved');
            Assert.areEqual('Updated', [SELECT FirstName FROM Contact WHERE Id = :single.Id].FirstName, 'The upsert should update the contact');
        }
    }

    @IsTest
    static void shouldSaveRegistrationsInUserMode() {
        Id eventId = getEventId();
        System.runAs(currentUser()) {
            Test.startTest();
            Registration_SCH__c first = newRegistration(eventId, 'Ann');
            EventBookingSchDmlSupport.upsertRegistrationUserMode(first);
            EventBookingSchDmlSupport.insertRegistrations(new List<Registration_SCH__c>{ newRegistration(eventId, 'Ben') });
            first.Status__c = 'Cancelled';
            EventBookingSchDmlSupport.updateRegistrations(new List<Registration_SCH__c>{ first });
            EventBookingSchDmlSupport.insertRegistrations(null);
            EventBookingSchDmlSupport.updateRegistrations(null);
            Test.stopTest();

            Assert.areEqual(2, [SELECT COUNT() FROM Registration_SCH__c], 'Both registrations should be saved');
            Assert.areEqual('Cancelled', [SELECT Status__c FROM Registration_SCH__c WHERE Id = :first.Id].Status__c, 'The update should be saved');
        }
    }

    @IsTest
    static void shouldCreateAndUpdateRegistrationsTogether() {
        Id eventId = getEventId();
        System.runAs(currentUser()) {
            Registration_SCH__c existing = newRegistration(eventId, 'Cara');
            EventBookingSchDmlSupport.insertRegistrations(new List<Registration_SCH__c>{ existing });
            existing.Status__c = 'Cancelled';

            Test.startTest();
            EventBookingSchDmlSupport.upsertRegistrations(
                new List<Registration_SCH__c>{ existing, null, newRegistration(eventId, 'Dan') }
            );
            EventBookingSchDmlSupport.upsertRegistration(newRegistration(eventId, 'Eve'));
            EventBookingSchDmlSupport.upsertRegistration(null);
            EventBookingSchDmlSupport.upsertRegistrations(null);
            Test.stopTest();

            Assert.areEqual(3, [SELECT COUNT() FROM Registration_SCH__c], 'Each new registration should be created once');
            Assert.areEqual('Cancelled', [SELECT Status__c FROM Registration_SCH__c WHERE Id = :existing.Id].Status__c, 'The existing registration should be updated');
        }
    }

    @IsTest
    static void shouldUpdateEvent() {
        Event__c evt = new Event__c(Id = getEventId(), Event_Status__c = 'Suspended');
        System.runAs(currentUser()) {
            Test.startTest();
            EventBookingSchDmlSupport.updateEvent(evt);
            Test.stopTest();

            Assert.areEqual('Suspended', [SELECT Event_Status__c FROM Event__c WHERE Id = :evt.Id].Event_Status__c, 'The event should be updated');
        }
    }

    @IsTest
    static void shouldRefuseRecordsThatCannotBeFiltered() {
        Contact person = new Contact(LastName = 'Wrong Type');
        System.runAs(currentUser()) {
            Test.startTest();
            List<SObject> none = FLSHelperSch.getSafeRecords(null, 'Contact', AccessType.CREATABLE);
            Boolean blankName = isRefused(new List<SObject>{ person }, '');
            Boolean unknownObject = isRefused(new List<SObject>{ person }, 'No_Such_Object__c');
            Boolean wrongType = isRefused(new List<SObject>{ person }, 'Registration_SCH__c');
            Boolean nullRecord = isRefused(new List<SObject>{ null }, 'Contact');
            Test.stopTest();

            Assert.isTrue(none.isEmpty(), 'No records should give an empty list');
            Assert.isTrue(blankName, 'A blank object name should be refused');
            Assert.isTrue(unknownObject, 'An unknown object should be refused');
            Assert.isTrue(wrongType, 'A record of another object should be refused');
            Assert.isTrue(nullRecord, 'A null record should be refused');
        }
    }

    private static Boolean isRefused(List<SObject> records, String objectApiName) {
        try {
            FLSHelperSch.getSafeRecords(records, objectApiName, AccessType.CREATABLE);
        } catch (AuraHandledException e) {
            return true;
        }
        return false;
    }

    private static Registration_SCH__c newRegistration(Id eventId, String firstName) {
        return new Registration_SCH__c(
            Event__c = eventId,
            Status__c = 'Booked',
            Customer_Name__c = firstName,
            Customer_Lastname__c = 'Guest',
            Customer_Email__c = firstName.toLowerCase() + '@dmlsupport.test',
            Registration_Time__c = System.now()
        );
    }

    private static Id getEventId() {
        return [SELECT Id FROM Event__c WHERE Name = :EVENT_NAME LIMIT 1].Id;
    }

    private static User currentUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

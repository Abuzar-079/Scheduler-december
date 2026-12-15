/**
 * @description Tests the self check-in and check-out screen and the screen that manages a registration. The event
 *              runs from midnight today to tomorrow night, so it is open for check-in at any time of day.
 */
@IsTest
private class SelfCheckInAndCheckOutTest {
    private static final String EVENT_NAME = 'Self Check-In Test Event';

    @TestSetup
    static void setup() {
        Date today = System.now().date();
        Event__c evt = new Event__c(
            Name = EVENT_NAME,
            Start_Date__c = DateTime.newInstance(today, Time.newInstance(0, 0, 0, 0)),
            End_Date__c = DateTime.newInstance(today.addDays(1), Time.newInstance(23, 59, 0, 0)),
            Week_Days__c = EventScheduleDays.getDayName(today),
            Event_Status__c = 'Active',
            Check_In_Start_Time__c = DateTime.newInstance(today, Time.newInstance(0, 0, 0, 0))
        );
        Event__c otherDay = evt.clone();
        otherDay.Name = 'Other Day Event';
        otherDay.Week_Days__c = EventScheduleDays.getDayName(today.addDays(1));
        insert new List<Event__c>{ evt, otherDay };
        insert new Event_Zone__c(Event__c = evt.Id, Status__c = 'Active');
        insert new List<Registration_SCH__c>{ newRegistration(evt.Id, 'Ann'), newRegistration(evt.Id, 'Ben') };
    }

    @IsTest
    static void shouldListOpenEventsByName() {
        System.runAs(currentUser()) {
            Test.startTest();
            List<Event__c> byName = SelfCheckInAndCheckOut.fetchActiveEvents('Self Check');
            List<Event__c> all = SelfCheckInAndCheckOut.fetchActiveEvents('');
            List<Event__c> none = SelfCheckInAndCheckOut.fetchActiveEvents('No such event');
            Test.stopTest();

            Assert.areEqual(1, byName.size(), 'The event should be found by name');
            Assert.areEqual(1, all.size(), 'Only the event that runs today should be open');
            Assert.areEqual(EVENT_NAME, all[0].Name, 'The open event should be returned');
            Assert.areEqual(0, none.size(), 'Nothing should match an unknown name');
        }
    }

    @IsTest
    static void shouldLoadEventWithZonesAndRegistrations() {
        Event__c evt = getEvent(EVENT_NAME);
        System.runAs(currentUser()) {
            Test.startTest();
            SelfCheckInAndCheckOut opened = SelfCheckInAndCheckOut.fetchEventandRegs(evt.Id);
            Test.stopTest();

            Assert.areEqual(evt.Id, opened.evt.Id, 'The event should be loaded');
            Assert.areEqual(1, opened.evtZones.size(), 'The active zone should be loaded');
            Assert.areEqual(2, opened.regs.size(), 'Both registrations should be listed');
            Assert.isFalse(opened.regs[0].checked, 'No registration should be selected');
        }
    }

    @IsTest
    static void shouldRefuseEventThatDoesNotRunToday() {
        Event__c otherDay = getEvent('Other Day Event');
        System.runAs(currentUser()) {
            Test.startTest();
            String notToday = getLoadError(otherDay.Id);
            String missing = getLoadError('not-an-id');
            Test.stopTest();

            Assert.areEqual('This Event is not active today.', notToday, 'An event of another week day should be refused');
            Assert.areEqual('Event not found.', missing, 'An unknown event should be refused');
        }
    }

    @IsTest
    static void shouldSearchRegistrations() {
        Event__c evt = getEvent(EVENT_NAME);
        String message;
        List<SelfCheckInAndCheckOut.RegWrap> byName;
        List<SelfCheckInAndCheckOut.RegWrap> all;
        System.runAs(currentUser()) {
            Test.startTest();
            byName = SelfCheckInAndCheckOut.fetchSearchRegs(' Ann ', evt.Id);
            all = SelfCheckInAndCheckOut.fetchSearchRegs('', evt.Id);
            try {
                SelfCheckInAndCheckOut.fetchSearchRegs('Zed', evt.Id);
            } catch (AuraHandledException e) {
                message = e.getMessage();
            }
            Test.stopTest();
        }
        Assert.areEqual(1, byName.size(), 'The registration should be found by first name');
        Assert.areEqual('Ann', byName[0].regn.Customer_Name__c, 'The matching registration should be returned');
        Assert.areEqual(2, all.size(), 'A blank search should list every registration');
        Assert.areEqual('No registrations found.', message, 'An empty result should be reported');
    }

    @IsTest
    static void shouldCheckInAndOut() {
        Registration_SCH__c ann = getRegistration('Ann');
        String selected = JSON.serialize(new List<SelfCheckInAndCheckOut.RegWrap>{ new SelfCheckInAndCheckOut.RegWrap(ann) });
        SelfCheckInAndCheckOut afterCheckIn;
        Registration_SCH__c checkedIn;
        System.runAs(currentUser()) {
            Test.startTest();
            afterCheckIn = SelfCheckInAndCheckOut.saveCheckInRegs(selected);
            checkedIn = getRegistration('Ann');
            SelfCheckInAndCheckOut.saveCheckOutRegs(selected);
            Test.stopTest();
        }
        Registration_SCH__c checkedOut = getRegistration('Ann');
        Assert.areEqual(2, afterCheckIn.regs.size(), 'The registrations should be listed again');
        Assert.areEqual('Checked In', checkedIn.Status__c, 'The attendee should be checked in');
        Assert.areEqual('Attended', checkedIn.Customer_Status__c, 'The attendee should be marked as attended');
        Assert.isNotNull(checkedIn.Checked_in_Date_Time__c, 'The check-in time should be stored');
        Assert.areEqual('Checked Out', checkedOut.Status__c, 'The attendee should be checked out');
        Assert.isTrue(checkedOut.Check_In__c, 'The attendee should stay marked as checked in');
        Assert.isNotNull(checkedOut.Checked_Out_Time__c, 'The check-out time should be stored');
    }

    @IsTest
    static void shouldOnlyChangeStatusFields() {
        Registration_SCH__c ann = getRegistration('Ann');
        ann.Customer_Name__c = 'Changed on screen';
        String selected = JSON.serialize(new List<SelfCheckInAndCheckOut.RegWrap>{ new SelfCheckInAndCheckOut.RegWrap(ann) });
        System.runAs(currentUser()) {
            Test.startTest();
            SelfCheckInAndCheckOut.saveCheckInRegs(selected);
            Test.stopTest();
        }
        Registration_SCH__c saved = [SELECT Customer_Name__c, Status__c FROM Registration_SCH__c WHERE Id = :ann.Id];
        Assert.areEqual('Ann', saved.Customer_Name__c, 'Fields other than the status should not be taken from the screen');
        Assert.areEqual('Checked In', saved.Status__c, 'The attendee should be checked in');
    }

    @IsTest
    static void shouldRefuseEmptySelection() {
        String message;
        System.runAs(currentUser()) {
            Test.startTest();
            try {
                SelfCheckInAndCheckOut.saveCheckInRegs('[]');
            } catch (AuraHandledException e) {
                message = e.getMessage();
            }
            Test.stopTest();
        }
        Assert.areEqual('No registrations were selected.', message, 'An empty selection should be refused');
    }

    @IsTest
    static void shouldReturnKeyPrefixes() {
        System.runAs(currentUser()) {
            Test.startTest();
            Map<String, String> prefixes = SelfCheckInAndCheckOut.fetchObjTypes();
            Test.stopTest();

            Assert.areEqual(Event__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix(), prefixes.get('event__c'), 'The event prefix should be returned');
            Assert.areEqual(
                Registration_SCH__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix(),
                prefixes.get('registration_sch__c'),
                'The registration prefix should be returned'
            );
        }
    }

    @IsTest
    static void shouldFindRegistrationsWithSameParent() {
        Registration_SCH__c ann = getRegistration('Ann');
        Registration_SCH__c ben = getRegistration('Ben');
        Registration_SCH__c child = newRegistration(ann.Event__c, 'Cara');
        child.Registration_SCH__c = ann.Id;
        Registration_SCH__c cancelled = newRegistration(ann.Event__c, 'Dan');
        cancelled.Registration_SCH__c = ann.Id;
        cancelled.Status__c = 'Cancelled';
        ben.Registration_SCH__c = ann.Id;
        update ben;
        insert new List<Registration_SCH__c>{ child, cancelled };
        System.runAs(currentUser()) {
            Test.startTest();
            List<Registration_SCH__c> siblings = SelfCheckInAndCheckOut.getSiblingRegistrations(ann.Id, ben.Id);
            List<Registration_SCH__c> noParent = SelfCheckInAndCheckOut.getSiblingRegistrations(null, ben.Id);
            List<Map<String, String>> reasons = SelfCheckInAndCheckOut.getCancellationReasons();
            Registration_SCH__c loaded = SelfCheckInAndCheckOut.getRegistration(ben.Id);
            SelfCheckInAndCheckOut.cancelRegistrations(new List<Id>(), 'ignored');
            Test.stopTest();

            Assert.areEqual(1, siblings.size(), 'Only the other active registration should be returned');
            Assert.areEqual(child.Id, siblings[0].Id, 'The other child should be returned');
            Assert.areEqual(0, noParent.size(), 'A registration without parent has no siblings');
            Assert.isFalse(reasons.isEmpty(), 'The cancellation reasons should be listed');
            Assert.areEqual(ann.Id, loaded.Registration_SCH__c, 'The registration should be loaded with its parent');
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Registration_SCH__c WHERE Status__c = 'Cancelled' AND Id != :cancelled.Id], 'Nothing should be cancelled');
    }

    private static String getLoadError(String eventId) {
        try {
            SelfCheckInAndCheckOut.fetchEventandRegs(eventId);
            return null;
        } catch (AuraHandledException e) {
            return e.getMessage();
        }
    }

    private static Registration_SCH__c newRegistration(Id eventId, String firstName) {
        return new Registration_SCH__c(
            Event__c = eventId,
            Status__c = 'Booked',
            Customer_Name__c = firstName,
            Customer_Lastname__c = 'Guest',
            Customer_Email__c = firstName.toLowerCase() + '@selfcheck.test',
            Registration_Time__c = System.now()
        );
    }

    private static Event__c getEvent(String name) {
        return [SELECT Id FROM Event__c WHERE Name = :name LIMIT 1];
    }

    private static Registration_SCH__c getRegistration(String firstName) {
        return [
            SELECT Id, Event__c, Customer_Name__c, Status__c, Customer_Status__c, Check_In__c, Checked_in_Date_Time__c, Checked_Out_Time__c
            FROM Registration_SCH__c
            WHERE Customer_Name__c = :firstName
            LIMIT 1
        ];
    }

    private static User currentUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

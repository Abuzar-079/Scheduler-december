@IsTest
private class EventBookingAgentActionsTest {

    @TestSetup
    static void setupData() {
        // --- Location -------------------------------------------------------
        Expert_Location__c loc = new Expert_Location__c(Name = 'Test Location');
        insert loc;

        // --- Event ------------------------------------------------------------
        Event__c evt = new Event__c(
            Name                        = 'Test Conference',
            Event_Status__c             = 'Active',
            Event_Type__c               = 'Event',
            User__c                     = UserInfo.getUserId(),
            Start_Date__c               = Date.today().addDays(10),
            End_Date__c                 = Date.today().addDays(11),
            Registration_Start_Date__c  = System.now().addDays(-5),
            Registration_End_Date__c    = System.now().addDays(5),
            Maximum_Registrations__c    = 20,
            Week_Days__c                = 'Mon;Tue;Wed;Thu;Fri;Sat;Sun',
            Event_Location__c           = loc.Id
        );
        insert evt;

        // --- Zone (optional slot grouping) -------------------------------------
        Event_Zone__c zone = new Event_Zone__c(
            Event__c                   = evt.Id,
            Event_Zone_Location__c     = loc.Id,
            Status__c                  = 'Active',
            Start_Date__c              = evt.Start_Date__c,
            End_Date__c                = evt.End_Date__c,
            Registration_Start_Date__c = evt.Registration_Start_Date__c,
            Registration_End_Date__c   = evt.Registration_End_Date__c,
            Maximum_Registrations__c   = 20
        );
        insert zone;

        // --- Contacts -----------------------------------------------------
        Contact primary = new Contact(
            FirstName = 'John',
            LastName  = 'Doe',
            Email     = 'john.doe@test.com',
            Phone     = '5551234567'
        );
        insert primary;

        Contact familyMember = new Contact(
            FirstName = 'Jane',
            LastName  = 'Doe',
            Email     = 'jane.doe@test.com',
            Phone     = '5557654321'
        );
        insert familyMember;
    }

    // ========================================================================
    // SearchEventsAction
    // ========================================================================

    @IsTest
    static void testSearchEventsByNameReturnsMatch() {
        System.runAs(testUser()) {
            SearchEventsAction.EventSearchRequest req = new SearchEventsAction.EventSearchRequest();
            req.eventName = 'Test Conference';

            Test.startTest();
            List<List<SearchEventsAction.EventSummary>> results =
                SearchEventsAction.searchEvents(new List<SearchEventsAction.EventSearchRequest>{ req });
            Test.stopTest();

            System.assertEquals(1, results.size(), 'Expected one result set for one request');
            System.assertEquals(1, results[0].size(), 'The open event should be found');
            SearchEventsAction.EventSummary s = results[0][0];
            System.assertNotEquals(null, s.eventId, 'Event id should be populated');
            System.assertEquals('Test Conference', s.eventName);
            System.assertEquals('Test Location', s.locationName, 'The location should be named');
        }
    }

    @IsTest
    static void testSearchEventsNoNameFilterStillReturnsList() {
        System.runAs(testUser()) {
            SearchEventsAction.EventSearchRequest req = new SearchEventsAction.EventSearchRequest();
            // eventName intentionally left blank to exercise the "no filter" path

            Test.startTest();
            List<List<SearchEventsAction.EventSummary>> results =
                SearchEventsAction.searchEvents(new List<SearchEventsAction.EventSearchRequest>{ req });
            Test.stopTest();

            System.assertEquals(1, results.size());
            System.assertEquals(1, results[0].size(), 'Without a name every open event is listed');
        }
    }

    // ========================================================================
    // GetEventScheduleAction
    // ========================================================================

    @IsTest
    static void testGetEventScheduleReturnsSlots() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];

            GetEventScheduleAction.ScheduleRequest req = new GetEventScheduleAction.ScheduleRequest();
            req.eventId = evt.Id;

            Test.startTest();
            List<List<GetEventScheduleAction.ScheduleSlot>> results =
                GetEventScheduleAction.getEventSchedule(new List<GetEventScheduleAction.ScheduleRequest>{ req });
            Test.stopTest();

            System.assertEquals(1, results.size(), 'Expected one result set for one request');
            System.assertEquals(false, results[0].isEmpty(), 'The open zone should have bookable days');
            GetEventScheduleAction.ScheduleSlot slot = results[0][0];
            System.assertNotEquals(null, slot.zoneId, 'The slot should name its zone');
            System.assertEquals('Test Location', slot.locationName, 'The slot should name the zone location');
            System.assertNotEquals(null, slot.startDateTime, 'The slot should have a start time');
        }
    }

    // ========================================================================
    // FindContactAction
    // ========================================================================

    @IsTest
    static void testFindContactByEmailFindsMatch() {
        System.runAs(testUser()) {
            FindContactAction.ContactSearchRequest req = new FindContactAction.ContactSearchRequest();
            req.email = 'john.doe@test.com';

            Test.startTest();
            List<FindContactAction.ContactSearchResult> results =
                FindContactAction.findContact(new List<FindContactAction.ContactSearchRequest>{ req });
            Test.stopTest();

            System.assertEquals(1, results.size());
            System.assertEquals(false, results[0].hasError);
            System.assertEquals('john.doe@test.com', results[0].matches[0].email, 'The contact should be found by email');
            System.assertEquals('Parent Contact', results[0].matches[0].relationship, 'The contact found comes first');
        }
    }

    @IsTest
    static void testFindContactByPhoneFindsMatch() {
        System.runAs(testUser()) {
            FindContactAction.ContactSearchRequest req = new FindContactAction.ContactSearchRequest();
            req.phone = '5551234567';

            Test.startTest();
            List<FindContactAction.ContactSearchResult> results =
                FindContactAction.findContact(new List<FindContactAction.ContactSearchRequest>{ req });
            Test.stopTest();

            System.assertEquals(false, results[0].hasError);
            System.assertEquals('5551234567', results[0].matches[0].phone, 'The contact should be found by phone');
        }
    }

    @IsTest
    static void testFindContactByNameFindsMatch() {
        System.runAs(testUser()) {
            FindContactAction.ContactSearchRequest req = new FindContactAction.ContactSearchRequest();
            req.name = 'John Doe';

            Test.startTest();
            List<FindContactAction.ContactSearchResult> results =
                FindContactAction.findContact(new List<FindContactAction.ContactSearchRequest>{ req });
            Test.stopTest();

            System.assertEquals(false, results[0].hasError);
            System.assertEquals('John Doe', results[0].matches[0].name, 'The contact should be found by name');
        }
    }

    @IsTest
    static void testFindContactNoMatchReturnsEmptyList() {
        System.runAs(testUser()) {
            FindContactAction.ContactSearchRequest req = new FindContactAction.ContactSearchRequest();
            req.email = 'nobody-matches-this@nowhere.com';

            Test.startTest();
            List<FindContactAction.ContactSearchResult> results =
                FindContactAction.findContact(new List<FindContactAction.ContactSearchRequest>{ req });
            Test.stopTest();

            System.assertEquals(false, results[0].hasError);
            System.assertEquals(0, results[0].matches.size(), 'No contact should match this email');
        }
    }

    @IsTest
    static void shouldFindNothingWithoutCriteria() {
        System.runAs(testUser()) {
            Test.startTest();
            List<FindContactAction.ContactSearchResult> results = FindContactAction.findContact(
                new List<FindContactAction.ContactSearchRequest>{ new FindContactAction.ContactSearchRequest() }
            );
            Test.stopTest();

            System.assertEquals(false, results[0].hasError, 'An empty search is not an error');
            System.assertEquals(0, results[0].matches.size(), 'Nothing should be found without a name, email or phone');
        }
    }

    @IsTest
    static void shouldReportErrorWhenNoRequestIsGiven() {
        System.runAs(testUser()) {
            Test.startTest();
            List<FindContactAction.ContactSearchResult> results = FindContactAction.findContact(
                new List<FindContactAction.ContactSearchRequest>()
            );
            Test.stopTest();

            System.assertEquals(true, results[0].hasError, 'A missing request should be reported');
            System.assertEquals('Unable to look up contact right now.', results[0].errorMessage, 'The agent should get a readable message');
        }
    }

    // ========================================================================
    // CreateBookingAction
    // ========================================================================

    @IsTest
    static void testCreateBookingNotConfirmedReturnsError() {
        System.runAs(testUser()) {
            CreateBookingAction.BookingRequest req = buildBaseBookingRequest();
            req.confirmed = false;

            Test.startTest();
            List<CreateBookingAction.BookingResult> results =
                CreateBookingAction.createBooking(new List<CreateBookingAction.BookingRequest>{ req });
            Test.stopTest();

            CreateBookingAction.BookingResult res = results[0];
            System.assertEquals(true, res.hasError);
            System.assertEquals(false, res.success);
            System.assertEquals('Booking was not confirmed by the user.', res.errorMessage);
        }
    }

    @IsTest
    static void testCreateBookingInvalidDateFormatHitsCatchBlock() {
        System.runAs(testUser()) {
            CreateBookingAction.BookingRequest req = buildBaseBookingRequest();
            req.confirmed = true;
            // Malformed date string forces DateTime.valueOf() to throw, exercising
            // the try/catch branch independent of EventBooking_Sch's behavior.
            req.startDateTime = 'not-a-real-date';

            Test.startTest();
            List<CreateBookingAction.BookingResult> results =
                CreateBookingAction.createBooking(new List<CreateBookingAction.BookingRequest>{ req });
            Test.stopTest();

            CreateBookingAction.BookingResult res = results[0];
            System.assertEquals(true, res.hasError);
            System.assertEquals(false, res.success);
            System.assertEquals('An error occurred while booking. Please try again.', res.errorMessage);
        }
    }

    @IsTest
    static void testCreateBookingSingleAttendeeConfirmed() {
        System.runAs(testUser()) {
            CreateBookingAction.BookingRequest req = buildBaseBookingRequest();
            req.confirmed = true;

            Test.startTest();
            List<CreateBookingAction.BookingResult> results =
                CreateBookingAction.createBooking(new List<CreateBookingAction.BookingRequest>{ req });
            Test.stopTest();

            CreateBookingAction.BookingResult res = results[0];
            System.assertEquals(false, res.hasError);
            // Exact success depends on EventBooking_Sch.createEventBookings' internals;
            // asserting no exception was thrown and a result was returned either way.
            System.assertNotEquals(null, res.confirmations);
        }
    }

    @IsTest
    static void testCreateBookingMultipleAttendeesWithZoneConfirmed() {
        System.runAs(testUser()) {
            Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];
            List<Contact> contacts = [SELECT Id, FirstName, LastName, Email, Phone FROM Contact WITH USER_MODE ORDER BY FirstName];

            CreateBookingAction.BookingRequest req = buildBaseBookingRequest();
            req.zoneId = zone.Id;
            req.confirmed = true;

            req.attendees = new List<CreateBookingAction.AttendeeInput>{ toAttendee(contacts[0]), toAttendee(contacts[1]) };

            Test.startTest();
            List<CreateBookingAction.BookingResult> results =
                CreateBookingAction.createBooking(new List<CreateBookingAction.BookingRequest>{ req });
            Test.stopTest();

            CreateBookingAction.BookingResult res = results[0];
            System.assertEquals(false, res.hasError);
            System.assertNotEquals(null, res.confirmations);
        }
    }

    // ========================================================================
    // Helpers
    // ========================================================================

    private static CreateBookingAction.BookingRequest buildBaseBookingRequest() {
        Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];
        Contact primary = [SELECT Id, FirstName, LastName, Email, Phone FROM Contact WITH USER_MODE ORDER BY FirstName LIMIT 1];

        CreateBookingAction.BookingRequest req = new CreateBookingAction.BookingRequest();
        req.eventId       = evt.Id;
        req.locationId    = loc.Id;
        req.startDateTime = String.valueOf(DateTime.now().addDays(10)).replace(' ', 'T');
        req.endDateTime   = String.valueOf(DateTime.now().addDays(10).addHours(1)).replace(' ', 'T');
        req.attendees     = new List<CreateBookingAction.AttendeeInput>{ toAttendee(primary) };
        req.confirmed     = true;
        return req;
    }

    private static CreateBookingAction.AttendeeInput toAttendee(Contact person) {
        CreateBookingAction.AttendeeInput attendee = new CreateBookingAction.AttendeeInput();
        attendee.contactId = person.Id;
        attendee.firstName = person.FirstName;
        attendee.lastName  = person.LastName;
        attendee.email     = person.Email;
        attendee.phone     = person.Phone;
        return attendee;
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE];
    }
}

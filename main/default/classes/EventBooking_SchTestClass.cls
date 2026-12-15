@IsTest
public class EventBooking_SchTestClass {

    private static final String ALL_WEEK_DAYS = 'Mon;Tue;Wed;Thu;Fri;Sat;Sun';

    @TestSetup
    static void makeData() {
        SchedulerStaffTestData.createAdmin();
        EventBooking_SchTestDataFactory.createBaseData();
    }

    @IsTest
    static void shouldListBookableEventsAndApplyFilters() {
        Event__c evt = [SELECT Id, Name, Event_Location__c FROM Event__c WITH USER_MODE LIMIT 1];

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.EventsWrapper matching = EventBooking_Sch.fetchEventList('Test', evt.Event_Location__c, 'Event');
            EventBooking_Sch.EventsWrapper unfiltered = EventBooking_Sch.fetchEventList(null, null, null);
            EventBooking_Sch.EventsWrapper otherType = EventBooking_Sch.fetchEventList(null, null, 'Not A Type');
            Test.stopTest();

            Assert.areEqual(1, matching.evtList.size(), 'The event should match its name, location and type');
            Assert.areEqual(evt.Id, matching.evtList[0].evt.Id, 'The matching event should be returned');
            Assert.areEqual(new List<String>{ 'Mon', 'Tue', 'Wed' }, matching.evtList[0].evtWeekDays, 'The week days should be listed');
            Assert.areEqual(1, unfiltered.evtList.size(), 'Without filters every bookable event should be returned');
            Assert.areEqual(0, otherType.evtList.size(), 'An event of another type should not be returned');
            Integer grouped = matching.todaysEvents + matching.thisWeeksEvents + matching.nextWeeksEvents + matching.futureEvents;
            Assert.isTrue(grouped >= 1, 'The event should be placed in at least one week group');
        }
    }

    @IsTest
    static void shouldLoadEventDetails() {
        Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventDetailService.EventDetails withZone = EventBooking_Sch.getEventDetail(evt.Id, zone.Id, loc.Id);
            EventDetailService.EventDetails withoutZone = EventBooking_Sch.getEventDetail(evt.Id, '', '');
            Test.stopTest();

            Assert.areEqual(1, withZone.agendaList.size(), 'The agenda item of the zone should be returned');
            Assert.areEqual(1, withZone.speakerList.size(), 'The active speaker should be returned');
            Assert.areEqual(1, withZone.sponsorshipList.size(), 'The active sponsorship should be returned');
            Assert.areEqual(loc.Id, withZone.location.Id, 'The location should be returned');
            Assert.areEqual(0, withZone.faqList.size(), 'The event has no questions');
            Assert.areEqual(1, withoutZone.speakerList.size(), 'Without a zone all speakers should be returned');
            Assert.isNull(withoutZone.location, 'No location is loaded without a location Id');
        }
    }

    @IsTest
    static void shouldReturnNoDetailsForUnknownEvent() {
        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventDetailService.EventDetails details = EventBooking_Sch.getEventDetail('invalidId', null, null);
            Test.stopTest();

            Assert.areEqual(0, details.agendaList.size(), 'An unknown event has no agenda');
            Assert.areEqual(0, details.speakerList.size(), 'An unknown event has no speakers');
            Assert.areEqual(0, details.sponsorshipList.size(), 'An unknown event has no sponsors');
            Assert.areEqual(0, details.faqList.size(), 'An unknown event has no questions');
        }
    }

    @IsTest
    static void shouldBuildZoneCalendar() {
        Event__c evt = newOpenEvent('Zone Calendar Event');
        Event_Zone__c zone = new Event_Zone__c(
            Name = 'Morning',
            Event__c = evt.Id,
            Status__c = 'Active',
            Maximum_Registrations__c = 10,
            Start_Date__c = evt.Start_Date__c,
            End_Date__c = evt.End_Date__c,
            Registration_Start_Date__c = evt.Registration_Start_Date__c,
            Registration_End_Date__c = evt.Registration_End_Date__c,
            Allow_Waiting_List__c = true
        );
        insert as user zone;
        Registration_SCH__c reg = newRegistration(evt.Id, 'zone.booker@test.com');
        reg.Event_Zone__c = zone.Id;
        insert as user reg;

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.Container result = EventBooking_Sch.getAllDaysCon(evt.Id, reg.Id);
            Test.stopTest();

            Assert.areEqual(evt.Id, result.event.Id, 'The event should be returned');
            Assert.areEqual(reg.Id, result.registration.Id, 'The registration being changed should be returned');
            Assert.areEqual(2, result.dateColumnList.size(), 'Both days of the zone should be bookable');
            for (EventBooking_Sch.DateColumn day : result.dateColumnList) {
                Assert.areEqual(zone.Id, day.zone.Id, 'Each day should belong to the zone');
                Assert.areEqual(1, day.bookedQuantity, 'The timed registration of the zone should count on each day');
                Assert.areEqual('No', day.isBlank, 'Each day should have slots');
            }
            Assert.areEqual(evt.Start_Date__c.date().addDays(1), result.dateColumnList[1].availableDate, 'The second day should follow the first');
        }
    }

    @IsTest
    static void shouldBuildEventCalendarWithoutZones() {
        Event__c evt = newOpenEvent('Plain Calendar Event');
        Registration_SCH__c reg = newRegistration(evt.Id, 'day.booker@test.com');
        reg.Registration_Time__c = evt.Start_Date__c;
        reg.End_Time__c = evt.Start_Date__c.addHours(1);
        insert as user reg;
        Decimal capacity = [SELECT Available_Registrations__c FROM Event__c WHERE Id = :evt.Id WITH USER_MODE].Available_Registrations__c;

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.Container result = EventBooking_Sch.getAllDaysCon(evt.Id, '');
            Test.stopTest();

            Assert.areEqual(2, result.dateColumnList.size(), 'Both days of the event should be bookable');
            Assert.areEqual(1, result.dateColumnList[0].bookedQuantity, 'The registration covers the first day');
            Assert.areEqual(0, result.dateColumnList[1].bookedQuantity, 'The registration does not cover the second day');
            Assert.isNull(result.dateColumnList[0].zone, 'Days of an event without zones have no zone');
            Integer expected = capacity > 0 ? Integer.valueOf(capacity) : 0;
            Assert.areEqual(expected, result.dateColumnList[0].availableQuantity, 'The free places of the event should be shown');
            Assert.areEqual('', result.errMsg, 'No message is needed when days are available');
        }
    }

    @IsTest
    static void shouldExplainWhenNoDayIsBookable() {
        Event__c evt = newOpenEvent('Closed Calendar Event');
        evt.Registration_End_Date__c = System.now().addDays(-1);
        update as user evt;

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.Container result = EventBooking_Sch.getAllDaysCon(evt.Id, null);
            Test.stopTest();

            Assert.areEqual(0, result.dateColumnList.size(), 'A closed registration window has no bookable day');
            Assert.areEqual('Sorry slots not available for registration', result.errMsg, 'The user should be told why');
        }
    }

    @IsTest
    static void shouldFindContactsAndFamily() {
        Contact parentCon = new Contact(FirstName = 'Parent', LastName = 'Person', Email = 'parentcon@test.com', Phone = '5550001');
        insert as user parentCon;
        insert as user new Contact(FirstName = 'Child', LastName = 'Person', Email = 'childcon@test.com', ReportsToId = parentCon.Id);

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            List<EventBooking_Sch.RecordWrp> found = EventBooking_Sch.getSearchRecords('Test Contact');
            List<EventBooking_Sch.RecordWrp> family = EventBooking_Sch.getParentAndChildContacts(parentCon.Id);
            List<EventBooking_Sch.RecordWrp> none = EventBooking_Sch.getParentAndChildContacts('');
            Test.stopTest();

            Assert.areEqual(1, found.size(), 'The contact should be found by name');
            Assert.areEqual('1234567890', found[0].phone, 'The mobile phone should be returned');
            Assert.areEqual(2, family.size(), 'The parent and the child should be returned');
            Assert.areEqual('Parent Contact', family[0].family, 'The parent should come first');
            Assert.areEqual('5550001', family[0].phone, 'The phone is used when there is no mobile phone');
            Assert.areEqual('Reports To: Parent Person', family[1].family, 'The child should name its parent');
            Assert.isTrue(none.isEmpty(), 'A blank Id should return nothing');
        }
    }

    @IsTest
    static void shouldCreateBookingWithAdditionalAttendee() {
        Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
        EventBooking_Sch.BookingGroup bookingGroup = new EventBooking_Sch.BookingGroup();
        bookingGroup.parent = newRegistration(evt.Id, 'parent.booker@test.com');
        bookingGroup.children = new List<Registration_SCH__c>{ newRegistration(evt.Id, 'child.booker@test.com') };

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.ResultWrapper result = EventBooking_Sch.createEventBookings(
                JSON.serialize(new List<EventBooking_Sch.BookingGroup>{ bookingGroup })
            );
            Test.stopTest();

            Assert.areEqual(1, result.parentRegs.size(), 'The main registration should be created');
            Assert.areEqual(1, result.childRegs.size(), 'The additional attendee should be registered');
            Assert.areEqual(
                2,
                [SELECT COUNT() FROM Registration_SCH__c WHERE Customer_Email__c IN ('parent.booker@test.com', 'child.booker@test.com') WITH USER_MODE],
                'Both registrations should be saved'
            );
        }
    }

    @IsTest
    static void shouldRefuseDuplicateAndOverlappingBookings() {
        Event__c evt1 = newOpenEvent('Event One');
        Event__c evt2 = newOpenEvent('Event Two');
        Contact attendee = new Contact(FirstName = 'Conflict', LastName = 'User', Email = 'conflictuser@test.com');
        insert as user attendee;
        Registration_SCH__c existingReg = newRegistration(evt1.Id, attendee.Email);
        existingReg.Contact__c = attendee.Id;
        insert as user existingReg;

        Registration_SCH__c dupReg = newRegistration(evt1.Id, attendee.Email);
        dupReg.Contact__c = attendee.Id;
        Registration_SCH__c overlapReg = newRegistration(evt2.Id, attendee.Email);
        overlapReg.Contact__c = attendee.Id;
        overlapReg.Registration_Time__c = existingReg.Registration_Time__c.addMinutes(30);
        overlapReg.End_Time__c = existingReg.End_Time__c.addMinutes(30);

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            Integer refused = tryBooking(dupReg) + tryBooking(overlapReg);
            Test.stopTest();

            Assert.areEqual(2, refused, 'Both bookings should be refused');
            Assert.areEqual(1, [SELECT COUNT() FROM Registration_SCH__c WHERE Contact__c = :attendee.Id WITH USER_MODE],
                'Only the first registration should exist');
        }
    }

    @IsTest
    static void shouldReturnPrimaryEventSeating() {
        Event__c evt = newOpenEvent('Seating Test Event');
        Event_Seating_Plan__c plan = newPlan(evt.Id, null);
        plan.Is_Primary__c = true;
        insert as user plan;
        Registration_SCH__c reg = newRegistration(evt.Id, 'seated@test.com');
        reg.Booked_Seats__c = 'seat-1, seat-2';
        insert as user reg;

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.SeatingDetails details = EventBooking_Sch.getEventSeatingDetails(evt.Id, null);
            Test.stopTest();

            Assert.areEqual(plan.Layout_JSON__c, details.layoutJson, 'The primary plan should be returned');
            Assert.isTrue(details.isPrimary, 'The event plan applies to all zones');
            Assert.areEqual(new Set<String>{ 'seat-1', 'seat-2' }, new Set<String>(details.bookedSeats), 'Both booked seats should be reported');
        }
    }

    @IsTest
    static void shouldReturnZoneSeating() {
        Event__c evt = newOpenEvent('Zone Seating Event');
        Event_Zone__c zone = new Event_Zone__c(Name = 'VIP Zone', Event__c = evt.Id);
        insert as user zone;
        Event_Seating_Plan__c zonePlan = newPlan(evt.Id, zone.Id);
        insert as user zonePlan;
        Registration_SCH__c inZone = newRegistration(evt.Id, 'vip@test.com');
        inZone.Event_Zone__c = zone.Id;
        inZone.Booked_Seats__c = 'seat-A1';
        Registration_SCH__c outsideZone = newRegistration(evt.Id, 'other@test.com');
        outsideZone.Booked_Seats__c = 'seat-B1';
        insert as user new List<Registration_SCH__c>{ inZone, outsideZone };

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.SeatingDetails details = EventBooking_Sch.getEventSeatingDetails(evt.Id, zone.Id);
            Test.stopTest();

            Assert.areEqual(zonePlan.Layout_JSON__c, details.layoutJson, 'The zone plan should be returned');
            Assert.isFalse(details.isPrimary, 'A zone plan is not primary');
            Assert.areEqual(new List<String>{ 'seat-A1' }, details.bookedSeats, 'Only seats of the zone should be reported');
        }
    }

    @IsTest
    static void shouldFallBackToEventSeating() {
        Event__c evt = newOpenEvent('Fallback Event');
        Event_Seating_Plan__c plan = newPlan(evt.Id, null);
        insert as user plan;

        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.SeatingDetails fallbackDetails = EventBooking_Sch.getEventSeatingDetails(evt.Id, null);
            EventBooking_Sch.SeatingDetails nullDetails = EventBooking_Sch.getEventSeatingDetails(null, null);
            Test.stopTest();

            Assert.areEqual(plan.Layout_JSON__c, fallbackDetails.layoutJson, 'The event plan should be used without a zone');
            Assert.isTrue(String.isBlank(nullDetails.layoutJson), 'No event means no layout');
        }
    }

    private static Integer tryBooking(Registration_SCH__c reg) {
        EventBooking_Sch.BookingGroup bookingGroup = new EventBooking_Sch.BookingGroup();
        bookingGroup.parent = reg;
        bookingGroup.children = new List<Registration_SCH__c>();
        try {
            EventBooking_Sch.createEventBookings(JSON.serialize(new List<EventBooking_Sch.BookingGroup>{ bookingGroup }));
            return 0;
        } catch (AuraHandledException error) {
            return 1;
        }
    }

    private static Event__c newOpenEvent(String name) {
        Event__c evt = new Event__c(
            Name = name,
            Event_Status__c = 'Active',
            Event_Type__c = 'Event',
            Start_Date__c = System.now().addDays(1),
            End_Date__c = System.now().addDays(2),
            Registration_Start_Date__c = System.now().addDays(-5),
            Registration_End_Date__c = System.now().addDays(5),
            Maximum_Registrations__c = 20,
            Week_Days__c = ALL_WEEK_DAYS,
            Active__c = true
        );
        insert as user evt;
        return evt;
    }

    private static Registration_SCH__c newRegistration(Id eventId, String email) {
        return new Registration_SCH__c(
            Event__c = eventId,
            Customer_Name__c = 'Guest',
            Customer_Lastname__c = email.substringBefore('@'),
            Customer_Email__c = email,
            Status__c = 'Booked',
            Registration_Time__c = System.now().addDays(1),
            End_Time__c = System.now().addDays(1).addHours(2)
        );
    }

    private static Event_Seating_Plan__c newPlan(Id eventId, Id zoneId) {
        return new Event_Seating_Plan__c(
            Name = 'Plan',
            Event__c = eventId,
            Event_Zone__c = zoneId,
            Layout_JSON__c = '[{"id":"row-1","cells":[{"id":"seat-1"}]}]',
            Is_Primary__c = false,
            Active__c = true
        );
    }
}

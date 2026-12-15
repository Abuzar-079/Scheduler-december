/**
 * @description Covers the service classes behind the scheduler screens, as a staff member who holds only the Axolt
 *              Scheduler permission set.
 */
@IsTest
private class SchedulerServiceTest {
    private static final String STAFF_ALIAS = SchedulerStaffTestData.STAFF_ALIAS;

    @TestSetup
    static void setupData() {
        SchedulerStaffTestData.create();
    }

    @IsTest
    static void shouldBookAttendeesOfAgent() {
        Event__c evt = getEvent();
        CreateBookingAction.BookingRequest request = new CreateBookingAction.BookingRequest();
        request.eventId = evt.Id;
        request.zoneId = getZoneId();
        request.locationId = evt.Event_Location__c;
        request.startDateTime = '2040-05-01T09:00:00';
        request.endDateTime = '2040-05-01T10:00:00';
        request.attendees = new List<CreateBookingAction.AttendeeInput>{ newAttendee('Paula'), newAttendee('Quinn') };
        request.confirmed = true;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            CreateBookingAction.BookingResult result = CreateBookingAction.createBooking(new List<CreateBookingAction.BookingRequest>{ request })[0];
            CreateBookingAction.BookingResult again = CreateBookingAction.createBooking(new List<CreateBookingAction.BookingRequest>{ request })[0];
            Test.stopTest();
            Assert.isTrue(result.success, 'The booking should succeed: ' + result.errorMessage);
            Assert.areEqual(2, result.confirmations.size(), 'Both attendees should be confirmed');
            Assert.isTrue(again.hasError, 'The same attendees cannot be booked twice');
            Registration_SCH__c main = [SELECT Registration_Time__c FROM Registration_SCH__c WHERE Customer_Name__c = 'Paula' WITH USER_MODE];
            Assert.areEqual(DateTime.valueOf('2040-05-01 09:00:00'), main.Registration_Time__c, 'The start time should be stored');
        }
        Registration_SCH__c guest = [
            SELECT Registration_SCH__r.Customer_Name__c, Registration_Type__c, Event_Zone__c
            FROM Registration_SCH__c WHERE Customer_Name__c = 'Quinn' WITH USER_MODE
        ];
        Assert.areEqual('Paula', guest.Registration_SCH__r.Customer_Name__c, 'The guest should be linked to the main attendee');
        Assert.areEqual('Online', guest.Registration_Type__c, 'The booking should be marked as online');
        Assert.areEqual(request.zoneId, guest.Event_Zone__c, 'The zone should be stored');
    }

    private static CreateBookingAction.AttendeeInput newAttendee(String firstName) {
        CreateBookingAction.AttendeeInput attendee = new CreateBookingAction.AttendeeInput();
        attendee.firstName = firstName;
        attendee.lastName = 'Agent';
        attendee.email = firstName.toLowerCase() + '@example.com';
        attendee.phone = '5550101';
        return attendee;
    }

    @IsTest
    static void shouldSaveAndCopyEvent() {
        Event__c evt = getEvent();
        Id copyId;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            Id savedId = EventBuilder.saveEvent(new Event__c(Id = evt.Id, Name = 'Saved Event', Start_Date__c = evt.Start_Date__c));
            copyId = EventBuilder.cloneEvent(evt.Id);
            Test.stopTest();
            Assert.areEqual(evt.Id, savedId, 'The same event should be updated');
        }
        Assert.areEqual('Clone - Saved Event', [SELECT Name FROM Event__c WHERE Id = :copyId WITH USER_MODE].Name, 'The copy should be named after the event');
        Assert.areEqual(1, [SELECT COUNT() FROM Event_Zone__c WHERE Event__c = :copyId WITH USER_MODE], 'The zone should be copied');
        Assert.areEqual(1, [SELECT COUNT() FROM Speaker__c WHERE Event__c = :copyId WITH USER_MODE], 'The speaker should be copied');
        Assert.areEqual(1, [SELECT COUNT() FROM Event_FAQ__c WHERE Event__c = :copyId WITH USER_MODE], 'The question should be copied');
    }

    @IsTest
    static void shouldKeepOneSeatingPlanPerEventAndZone() {
        Event__c evt = getEvent();
        Id zoneId = getZoneId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBuilder.saveSeatingPlan(new Event_Seating_Plan__c(Layout_JSON__c = '[1]', Event__c = evt.Id, Name = 'Hall', Is_Primary__c = true));
            EventBuilder.saveSeatingPlan(new Event_Seating_Plan__c(Layout_JSON__c = '[2]', Event__c = evt.Id, Event_Zone__c = zoneId, Is_Primary__c = true));
            EventBuilder.saveSeatingPlan(new Event_Seating_Plan__c(Layout_JSON__c = '[3]', Event__c = evt.Id, Event_Zone__c = zoneId, Name = 'Balcony'));
            Test.stopTest();
        }
        List<Event_Seating_Plan__c> plans = [
            SELECT Name, Layout_JSON__c, Is_Primary__c, Active__c, Event_Zone__c
            FROM Event_Seating_Plan__c WHERE Event__c = :evt.Id WITH USER_MODE ORDER BY Name DESC
        ];
        Assert.areEqual(2, plans.size(), 'Saving again should update the plan');
        Assert.areEqual('Hall', plans[0].Name, 'The plan of the event should be renamed');
        Assert.isTrue(plans[0].Is_Primary__c, 'The plan of the event should be the primary one');
        Assert.areEqual('Balcony', plans[1].Name, 'The plan of the zone should be renamed');
        Assert.areEqual('[3]', plans[1].Layout_JSON__c, 'The last layout should be stored');
        Assert.isFalse(plans[1].Is_Primary__c, 'The plan of a zone is never the primary one');
    }

    @IsTest
    static void shouldMoveSessionToFreeDateOnly() {
        Event__c evt = getEvent();
        Date today = Date.today();
        update new Event__c(
            Id = evt.Id, Name = 'A'.repeat(80), Start_Date__c = DateTime.newInstance(today.addDays(-1), Time.newInstance(9, 0, 0, 0)),
            End_Date__c = DateTime.newInstance(today.addDays(20), Time.newInstance(17, 0, 0, 0)),
            Week_Days__c = DateTime.newInstance(today, Time.newInstance(0, 0, 0, 0)).format('EEE')
        );
        Id movedId;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            Assert.isTrue(ClientRegistration.checkDateAvailability(evt.Id, today.addDays(1)), 'A day without a session is free');
            Assert.isFalse(ClientRegistration.checkDateAvailability(evt.Id, today), 'A regular session day is taken');
            movedId = ClientRegistration.rescheduleSession(new Session_Exception__c(
                Event__c = evt.Id, Original_Date__c = today, New_Date__c = today.addDays(1), Reason__c = 'Rescheduled'
            ));
            Assert.isTrue(ClientRegistration.checkDateAvailability(evt.Id, today), 'The original day is free again');
            Assert.isFalse(ClientRegistration.checkDateAvailability(evt.Id, today.addDays(1)), 'The new day is taken');
            Assert.areEqual('That date already has a session scheduled. Please pick a different date.', getMoveError(evt.Id, today.addDays(7), today.addDays(1)), 'A taken day should be refused');
            Assert.areEqual('The new date must fall within the event\'s active dates.', getMoveError(evt.Id, today.addDays(7), today.addDays(40)), 'A day outside the event should be refused');
            Assert.areEqual('Event, original date and new date are all required.', getMoveError(evt.Id, today, null), 'The new date is required');
            Test.stopTest();
        }
        Session_Exception__c moved = [SELECT Name, Original_Date__c, New_Date__c, Exception_Type__c, Reason__c FROM Session_Exception__c WHERE Id = :movedId WITH USER_MODE];
        Assert.areEqual(today, moved.Original_Date__c, 'The original date should be stored');
        Assert.areEqual(today.addDays(1), moved.New_Date__c, 'The new date should be stored');
        Assert.areEqual('Rescheduled', moved.Exception_Type__c, 'The session should be marked as moved');
        Assert.areEqual(80, moved.Name.length(), 'A long event name should be shortened to fit');
    }

    private static String getMoveError(Id eventId, Date fromDate, Date toDate) {
        try {
            SessionScheduleService.rescheduleSession(new Session_Exception__c(Event__c = eventId, Original_Date__c = fromDate, New_Date__c = toDate));
            return null;
        } catch (SessionScheduleService.ScheduleException e) {
            return e.getMessage();
        }
    }

    @IsTest
    static void shouldKeepOneAttendanceAndFeedbackRecord() {
        Event__c evt = getEvent();
        Id regId = [SELECT Id FROM Registration_SCH__c WITH USER_MODE LIMIT 1].Id;
        Attendance__c absent = new Attendance__c(Name = 'REG', Registration__c = regId, Event__c = evt.Id, Attendance_Date__c = Date.today(), Status__c = 'Absent');
        Attendance__c present = absent.clone();
        present.Status__c = 'Present';
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            ClientRegistration.saveAttendance(new List<Attendance__c>{ absent });
            ClientRegistration.saveAttendance(new List<Attendance__c>{ present });
            RegistrationDashboardController.submitFeedback(regId, 2, 'Fair');
            RegistrationDashboardController.submitFeedback(regId, 5, 'Great');
            Test.stopTest();
        }
        Assert.areEqual('Present', [SELECT Status__c FROM Attendance__c WHERE Registration__c = :regId WITH USER_MODE].Status__c, 'The attendance should be updated');
        Assert.areEqual(5, [SELECT Rating__c FROM Event_Feedback__c WHERE Registration__c = :regId WITH USER_MODE].Rating__c, 'The feedback should be replaced');
    }

    @IsTest
    static void shouldOnlyPlanEntriesOfGivenEvents() {
        Event__c evt = getEvent();
        evt.Create_Calendar_Events__c = false;
        Id otherId = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1].Id;
        List<Event> entries = new List<Event>{ new Event(WhatId = evt.Id), new Event(WhoId = otherId) };
        EventCalendarSyncHandler.CalendarChanges changes;
        String message;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            changes = EventCalendarSyncHandler.getCalendarChanges(new List<Event__c>{ evt }, new List<Session_Exception__c>(), entries);
            Test.stopTest();
        }
        System.runAs(getUser(SchedulerStaffTestData.OWNER_ALIAS)) {
            try {
                EventCalendarSyncHandler.getCalendarChanges(new List<Event__c>{ evt }, new List<Session_Exception__c>(), entries);
            } catch (EventCalendarSyncHandler.CalendarAccessException e) {
                message = e.getMessage();
            }
        }
        Assert.areEqual(1, changes.toDelete.size(), 'Only entries of the given event should be removed');
        Assert.areEqual(evt.Id, changes.toDelete[0].WhatId, 'Entries of other records should be left alone');
        Assert.isNotNull(message, 'Users who may not edit calendar entries should be refused');
    }

    private static Event__c getEvent() {
        return [SELECT Id, Event_Location__c, Start_Date__c FROM Event__c WITH USER_MODE LIMIT 1];
    }

    private static Id getZoneId() {
        return [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1].Id;
    }

    private static User getUser(String userAlias) {
        return [SELECT Id FROM User WHERE Alias = :userAlias AND IsActive = TRUE WITH USER_MODE LIMIT 1];
    }
}

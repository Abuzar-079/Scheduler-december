@IsTest
private class AttendanceServiceTest {

    private static final String ALL_DAYS = 'Mon;Tue;Wed;Thu;Fri;Sat;Sun';

    @TestSetup
    static void setup() {
        Event__c event = new Event__c(
            Name = 'Attendance Test Event', Active__c = true, Week_Days__c = ALL_DAYS,
            Start_Date__c = DateTime.now().addDays(-10), End_Date__c = DateTime.now().addDays(10)
        );
        insert event;
        Registration_SCH__c registration = new Registration_SCH__c(
            Event__c = event.Id, Customer_Name__c = 'Test', Customer_Lastname__c = 'Registrant', Customer_Email__c = 'reg@test.com',
            Registration_Time__c = DateTime.now().addDays(-10), End_Time__c = DateTime.now().addDays(10)
        );
        insert registration;
        insert new Attendance__c(Registration__c = registration.Id, Attendance_Date__c = Date.today(), Status__c = 'Present');
    }

    @IsTest
    static void shouldListActiveEventsAndExpectedRegistrations() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Test.startTest();
            List<Event__c> events = ClientRegistration.getEvents();
            List<Registration_SCH__c> expected = ClientRegistration.getRegistrations(eventId, Date.today());
            List<Registration_SCH__c> noEvent = ClientRegistration.getRegistrations(null, Date.today());
            List<Registration_SCH__c> noDate = ClientRegistration.getRegistrations(eventId, null);
            Test.stopTest();

            Assert.areEqual('Attendance Test Event', events[0].Name, 'The active event should be listed');
            Assert.areEqual(1, expected.size(), 'The registration covering today should be expected');
            Assert.isTrue(noEvent.isEmpty() && noDate.isEmpty(), 'Nothing is expected without an event and a date');
        }
    }

    @IsTest
    static void shouldExpectNobodyOutsideTheSessionDays() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Date today = Date.today();
            update new Event__c(Id = eventId, Week_Days__c = getOtherDay(today));
            Test.startTest();
            List<Registration_SCH__c> otherDay = ClientRegistration.getRegistrations(eventId, today);
            update new Event__c(Id = eventId, Week_Days__c = null);
            List<Registration_SCH__c> noDays = ClientRegistration.getRegistrations(eventId, today);
            Test.stopTest();

            Assert.isTrue(otherDay.isEmpty(), 'Today is not a session day of the event');
            Assert.isTrue(noDays.isEmpty(), 'An event without session days has no sessions');
        }
    }

    @IsTest
    static void shouldFollowCancelledAndMovedSessions() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Date today = Date.today();
            update new Event__c(Id = eventId, Week_Days__c = getOtherDay(today));
            insert new Session_Exception__c(Event__c = eventId, Original_Date__c = today.addDays(-1), New_Date__c = today, Exception_Type__c = 'Added', Reason__c = 'Extra');
            insert new Session_Exception__c(Event__c = eventId, Original_Date__c = today.addDays(1), Exception_Type__c = 'Cancelled', Reason__c = 'Holiday');

            Test.startTest();
            List<Registration_SCH__c> addedDay = ClientRegistration.getRegistrations(eventId, today);
            List<Registration_SCH__c> cancelledDay = ClientRegistration.getRegistrations(eventId, today.addDays(1));
            AttendanceService.SessionChange added = ClientRegistration.getSessionException(eventId, today);
            AttendanceService.SessionChange cancelled = ClientRegistration.getSessionException(eventId, today.addDays(1));
            AttendanceService.SessionChange unchanged = ClientRegistration.getSessionException(eventId, today.addDays(2));
            Test.stopTest();

            Assert.areEqual(1, addedDay.size(), 'A session added to a day brings the registrations');
            Assert.isTrue(cancelledDay.isEmpty(), 'A cancelled session has no attendees');
            Assert.areEqual('Added', added.exceptionType, 'The added session should be reported');
            Assert.areEqual('Holiday', cancelled.reason, 'The reason of the cancellation should be reported');
            Assert.areEqual(today.addDays(1), cancelled.originalDate, 'The cancelled date should be reported');
            Assert.isNull(unchanged, 'An unchanged session has no change');
            Assert.isNull(ClientRegistration.getSessionException(null, today), 'No event means no change');
        }
    }

    @IsTest
    static void shouldReadAttendanceOfDayAndRange() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Test.startTest();
            List<Attendance__c> ofDay = ClientRegistration.getAttendanceForDate(eventId, Date.today());
            List<Attendance__c> ofRange = ClientRegistration.getAttendanceForDateRange(eventId, Date.today().addDays(-1), Date.today().addDays(1));
            Test.stopTest();

            Assert.areEqual('Present', ofDay[0].Status__c, 'The attendance of the day should be returned');
            Assert.areEqual('Registrant', ofRange[0].Registration__r.Customer_Lastname__c, 'The registration should be named');
        }
    }

    @IsTest
    static void shouldSaveAndUpdateAttendance() {
        System.runAs(testUser()) {
            Id registrationId = [SELECT Id FROM Registration_SCH__c LIMIT 1].Id;
            Date tomorrow = Date.today().addDays(1);
            Test.startTest();
            ClientRegistration.saveAttendance(new List<Attendance__c>{
                new Attendance__c(Registration__c = registrationId, Attendance_Date__c = tomorrow, Status__c = 'Present')
            });
            ClientRegistration.saveAttendance(new List<Attendance__c>{
                new Attendance__c(Registration__c = registrationId, Attendance_Date__c = tomorrow, Status__c = 'Absent')
            });
            Test.stopTest();

            Attendance__c saved = [SELECT Duplicate_Check__c, Status__c FROM Attendance__c WHERE Attendance_Date__c = :tomorrow];
            Assert.areEqual(registrationId + '_' + String.valueOf(tomorrow), saved.Duplicate_Check__c, 'The key should name the registration and date');
            Assert.areEqual('Absent', saved.Status__c, 'Saving again should update the same record');
        }
    }

    @IsTest
    static void shouldCountAttendanceOfTheWeek() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Date weekStart = Date.today().addDays(-1);
            Id registrationId = [SELECT Id FROM Registration_SCH__c LIMIT 1].Id;
            insert new Attendance__c(Registration__c = registrationId, Attendance_Date__c = weekStart, Status__c = 'Late');

            Test.startTest();
            Map<String, Map<String, Integer>> summary = ClientRegistration.getWeeklyAttendanceSummary(eventId, weekStart);
            Test.stopTest();

            Assert.areEqual(7, summary.size(), 'Every day of the week should be counted');
            Assert.areEqual(1, summary.get(String.valueOf(weekStart)).get('Late'), 'The late arrival should be counted');
            Assert.areEqual(1, summary.get(String.valueOf(Date.today())).get('Present'), 'The present attendee should be counted');
            Assert.areEqual(0, summary.get(String.valueOf(weekStart.addDays(2))).get('Present'), 'A day without attendance counts zero');
        }
    }

    @IsTest
    static void shouldCreateCheckinToken() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Test.startTest();
            String token = ClientRegistration.generateCheckinToken(eventId);
            Test.stopTest();

            Assert.areEqual(String.valueOf(eventId), String.valueOf(CheckinTokenService.validateToken(token).get('eventId')), 'The token should name the event');
        }
    }

    private static String getOtherDay(Date onDate) {
        return DateTime.newInstance(onDate.addDays(3), Time.newInstance(0, 0, 0, 0)).format('EEE');
    }

    private static Id getEventId() {
        return [SELECT Id FROM Event__c LIMIT 1].Id;
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

@IsTest
private class RegistrationDashboardControllerTest {

    private static final String TEST_EMAIL = 'dashboard.tester@test.com';

    @TestSetup
    static void setup() {
        // Event with a 10-day window ending today, every day of the week allowed,
        // so scheduledDates == every calendar day from start to today.
        Event__c fullAttendanceEvent = new Event__c(
            Name = 'Full Attendance Event',
            Start_Date__c = DateTime.now().addDays(-9),
            End_Date__c   = DateTime.now(),
            Week_Days__c  = 'Mon;Tue;Wed;Thu;Fri;Sat;Sun'
        );

        Event__c brokenStreakEvent = new Event__c(
            Name = 'Broken Streak Event',
            Start_Date__c = DateTime.now().addDays(-9),
            End_Date__c   = DateTime.now(),
            Week_Days__c  = 'Mon;Tue;Wed;Thu;Fri;Sat;Sun'
        );

        Event__c futureEvent = new Event__c(
            Name = 'Future Event',
            Start_Date__c = DateTime.now().addDays(5),
            End_Date__c   = DateTime.now().addDays(10),
            Week_Days__c  = 'Mon;Tue;Wed;Thu;Fri;Sat;Sun'
        );

        insert new List<Event__c>{ fullAttendanceEvent, brokenStreakEvent, futureEvent };

        Registration_SCH__c regFull = new Registration_SCH__c(
            Customer_Name__c  = 'Dashboard Tester',
            Customer_Email__c = TEST_EMAIL,
            Event__c           = fullAttendanceEvent.Id
        );

        Registration_SCH__c regBroken = new Registration_SCH__c(
            Customer_Name__c  = 'Dashboard Tester',
            Customer_Email__c = TEST_EMAIL,
            Event__c           = brokenStreakEvent.Id
        );

        Registration_SCH__c regFuture = new Registration_SCH__c(
            Customer_Name__c  = 'Dashboard Tester',
            Customer_Email__c = TEST_EMAIL,
            Event__c           = futureEvent.Id
        );

        insert new List<Registration_SCH__c>{ regFull, regBroken, regFuture };

        // Perfect attendance: mark every day from start to today as Present.
        List<Attendance__c> attendances = new List<Attendance__c>();
        for (Date d = fullAttendanceEvent.Start_Date__c.date(); d <= Date.today(); d = d.addDays(1)) {
            attendances.add(new Attendance__c(
                Registration__c    = regFull.Id,
                Attendance_Date__c = d,
                Status__c           = 'Present'
            ));
        }

        // Broken streak: attend the earliest days, miss a day in the middle,
        // then miss today (so currentStreak walking back from today is 0),
        // but still have a longest streak > 0 earlier in the range.
        Date brokenStart = brokenStreakEvent.Start_Date__c.date();
        attendances.add(new Attendance__c(Registration__c = regBroken.Id, Attendance_Date__c = brokenStart, Status__c = 'Present'));
        attendances.add(new Attendance__c(Registration__c = regBroken.Id, Attendance_Date__c = brokenStart.addDays(1), Status__c = 'Present'));
        attendances.add(new Attendance__c(Registration__c = regBroken.Id, Attendance_Date__c = brokenStart.addDays(2), Status__c = 'Present'));
        // day 3 intentionally skipped (absent) to break the streak
        attendances.add(new Attendance__c(Registration__c = regBroken.Id, Attendance_Date__c = brokenStart.addDays(4), Status__c = 'Absent'));

        insert attendances;

        // Existing feedback for the full-attendance registration only.
        Event_Feedback__c fb = new Event_Feedback__c(
            Registration__c = regFull.Id,
            Event__c        = fullAttendanceEvent.Id,
            Rating__c       = 5,
            Comments__c     = 'Great session',
            Duplicate_Check__c   = regFull.Id
        );
        insert fb;
    }

    private static Registration_SCH__c getReg(String eventName) {
        return [
            SELECT Id, Event__c, Event__r.Name
            FROM Registration_SCH__c
            WHERE Event__r.Name = :eventName
            LIMIT 1
        ];
    }

    @IsTest
    static void testGetDashboardByEmailReturnsAllRegistrations() {
        System.runAs(testUser()) {
            Test.startTest();
            RegistrationDashboardController.DashboardResult result =
                RegistrationDashboardController.getDashboard(TEST_EMAIL, null);
            Test.stopTest();

            System.assertEquals(3, result.totalRegistrations);
            System.assertEquals('Dashboard Tester', result.customerName);
            System.assert(result.totalDaysAttended > 0);
        }
    }

    @IsTest
    static void testGetDashboardPerfectAttendanceBadgesAndStreak() {
        System.runAs(testUser()) {
            Registration_SCH__c regFull = getReg('Full Attendance Event');

            Test.startTest();
            RegistrationDashboardController.DashboardResult result =
                RegistrationDashboardController.getDashboard(null, regFull.Id);
            Test.stopTest();

            System.assertEquals(1, result.registrations.size());
            RegistrationDashboardController.RegistrationSummary summary = result.registrations[0];

            System.assertEquals(summary.scheduledSoFar, summary.daysAttended);
            System.assertEquals(100, summary.attendancePct);
            System.assertEquals(summary.scheduledSoFar, summary.currentStreak);
            System.assertEquals(summary.scheduledSoFar, summary.longestStreak);
            System.assertEquals(Date.today(), summary.lastAttendedDate);

            Boolean hasPerfectBadge = false;
            Boolean hasFirstCheckin = false;
            for (RegistrationDashboardController.Badge b : summary.badges) {
                if (b.label == 'Perfect Attendance') {
                    hasPerfectBadge = true;
                }
                if (b.label == 'First Check-in') {
                    hasFirstCheckin = true;
                }
            }
            System.assertEquals(true, hasPerfectBadge);
            System.assertEquals(true, hasFirstCheckin);

            // Feedback already submitted in setup
            System.assertEquals(true, summary.feedbackSubmitted);
            System.assertEquals(5, summary.existingRating);
            System.assertEquals('Great session', summary.existingComments);
        }
    }

    @IsTest
    static void testGetDashboardBrokenStreakCurrentResetsButLongestPersists() {
        System.runAs(testUser()) {
            Registration_SCH__c regBroken = getReg('Broken Streak Event');

            Test.startTest();
            RegistrationDashboardController.DashboardResult result =
                RegistrationDashboardController.getDashboard(null, regBroken.Id);
            Test.stopTest();

            RegistrationDashboardController.RegistrationSummary summary = result.registrations[0];

            // Attended 3 consecutive days early in the range, then a gap ->
            // longest streak should be 3, current streak (walking back from
            // most recent scheduled day, which was never attended) should be 0.
            System.assertEquals(3, summary.longestStreak);
            System.assertEquals(0, summary.currentStreak);
            System.assertEquals(false, summary.feedbackSubmitted);
            System.assertEquals(null, summary.existingRating);
        }
    }

    @IsTest
    static void testGetDashboardFutureEventNoScheduledDatesYet() {
        System.runAs(testUser()) {
            Registration_SCH__c regFuture = getReg('Future Event');

            Test.startTest();
            RegistrationDashboardController.DashboardResult result =
                RegistrationDashboardController.getDashboard(null, regFuture.Id);
            Test.stopTest();

            RegistrationDashboardController.RegistrationSummary summary = result.registrations[0];
            System.assertEquals(0, summary.scheduledSoFar);
            System.assertEquals(0, summary.daysAttended);
            System.assertEquals(0, summary.attendancePct);
            System.assertEquals(0, summary.currentStreak);
            System.assertEquals(0, summary.longestStreak);
            System.assertEquals(null, summary.lastAttendedDate);
        }
    }

    @IsTest
    static void testGetDashboardBlankInputsReturnsEmptyResult() {
        System.runAs(testUser()) {
            Test.startTest();
            RegistrationDashboardController.DashboardResult result =
                RegistrationDashboardController.getDashboard(null, null);
            Test.stopTest();

            System.assertEquals(0, result.registrations.size());
            System.assertEquals(0, result.totalDaysAttended);
            System.assertEquals(0, result.bestCurrentStreak);
        }
    }

    @IsTest
    static void testGetDashboardNoMatchingRegistrations() {
        System.runAs(testUser()) {
            Test.startTest();
            RegistrationDashboardController.DashboardResult result =
                RegistrationDashboardController.getDashboard('nobody@nowhere.com', null);
            Test.stopTest();

            System.assertEquals(0, result.registrations.size());
        }
    }

    @IsTest
    static void testGetDashboardEmailCaseAndWhitespaceNormalized() {
        System.runAs(testUser()) {
            Test.startTest();
            RegistrationDashboardController.DashboardResult result =
                RegistrationDashboardController.getDashboard('  ' + TEST_EMAIL.toUpperCase() + '  ', null);
            Test.stopTest();

            System.assertEquals(3, result.registrations.size());
        }
    }

    @IsTest
    static void testSubmitFeedbackSuccessInsertsNewRecord() {
        System.runAs(testUser()) {
            Registration_SCH__c regBroken = getReg('Broken Streak Event');

            Test.startTest();
            RegistrationDashboardController.submitFeedback(regBroken.Id, 4, 'Pretty good');
            Test.stopTest();

            Event_Feedback__c fb = [
                SELECT Rating__c, Comments__c
                FROM Event_Feedback__c
                WHERE Registration__c = :regBroken.Id
            ];
            System.assertEquals(4, fb.Rating__c);
            System.assertEquals('Pretty good', fb.Comments__c);
        }
    }

    @IsTest
    static void testSubmitFeedbackResubmissionOverwritesExisting() {
        System.runAs(testUser()) {
            Registration_SCH__c regFull = getReg('Full Attendance Event');

            Test.startTest();
            RegistrationDashboardController.submitFeedback(regFull.Id, 2, 'Changed my mind');
            Test.stopTest();

            List<Event_Feedback__c> fbList = [
                SELECT Id, Rating__c, Comments__c
                FROM Event_Feedback__c
                WHERE Registration__c = :regFull.Id
            ];
            System.assertEquals(1, fbList.size()); // still just one record (upsert by Duplicate_Check__c)
            System.assertEquals(2, fbList[0].Rating__c);
            System.assertEquals('Changed my mind', fbList[0].Comments__c);
        }
    }

    @IsTest
    static void testSubmitFeedbackMissingRegistrationOrEventThrows() {
        Integer feedbackBefore = [SELECT COUNT() FROM Event_Feedback__c];
        System.runAs(testUser()) {
            Test.startTest();
            try {
                RegistrationDashboardController.submitFeedback(null, 3, 'x');
                System.assert(false, 'Expected AuraHandledException for missing registrationId');
            } catch (AuraHandledException e) {
                System.assertEquals('Missing registration or event.', e.getMessage());
            }

            try {
                RegistrationDashboardController.submitFeedback('someRegId', 3, 'x');
                System.assert(false, 'Expected AuraHandledException for an unknown registration');
            } catch (AuraHandledException e) {
                System.assertEquals('Could not save your feedback: Missing registration or event.', e.getMessage());
            }
            Test.stopTest();
            System.assertEquals(feedbackBefore, [SELECT COUNT() FROM Event_Feedback__c], 'Nothing should be saved');
        }
    }

    @IsTest
    static void testSubmitFeedbackInvalidRatingThrows() {
        System.runAs(testUser()) {
            Registration_SCH__c regFull = getReg('Full Attendance Event');

            Test.startTest();
            try {
                RegistrationDashboardController.submitFeedback(regFull.Id, 0, 'bad');
                System.assert(false, 'Expected AuraHandledException for rating below range');
            } catch (AuraHandledException e) {
                System.assert(true);
            }

            try {
                RegistrationDashboardController.submitFeedback(regFull.Id, 6, 'bad');
                System.assert(false, 'Expected AuraHandledException for rating above range');
            } catch (AuraHandledException e) {
                System.assert(true);
            }

            try {
                RegistrationDashboardController.submitFeedback(regFull.Id, null, 'bad');
                System.assert(false, 'Expected AuraHandledException for null rating');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testDashboardSkipsRegistrationsWithoutEvent() {
        insert new Registration_SCH__c(Customer_Name__c = 'Dashboard Tester', Customer_Email__c = TEST_EMAIL);
        System.runAs(testUser()) {
            Test.startTest();
            RegistrationDashboardController.DashboardResult result = RegistrationDashboardController.getDashboard(TEST_EMAIL, null);
            Test.stopTest();

            System.assertEquals(3, result.totalRegistrations, 'A registration without an event should not be shown');
        }
    }

    @IsTest
    static void testValidateCheckinTokenNamesEvent() {
        Registration_SCH__c regFull = getReg('Full Attendance Event');
        String unknownEventId = Event__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix() + '000000000001';
        System.runAs(testUser()) {
            Test.startTest();
            Map<String, Object> valid = RegistrationDashboardController.validateCheckinToken(CheckinTokenService.generateToken(regFull.Event__c));
            Map<String, Object> unknownEvent = RegistrationDashboardController.validateCheckinToken(CheckinTokenService.generateToken(unknownEventId));
            Map<String, Object> garbage = RegistrationDashboardController.validateCheckinToken('not-a-token');
            Test.stopTest();

            System.assertEquals(true, valid.get('valid'), 'A fresh token should be valid: ' + valid.get('reason'));
            System.assertEquals('Full Attendance Event', valid.get('eventName'), 'The event name should be returned');
            System.assertEquals(false, unknownEvent.get('valid'), 'A token of a missing event should be refused');
            System.assert(String.valueOf(unknownEvent.get('reason')).startsWith('Event not found'), 'The reason should name the missing event');
            System.assertEquals(false, garbage.get('valid'), 'A malformed token should be refused');
        }
    }

    @IsTest
    static void testProcessCheckinMarksAttendeePresent() {
        Registration_SCH__c regBroken = getReg('Broken Streak Event');
        System.runAs(testUser()) {
            String token = CheckinTokenService.generateToken(regBroken.Event__c);
            Test.startTest();
            Map<String, Object> result = RegistrationDashboardController.processCheckin(token, '  ' + TEST_EMAIL.toUpperCase() + ' ');
            Test.stopTest();

            System.assertEquals(true, result.get('success'), 'The check-in should succeed: ' + result.get('message'));
            System.assertEquals('Dashboard Tester', result.get('registrantName'), 'The attendee should be named');
        }
        System.assertEquals(1, [
            SELECT COUNT() FROM Attendance__c
            WHERE Registration__c = :regBroken.Id AND Attendance_Date__c = TODAY AND Status__c = 'Present'
        ], 'Today should be marked present');
    }

    @IsTest
    static void testProcessCheckinRefusesUnknownTokenOrEmail() {
        Registration_SCH__c regBroken = getReg('Broken Streak Event');
        System.runAs(testUser()) {
            String token = CheckinTokenService.generateToken(regBroken.Event__c);
            Test.startTest();
            Map<String, Object> badToken = RegistrationDashboardController.processCheckin('not-a-token', TEST_EMAIL);
            Map<String, Object> otherEmail = RegistrationDashboardController.processCheckin(token, 'someone.else@test.com');
            Map<String, Object> noEmail = RegistrationDashboardController.processCheckin(token, null);
            Test.stopTest();

            System.assertEquals('Invalid or expired QR code.', badToken.get('message'), 'A bad token should be refused');
            System.assertEquals('No registration found for this email and event.', otherEmail.get('message'), 'An unknown email should be refused');
            System.assertEquals(false, noEmail.get('success'), 'A missing email should be refused');
        }
        System.assertEquals(0, [
            SELECT COUNT() FROM Attendance__c WHERE Registration__c = :regBroken.Id AND Attendance_Date__c = TODAY
        ], 'Nothing should be saved');
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

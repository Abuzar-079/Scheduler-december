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
            RegistrationDashboardController.submitFeedback(
                regBroken.Id, regBroken.Event__c, 4, 'Pretty good'
            );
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
            RegistrationDashboardController.submitFeedback(
                regFull.Id, regFull.Event__c, 2, 'Changed my mind'
            );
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
        System.runAs(testUser()) {
            Test.startTest();
            try {
                RegistrationDashboardController.submitFeedback(null, 'someEventId', 3, 'x');
                System.assert(false, 'Expected AuraHandledException for missing registrationId');
            } catch (AuraHandledException e) {
                System.assert(true);
            }

            try {
                RegistrationDashboardController.submitFeedback('someRegId', null, 3, 'x');
                System.assert(false, 'Expected AuraHandledException for missing eventId');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testSubmitFeedbackInvalidRatingThrows() {
        System.runAs(testUser()) {
            Registration_SCH__c regFull = getReg('Full Attendance Event');

            Test.startTest();
            try {
                RegistrationDashboardController.submitFeedback(regFull.Id, regFull.Event__c, 0, 'bad');
                System.assert(false, 'Expected AuraHandledException for rating below range');
            } catch (AuraHandledException e) {
                System.assert(true);
            }

            try {
                RegistrationDashboardController.submitFeedback(regFull.Id, regFull.Event__c, 6, 'bad');
                System.assert(false, 'Expected AuraHandledException for rating above range');
            } catch (AuraHandledException e) {
                System.assert(true);
            }

            try {
                RegistrationDashboardController.submitFeedback(regFull.Id, regFull.Event__c, null, 'bad');
                System.assert(false, 'Expected AuraHandledException for null rating');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

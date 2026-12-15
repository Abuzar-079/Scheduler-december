@IsTest
private class EventCalendarSyncTest {

    private static User createTestUser() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User u = new User(
            FirstName = 'Sync',
            LastName = 'Tester',
            Alias = 'synctst',
            Email = 'sync.tester@example.com.test',
            Username = 'sync.tester@example.com.' + DateTime.now().getTime() + '.test',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = p.Id
        );
        insert u;
        return u;
    }

    // Builds a weekly Event__c with calendar sync on: starts on a known Monday, runs 3 weeks,
    // scheduled Mon/Wed/Fri, 10:00 AM - 11:00 AM each occurrence.
    private static Event__c buildWeeklyEvent(Id ownerId) {
        Date startMonday = Date.newInstance(2026, 9, 7); // known Monday
        Event__c evt = new Event__c(
            Name = 'Sync Test Event',
            User__c = ownerId,
            Create_Calendar_Events__c = true,
            Week_Days__c = 'Mon;Wed;Fri',
            Start_Date__c = DateTime.newInstance(startMonday, Time.newInstance(10, 0, 0, 0)),
            End_Date__c = DateTime.newInstance(startMonday.addDays(20), Time.newInstance(11, 0, 0, 0))
        );
        return evt;
    }

    // ---- EventTrigger / handleEventAfterInsert ---------------------------

    @IsTest
    static void testEventInsertCreatesCalendarEventsOnMatchingWeekdays() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);

            Test.startTest();
            insert evt;
            Test.stopTest();

            List<Event> created = [
                SELECT Id, OwnerId, Subject, ActivityDate, StartDateTime, EndDateTime
                FROM Event WHERE WhatId = :evt.Id ORDER BY ActivityDate
            ];

            // Mon/Wed/Fri across 3 weeks (Sep 7 - Sep 27, 2026) = 9 occurrences
            System.assertEquals(9, created.size(), 'Expected one Event per Mon/Wed/Fri in range');
            for (Event e : created) {
                System.assertEquals(u.Id, e.OwnerId);
                System.assertEquals('Sync Test Event', e.Subject);
                System.assertEquals(Time.newInstance(10, 0, 0, 0), e.StartDateTime.time());
                System.assertEquals(Time.newInstance(11, 0, 0, 0), e.EndDateTime.time());
            }
        }
    }

    @IsTest
    static void testEventInsertNoCalendarEventsWhenSyncDisabled() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            evt.Create_Calendar_Events__c = false;

            Test.startTest();
            insert evt;
            Test.stopTest();

            List<Event> created = [SELECT Id FROM Event WHERE WhatId = :evt.Id];
            System.assertEquals(0, created.size(), 'No calendar Events should be created when sync is off');
        }
    }

    // ---- EventTrigger / handleEventAfterUpdate ---------------------------

    @IsTest
    static void testEventUpdateScheduleChangeResyncsCalendarEvents() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            insert evt;

            Integer beforeCount = [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id];
            System.assertEquals(9, beforeCount);

            Test.startTest();
            // Shrink the window to a single week and drop Friday from the pattern
            evt.End_Date__c = DateTime.newInstance(Date.newInstance(2026, 9, 13), Time.newInstance(11, 0, 0, 0));
            evt.Week_Days__c = 'Mon;Wed';
            update evt;
            Test.stopTest();

            List<Event> afterUpdate = [SELECT Id, ActivityDate FROM Event WHERE WhatId = :evt.Id ORDER BY ActivityDate];
            System.assertEquals(2, afterUpdate.size(), 'Only Mon+Wed in the first week should remain');
            System.assertEquals(Date.newInstance(2026, 9, 7), afterUpdate[0].ActivityDate);
            System.assertEquals(Date.newInstance(2026, 9, 9), afterUpdate[1].ActivityDate);
        }
    }

    @IsTest
    static void testEventUpdateTurningOffSyncDeletesExistingCalendarEvents() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            insert evt;
            System.assertEquals(9, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id]);

            Test.startTest();
            evt.Create_Calendar_Events__c = false;
            update evt;
            Test.stopTest();

            System.assertEquals(0, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id],
                'Turning sync off should clear out previously generated calendar Events');
        }
    }

    @IsTest
    static void testEventUpdateTurningOnSyncCreatesCalendarEvents() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            evt.Create_Calendar_Events__c = false;
            insert evt;
            System.assertEquals(0, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id]);

            Test.startTest();
            evt.Create_Calendar_Events__c = true;
            update evt;
            Test.stopTest();

            System.assertEquals(9, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id],
                'Turning sync on should generate calendar Events for the existing schedule');
        }
    }

    @IsTest
    static void testEventUpdateUnrelatedFieldChangeDoesNotResync() {
        System.runAs(testUser()) {
            // Sanity check that a no-op resync (no schedule/user/name change) doesn't
            // error out or duplicate Events - handler should just leave things as-is.
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            insert evt;

            Test.startTest();
            evt.Create_Calendar_Events__c = true; // same value, isSyncing && !wasSyncing is false, scheduleChanged false
            update evt;
            Test.stopTest();

            System.assertEquals(9, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id]);
        }
    }

    // ---- SessionExceptionTrigger / Cancelled ------------------------------

    @IsTest
    static void testSessionExceptionCancelledRemovesThatOccurrence() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            insert evt;
            System.assertEquals(9, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id]);

            Date targetMonday = Date.newInstance(2026, 9, 7);

            Test.startTest();
            insert new Session_Exception__c(
                Event__c = evt.Id,
                Original_Date__c = targetMonday,
                Exception_Type__c = 'Cancelled'
            );
            Test.stopTest();

            List<Event> remaining = [SELECT Id, ActivityDate FROM Event WHERE WhatId = :evt.Id];
            System.assertEquals(8, remaining.size());
            for (Event e : remaining) {
                System.assertNotEquals(targetMonday, e.ActivityDate);
            }
        }
    }

    // ---- SessionExceptionTrigger / Rescheduled ----------------------------

    @IsTest
    static void testSessionExceptionRescheduledMovesOccurrenceToNewDate() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            insert evt;

            Date originalDate = Date.newInstance(2026, 9, 7); // Mon
            Date newDate = Date.newInstance(2026, 9, 10);     // Thu (not in Mon/Wed/Fri pattern)

            Test.startTest();
            insert new Session_Exception__c(
                Event__c = evt.Id,
                Original_Date__c = originalDate,
                New_Date__c = newDate,
                Exception_Type__c = 'Rescheduled'
            );
            Test.stopTest();

            List<Event> synced = [SELECT Id, ActivityDate FROM Event WHERE WhatId = :evt.Id ORDER BY ActivityDate];
            System.assertEquals(9, synced.size(), 'Same total count - one date swapped for another');

            Set<Date> dates = new Set<Date>();
            for (Event e : synced) {
                dates.add(e.ActivityDate);
            }
            System.assert(!dates.contains(originalDate), 'Original date should no longer have a calendar Event');
            System.assert(dates.contains(newDate), 'New date should have a calendar Event');
        }
    }

    // ---- SessionExceptionTrigger / Added -----------------------------------

    @IsTest
    static void testSessionExceptionAddedCreatesExtraOccurrence() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            insert evt;
             Date orgDate = Date.newInstance(2026, 9, 11);
            Date extraDate = Date.newInstance(2026, 9, 12); // Saturday, outside the weekly pattern

            Test.startTest();
            insert new Session_Exception__c(
                Event__c = evt.Id,
                Original_Date__c = orgDate,
                New_Date__c = extraDate,
                Exception_Type__c = 'Added'
            );
            Test.stopTest();

            List<Event> synced = [SELECT Id, ActivityDate FROM Event WHERE WhatId = :evt.Id];
            System.assertEquals(10, synced.size(), 'Weekly pattern occurrences plus the ad-hoc Added date');

            Boolean foundExtra = false;
            for (Event e : synced) {
                if (e.ActivityDate == extraDate) {
                    foundExtra = true;
                }
            }
            System.assert(foundExtra, 'Added exception date should get its own calendar Event');
        }
    }

    // ---- SessionExceptionTrigger / delete ----------------------------------

    @IsTest
    static void testSessionExceptionDeleteRestoresOriginalOccurrence() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            insert evt;

            Date targetMonday = Date.newInstance(2026, 9, 7);
            Session_Exception__c se = new Session_Exception__c(
                Event__c = evt.Id,
                Original_Date__c = targetMonday,
                Exception_Type__c = 'Cancelled'
            );
            insert se;
            System.assertEquals(8, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id]);

            Test.startTest();
            delete se;
            Test.stopTest();

            List<Event> restored = [SELECT Id, ActivityDate FROM Event WHERE WhatId = :evt.Id];
            System.assertEquals(9, restored.size(), 'Deleting the cancellation should bring the occurrence back');
        }
    }

    // ---- SessionExceptionTrigger / on an Event__c with sync disabled ------

    @IsTest
    static void testSessionExceptionNoSyncWhenCreateCalendarEventsIsFalse() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            evt.Create_Calendar_Events__c = false;
            insert evt;

            Test.startTest();
            insert new Session_Exception__c(
                Event__c = evt.Id,
                Original_Date__c = Date.newInstance(2026, 9, 11),
                New_Date__c = Date.newInstance(2026, 9, 12),
                Exception_Type__c = 'Added'
            );
            Test.stopTest();

            System.assertEquals(0, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id],
                'handleExceptionChange should filter out Events with Create_Calendar_Events__c = false');
        }
    }

    // ---- bulk / governor-limit safety --------------------------------------

    @IsTest
    static void testBulkEventInsertHandlesMultipleEventsInOneTransaction() {
        System.runAs(testUser()) {
            User u = createTestUser();
            List<Event__c> events = new List<Event__c>();
            for (Integer i = 0; i < 20; i++) {
                events.add(buildWeeklyEvent(u.Id));
            }

            Test.startTest();
            insert events;
            Test.stopTest();

            // 20 events x 9 occurrences each = 180 calendar Events, all in one sync pass
            Integer totalCreated = [SELECT COUNT() FROM Event WHERE WhatId IN :events];
            System.assertEquals(180, totalCreated);
        }
    }

    @IsTest
    static void testEventWithoutDatesSavesWithoutCalendarEvents() {
        System.runAs(testUser()) {
            User u = createTestUser();
            Event__c evt = buildWeeklyEvent(u.Id);
            evt.Start_Date__c = null;
            evt.End_Date__c = null;

            Test.startTest();
            insert evt;
            Test.stopTest();

            System.assertNotEquals(null, evt.Id, 'An event without dates should still be saved');
            System.assertEquals(0, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id], 'An event without dates has no schedule to sync');
        }
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

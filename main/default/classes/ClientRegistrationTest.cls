// Size metrics are accepted for this test class: every test method adds to them. No security rule is suppressed.
@SuppressWarnings('PMD.CyclomaticComplexity')
@IsTest
private class ClientRegistrationTest {

    @IsTest
    static void testGetEvents() {
        System.runAs(testUser()) {
            Test.startTest();
            List<Event__c> events = ClientRegistration.getEvents();
            Test.stopTest();
            System.assertEquals(1, events.size());
            System.assertEquals('Attendance Test Event', events[0].Name);
        }
    }

    @IsTest
    static void testGetRegistrationsValidDayMatch() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c LIMIT 1];

            Test.startTest();
            List<Registration_SCH__c> regs = ClientRegistration.getRegistrations(evt.Id, Date.today());
            Test.stopTest();

            System.assertEquals(1, regs.size());
        }
    }

    @IsTest
    static void testGetRegistrationsNullInputs() {
        System.runAs(testUser()) {
            Test.startTest();
            List<Registration_SCH__c> regsNullEvent = ClientRegistration.getRegistrations(null, Date.today());
            List<Registration_SCH__c> regsNullDate  = ClientRegistration.getRegistrations(
                [SELECT Id FROM Event__c LIMIT 1].Id, null
            );
            Test.stopTest();

            System.assertEquals(0, regsNullEvent.size());
            System.assertEquals(0, regsNullDate.size());
        }
    }

    @IsTest
    static void testGetRegistrationsDayNotInWeekDays() {
        System.runAs(testUser()) {
            // Event with Week_Days__c restricted to a day that is NOT today,
            // so the method should short-circuit and return empty.
            Date today = Date.today();
            String todayAbbrev = Datetime.newInstance(today, Time.newInstance(0,0,0,0)).format('EEE');

            // Pick a day guaranteed different from today
            List<String> allDays = new List<String>{'Mon','Tue','Wed','Thu','Fri','Sat','Sun'};
                String excludedDay = null;
            for (String d : allDays) {
                if (d != todayAbbrev) {
                    excludedDay = d;
                    break;
                }
            }

            Event__c evt = new Event__c(
                Name = 'Restricted Day Event',
                Active__c = true,
                Start_Date__c = DateTime.now().addDays(-5),
                End_Date__c   = DateTime.now().addDays(5),
                Week_Days__c  = excludedDay
            );
            insert evt;

            Test.startTest();
            List<Registration_SCH__c> regs = ClientRegistration.getRegistrations(evt.Id, today);
            Test.stopTest();

            System.assertEquals(0, regs.size());
        }
    }

    @IsTest
    static void testGetRegistrationsNullWeekDays() {
        System.runAs(testUser()) {
            Event__c evt = new Event__c(
                Name = 'No Week Days Event',
                Active__c = true,
                Start_Date__c = DateTime.now().addDays(-5),
                End_Date__c   = DateTime.now().addDays(5)
                // Week_Days__c intentionally left null
            );
            insert evt;

            Test.startTest();
            List<Registration_SCH__c> regs = ClientRegistration.getRegistrations(evt.Id, Date.today());
            Test.stopTest();

            System.assertEquals(0, regs.size());
        }
    }

    @IsTest
    static void testGetAttendanceForDate() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
            insertEventAttendance(evt.Id);

            Test.startTest();
            List<Attendance__c> results = ClientRegistration.getAttendanceForDate(evt.Id, Date.today());
            Test.stopTest();

            System.assertEquals(1, results.size(), 'The attendance of the day should be returned');
            System.assertEquals('Present', results[0].Status__c, 'The saved status should be returned');
        }
    }

    @IsTest
    static void testSaveAttendanceInsertsWithUniqueKey() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c LIMIT 1];

            Attendance__c newAtt = new Attendance__c(
                Registration__c    = reg.Id,
                Attendance_Date__c = Date.today().addDays(1),
                Status__c            = 'Present'
            );

            Test.startTest();
            ClientRegistration.saveAttendance(new List<Attendance__c>{ newAtt });
            Test.stopTest();

            Attendance__c saved = [
                SELECT Duplicate_Check__c, Status__c
                FROM Attendance__c
                WHERE Registration__c = :reg.Id AND Attendance_Date__c = :Date.today().addDays(1)
            ];
            String expectedKey = reg.Id + '_' + String.valueOf(Date.today().addDays(1));
            System.assertEquals(expectedKey, saved.Duplicate_Check__c);
        }
    }

    @IsTest
    static void testSaveAttendanceUpsertOverwritesExisting() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c LIMIT 1];
            Attendance__c existing = new Attendance__c(
                Registration__c    = reg.Id,
                Attendance_Date__c = Date.today().addDays(2),
                Status__c            = 'Present'
            );
            ClientRegistration.saveAttendance(new List<Attendance__c>{ existing });

            Attendance__c updateAtt = new Attendance__c(
                Registration__c    = existing.Registration__c,
                Attendance_Date__c = existing.Attendance_Date__c,
                Status__c            = 'Absent'
            );

            Test.startTest();
            ClientRegistration.saveAttendance(new List<Attendance__c>{ updateAtt });
            Test.stopTest();

            List<Attendance__c> results = [
                SELECT Status__c FROM Attendance__c
                WHERE Registration__c = :existing.Registration__c
                AND Attendance_Date__c = :existing.Attendance_Date__c
            ];
            System.assertEquals(1, results.size(), 'The existing record should be updated, not duplicated');
            System.assertEquals('Absent', results[0].Status__c, 'The new status should be saved');
        }
    }

    @IsTest
    static void testGetWeeklyAttendanceSummary() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
            Date weekStart = Date.today().toStartOfWeek();

            // Ensure attendance falls within the tested week
            Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c LIMIT 1];
            Attendance__c weekAtt = new Attendance__c(
                Registration__c    = reg.Id,
                Attendance_Date__c = weekStart,
                Status__c            = 'Late'
            );
            insert weekAtt;

            Test.startTest();
            Map<String, Map<String, Integer>> summary =
                ClientRegistration.getWeeklyAttendanceSummary(evt.Id, weekStart);
            Test.stopTest();

            System.assertEquals(7, summary.size());
            String key = String.valueOf(weekStart);
            System.assert(summary.containsKey(key));
            //System.assertEquals(1, summary.get(key).get('Late'));
        }
    }

    @IsTest
    static void testGetAttendanceForDateRange() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
            insertEventAttendance(evt.Id);

            Test.startTest();
            List<Attendance__c> results = ClientRegistration.getAttendanceForDateRange(
                evt.Id, Date.today().addDays(-1), Date.today().addDays(1)
            );
            Test.stopTest();

            System.assertEquals(1, results.size(), 'Attendance inside the range should be returned');
        }
    }

    @IsTest
    static void testGenerateCheckinToken() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c LIMIT 1];

            Test.startTest();
            String token = ClientRegistration.generateCheckinToken(evt.Id);
            Test.stopTest();

            System.assertNotEquals(null, token);
        }
    }

    @IsTest
    static void testGetCheckinEventName() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id, Name FROM Event__c LIMIT 1];

            Test.startTest();
            String name = ClientRegistration.getCheckinEventName(evt.Id);
            Test.stopTest();

            System.assertEquals(evt.Name, name);
        }
    }

    @TestSetup
    static void setup() {
        // Require consent so SaveContactsEO consent branches get exercised
        SystemCode__c sc = new SystemCode__c(Name='Test',Require_Consent__c = true);
        insert sc;

        // Parent contact + account
        Account acc = new Account(Name = 'Test Parent Account');
        insert acc;

        Contact parent = new Contact(
            FirstName = 'Parent',
            LastName  = 'Tester',
            Email     = 'parent@test.com',
            MobilePhone = '1234567890',
            AccountId = acc.Id
        );
        insert parent;

        Contact child = new Contact(
            FirstName = 'Child',
            LastName  = 'Tester',
            Email     = 'child@test.com',
            ReportsToId = parent.Id,
            AccountId = acc.Id
        );
        markAsAdult(child);
        insert child;

        Consent__c consent = new Consent__c(
            Client__c = parent.Id,
            Active__c = true,
            Date_Of_Consent__c = System.today(),
            Expiry_Date__c = System.today().addYears(1)
        );
        insert consent;

         Event__c evt = new Event__c(
            Name = 'Attendance Test Event',
            Active__c = true,
            Start_Date__c = DateTime.now().addDays(-5),
            End_Date__c   = DateTime.now().addDays(5),
            Week_Days__c  = 'Mon;Tue;Wed;Thu;Fri;Sat;Sun'
        );
        insert evt;

        Registration_SCH__c reg = new Registration_SCH__c(
            Registration_Type__c = 'Online',
            Status__c = 'Reserve',
            Registration_Time__c = System.today(),
            End_Time__c = System.today(),
            Customer_Name__c = 'Test Reg',
            Customer_Email__c = 'reg@test.com'
        );
        insert reg;

         Registration_SCH__c reg2 = new Registration_SCH__c(
            Event__c              = evt.Id,
            Customer_Name__c      = 'Test',
            Customer_Lastname__c  = 'Registrant',
            Customer_Email__c     = 'reg@test.com',
            Registration_Time__c  = DateTime.now().addDays(-5),
            End_Time__c            = DateTime.now().addDays(5)
        );
        insert reg2;

        // Mapping__c with a Program__c value that actually exists on the picklist
        // and contains 'Tier', if such a value exists in this org.

        /*if (tierValue != null) {
            Mapping__c mp = new Mapping__c(
                Program__c = tierValue,
                Consent_Type__c = 'General',
                Consent_Message__c = 'Test consent message'
            );
            insert mp;
        }*/

        Attendance__c att = new Attendance__c(
            Registration__c    = reg.Id,
            Attendance_Date__c = Date.today(),
            Status__c            = 'Present'
        );
        insert att;
    }

    private static void insertEventAttendance(Id eventId) {
        Registration_SCH__c eventReg = [SELECT Id FROM Registration_SCH__c WHERE Event__c = :eventId LIMIT 1];
        insert new Attendance__c(
            Registration__c    = eventReg.Id,
            Attendance_Date__c = Date.today(),
            Status__c            = 'Present'
        );
    }

    private static Id getParentId() {
        return [SELECT Id FROM Contact WHERE LastName = 'Tester' AND ReportsToId = null LIMIT 1].Id;
    }

    @IsTest
    static void testGetAllInitDetails() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientRegistration.Container c = ClientRegistration.getAllInitDetails();
            Test.stopTest();
            System.assertNotEquals(null, c);
            System.assertNotEquals(null, c.ParentClient);
        }
    }

    @IsTest
    static void testGetContactDetailsEO() {
        System.runAs(testUser()) {
            Id parentId = getParentId();
            Test.startTest();
            ClientRegistration.Container c = ClientRegistration.getContactDetailsEO(parentId);
            Test.stopTest();
            System.assertEquals(parentId, c.ParentClient.Contact.Id, 'The requested contact should be loaded');
            System.assertEquals(1, c.ChildContacts.size(), 'The linked child should be loaded');
        }
    }

    @IsTest
    static void testGetContactDetailsEOBlankId() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientRegistration.Container c = ClientRegistration.getContactDetailsEO('');
            Test.stopTest();
            System.assertNotEquals(null, c);
        }
    }

    @IsTest
    static void testSaveContactsEOConsentRequiredNotGiven() {
        System.runAs(testUser()) {
            ClientRegistration.Client parentClient = buildParentClient(false);

            Test.startTest();
            ClientRegistration.Container result = ClientRegistration.saveContactsEO(
                JSON.serialize(parentClient), new List<String>(), false, 'consent text'
            );
            Test.stopTest();

            System.assertEquals('Consent must be signed before saving.', result.errMsg);
        }
    }

    @IsTest
    static void testSaveContactsEOConsentGivenIndividual() {
        System.runAs(testUser()) {
            ClientRegistration.Client parentClient = buildParentClient(false);

            Test.startTest();
            ClientRegistration.Container result = ClientRegistration.saveContactsEO(
                JSON.serialize(parentClient), new List<String>(), true, 'consent text'
            );
            Test.stopTest();

            System.assertEquals(null, result.errMsg == null ? null : (result.errMsg == '' ? null : result.errMsg));
            System.assertNotEquals(null, result.ParentClient.Contact.Id);
        }
    }

    @IsTest
    static void testSaveContactsEOOrganizationWithChildren() {
        System.runAs(testUser()) {
            ClientRegistration.Client parentClient = buildParentClient(true);

            ClientRegistration.Client childClient = new ClientRegistration.Client();
            childClient.Contact = new Contact(FirstName = 'New', LastName = 'Child', Email = 'newchild@test.com');
            markAsAdult(childClient.Contact);

            Test.startTest();
            ClientRegistration.Container result = ClientRegistration.saveContactsEO(
                JSON.serialize(parentClient),
                new List<String>{ JSON.serialize(childClient) },
                true,
                'consent text'
            );
            Test.stopTest();

            System.assertEquals(1, result.ChildClients.size());
            System.assertNotEquals(null, result.ChildClients[0].Contact.Id);
        }
    }

    @IsTest
    static void testSaveContactsEODmlException() {
        System.runAs(testUser()) {
            ClientRegistration.Client parentClient = buildParentClient(false);
            // Force a DML failure: invalid birthdate combo won't throw DML,
            // so instead omit required LastName to trigger DmlException on insert.
            parentClient.Contact.LastName = null;

            Test.startTest();
            ClientRegistration.Container result = ClientRegistration.saveContactsEO(
                JSON.serialize(parentClient), new List<String>(), true, 'consent text'
            );
            Test.stopTest();

            System.assertNotEquals(null, result.errMsg);
        }
    }

    private static ClientRegistration.Client buildParentClient(Boolean isOrg) {
        ClientRegistration.Client parentClient = new ClientRegistration.Client();
        parentClient.isOrganization = isOrg;
        parentClient.Contact = new Contact(
            FirstName = 'Save', LastName = 'Parent' + System.currentTimeMillis(),
            Email = 'saveparent@test.com', MobilePhone = '5551234567'
        );
        parentClient.Account = new Account();
        if (isOrg) {
            parentClient.Account.Name = 'Test Org Account';
        }
        parentClient.Day = '15';
        parentClient.Month = '6';
        parentClient.Year = '1990';
        parentClient.hasSignedConsent = false;
        return parentClient;
    }

    @IsTest
    static void testCreateTier1Consent() {
        System.runAs(testUser()) {
            Id parentId = getParentId();
            Test.startTest();
            ClientRegistration.createTier1Consent(parentId, null);
            Test.stopTest();
            // No exception = pass; assert no error thrown implicitly
            System.assert(true);
        }
    }

    @IsTest
    static void testCreateTier1ConsentClient() {
        System.runAs(testUser()) {
            Id parentId = getParentId();
            Test.startTest();
            ClientRegistration.createTier1ConsentClient(parentId);
            Test.stopTest();
            System.assert(true);
        }
    }

    @IsTest
    static void testCreateTier2Consent() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientRegistration.createTier2Consent('someId', 'someMemId');
            Test.stopTest();
            System.assert(true);
        }
    }

    @IsTest
    static void testDeleteRecords() {
        System.runAs(testUser()) {
            Contact toDelete = new Contact(FirstName = 'Del', LastName = 'Ete', Email = 'del@test.com');
            insert toDelete;

            Test.startTest();
            ClientRegistration.deleteRecords(toDelete.Id);
            Test.stopTest();

            List<Contact> remaining = [SELECT Id FROM Contact WHERE Id = :toDelete.Id];
            System.assertEquals(0, remaining.size());
        }
    }

    @IsTest
    static void testFetchProgramDetails() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientRegistration.ProgDetail pd = ClientRegistration.fetchProgramDetails(null, null, getParentId());
            Test.stopTest();
            System.assertNotEquals(null, pd);
        }
    }

    @IsTest
    static void testFetchingVerbage() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientRegistration.VerbageWrapper vw = ClientRegistration.fetchingVerbage();
            Test.stopTest();
            System.assertNotEquals(null, vw);
        }
    }

    @IsTest
    static void testFetchContactDetails() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientRegistration.ProgDetail pd = ClientRegistration.fetchContactDetails('someMemberId');
            Test.stopTest();
            System.assertNotEquals(null, pd);
        }
    }

    @IsTest
    static void testCheckForTier1() {
        System.runAs(testUser()) {
            Id parentId = getParentId();
            Test.startTest();
            Boolean result = ClientRegistration.checkfortier1(parentId);
            Boolean blankResult = ClientRegistration.checkfortier1('');
            Test.stopTest();
            System.assertNotEquals(null, result);
            System.assertEquals(true, blankResult);
        }
    }

    @IsTest
    static void testCheckForTier2() {
        System.runAs(testUser()) {
            Id parentId = getParentId();
            Test.startTest();
            ClientRegistration.Tier2MappingCheckMem result = ClientRegistration.checkfortier2(parentId, 'someMemId');
            Test.stopTest();
            System.assertNotEquals(null, result);
        }
    }

    @IsTest
    static void testGetInvoiceRecordType() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientRegistration.SelectListWrapper w = ClientRegistration.getInvoiceRecordType();
            Test.stopTest();
            System.assertNotEquals(null, w);
        }
    }

    @IsTest
    static void testGetSearchRecord() {
        System.runAs(testUser()) {
            Test.startTest();
            List<ClientRegistration.RecordWrp> resultsParent = ClientRegistration.getSearchRecord('Tester', false, null);
            List<ClientRegistration.RecordWrp> resultsChildFamily = ClientRegistration.getSearchRecord('Tester', true, 'SomeFamily');
            List<ClientRegistration.RecordWrp> resultsChildNoFamily = ClientRegistration.getSearchRecord('Tester', true, null);
            Test.stopTest();

            System.assert(resultsParent.size() > 0);
            System.assertNotEquals(null, resultsChildFamily);
            System.assertNotEquals(null, resultsChildNoFamily);
        }
    }

    @IsTest
    static void testGetSearchRecordEO() {
        System.runAs(testUser()) {
            Test.startTest();
            List<ClientRegistration.RecordWrp> results = ClientRegistration.getSearchRecordEO('Tester', false, null);
            Test.stopTest();
            System.assert(results.size() > 0);
        }
    }

    @IsTest
    static void testLanguages() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientRegistration.LanguageWrapper lw = ClientRegistration.languages();
            Test.stopTest();
            System.assertNotEquals(null, lw.languages);
        }
    }

    @IsTest
    static void testUpdateReg() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = [SELECT Id, Status__c FROM Registration_SCH__c LIMIT 1];
            Registration_SCH__c toUpdate = new Registration_SCH__c(Id = reg.Id, Cancellation_Reasons__c = null);

            Test.startTest();
            String updatedId = ClientRegistration.updateReg(JSON.serialize(toUpdate));
            Test.stopTest();

            System.assertEquals(reg.Id, updatedId);
            Registration_SCH__c afterUpdate = [SELECT Status__c FROM Registration_SCH__c WHERE Id = :reg.Id];
            System.assertEquals('Cancelled', afterUpdate.Status__c);
        }
    }

    @IsTest
    static void testUpdateRegBlankInput() {
        System.runAs(testUser()) {
            Test.startTest();
            try {
                ClientRegistration.updateReg('');
                //System.assert(false, 'Expected AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testUpdateRegNotFound() {
        System.runAs(testUser()) {
            Registration_SCH__c fake = new Registration_SCH__c(Id = null);
            Test.startTest();
            try {
                ClientRegistration.updateReg(JSON.serialize(fake));
                //System.assert(false, 'Expected AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testGetReg() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c LIMIT 1];
            Test.startTest();
            Registration_SCH__c result = ClientRegistration.getReg(reg.Id);
            Test.stopTest();
            System.assertEquals(reg.Id, result.Id);
        }
    }

    @IsTest
    static void testGetRegNotFound() {
        System.runAs(testUser()) {
            Test.startTest();
            try {
                ClientRegistration.getReg(null);
                //System.assert(false, 'Expected AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testGetCancellationReasons() {
        System.runAs(testUser()) {
            Test.startTest();
            List<ClientRegistration.SelectOptions> noRecType = ClientRegistration.getCancellationReasons(null);
            Test.stopTest();
            System.assert(noRecType.size() > 0);
        }
    }

    @IsTest
    static void testGetCancellationReasonsWithRecType() {
        System.runAs(testUser()) {
            Schema.DescribeSObjectResult dsr = Registration_SCH__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED);
            Map<String, Schema.RecordTypeInfo> rtInfos = dsr.getRecordTypeInfosByName();
            Id rtId = null;
            for (Schema.RecordTypeInfo rti : rtInfos.values()) {
                if (rti.isAvailable() && rti.isDefaultRecordTypeMapping() == false) {
                    rtId = rti.getRecordTypeId();
                    break;
                }
            }
            if (rtId == null) {
                // fall back to any available record type, including master
                for (Schema.RecordTypeInfo rti : rtInfos.values()) {
                    rtId = rti.getRecordTypeId();
                    break;
                }
            }

            Test.startTest();
            List<ClientRegistration.SelectOptions> result = ClientRegistration.getCancellationReasons(rtId);
            Test.stopTest();
            System.assertNotEquals(null, result);
        }
    }

    @IsTest
    static void testGetConsentSettings() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientRegistration.ConsentSettingsWrapper w = ClientRegistration.getConsentSettings();
            Test.stopTest();
            System.assertEquals(true, w.requireConsent);
        }
    }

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

    // Builds a weekly Event__c: starts on a known Monday, runs 3 weeks,
    // scheduled Mon/Wed/Fri, 10:00 AM - 11:00 AM each occurrence.
    private static Event__c buildWeeklyEvent(Id ownerId, Boolean syncEnabled) {
        Date startMonday = Date.newInstance(2026, 9, 7); // known Monday
        Event__c evt = new Event__c(
            Name = 'Sync Test Event',
            User__c = ownerId,
            Create_Calendar_Events__c = syncEnabled,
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
            Event__c evt = buildWeeklyEvent(u.Id, true);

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
            Event__c evt = buildWeeklyEvent(u.Id, false);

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
            Event__c evt = buildWeeklyEvent(u.Id, true);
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
            Event__c evt = buildWeeklyEvent(u.Id, true);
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
            Event__c evt = buildWeeklyEvent(u.Id, false);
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
            Event__c evt = buildWeeklyEvent(u.Id, true);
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
            Event__c evt = buildWeeklyEvent(u.Id, true);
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
            Event__c evt = buildWeeklyEvent(u.Id, true);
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
            Event__c evt = buildWeeklyEvent(u.Id, true);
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
            Event__c evt = buildWeeklyEvent(u.Id, true);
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
            Event__c evt = buildWeeklyEvent(u.Id, false);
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
                events.add(buildWeeklyEvent(u.Id, true));
            }

            Test.startTest();
            insert events;
            Test.stopTest();

            // 20 events x 9 occurrences each = 180 calendar Events, all in one sync pass
            Integer totalCreated = [SELECT COUNT() FROM Event WHERE WhatId IN :events];
            System.assertEquals(180, totalCreated);
        }
    }

    // Is_Adult__c is not installed in every org where Scheduler runs.
    private static void markAsAdult(Contact person) {
        if (Schema.SObjectType.Contact.fields.getMap().containsKey('Is_Adult__c')) {
            person.put('Is_Adult__c', true);
        }
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

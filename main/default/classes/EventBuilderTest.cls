// Size metrics are accepted for this test class: every test method adds to them. No security rule is suppressed.
@SuppressWarnings('PMD.CyclomaticComplexity,PMD.NcssCount')
@IsTest
private class EventBuilderTest {

    @TestSetup
    static void setup() {
        Account acc = new Account(Name = 'EventBuilder Test Account');
        insert acc;

        Contact con = new Contact(FirstName = 'EB', LastName = 'Tester', AccountId = acc.Id, Email = 'ebtester@test.com');
        insert con;

        Event__c evt = new Event__c(
            Name              = 'Builder Test Event',
            Event_Type__c     = 'Event',
            Event_Status__c   = 'Draft',
            Start_Date__c     = Date.today(),
            End_Date__c       = Date.today().addDays(3),
            Registration_Start_Date__c = Date.today().addDays(-5),
            Registration_End_Date__c   = Date.today().addDays(-1),
            Organisers__c     = acc.Id
        );
        insert evt;

        Event_FAQ__c faq = new Event_FAQ__c(
            Event__c    = evt.Id,
            Question__c = 'Is this a test?',
            Answer__c   = 'Yes',
            Sort_Order__c = 1,
            Is_Active__c  = true
        );
        insert faq;

        Event__c pastEvent = new Event__c(
            Name            = 'Past Active Event',
            Event_Status__c = 'Active',
            Event_Type__c   = 'Event',
            Start_Date__c   = Date.today().addDays(-10),
            End_Date__c     = Date.today().addDays(-1),
            Organisers__c   = acc.Id
        );
        insert pastEvent;

        Event__c currentEvent = new Event__c(
            Name            = 'Current Event',
            Event_Status__c = 'Draft',
            Event_Type__c   = 'Event',
            Start_Date__c   = Date.today(),
            End_Date__c     = Date.today().addDays(5),
            Organisers__c   = acc.Id
        );
        insert currentEvent;

        Event_Zone__c zone = new Event_Zone__c(
            Name    = 'Setup Zone',
            Event__c = currentEvent.Id
        );
        insert zone;
    }

    private static Id getEventId() {
        return [SELECT Id FROM Event__c LIMIT 1].Id;
    }

    // -----------------------------------------------------------
    // Speaker image handling
    // -----------------------------------------------------------

    @IsTest
    static void testGetSpeakerImagesNoneAndWithFiles() {
        System.runAs(testUser()) {
            Contact con = [SELECT Id FROM Contact LIMIT 1];

            Test.startTest();
            List<Map<String, String>> noneResult = EventBuilder.getSpeakerImages(con.Id);
            Test.stopTest();

            System.assertEquals(0, noneResult.size());
        }
    }

    @IsTest
    static void testGetSpeakerImagesWithContentVersion() {
        System.runAs(testUser()) {
            Contact con = [SELECT Id FROM Contact LIMIT 1];

            ContentVersion cv = new ContentVersion(
                Title = 'Speaker Photo',
                PathOnClient = 'speaker.jpg',
                VersionData = Blob.valueOf('fake image data'),
                IsMajorVersion = true
            );
            insert cv;

            ContentVersion insertedCv = [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];

            ContentDocumentLink cdl = new ContentDocumentLink(
                ContentDocumentId = insertedCv.ContentDocumentId,
                LinkedEntityId    = con.Id,
                ShareType         = 'V'
            );
            insert cdl;

            Test.startTest();
            List<Map<String, String>> results = EventBuilder.getSpeakerImages(con.Id);
            String url = EventBuilder.getSpeakerImageUrl(con.Id);
            Test.stopTest();

            System.assertEquals(1, results.size());
            System.assertEquals('Speaker Photo', results[0].get('title'));
            System.assertNotEquals(null, url);
        }
    }

    @IsTest
    static void testDeleteSpeakerImage() {
        System.runAs(testUser()) {
            ContentVersion cv = new ContentVersion(
                Title = 'To Delete',
                PathOnClient = 'delete.jpg',
                VersionData = Blob.valueOf('data'),
                IsMajorVersion = true
            );
            insert cv;
            ContentVersion insertedCv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];

            Test.startTest();
            EventBuilder.deleteSpeakerImage(insertedCv.ContentDocumentId);
            Test.stopTest();

            List<ContentDocument> remaining = [SELECT Id FROM ContentDocument WHERE Id = :insertedCv.ContentDocumentId];
            System.assertEquals(0, remaining.size());
        }
    }

    @IsTest
    static void testGetSpeakerImageUrlNone() {
        System.runAs(testUser()) {
            Contact con = [SELECT Id FROM Contact LIMIT 1];
            Test.startTest();
            String url = EventBuilder.getSpeakerImageUrl(con.Id);
            Test.stopTest();
            System.assertEquals(null, url);
        }
    }

    // -----------------------------------------------------------
    // FAQ CRUD (safest surface area - no RecordType dependency)
    // -----------------------------------------------------------

    @IsTest
    static void testSaveFAQsInsertAndUpdate() {
        System.runAs(testUser()) {
            Id eventId = getEventId();

            Event_FAQ__c newFaq = new Event_FAQ__c(
                Event__c = eventId, Question__c = 'New Q', Answer__c = 'New A', Sort_Order__c = 2, Is_Active__c = true
            );

            Test.startTest();
            List<Event_FAQ__c> saved = EventBuilder.saveFAQs(new List<Event_FAQ__c>{ newFaq });
            Test.stopTest();

            System.assertEquals(1, saved.size());
            System.assertNotEquals(null, saved[0].Id);
        }
    }

    @IsTest
    static void testSaveFAQsNullInput() {
        System.runAs(testUser()) {
            Test.startTest();
            List<Event_FAQ__c> result = EventBuilder.saveFAQs(null);
            Test.stopTest();
            System.assertEquals(0, result.size());
        }
    }

    @IsTest
    static void testDeleteFAQ() {
        System.runAs(testUser()) {
            Event_FAQ__c faq = [SELECT Id FROM Event_FAQ__c LIMIT 1];

            Test.startTest();
            EventBuilder.deleteFAQ(faq.Id);
            Test.stopTest();

            List<Event_FAQ__c> remaining = [SELECT Id FROM Event_FAQ__c WHERE Id = :faq.Id];
            System.assertEquals(0, remaining.size());
        }
    }

    // -----------------------------------------------------------
    // loadEvent
    // -----------------------------------------------------------

    @IsTest
    static void testLoadEventExisting() {
        System.runAs(testUser()) {
            Id eventId = getEventId();

            Test.startTest();
            EventBuilder.EventWrapper wrapper = EventBuilder.loadEvent(eventId);
            Test.stopTest();

            System.assertEquals('Builder Test Event', wrapper.eventRecord.Name);
            System.assertEquals(1, wrapper.faqs.size());
            System.assertEquals(2, wrapper.eventTypes.size());
            System.assertEquals(3, wrapper.eventStatuses.size());
        }
    }

    @IsTest
    static void testLoadEventNewEvent() {
        System.runAs(testUser()) {
            Test.startTest();
            EventBuilder.EventWrapper wrapper = EventBuilder.loadEvent(null);
            Test.stopTest();

            System.assertEquals('Active', wrapper.eventRecord.Event_Status__c);
            System.assertEquals('Event', wrapper.eventRecord.Event_Type__c);
        }
    }

    // -----------------------------------------------------------
    // saveEvent / validateEvent
    // -----------------------------------------------------------

    @IsTest
    static void testSaveEventSuccess() {
        System.runAs(testUser()) {
            Event__c newEvent = new Event__c(
                Name = 'Valid Save Event',
                Start_Date__c = Date.today().addYears(10),
                End_Date__c   = Date.today().addYears(10).addDays(1),
                Registration_Start_Date__c = Date.today().addYears(10).addDays(-2),
                Registration_End_Date__c   = Date.today().addYears(10).addDays(-1)
            );

            Test.startTest();
            Id savedId = EventBuilder.saveEvent(newEvent);
            Test.stopTest();

            System.assertNotEquals(null, savedId);
        }
    }

    @IsTest
    static void testSaveEventMissingNameThrows() {
        System.runAs(testUser()) {
            Event__c invalidEvent = new Event__c(Start_Date__c = Date.today());

            Test.startTest();
            try {
                EventBuilder.saveEvent(invalidEvent);
                System.assert(false, 'Expected AuraHandledException for missing Name');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testSaveEventEndBeforeStartThrows() {
        System.runAs(testUser()) {
            Event__c invalidEvent = new Event__c(
                Name = 'Bad Dates',
                Start_Date__c = Date.today(),
                End_Date__c   = Date.today().addDays(-5)
            );

            Test.startTest();
            try {
                EventBuilder.saveEvent(invalidEvent);
                System.assert(false, 'Expected AuraHandledException for End < Start');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testSaveEventRegEndBeforeRegStartThrows() {
        System.runAs(testUser()) {
            Event__c invalidEvent = new Event__c(
                Name = 'Bad Reg Dates',
                Start_Date__c = Date.today(),
                End_Date__c   = Date.today().addDays(2),
                Registration_Start_Date__c = Date.today(),
                Registration_End_Date__c   = Date.today().addDays(-3)
            );

            Test.startTest();
            try {
                EventBuilder.saveEvent(invalidEvent);
                System.assert(false, 'Expected AuraHandledException for Registration End < Start');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testSaveEventOrganizerConflictThrows() {
        System.runAs(testUser()) {
            Event__c existingEvent = new Event__c(
                Name = 'Existing Host Event',
                Event_Status__c = 'Active',
                Event_Type__c = 'Event',
                Start_Date__c = Date.today().addDays(500),
                End_Date__c = Date.today().addDays(503)
            );
            insert existingEvent;

            Event__c conflictingEvent = new Event__c(
                Name = 'Conflicting Event',
                Event_Status__c = 'Draft',
                Event_Type__c = 'Event',
                Start_Date__c = Date.today().addDays(501),
                End_Date__c = Date.today().addDays(504)
            );
            Boolean rejected = false;
            Test.startTest();
            try {
                EventBuilder.saveEvent(conflictingEvent);
            } catch (AuraHandledException e) {
                rejected = true;
            }
            Test.stopTest();

            System.assert(rejected, 'An organizer cannot host two overlapping events');
            System.assertEquals(0, [SELECT COUNT() FROM Event__c WHERE Name = 'Conflicting Event'], 'The overlapping event should not be saved');
        }
    }

    // -----------------------------------------------------------
    // Zones
    // -----------------------------------------------------------

    @IsTest
    static void testSaveZonesInsertAndDelete() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Event_Zone__c zone = new Event_Zone__c(Name = 'Zone A', Event__c = eventId);

            Test.startTest();
            List<Event_Zone__c> saved = EventBuilder.saveZones(new List<Event_Zone__c>{ zone });
            EventBuilder.deleteZone(saved[0].Id);
            Test.stopTest();

            List<Event_Zone__c> remaining = [SELECT Id FROM Event_Zone__c WHERE Id = :saved[0].Id];
            System.assertEquals(0, remaining.size());
        }
    }

    @IsTest
    static void testSaveZonesNullInput() {
        System.runAs(testUser()) {
            Test.startTest();
            List<Event_Zone__c> result = EventBuilder.saveZones(null);
            Test.stopTest();
            System.assertEquals(0, result.size());
        }
    }

    // -----------------------------------------------------------
    // Speakers / Agendas (basic upsert/delete, no RecordType lookups)
    // -----------------------------------------------------------

    @IsTest
    static void testSaveSpeakersAndDelete() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Contact con = [SELECT Id FROM Contact LIMIT 1];

            Speaker__c speaker = new Speaker__c(
                Name = 'Test Speaker', Event__c = eventId, Contact__c = con.Id, Active__c = true
            );

            Test.startTest();
            List<Speaker__c> saved = EventBuilder.saveSpeakers(new List<Speaker__c>{ speaker });
            EventBuilder.deleteSpeaker(saved[0].Id);
            Test.stopTest();

            List<Speaker__c> remaining = [SELECT Id FROM Speaker__c WHERE Id = :saved[0].Id];
            System.assertEquals(0, remaining.size());
        }
    }

    @IsTest
    static void testSaveSpeakersNullInput() {
        System.runAs(testUser()) {
            Test.startTest();
            List<Speaker__c> result = EventBuilder.saveSpeakers(null);
            Test.stopTest();
            System.assertEquals(0, result.size());
        }
    }

    @IsTest
    static void testSaveAgendasAndDelete() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Agenda__c agenda = new Agenda__c(
                Name = 'Test Agenda', Event__c = eventId, Event_Date__c = Date.today()
            );

            Test.startTest();
            List<Agenda__c> saved = EventBuilder.saveAgendas(new List<Agenda__c>{ agenda });
            EventBuilder.deleteAgenda(saved[0].Id);
            Test.stopTest();

            List<Agenda__c> remaining = [SELECT Id FROM Agenda__c WHERE Id = :saved[0].Id];
            System.assertEquals(0, remaining.size());
        }
    }

    @IsTest
    static void testSaveAgendasNullInput() {
        System.runAs(testUser()) {
            Test.startTest();
            List<Agenda__c> result = EventBuilder.saveAgendas(null);
            Test.stopTest();
            System.assertEquals(0, result.size());
        }
    }

    // -----------------------------------------------------------
    // searchRecords (dynamic SOQL)
    // -----------------------------------------------------------

    @IsTest
    static void testSearchRecordsFound() {
        System.runAs(testUser()) {
            Test.startTest();
            List<SObject> results = EventBuilder.searchRecords('Contact', 'LastName', 'Tester');
            Test.stopTest();

            System.assertEquals(1, results.size());
        }
    }

    @IsTest
    static void testSearchRecordsBlankTerm() {
        System.runAs(testUser()) {
            Test.startTest();
            List<SObject> results = EventBuilder.searchRecords('Contact', 'LastName', '');
            Test.stopTest();

            System.assertEquals(0, results.size());
        }
    }

    // -----------------------------------------------------------
    // getContact / getEventDetails / getDefaultAccount
    // -----------------------------------------------------------

    @IsTest
    static void testGetContact() {
        System.runAs(testUser()) {
            Test.startTest();
            Contact result = EventBuilder.getContact();
            Test.stopTest();
            System.assertNotEquals(null, result);
        }
    }

    @IsTest
    static void testGetEventDetails() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Test.startTest();
            Event__c result = EventBuilder.getEventDetails(eventId);
            Event__c nullResult = EventBuilder.getEventDetails(null);
            Test.stopTest();

            System.assertEquals('Builder Test Event', result.Name);
            System.assertEquals(null, nullResult);
        }
    }

    @IsTest
    static void testGetDefaultAccount() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Test.startTest();
            Account acc = EventBuilder.getDefaultAccount(eventId);
            Test.stopTest();
            System.assertEquals('EventBuilder Test Account', acc.Name);
        }
    }

    // -----------------------------------------------------------
    // "getNew..." instance factories (trivial but cheap coverage)
    // -----------------------------------------------------------

    @IsTest
    static void testNewInstanceFactories() {
        System.runAs(testUser()) {
            Test.startTest();
            System.assertNotEquals(null, EventBuilder.getNewL());
            System.assertNotEquals(null, EventBuilder.getNewE());
            System.assertNotEquals(null, EventBuilder.getNewEZ());
            System.assertNotEquals(null, EventBuilder.getNewEA());
            System.assertNotEquals(null, EventBuilder.getNewS());
            System.assertNotEquals(null, EventBuilder.getNewA());
            System.assertNotEquals(null, EventBuilder.getNewPBE());
            System.assertNotEquals(null, EventBuilder.getNewPB());
            System.assertNotEquals(null, EventBuilder.getNewExp());
            System.assertNotEquals(null, EventBuilder.getNewSpeaker());
            System.assertNotEquals(null, EventBuilder.getNewExpert());
            System.assertNotEquals(null, EventBuilder.getNewProduct());
            System.assertNotEquals(null, EventBuilder.getNewAcc());
            Test.stopTest();
        }
    }

    // -----------------------------------------------------------
    // getRemoveImage
    // -----------------------------------------------------------

    @IsTest
    static void testGetRemoveImage() {
        System.runAs(testUser()) {
            Attachment att = new Attachment(
                Name = 'test.txt', Body = Blob.valueOf('data'), ParentId = getEventId()
            );
            insert att;

            Test.startTest();
            String result = EventBuilder.getRemoveImage(att.Id);
            Test.stopTest();

            System.assertEquals(null, result);
            List<Attachment> remaining = [SELECT Id FROM Attachment WHERE Id = :att.Id];
            System.assertEquals(0, remaining.size());
        }
    }

    // -----------------------------------------------------------
    // getEventRegistrations
    // -----------------------------------------------------------

    @IsTest
    static void testGetEventRegistrations() {
        System.runAs(testUser()) {
            Id eventId = getEventId();
            Registration_SCH__c reg = new Registration_SCH__c(
                Event__c = eventId, Customer_Name__c = 'Reg', Customer_Email__c = 'reg@test.com', Status__c = 'Confirmed'
            );
            insert reg;

            Test.startTest();
            List<Registration_SCH__c> results = EventBuilder.getEventRegistrations(eventId);
            Test.stopTest();

            System.assertEquals(1, results.size());
        }
    }

    // -----------------------------------------------------------
    // getRecords / getCloneRelatedRecords / cloneEvent
    // These depend on Event_Zone__c / Speaker__c / Agenda__c linked
    // via Event_Allocation__c -> Expert_Location__c, and RecordType
    // filters. Exercised end-to-end without deep RT assertions.
    // -----------------------------------------------------------

    @IsTest
    static void testGetRecordsEmptyRelatedLists() {
        System.runAs(testUser()) {
            Id eventId = getEventId();

            Test.startTest();
            EventBuilder result = EventBuilder.getRecords(eventId, 'Event');
            Test.stopTest();

            System.assertNotEquals(null, result.Event);
            System.assertNotEquals(null, result.ZoneList);
            System.assertNotEquals(null, result.AgendaList);
        }
    }

    @IsTest
    static void testGetRecordsBlankEventId() {
        System.runAs(testUser()) {
            Test.startTest();
            EventBuilder result = EventBuilder.getRecords(null, 'Event');
            Test.stopTest();

            System.assertEquals(null, result.Event); // Event property never populated when EventId blank
        }
    }

    @IsTest
    static void testCloneEventAndRelatedRecords() {
        System.runAs(testUser()) {
            Id eventId = getEventId();

            Event_Zone__c zone = new Event_Zone__c(Name = 'Zone To Clone', Event__c = eventId);
            insert zone;

            Test.startTest();
            Id clonedId = EventBuilder.cloneEvent(eventId);
            Test.stopTest();

            Event__c cloned = [SELECT Name, Event_Status__c FROM Event__c WHERE Id = :clonedId];
            System.assertEquals('Clone - Builder Test Event', cloned.Name);
            System.assertEquals('Draft', cloned.Event_Status__c);

            List<Event_Zone__c> clonedZones = [SELECT Id, Name FROM Event_Zone__c WHERE Event__c = :clonedId];
            System.assertEquals(1, clonedZones.size());
            System.assertEquals('Zone To Clone', clonedZones[0].Name);

            List<Event_FAQ__c> clonedFaqs = [SELECT Id FROM Event_FAQ__c WHERE Event__c = :clonedId];
            System.assertEquals(1, clonedFaqs.size());
        }
    }

    @IsTest
    static void testGetCloneRelatedRecordsBlankIds() {
        System.runAs(testUser()) {
            Test.startTest();
            EventBuilder result = EventBuilder.getCloneRelatedRecords(null, getEventId());
            Test.stopTest();

            System.assertEquals(null, result);
        }
    }

    private static Id getPastEventId() {
        return [SELECT Id FROM Event__c WHERE Name = 'Past Active Event' LIMIT 1].Id;
    }

    private static Id getCurrentEventId() {
        return [SELECT Id FROM Event__c WHERE Name = 'Current Event' LIMIT 1].Id;
    }

    private static Id getSetupZoneId() {
        return [SELECT Id FROM Event_Zone__c LIMIT 1].Id;
    }

    // Returns a usable RecordType.Name for the given sObject, or null if only
    // the Master record type exists (no custom RTs configured in this org).
    private static String getAnyRecordTypeName(String objectApiName) {
        Schema.SObjectType sObjType = Schema.getGlobalDescribe().get(objectApiName);
        if (sObjType == null) {
            return null;
        }
        Map<String, Schema.RecordTypeInfo> rtMap = sObjType.getDescribe().getRecordTypeInfosByName();
        for (String name : rtMap.keySet()) {
            if (name != 'Master' && rtMap.get(name).isAvailable()) {
                return name;
            }
        }
        return null;
    }

    private static String getAnyRecordTypeDeveloperName(String objectApiName) {
        Schema.SObjectType sObjType = Schema.getGlobalDescribe().get(objectApiName);
        if (sObjType == null) {
            return null;
        }
        Map<Id, Schema.RecordTypeInfo> rtMap = sObjType.getDescribe().getRecordTypeInfosById();
        for (Schema.RecordTypeInfo rti : rtMap.values()) {
            if (!rti.isMaster() && rti.isAvailable()) {
                return rti.getDeveloperName();
            }
        }
        return null;
    }

    // -----------------------------------------------------------
    // getInstances
    // -----------------------------------------------------------

    @IsTest
    static void testGetInstancesCompletesExpiredActiveEventsNoEventId() {
        System.runAs(testUser()) {
            Test.startTest();
            EventBuilder ec = EventBuilder.getInstances(null);
            Test.stopTest();

            // Past-dated Active event should have been flipped to Completed
            Event__c pastEvent = [SELECT Event_Status__c FROM Event__c WHERE Name = 'Past Active Event'];
            System.assertEquals('Completed', pastEvent.Event_Status__c);

            System.assertNotEquals(null, ec.Event);
            System.assertNotEquals(null, ec.Location);
            System.assertNotEquals(null, ec.Agenda);
            System.assertNotEquals(null, ec.Expert);
            System.assertNotEquals(null, ec.Account);
            System.assertNotEquals(null, ec.Zone);
            System.assertNotEquals(null, ec.Speaker);
            System.assertNotEquals(null, ec.Sponsorship);
            System.assertNotEquals(null, ec.Allocation);
            System.assertNotEquals(null, ec.Product);
            System.assert(ec.eventTypeList.size() > 0);
            System.assert(ec.TypeOfEventList.size() > 0);
            System.assert(ec.zoneTypeList.size() > 0);
            System.assert(ec.sponsorshipTypeList.size() > 0);
            System.assert(ec.AccountIndustryList.size() > 0);
            System.assert(ec.eventStatusList.size() > 0);
            System.assertNotEquals(null, ec.ExpertRecordTypeList); // may be empty list if RTs absent, but not null
            System.assert(ec.MStatusList.size() > 0);
        }
    }

    @IsTest
    static void testGetInstancesWithEventId() {
        System.runAs(testUser()) {
            Id currentEventId = getCurrentEventId();

            Test.startTest();
            EventBuilder ec = EventBuilder.getInstances(currentEventId);
            Test.stopTest();

            System.assertEquals(currentEventId, ec.Event.Id);
            System.assertEquals('Current Event', ec.Event.Name);
        }
    }

    // -----------------------------------------------------------
    // getCreateEvent
    // -----------------------------------------------------------

    @IsTest
    static void testGetCreateEventInsertsNewEvent() {
        System.runAs(testUser()) {
            Event__c newEvent = new Event__c(
                Name            = 'JSON Created Event',
                Event_Status__c = 'Draft',
                Event_Type__c   = 'Event',
                Start_Date__c   = Date.today().addYears(10),
                End_Date__c     = Date.today().addYears(10).addDays(2)
            );
            String eventJson = JSON.serialize(newEvent);

            Test.startTest();
            Event__c result = EventBuilder.getCreateEvent(eventJson);
            Test.stopTest();

            System.assertNotEquals(null, result.Id);
            System.assertEquals('JSON Created Event', result.Name);
        }
    }

    @IsTest
    static void testGetCreateEventUpdatesExistingEvent() {
        System.runAs(testUser()) {
            Id currentEventId = getCurrentEventId();
            Event__c toUpdate = new Event__c(Id = currentEventId, Name = 'Updated Via JSON');
            String eventJson = JSON.serialize(toUpdate);

            Test.startTest();
            Event__c result = EventBuilder.getCreateEvent(eventJson);
            Test.stopTest();

            System.assertEquals(currentEventId, result.Id);
            System.assertEquals('Updated Via JSON', result.Name);
        }
    }

    @IsTest
    static void testGetCreateEventBlankIdTreatedAsInsert() {
        System.runAs(testUser()) {
            Event__c newEvent = new Event__c(
                Id = null,
                Name = 'Blank Id Event',
                Event_Status__c = 'Draft',
                Event_Type__c = 'Event',
                Start_Date__c = Date.today().addYears(10),
                End_Date__c   = Date.today().addYears(10).addDays(2)
            );
            String eventJson = JSON.serialize(newEvent);

            Test.startTest();
            Event__c result = EventBuilder.getCreateEvent(eventJson);
            Test.stopTest();

            System.assertNotEquals(null, result.Id);
            System.assertEquals('Blank Id Event', result.Name);
        }
    }

    // -----------------------------------------------------------
    // getCreateZone
    // -----------------------------------------------------------

    @IsTest
    static void testGetCreateZoneInsertAndFetch() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Event_Zone__c newZone = new Event_Zone__c(
                Name  = 'JSON Zone',
                Event__c = eventId
            );
            String zoneJson = JSON.serialize(newZone);

            Test.startTest();
            Event_Zone__c result = EventBuilder.getCreateZone(zoneJson, 'new', null);
            Test.stopTest();

            System.assertNotEquals(null, result.Id);
            System.assertEquals('JSON Zone', result.Name);
            System.assertEquals(eventId, result.Event__c);
        }
    }

    @IsTest
    static void testGetCreateZoneUpdateExisting() {
        System.runAs(testUser()) {
            Id zoneId = getSetupZoneId();
            Event_Zone__c toUpdate = new Event_Zone__c(Id = zoneId, Name = 'Renamed Zone');
            String zoneJson = JSON.serialize(toUpdate);

            Test.startTest();
            Event_Zone__c result = EventBuilder.getCreateZone(zoneJson, 'update', null);
            Test.stopTest();

            System.assertEquals('Renamed Zone', result.Name);
        }
    }

    @IsTest
    static void testGetCreateZoneDelete() {
        System.runAs(testUser()) {
            Id zoneId = getSetupZoneId();

            Test.startTest();
            Event_Zone__c result = EventBuilder.getCreateZone(null, 'delete', zoneId);
            Test.stopTest();

            System.assertEquals(null, result);
            List<Event_Zone__c> remaining = [SELECT Id FROM Event_Zone__c WHERE Id = :zoneId];
            System.assertEquals(0, remaining.size());
        }
    }

    // -----------------------------------------------------------
    // getCreateAgendaRec
    // -----------------------------------------------------------

    @IsTest
    static void testGetCreateAgendaRecInsert() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Agenda__c newAgenda = new Agenda__c(
                Name = 'JSON Agenda',
                Event__c = eventId,
                Event_Date__c = Date.today()
            );
            String agendasJson = JSON.serialize(new List<Agenda__c>{ newAgenda });

            Test.startTest();
            List<Agenda__c> result = EventBuilder.getCreateAgendaRec(
                agendasJson, 'insert', null, null, null, null, eventId
            );
            Test.stopTest();

            System.assert(result.size() > 0);
            Boolean found = false;
            for (Agenda__c a : result) {
                if (a.Name == 'JSON Agenda') {
                    found = true;
                }
            }
            System.assertEquals(true, found);
        }
    }

    @IsTest
    static void testGetCreateAgendaRecUpdate() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Agenda__c agenda = new Agenda__c(Name = 'Original Agenda', Event__c = eventId, Event_Date__c = Date.today());
            insert agenda;

            Agenda__c toUpdate = new Agenda__c(Id = agenda.Id, Name = 'Original Agenda', Event__c = eventId);
            String agendaJson = JSON.serialize(toUpdate);

            Test.startTest();
            EventBuilder.getCreateAgendaRec(
                null, 'update', null, agendaJson, '10:30', '11:45', null
            );
            Test.stopTest();

            Agenda__c updated = [SELECT Start_Time__c, End_Time__c FROM Agenda__c WHERE Id = :agenda.Id];
            System.assertEquals(Time.newInstance(10, 30, 0, 0), updated.Start_Time__c);
            System.assertEquals(Time.newInstance(11, 45, 0, 0), updated.End_Time__c);
        }
    }

    @IsTest
    static void testGetCreateAgendaRecDelete() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Agenda__c agenda = new Agenda__c(Name = 'To Delete', Event__c = eventId, Event_Date__c = Date.today());
            insert agenda;

            Test.startTest();
            EventBuilder.getCreateAgendaRec(null, 'delete', agenda.Id, null, null, null, eventId);
            Test.stopTest();

            List<Agenda__c> remaining = [SELECT Id FROM Agenda__c WHERE Id = :agenda.Id];
            System.assertEquals(0, remaining.size());
        }
    }

    // -----------------------------------------------------------
    // getCreateSponsorship
    // -----------------------------------------------------------

    @IsTest
    static void testGetCreateSponsorshipInsertAndFetch() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Sponsorship__c sponsorship = new Sponsorship__c(
                Name  = 'JSON Sponsorship',
                Event__c = eventId,
                Active__c = true
            );
            String sponsorshipJson = JSON.serialize(sponsorship);

            Test.startTest();
            Sponsorship__c result = EventBuilder.getCreateSponsorship(
                sponsorshipJson, 'new', null, null, null, null, null
            );
            Test.stopTest();

            System.assertNotEquals(null, result.Id);
            System.assertEquals('JSON Sponsorship', result.Name);
        }
    }

    @IsTest
    static void testGetCreateSponsorshipDelete() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Sponsorship__c sponsorship = new Sponsorship__c(Name = 'To Delete', Event__c = eventId);
            insert sponsorship;

            Test.startTest();
            Sponsorship__c result = EventBuilder.getCreateSponsorship(
                null, 'delete', sponsorship.Id, null, null, null, null
            );
            Test.stopTest();

            System.assertEquals(null, result);
            List<Sponsorship__c> remaining = [SELECT Id FROM Sponsorship__c WHERE Id = :sponsorship.Id];
            System.assertEquals(0, remaining.size());
        }
    }

    // -----------------------------------------------------------
    // getCreateLocation + getSelectedZone
    // NOTE: this method requires an existing RecordType on
    // Event_Allocation__c (looked up by Name). If your org has none besides
    // Master, the 'new'/'update' branches will throw List-has-no-rows —
    // the test below handles both cases explicitly.
    // -----------------------------------------------------------

    @IsTest
    static void testGetCreateLocationNewAllocationAndSelectedZone() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Id zoneId  = getSetupZoneId();
            String allocationRTName = getAnyRecordTypeName('Event_Allocation__c');

            Expert_Location__c location = new Expert_Location__c(
                Name = 'JSON Location'
            );
            String locationJson = JSON.serialize(location);

            Test.startTest();
            if (allocationRTName == null) {
                // No custom RecordType exists for Event_Allocation__c in this org;
                // the method's single-row RT query will throw. Assert that.
                try {
                    EventBuilder.getCreateLocation(locationJson, 'new', null, eventId, zoneId, 'NonExistentRT');
                    System.assert(false, 'Expected QueryException due to missing RecordType');
                } catch (Exception e) {
                    System.assert(true);
                }
            } else {
                Expert_Location__c result = EventBuilder.getCreateLocation(
                    locationJson, 'new', null, eventId, zoneId, allocationRTName
                );
                System.assertNotEquals(null, result.Id);
                System.assertEquals('JSON Location', result.Name);

                // getSelectedZone should now resolve the zone we allocated against
                String selectedZone = EventBuilder.getSelectedZone(eventId, result.Id);
                System.assertEquals(zoneId, selectedZone);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testGetCreateLocationUpdateAction() {
        System.runAs(testUser()) {
            String allocationRTName = getAnyRecordTypeName('Event_Allocation__c');
            if (allocationRTName == null) {
                // Nothing meaningful to test without an RT; skip gracefully.
                System.assert(true);
                return;
            }

            Id eventId = getCurrentEventId();
            Id zoneId  = getSetupZoneId();

            Expert_Location__c location = new Expert_Location__c(Name = 'Update Test Location');
            insert location;

            // Seed the allocation row that the 'update' branch expects to find
            Schema.DescribeSObjectResult dsr = Event_Allocation__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED);
            Id rtId = dsr.getRecordTypeInfosByName().get(allocationRTName).getRecordTypeId();
            Event_Allocation__c existingAlloc = new Event_Allocation__c(
                Event__c = eventId,
                Location__c = location.Id,
                RecordTypeId = rtId
            );
            insert existingAlloc;

            Expert_Location__c toUpdate = new Expert_Location__c(Id = location.Id, Name = 'Update Test Location');
            String locationJson = JSON.serialize(toUpdate);

            Test.startTest();
            Expert_Location__c result = EventBuilder.getCreateLocation(
                locationJson, 'update', null, eventId, zoneId, allocationRTName
            );
            Test.stopTest();

            System.assertEquals(location.Id, result.Id);

            Event_Allocation__c updatedAlloc = [SELECT Event_Zone__c FROM Event_Allocation__c WHERE Id = :existingAlloc.Id];
            System.assertEquals(zoneId, updatedAlloc.Event_Zone__c);
        }
    }

    @IsTest
    static void testGetCreateLocationDelete() {
        System.runAs(testUser()) {
            String allocationRTName = getAnyRecordTypeName('Event_Allocation__c');
            if (allocationRTName == null) {
                System.assert(true);
                return;
            }

            Id eventId = getCurrentEventId();
            Expert_Location__c location = new Expert_Location__c(Name = 'Delete Test Location');
            insert location;

            Schema.DescribeSObjectResult dsr = Event_Allocation__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED);
            Id rtId = dsr.getRecordTypeInfosByName().get(allocationRTName).getRecordTypeId();
            Event_Allocation__c alloc = new Event_Allocation__c(
                Event__c = eventId,
                Location__c = location.Id,
                RecordTypeId = rtId
            );
            insert alloc;

            String locationJson = JSON.serialize(new Expert_Location__c(Id = location.Id));

            Test.startTest();
            Expert_Location__c result = EventBuilder.getCreateLocation(
                locationJson, 'delete', location.Id, eventId, null, allocationRTName
            );
            Test.stopTest();

            System.assertEquals(null, result);
            List<Expert_Location__c> remainingLoc = [SELECT Id FROM Expert_Location__c WHERE Id = :location.Id];
            List<Event_Allocation__c> remainingAlloc = [SELECT Id FROM Event_Allocation__c WHERE Id = :alloc.Id];
            System.assertEquals(0, remainingLoc.size());
            System.assertEquals(0, remainingAlloc.size());
        }
    }

    @IsTest
    static void testGetSelectedZoneNoMatch() {
        System.runAs(testUser()) {
            Test.startTest();
            String result = EventBuilder.getSelectedZone(getCurrentEventId(), null);
            Test.stopTest();

            System.assertEquals(null, result);
        }
    }

    // -----------------------------------------------------------
    // CreateLocationFromLookup
    // Requires a RecordType on Expert_Location__c (looked up by
    // DeveloperName). Handles missing-RT orgs gracefully.
    // -----------------------------------------------------------

    @IsTest
    static void testCreateLocationFromLookup() {
        System.runAs(testUser()) {
            String locationRTDevName = getAnyRecordTypeDeveloperName('Expert_Location__c');

            Expert_Location__c location = new Expert_Location__c(Name = 'Lookup Created Location');
            String locationJson = JSON.serialize(location);

            Test.startTest();
            Expert_Location__c result = EventBuilder.createLocationFromLookup(locationJson, locationRTDevName);
            Test.stopTest();

            if (locationRTDevName == null) {
                // Method catches all exceptions internally and returns null
                System.assertEquals(null, result);
            } else {
                System.assertNotEquals(null, result);
                System.assertEquals('Lookup Created Location', result.Name);
            }
        }
    }

    @IsTest
    static void testCreateLocationFromLookupInvalidRecordTypeReturnsNull() {
        System.runAs(testUser()) {
            Expert_Location__c location = new Expert_Location__c(Name = 'Bad RT Location');
            String locationJson = JSON.serialize(location);

            Test.startTest();
            Expert_Location__c result = EventBuilder.createLocationFromLookup(locationJson, 'Definitely_Not_A_Real_RT');
            Test.stopTest();

            // Method wraps everything in try/catch and returns null on any exception
            System.assertEquals(null, result);
        }
    }

    // -----------------------------------------------------------
    // getCreateAllocation
    // -----------------------------------------------------------

    @IsTest
    static void testGetCreateAllocationInsertAndFetch() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Id zoneId  = getSetupZoneId();

            Event_Allocation__c allocation = new Event_Allocation__c(
                Event__c = eventId,
                Event_Zone__c = zoneId
            );
            String allocationJson = JSON.serialize(allocation);

            Test.startTest();
            Event_Allocation__c result = EventBuilder.getCreateAllocation(allocationJson, 'new', null);
            Test.stopTest();

            System.assertNotEquals(null, result.Id);
            System.assertEquals(eventId, result.Event__c);
        }
    }

    @IsTest
    static void testGetCreateAllocationDelete() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Event_Allocation__c allocation = new Event_Allocation__c(Event__c = eventId);
            insert allocation;

            Test.startTest();
            Event_Allocation__c result = EventBuilder.getCreateAllocation(null, 'delete', allocation.Id);
            Test.stopTest();

            System.assertEquals(null, result);
            List<Event_Allocation__c> remaining = [SELECT Id FROM Event_Allocation__c WHERE Id = :allocation.Id];
            System.assertEquals(0, remaining.size());
        }
    }
       // -----------------------------------------------------------
    // Seating Plan Unit Tests
    // -----------------------------------------------------------

    @IsTest
    static void testSaveAndGetSavedLayoutEventLevel() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            String layoutJson = '[{"id":"row-1","cells":[{"id":"seat-1","isSeat":true,"class":"seat","text":"1"}]}]';

            Test.startTest();
            Id planId = EventBuilder.saveSeatingPlan(layoutJson, eventId, null, 'Test Event Layout', false);
            String retrievedLayout = EventBuilder.getSavedLayout(eventId, null);
            Test.stopTest();

            System.assertNotEquals(null, planId, 'The plan should be saved');
            System.assertEquals(layoutJson, retrievedLayout, 'The saved layout should be returned');
        }
    }

    @IsTest
    static void testSaveAndGetSavedLayoutZoneLevel() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Id zoneId  = getSetupZoneId();
            String layoutJson = '[{"id":"row-1","cells":[{"id":"seat-1","isSeat":true,"class":"seat","text":"1"}]}]';

            Test.startTest();
            Id planId = EventBuilder.saveSeatingPlan(layoutJson, eventId, zoneId, 'Test Zone Layout', false);
            String retrievedZoneLayout = EventBuilder.getSavedLayout(eventId, zoneId);

            String updatedLayoutJson = '[{"id":"row-1","cells":[{"id":"seat-1","isSeat":true,"class":"seat","text":"1"},{"id":"seat-2","isSeat":true,"class":"seat","text":"2"}]}]';
            Id updatedPlanId = EventBuilder.saveSeatingPlan(updatedLayoutJson, eventId, zoneId, 'Updated Zone Layout', false);
            Test.stopTest();

            System.assertEquals(layoutJson, retrievedZoneLayout, 'The zone layout should be returned');
            System.assertEquals(planId, updatedPlanId, 'Saving again should update the same plan');
        }
    }

    @IsTest
    static void testSaveSeatingPlanValidationErrors() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();

            Test.startTest();
            System.assert(isPlanRejected('', eventId), 'A blank layout should be rejected');
            System.assert(isPlanRejected('[{"id":"row-1"}]', null), 'A plan without an event or zone should be rejected');
            Test.stopTest();
        }
    }

    private static Boolean isPlanRejected(String layoutJson, Id eventId) {
        try {
            EventBuilder.saveSeatingPlan(layoutJson, eventId, null, 'Test', false);
            return false;
        } catch (AuraHandledException e) {
            return true;
        }
    }

    @IsTest
    static void testGetSavedLayoutNoPlanFound() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();

            Test.startTest();
            String result = EventBuilder.getSavedLayout(eventId, null);
            String nullResult = EventBuilder.getSavedLayout(null, null);
            Test.stopTest();

            System.assertEquals('[]', result, 'An event without a plan has an empty layout');
            System.assertEquals('[]', nullResult, 'No event means an empty layout');
        }
    }

    @IsTest
    static void testEventHasZones() {
        System.runAs(testUser()) {
            Id currentEventId = getCurrentEventId();

            Event__c eventWithoutZones = new Event__c(
                Name = 'No Zones Event',
                Event_Status__c = 'Draft',
                Event_Type__c = 'Event'
            );
            insert eventWithoutZones;

            Test.startTest();
            Boolean hasZonesTrue = EventBuilder.eventHasZones(currentEventId);
            Boolean hasZonesFalse = EventBuilder.eventHasZones(eventWithoutZones.Id);
            Boolean nullEventResult = EventBuilder.eventHasZones(null);
            Test.stopTest();

            System.assertEquals(true, hasZonesTrue, 'The setup event has zones');
            System.assertEquals(false, hasZonesFalse, 'The new event has no zones');
            System.assertEquals(false, nullEventResult, 'No event means no zones');
        }
    }

    @IsTest
    static void testGetMaxRegistrations() {
        System.runAs(testUser()) {
            Event__c evt = new Event__c(
                Name = 'Cap Event',
                Maximum_Registrations__c = 250,
                Event_Status__c = 'Draft',
                Event_Type__c = 'Event'
            );
            insert evt;

            Event_Zone__c zone = new Event_Zone__c(
                Name = 'Cap Zone',
                Event__c = evt.Id,
                Maximum_Registrations__c = 50
            );
            insert zone;

            Test.startTest();
            Integer zoneMax = EventBuilder.getMaxRegistrations(evt.Id, zone.Id);
            Integer eventMax = EventBuilder.getMaxRegistrations(evt.Id, null);
            Integer nullMax = EventBuilder.getMaxRegistrations(null, null);
            Test.stopTest();

            System.assertEquals(50, zoneMax, 'The zone limit should win');
            System.assertEquals(250, eventMax, 'The event limit should be used without a zone');
            System.assertEquals(0, nullMax, 'No record means no known limit');
        }
    }

    private class GeminiHttpCalloutMock implements HttpCalloutMock {
        /**
         * @description Returns the mocked response.
         * @param request HTTP request.
         * @return Mocked response.
         */
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setBody('{"candidates":[{"content":{"parts":[{"text":"[[1,1],[1,1]]"}]}}]}');
            return response;
        }
    }

    @IsTest
    static void testGetSeatingLayoutCredentialsMissing() {
        System.runAs(testUser()) {
            Test.startTest();
            String result = EventBuilder.getSeatingLayout('data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=');
            Test.stopTest();

            System.assert(result.startsWith('Error:'), 'Missing credentials should be reported');
        }
    }

    @IsTest
    static void testGetSeatingLayoutWithMockSuccess() {
        System.runAs(testUser()) {
            CredentialsSCH__c cred = new CredentialsSCH__c(
                Name = 'Gemini',
                URL__c = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-pro-vision:generateContent',
                Encrypted_Key__c = 'test-api-key'
            );
            insert cred;

            Test.setMock(HttpCalloutMock.class, new GeminiHttpCalloutMock());

            Test.startTest();
            String result = EventBuilder.getSeatingLayout('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=');
            Test.stopTest();

            System.assertEquals(false, result.startsWith('Error:'), 'The mocked layout should be returned: ' + result);
        }
    }
    @IsTest
    static void testGetSpeakerAccountAndContact() {
        System.runAs(testUser()) {
            Account acc = [SELECT Id FROM Account LIMIT 1];
            Contact con = [SELECT Id FROM Contact LIMIT 1];

            Test.startTest();
            Speaker__c spkAcc = EventBuilder.getSpeaker(acc.Id, null);
            Speaker__c spkCon = EventBuilder.getSpeaker(null, con.Id);
            Test.stopTest();

            System.assertEquals([SELECT Name FROM Account WHERE Id = :acc.Id].Name, spkAcc.Name, 'The account name should be copied');
            System.assertEquals([SELECT Name FROM Contact WHERE Id = :con.Id].Name, spkCon.Name, 'The contact name should be copied');
        }
    }

    @IsTest
    static void testGetCreateSpeakersDeleteAction() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Speaker__c spk = new Speaker__c(Name = 'ToDelete Speaker', Event__c = eventId);
            insert spk;

            Test.startTest();
            EventBuilder.getCreateSpeakers(null, 'delete', spk.Id, null, null, null, null, null);
            Test.stopTest();

            System.assertEquals(0, [SELECT COUNT() FROM Speaker__c WHERE Id = :spk.Id], 'The speaker should be deleted');
        }
    }

    @IsTest
    static void testGetCreateSpeakersNewAction() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            Contact con = [SELECT Id FROM Contact LIMIT 1];
            String speakerRTName = getAnyRecordTypeName('Speaker__c');

            Speaker__c spk = new Speaker__c(Name = 'New Speaker', Event__c = eventId, Contact__c = con.Id);
            String speakerJson = JSON.serialize(spk);

            Test.startTest();
            Speaker__c result = EventBuilder.getCreateSpeakers(speakerJson, 'new', null, speakerRTName, null, null, null, null);
            Test.stopTest();

            System.assertNotEquals(null, result.Id, 'The speaker should be created');
            System.assertEquals(con.Id, result.Contact__c, 'The speaker should keep its contact');
        }
    }

    @IsTest
    static void testGenerateSeatingLayoutFromPromptValidationAndMock() {
        System.runAs(testUser()) {
            Test.startTest();
            String blankResult = EventBuilder.generateSeatingLayoutFromPrompt('');
            String noCredsResult = EventBuilder.generateSeatingLayoutFromPrompt('10x10 grid');
            Test.stopTest();

            System.assertEquals('Error: Prompt cannot be empty.', blankResult, 'A blank prompt should be rejected');
            System.assert(noCredsResult.contains('credentials not found'), 'Missing credentials should be reported');
        }
    }

    @IsTest
    static void testGenerateSeatingLayoutFromPromptSuccessWithMock() {
        System.runAs(testUser()) {
            CredentialsSCH__c cred = new CredentialsSCH__c(
                Name = 'Gemini',
                URL__c = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-pro-vision:generateContent',
                Encrypted_Key__c = 'test-api-key'
            );
            insert cred;

            Test.setMock(HttpCalloutMock.class, new GeminiHttpCalloutMock());

            Test.startTest();
            String result = EventBuilder.generateSeatingLayoutFromPrompt('Create a 5x5 grid with center aisle');
            Test.stopTest();

            System.assertEquals(false, result.startsWith('Error:'), 'The mocked layout should be returned: ' + result);
        }
    }

    // -----------------------------------------------------------
    // Recent events, lookups and quick locations
    // -----------------------------------------------------------

    @IsTest
    static void shouldListRecentEvents() {
        System.runAs(testUser()) {
            Test.startTest();
            List<Event__c> recent = EventBuilder.getRecentEvents();
            Test.stopTest();

            Set<String> names = new Set<String>();
            for (Event__c evt : recent) {
                names.add(evt.Name);
            }
            Assert.areEqual(
                new Set<String>{ 'Builder Test Event', 'Past Active Event', 'Current Event' },
                names,
                'Every recent event should be listed'
            );
            Assert.isNotNull(recent[0].Event_Status__c, 'The status is shown next to the name');
        }
    }

    @IsTest
    static void shouldSearchEachLookupObject() {
        System.runAs(testUser()) {
            insert new Expert_Location__c(Name = 'Lookup Hall');
            Event__c openEvent = [SELECT Id FROM Event__c WHERE Name = 'Current Event'];

            Test.startTest();
            List<SObject> events = EventBuilder.searchBuilderRecords('Event__c', 'event', openEvent.Id);
            List<SObject> locations = EventBuilder.searchBuilderRecords('Expert_Location__c', 'lookup', null);
            List<SObject> contacts = EventBuilder.searchBuilderRecords('Contact', 'Tester', null);
            List<SObject> users = EventBuilder.searchBuilderRecords('User', UserInfo.getLastName(), null);
            List<SObject> unfiltered = EventBuilder.searchBuilderRecords('Contact', null, null);
            Test.stopTest();

            Assert.areEqual(2, events.size(), 'The event being edited should be left out');
            Assert.areEqual('Lookup Hall', locations[0].get('Name'), 'The location should be found by name');
            Assert.areEqual(1, contacts.size(), 'The contact should be found by name');
            Assert.isFalse(users.isEmpty(), 'Active users should be found by name');
            Assert.areEqual(1, unfiltered.size(), 'Blank text should list records');
        }
    }

    @IsTest
    static void shouldRejectLookupOnOtherObjects() {
        System.runAs(testUser()) {
            Boolean rejected = false;
            Test.startTest();
            try {
                EventBuilder.searchBuilderRecords('Account', 'EventBuilder', null);
            } catch (AuraHandledException e) {
                rejected = true;
            }
            Test.stopTest();

            Assert.isTrue(rejected, 'Only the objects used by the event builder can be searched');
        }
    }

    @IsTest
    static void shouldCreateQuickLocation() {
        System.runAs(testUser()) {
            EventBuilder.QuickLocationRequest request = new EventBuilder.QuickLocationRequest();
            request.name = ' Waterfront Hall ';
            request.address = '1 Pier Road';
            request.city = 'Seattle';
            request.stateProvince = 'WA';
            request.country = 'USA';
            request.zipCode = '98101';

            Test.startTest();
            Expert_Location__c created = EventBuilder.createQuickLocation(request);
            Test.stopTest();

            Expert_Location__c saved = [
                SELECT Name, Active__c, Address__c, City__c, Province_State__c, Country__c, Zip_Code__c
                FROM Expert_Location__c
                WHERE Id = :created.Id
            ];
            Assert.areEqual('Waterfront Hall', saved.Name, 'Spaces around the name should be removed');
            Assert.isTrue(saved.Active__c, 'Only active locations can be booked');
            Assert.areEqual(
                '1 Pier Road, Seattle, WA, USA, 98101',
                String.join(new List<String>{ saved.Address__c, saved.City__c, saved.Province_State__c, saved.Country__c, saved.Zip_Code__c }, ', '),
                'The whole address should be saved'
            );
        }
    }

    @IsTest
    static void shouldRequireQuickLocationName() {
        System.runAs(testUser()) {
            Boolean rejected = false;
            Test.startTest();
            try {
                EventBuilder.createQuickLocation(new EventBuilder.QuickLocationRequest());
            } catch (AuraHandledException e) {
                rejected = true;
            }
            Test.stopTest();

            Assert.isTrue(rejected, 'A location without a name should be rejected');
            Assert.areEqual(0, [SELECT COUNT() FROM Expert_Location__c], 'Nothing should be saved');
        }
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

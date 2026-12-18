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
            Test.stopTest();

            System.assertEquals(1, results.size());
            System.assertEquals('Speaker Photo', results[0].get('title'));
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
    static void shouldReturnZoneWithFreePlaces() {
        System.runAs(testUser()) {
            Event_Zone__c zone = new Event_Zone__c(Name = 'Zone A', Event__c = getEventId(), Maximum_Registrations__c = 25);
            insert zone;

            Test.startTest();
            Event_Zone__c found = EventBuilder.getZone(zone.Id);
            Test.stopTest();

            Assert.areEqual('Zone A', found.Name, 'The saved zone should be returned');
            Assert.areEqual(25, found.Available_Registrations__c, 'All places of a new zone are free');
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

    @IsTest
    static void testCloneEventAndRelatedRecords() {
        System.runAs(testUser()) {
            Id eventId = getEventId();

            Event_Zone__c zone = new Event_Zone__c(Name = 'Zone To Clone', Event__c = eventId);
            insert zone;
            Speaker__c speaker = new Speaker__c(Name = 'Speaker To Clone', Event__c = eventId, Event_Zone__c = zone.Id);
            insert speaker;
            insert new Agenda__c(Name = 'Agenda To Clone', Event__c = eventId, Event_Zone__c = zone.Id, Speaker__c = speaker.Id);

            Test.startTest();
            Id clonedId = EventBuilder.cloneEvent(eventId);
            Test.stopTest();

            Event__c cloned = [SELECT Name, Event_Status__c FROM Event__c WHERE Id = :clonedId];
            Assert.areEqual('Clone - Builder Test Event', cloned.Name, 'The copy should be named after the event');
            Assert.areEqual('Draft', cloned.Event_Status__c, 'The copy should start as a draft');

            Event_Zone__c clonedZone = [SELECT Id, Name FROM Event_Zone__c WHERE Event__c = :clonedId];
            Assert.areEqual('Zone To Clone', clonedZone.Name, 'The zone should be copied');
            Speaker__c clonedSpeaker = [SELECT Id, Event_Zone__c FROM Speaker__c WHERE Event__c = :clonedId];
            Assert.areEqual(clonedZone.Id, clonedSpeaker.Event_Zone__c, 'The copied speaker should use the copied zone');
            Agenda__c clonedAgenda = [SELECT Event_Zone__c, Speaker__c FROM Agenda__c WHERE Event__c = :clonedId];
            Assert.areEqual(clonedZone.Id, clonedAgenda.Event_Zone__c, 'The copied agenda item should use the copied zone');
            Assert.areEqual(clonedSpeaker.Id, clonedAgenda.Speaker__c, 'The copied agenda item should use the copied speaker');
            Assert.areEqual(1, [SELECT COUNT() FROM Event_FAQ__c WHERE Event__c = :clonedId], 'The questions should be copied');
        }
    }

    private static Id getCurrentEventId() {
        return [SELECT Id FROM Event__c WHERE Name = 'Current Event' LIMIT 1].Id;
    }

    private static Id getSetupZoneId() {
        return [SELECT Id FROM Event_Zone__c LIMIT 1].Id;
    }

    private static Event_Seating_Plan__c newPlan(String layoutJson, Id eventId, Id zoneId) {
        return new Event_Seating_Plan__c(
            Layout_JSON__c = layoutJson, Event__c = eventId, Event_Zone__c = zoneId, Name = 'Test Layout', Is_Primary__c = false
        );
    }

    @IsTest
    static void testSaveAndGetSavedLayoutEventLevel() {
        System.runAs(testUser()) {
            Id eventId = getCurrentEventId();
            String layoutJson = '[{"id":"row-1","cells":[{"id":"seat-1","isSeat":true,"class":"seat","text":"1"}]}]';

            Test.startTest();
            Id planId = EventBuilder.saveSeatingPlan(newPlan(layoutJson, eventId, null));
            String retrievedLayout = EventBuilder.getSeatingPlanDetails(eventId, null).layoutJson;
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
            Id planId = EventBuilder.saveSeatingPlan(newPlan(layoutJson, eventId, zoneId));
            String retrievedZoneLayout = EventBuilder.getSeatingPlanDetails(eventId, zoneId).layoutJson;

            String updatedLayoutJson = '[{"id":"row-1","cells":[{"id":"seat-1","isSeat":true,"class":"seat","text":"1"},{"id":"seat-2","isSeat":true,"class":"seat","text":"2"}]}]';
            Id updatedPlanId = EventBuilder.saveSeatingPlan(newPlan(updatedLayoutJson, eventId, zoneId));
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
            EventBuilder.saveSeatingPlan(newPlan(layoutJson, eventId, null));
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
            String result = EventBuilder.getSeatingPlanDetails(eventId, null).layoutJson;
            String nullResult = EventBuilder.getSeatingPlanDetails(null, null).layoutJson;
            Test.stopTest();

            System.assertEquals('[]', result, 'An event without a plan has an empty layout');
            System.assertEquals('[]', nullResult, 'No event means an empty layout');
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
            Assert.areEqual('test-api-key', request.getHeader('x-goog-api-key'), 'The key should be sent in a header');
            Assert.isFalse(request.getEndpoint().contains('test-api-key'), 'The key must not be part of the address');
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
    static void shouldSearchByFullApiName() {
        System.runAs(testUser()) {
            insert new Expert_Location__c(Name = 'Namespace Hall');
            Event__c openEvent = [SELECT Id FROM Event__c WHERE Name = 'Current Event'];
            // In the installed package the screen sends names with the namespace, such as Event__c.
            String eventApiName = Event__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getName();
            String locationApiName = Expert_Location__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getName();

            Test.startTest();
            List<SObject> events = EventBuilder.searchBuilderRecords(eventApiName, 'event', openEvent.Id);
            List<SObject> locations = EventBuilder.searchBuilderRecords(locationApiName, 'namespace', null);
            Test.stopTest();

            Assert.areEqual(2, events.size(), 'Events should be found by their full API name');
            Assert.areEqual(1, locations.size(), 'Locations should be found by their full API name');
            Assert.areEqual('Namespace Hall', locations[0].get('Name'), 'The location should be found by name');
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

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

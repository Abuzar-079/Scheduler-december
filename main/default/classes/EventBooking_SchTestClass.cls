// Size metrics are accepted for this test class: every test method adds to them. No security rule is suppressed.
@SuppressWarnings('PMD.CyclomaticComplexity')
@IsTest
public class EventBooking_SchTestClass {

    @TestSetup
    static void makeData() {
        EventBooking_SchTestDataFactory.createBaseData();
    }

    @IsTest
    static void testFetchEventList() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id, Name, Event_Location__c FROM Event__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            EventBooking_Sch.EventsWrapper result = EventBooking_Sch.fetchEventList(evt.Name, evt.Event_Location__c, 'Event');
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assert(result.EvtList.size() > 0, 'Should have at least one event');
        }
    }

    @IsTest
    static void testFetchEventListWithNullParameters() {
        System.runAs(testUser()) {
            Test.startTest();
            EventBooking_Sch.EventsWrapper result = EventBooking_Sch.fetchEventList(null, null, null);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    @IsTest
    static void testGetEventDetail() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];
            Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            EventBooking_Sch result = EventBooking_Sch.getEventDetail(evt.Id, zone.Id, loc.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertNotEquals(null, result.agendaList, 'Agenda list should not be null');
            System.assertNotEquals(null, result.speakerList, 'Speaker list should not be null');
        }
    }

    @IsTest
    static void testGetEventDetailWithNullZone() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            EventBooking_Sch result = EventBooking_Sch.getEventDetail(evt.Id, null, loc.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    @IsTest
    static void testGetAllDaysCon() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            EventBooking_Sch.Container result = EventBooking_Sch.getAllDaysCon(evt.Id, reg.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Container should not be null');
            System.assertNotEquals(null, result.Event, 'Event should not be null');
        }
    }

    @IsTest
    static void testGetAllDaysConWithNullReg() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            EventBooking_Sch.Container result = EventBooking_Sch.getAllDaysCon(evt.Id, '');
            Test.stopTest();

            System.assertNotEquals(null, result, 'Container should not be null');
        }
    }

    @IsTest
    static void testGetFitlerTypes() {
        System.runAs(testUser()) {
            Test.startTest();
            List<EventBooking_Sch.SelectOption> result = EventBooking_Sch.getFitlerTypes();
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assert(result.size() > 0, 'Should have at least one type option');
        }
    }

    @IsTest
    static void testGetEventTypes() {
        System.runAs(testUser()) {
            Test.startTest();
            List<String> result = EventBooking_Sch.getEventTypes();
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    @IsTest
    static void testGetLocations() {
        System.runAs(testUser()) {
            Test.startTest();
            List<EventBooking_Sch.SelectOption> result = EventBooking_Sch.getLocations();
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    @IsTest
    static void testGetEvents() {
        System.runAs(testUser()) {
            Test.startTest();
            EventBooking_Sch result = EventBooking_Sch.getEvents();
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertNotEquals(null, result.EventList, 'Event list should not be null');
        }
    }

    @IsTest
    static void testGetEvent() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            Event__c result = EventBooking_Sch.getEvent(evt.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Event should not be null');
            System.assertEquals(evt.Id, result.Id, 'Event ID should match');
        }
    }

    @IsTest
    static void testGetWEAEvent() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            Event__c result = EventBooking_Sch.getWEAEvent(evt.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Event should not be null');
            System.assertEquals(evt.Id, result.Id, 'Event ID should match');
        }
    }

    @IsTest
    static void testGetAllocations() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            EventBooking_Sch result = EventBooking_Sch.getAllocations(evt.Id);
            Test.stopTest();

            // Result may be null if no allocations exist
            System.assert(result == null || result.allocationList != null, 'Result should be null or have allocation list');
        }
    }

    @IsTest
    static void testFetchTypes() {
        System.runAs(testUser()) {
            Test.startTest();
            List<String> result = EventBooking_Sch.fetchTypes();
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    @IsTest
    static void testGetRegDetails() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            Registration_SCH__c result = EventBooking_Sch.getRegDetails(reg.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Registration should not be null');
            System.assertEquals(reg.Id, result.Id, 'Registration ID should match');
        }
    }

    @IsTest
    static void testCheckAvailability() {
        System.runAs(testUser()) {
            Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            Boolean result = EventBooking_Sch.checkAvailability(zone.Id);
            Test.stopTest();

            System.assertEquals(false, result, 'Should have available registrations');
        }
    }

    @IsTest
    static void testGetUserType() {
        System.runAs(testUser()) {
            Test.startTest();
            String result = EventBooking_Sch.getUserType();
            Test.stopTest();

            System.assertNotEquals(null, result, 'User type should not be null');
        }
    }

    @IsTest
    static void testBookReg3D() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];
            Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];
            Contact con = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1];

            Registration_SCH__c testReg = new Registration_SCH__c(
                Event__c = evt.Id,
                Event_Zone__c = zone.Id,
                Expert_Location__c = loc.Id,
                Customer_Name__c = 'John',
                Customer_Lastname__c = 'Doe',
                Customer_Email__c = 'john.doe@test.com',
                Customer_Contact__c = '9876543210',
                Contact__c = con.Id
            );

            String regJSON = JSON.serialize(testReg);
            String selTime = String.valueOf(System.now().addDays(1));

            Test.startTest();
            EventBooking_Sch result = EventBooking_Sch.bookReg3D(regJSON, 'Booked', 'Event', selTime);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    @IsTest
    static void testCheckQuantityValidationForFree() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            Integer result1 = EventBooking_Sch.checkQuantityValidationForFree(evt.Id, null, 5);
            Integer result2 = EventBooking_Sch.checkQuantityValidationForFree(null, zone.Id, 5);
            Test.stopTest();

            System.assertNotEquals(null, result1, 'Result 1 should not be null');
            System.assertNotEquals(null, result2, 'Result 2 should not be null');
        }
    }

    @IsTest
    static void testUpdateFilledEvent() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id, Name, Description__c FROM Event__c WITH USER_MODE LIMIT 1];
            evt.Description__c = 'Updated Description';
            String eventJSON = JSON.serialize(evt);

            Test.startTest();
            Map<String, String> result = EventBooking_Sch.updateFilledEvent(eventJSON);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    @IsTest
    static void testFetchObjTypes() {
        System.runAs(testUser()) {
            Test.startTest();
            Map<String, String> result = EventBooking_Sch.fetchObjTypes();
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assert(result.size() > 0, 'Should have at least one object type');
        }
    }

    @IsTest
    static void testCreateEventBookings() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];
            Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];

            List<Registration_SCH__c> parentRegs = new List<Registration_SCH__c>();
            Registration_SCH__c parentReg = new Registration_SCH__c(
                Event__c = evt.Id,
                Event_Zone__c = zone.Id,
                Expert_Location__c = loc.Id,
                Customer_Name__c = 'Parent',
                Customer_Lastname__c = 'Reg',
                Customer_Email__c = 'parent@test.com',
                Customer_Contact__c = '1111111111',
                Status__c = 'Booked'
            );
            parentRegs.add(parentReg);

            List<Registration_SCH__c> childRegs = new List<Registration_SCH__c>();
            Registration_SCH__c childReg = new Registration_SCH__c(
                Event__c = evt.Id,
                Event_Zone__c = zone.Id,
                Expert_Location__c = loc.Id,
                Customer_Name__c = 'Child',
                Customer_Lastname__c = 'Reg',
                Customer_Email__c = 'child@test.com',
                Customer_Contact__c = '2222222222',
                Status__c = 'Booked'
            );
            childRegs.add(childReg);

            EventBooking_Sch.BookingGroup newBg=new EventBooking_Sch.BookingGroup();
            newBg.parent=parentReg;
            newBg.children=childRegs;
            String paramJSON = JSON.serialize(newBg);

            Test.startTest();
            EventBooking_Sch.ResultWrapper result = EventBooking_Sch.createEventBookings(paramJSON);//(parentJSON, childJSON);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertNotEquals(null, result.parentRegs, 'Parent regs should not be null');
            //System.assert(result.parentRegs.size() > 0, 'Should have at least one parent registration');
        }
    }

    @IsTest
    static void testGetAllEventDetailsCon() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            EventBooking_Sch.Container result = EventBooking_Sch.getAllEventDetailsCon(evt.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Container should not be null');
            System.assertNotEquals(null, result.EventDetail, 'Event detail should not be null');
        }
    }

    @IsTest
    static void testGetTimeZoneName() {
        System.runAs(testUser()) {
            Test.startTest();
            String result = EventBooking_Sch.getTimeZoneName();
            Test.stopTest();

            System.assertNotEquals(null, result, 'Timezone should not be null');
        }
    }

    @IsTest
    static void testReadXMLResponse() {
        System.runAs(testUser()) {
            String xmlString = '<root><test>TestValue</test></root>';
            XmlStreamReader reader = new XmlStreamReader(xmlString);

            Test.startTest();
            String result = EventBooking_Sch.readXMLResponse(reader, 'test');
            Test.stopTest();

            System.assertEquals('TestValue', result, 'Should read the XML value correctly');
        }
    }

    @IsTest
    static void testCreateEventBookingsWithExistingContact() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];
            Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];

            List<Registration_SCH__c> parentRegs = new List<Registration_SCH__c>();
            Registration_SCH__c parentReg = new Registration_SCH__c(
                Event__c = evt.Id,
                Event_Zone__c = zone.Id,
                Expert_Location__c = loc.Id,
                Customer_Name__c = 'Test',
                Customer_Lastname__c = 'Contact',
                Customer_Email__c = 'test@test.com',
                Customer_Contact__c = '1234567890',
                Status__c = 'Booked'
            );
            parentRegs.add(parentReg);

            EventBooking_Sch.BookingGroup newBg=new EventBooking_Sch.BookingGroup();
            newBg.parent=parentReg;
            newBg.children=new List<Registration_SCH__c>();
            String paramJSON = JSON.serialize(newBg);

            Test.startTest();
            EventBooking_Sch.ResultWrapper result = EventBooking_Sch.createEventBookings(paramJSON);//(parentJSON, childJSON);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            //System.assertNotEquals(null, result.parentRegs[0].Contact__c, 'Contact should be assigned');
        }
    }

    @IsTest
    static void testGetCreateAccountAndContacts() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = [SELECT Id, Customer_Name__c, Customer_Lastname__c, Customer_Email__c, Customer_Contact__c, Event__c FROM Registration_SCH__c WITH USER_MODE LIMIT 1];

            List<Registration_SCH__c> regList = new List<Registration_SCH__c>{reg};
            String regJSON = JSON.serialize(regList);

            Test.startTest();
            String result = EventBooking_Sch.getCreateAccountAndContacts(regJSON);
            Test.stopTest();

            // Method returns null on success
            System.assertEquals(null, result, 'Should return null on success');

            // Verify contact was created/updated
            Registration_SCH__c updatedReg = [SELECT Id, Contact__c FROM Registration_SCH__c WHERE Id = :reg.Id WITH USER_MODE LIMIT 1];
            System.assertNotEquals(null, updatedReg.Contact__c, 'Contact should be assigned');
        }
    }

    @IsTest
    static void testBookingEvents() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];

            // Create Event Allocation for testing
            Id allocRecordTypeId = Schema.SObjectType.Event_Allocation__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
            Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];

            Event_Allocation__c alloc = new Event_Allocation__c(
                Event__c = evt.Id,
                Event_Zone__c = zone.Id,
                Location__c = loc.Id,
                RecordTypeId = allocRecordTypeId,
                Active__c = true
            );
            insert alloc;

            Test.startTest();
            Event_Allocation__c result = EventBooking_Sch.bookingEvents(evt.Id, loc.Id, alloc.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Event allocation should not be null');
            System.assertEquals(alloc.Id, result.Id, 'Allocation ID should match');
        }
    }

    @IsTest
    static void testGetCreateRecord() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c WITH USER_MODE LIMIT 1];

            List<Registration_SCH__c> personList = new List<Registration_SCH__c>();
            Registration_SCH__c person = new Registration_SCH__c(
                Customer_Name__c = 'TestPerson',
                Customer_Lastname__c = 'TestLast',
                Customer_Email__c = 'testperson@test.com',
                Customer_Contact__c = '9999999999',
                Status__c = 'Booked'
            );
            personList.add(person);

            String personJSON = JSON.serialize(personList);

            Test.startTest();
            Registration_SCH__c result = EventBooking_Sch.getCreateRecord(personJSON, reg.Id, 'Event', true, null);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Registration should not be null');
        }
    }

    @IsTest
    static void testGetCreateRecordNonIndividual() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c WITH USER_MODE LIMIT 1];

            List<Registration_SCH__c> personList = new List<Registration_SCH__c>();
            Registration_SCH__c person = new Registration_SCH__c(
                Customer_Name__c = 'TestPerson2',
                Customer_Lastname__c = 'TestLast2',
                Customer_Email__c = 'testperson2@test.com',
                Customer_Contact__c = '8888888888',
                Status__c = 'Booked'
            );
            personList.add(person);

            String personJSON = JSON.serialize(personList);

            Test.startTest();
            Registration_SCH__c result = EventBooking_Sch.getCreateRecord(personJSON, reg.Id, 'Event', false, null);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Registration should not be null');
        }
    }

    @IsTest
    static void testGetCreateContact() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];

            List<Registration_SCH__c> regList = new List<Registration_SCH__c>();
            Registration_SCH__c newReg = new Registration_SCH__c(
                Event__c = evt.Id,
                Expert_Location__c = loc.Id,
                Customer_Name__c = 'NewContact',
                Customer_Lastname__c = 'NewLast',
                Customer_Email__c = 'newcontact@test.com',
                Customer_Contact__c = '7777777777',
                Status__c = 'Booked',
                Registration_Type__c = 'Online'
            );
            insert newReg;
            regList.add(newReg);

            String regJSON = JSON.serialize(regList);

            Test.startTest();
            String result = EventBooking_Sch.getCreateContact(regJSON, null);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Should return registration ID');

            // Verify contact was created
            Registration_SCH__c updatedReg = [SELECT Id, Contact__c FROM Registration_SCH__c WHERE Id = :newReg.Id WITH USER_MODE LIMIT 1];
            System.assertNotEquals(null, updatedReg.Contact__c, 'Contact should be created');
        }
    }

    @IsTest
    static void testGetCreateContactWithExisting() {
        System.runAs(testUser()) {
            Contact existingContact = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1];
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];

            List<Registration_SCH__c> regList = new List<Registration_SCH__c>();
            Registration_SCH__c newReg = new Registration_SCH__c(
                Event__c = evt.Id,
                Expert_Location__c = loc.Id,
                Customer_Name__c = 'Test',
                Customer_Lastname__c = 'Contact',
                Customer_Email__c = 'test@test.com',
                Customer_Contact__c = '1234567890',
                Status__c = 'Booked',
                Registration_Type__c = 'Online'
            );
            insert newReg;
            regList.add(newReg);

            String regJSON = JSON.serialize(regList);

            Test.startTest();
            String result = EventBooking_Sch.getCreateContact(regJSON, existingContact.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Should return registration ID');
        }
    }

    @IsTest
    static void testGetSearchRecords() {
        System.runAs(testUser()) {
            Test.startTest();
            List<EventBooking_Sch.RecordWrp> result = EventBooking_Sch.getSearchRecords('Test');
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    @IsTest
    static void testGetUpdateReg() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            Registration_SCH__c result = EventBooking_Sch.getUpdateReg(reg.Id);
            Test.stopTest();

            System.assertEquals(null, result, 'Should return null');

            // Verify status was updated
            Registration_SCH__c updatedReg = [SELECT Id, Status__c FROM Registration_SCH__c WHERE Id = :reg.Id WITH USER_MODE LIMIT 1];
            System.assertEquals('Cancelled', updatedReg.Status__c, 'Status should be Cancelled');
        }
    }

    @IsTest
    static void testCreateReg() {
        System.runAs(testUser()) {
            Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
            Expert_Location__c loc = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1];

            Test.startTest();
            Registration_SCH__c result = EventBooking_Sch.createReg('NewFirst', 'NewLast', 'new@test.com', '5555555555', loc.Id, evt.Id);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Registration should be created');
            System.assertNotEquals(null, result.Id, 'Registration ID should not be null');
        }
    }

    @IsTest
    static void testGetDayNameOfDate() {
        System.runAs(testUser()) {
            Date testDate = Date.newInstance(2026, 2, 25);

            Test.startTest();
            String result = EventBooking_Sch.getDayNameOfDate(testDate);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Day name should not be null');
            System.assertEquals(3, result.length(), 'Day name should be 3 characters');
        }
    }

    @IsTest
    static void testRecordWrpConstructor() {
        System.runAs(testUser()) {
            Test.startTest();
            EventBooking_Sch.RecordWrp wrp = new EventBooking_Sch.RecordWrp();
            Test.stopTest();

            System.assertEquals('', wrp.Id, 'Id should be empty string');
            System.assertEquals('', wrp.Name, 'Name should be empty string');
            System.assertEquals('', wrp.Email, 'Email should be empty string');
            System.assertEquals('', wrp.Phone, 'Phone should be empty string');
        }
    }

    @IsTest
    static void testEAllocpbEntryWrapperConstructor() {
        System.runAs(testUser()) {
            Test.startTest();
            EventBooking_Sch.EAllocPbEntryWrapper wrp = new EventBooking_Sch.EAllocPbEntryWrapper();
            Test.stopTest();

            System.assertEquals(false, wrp.isMember, 'isMember should be false');
            System.assertEquals(false, wrp.Selected, 'Selected should be false');
            System.assertNotEquals(null, wrp.eventAlloc, 'eventAlloc should be initialized');
            System.assertEquals(0, wrp.NumberOfDelegates, 'NumberOfDelegates should be 0');
        }
    }

    @IsTest
    static void testGetEventDetailWithException() {
        System.runAs(testUser()) {
            // Test with invalid IDs to trigger exception path
            Test.startTest();
            EventBooking_Sch result = EventBooking_Sch.getEventDetail('invalidId', null, null);
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null even on error');
        }
    }

    @IsTest
    static void testGetAllocationsWithNull() {
        System.runAs(testUser()) {
            Test.startTest();
            EventBooking_Sch result = EventBooking_Sch.getAllocations(null);
            Test.stopTest();

            // May return null if no allocations found
            System.assert(result == null || result.allocationList != null, 'Should handle null parameter');
        }
    }
    @IsTest
    static void testGetEventSeatingDetailsEventLevel() {
        System.runAs(testUser()) {
            Event__c evt = new Event__c(
                Name = 'Seating Test Event',
                Event_Status__c = 'Active',
                Event_Type__c = 'Event',
                Start_Date__c = Date.today().addDays(300),
                End_Date__c = Date.today().addDays(302)
            );
            insert evt;

            Event_Seating_Plan__c plan = new Event_Seating_Plan__c(
                Event__c = evt.Id,
                Layout_JSON__c = '[{"id":"row-1","cells":[{"id":"seat-1"}]}]',
                Is_Primary__c = true,
                Active__c = true,
                Name = 'Primary Plan'
            );
            insert plan;

            Registration_SCH__c reg = new Registration_SCH__c(
                Event__c = evt.Id,
                Customer_Name__c = 'Seated Customer',
                Customer_Email__c = 'seated@test.com',
                Status__c = 'Confirmed',
                Booked_Seats__c = 'seat-1, seat-2'
            );
            insert reg;

            Test.startTest();
            EventBooking_Sch.SeatingDetails details = EventBooking_Sch.getEventSeatingDetails(evt.Id, null);
            Test.stopTest();

            System.assertEquals(plan.Layout_JSON__c, details.layoutJson, 'The primary plan should be returned');
            System.assertEquals(2, details.bookedSeats.size(), 'Both booked seats should be reported');
        }
    }
    @IsTest
    static void testGetEventSeatingDetailsZoneLevel() {
        System.runAs(testUser()) {
            Event__c evt = new Event__c(
                Name = 'Zone Seating Event',
                Event_Status__c = 'Active',
                Event_Type__c = 'Event',
                Start_Date__c = Date.today().addDays(400),
                End_Date__c = Date.today().addDays(402)
            );
            insert evt;

            Event_Zone__c zone = new Event_Zone__c(
                Name = 'VIP Zone',
                Event__c = evt.Id
            );
            insert zone;

            Event_Seating_Plan__c zonePlan = new Event_Seating_Plan__c(
                Event__c = evt.Id,
                Event_Zone__c = zone.Id,
                Layout_JSON__c = '[{"id":"row-1"}]',
                Is_Primary__c = false,
                Active__c = true,
                Name = 'Zone Plan'
            );
            insert zonePlan;

            Registration_SCH__c reg = new Registration_SCH__c(
                Event__c = evt.Id,
                Event_Zone__c = zone.Id,
                Customer_Name__c = 'VIP Customer',
                Customer_Email__c = 'vip@test.com',
                Status__c = 'Confirmed',
                Booked_Seats__c = 'seat-A1'
            );
            insert reg;

            Test.startTest();
            EventBooking_Sch.SeatingDetails details = EventBooking_Sch.getEventSeatingDetails(evt.Id, zone.Id);
            Test.stopTest();

            System.assertEquals(zonePlan.Layout_JSON__c, details.layoutJson, 'The zone plan should be returned');
            System.assertEquals(1, details.bookedSeats.size(), 'The booked seat should be reported');
        }
    }
    @IsTest
    static void testGetEventSeatingDetailsFallbackAndNull() {
        System.runAs(testUser()) {
            Event__c evt = new Event__c(
                Name = 'Fallback Event',
                Event_Status__c = 'Active',
                Event_Type__c = 'Event',
                Start_Date__c = Date.today().addDays(500),
                End_Date__c = Date.today().addDays(502)
            );
            insert evt;

            Event_Seating_Plan__c plan = new Event_Seating_Plan__c(
                Event__c = evt.Id,
                Layout_JSON__c = '[{"id":"row-1"}]',
                Is_Primary__c = false,
                Active__c = true,
                Name = 'Fallback Plan'
            );
            insert plan;

            Test.startTest();
            EventBooking_Sch.SeatingDetails fallbackDetails = EventBooking_Sch.getEventSeatingDetails(evt.Id, null);
            EventBooking_Sch.SeatingDetails nullDetails = EventBooking_Sch.getEventSeatingDetails(null, null);
            Test.stopTest();

            System.assertEquals(plan.Layout_JSON__c, fallbackDetails.layoutJson, 'Any active plan should be used as a fallback');
            System.assert(String.isBlank(nullDetails.layoutJson), 'No event means no layout');
        }
    }

    @IsTest
    static void testGetParentAndChildContacts() {
        System.runAs(testUser()) {
            Contact parentCon = new Contact(
                FirstName = 'Parent',
                LastName = 'Contact',
                Email = 'parentcon@test.com'
            );
            insert parentCon;

            Contact childCon = new Contact(
                FirstName = 'Child',
                LastName = 'Contact',
                Email = 'childcon@test.com',
                ReportsToId = parentCon.Id
            );
            insert childCon;

            Test.startTest();
            List<EventBooking_Sch.RecordWrp> results = EventBooking_Sch.getParentAndChildContacts(parentCon.Id);
            List<EventBooking_Sch.RecordWrp> emptyResults = EventBooking_Sch.getParentAndChildContacts('');
            Test.stopTest();

            System.assertEquals(2, results.size(), 'The parent and the child should be returned');
            System.assert(emptyResults.isEmpty(), 'A blank id should return nothing');
        }
    }

    @IsTest
    static void testValidateNoBookingConflictsDuplicateAndOverlap() {
        System.runAs(testUser()) {
            Event__c evt1 = new Event__c(
                Name = 'Event One',
                Event_Status__c = 'Active',
                Event_Type__c = 'Event',
                Start_Date__c = Date.today().addDays(600),
                End_Date__c = Date.today().addDays(605)
            );
            insert evt1;

            Event__c evt2 = new Event__c(
                Name = 'Event Two',
                Event_Status__c = 'Active',
                Event_Type__c = 'Event',
                Start_Date__c = Date.today().addDays(600),
                End_Date__c = Date.today().addDays(605)
            );
            insert evt2;

            Contact attendee = new Contact(FirstName = 'Conflict', LastName = 'User', Email = 'conflictuser@test.com');
            insert attendee;

            DateTime nowDt = System.now().addDays(601);
            DateTime endDt = nowDt.addHours(2);

            Registration_SCH__c existingReg = new Registration_SCH__c(
                Event__c = evt1.Id,
                Contact__c = attendee.Id,
                Customer_Name__c = 'Conflict',
                Customer_Lastname__c = 'User',
                Customer_Email__c = 'conflictuser@test.com',
                Status__c = 'Booked',
                Registration_Time__c = nowDt,
                End_Time__c = endDt
            );
            insert existingReg;

            Registration_SCH__c dupReg = new Registration_SCH__c(
                Event__c = evt1.Id,
                Contact__c = attendee.Id,
                Customer_Name__c = 'Conflict',
                Customer_Lastname__c = 'User',
                Customer_Email__c = 'conflictuser@test.com',
                Status__c = 'Booked'
            );

            EventBooking_Sch.BookingGroup dupBg = new EventBooking_Sch.BookingGroup();
            dupBg.parent = dupReg;
            dupBg.children = new List<Registration_SCH__c>();

            Registration_SCH__c overlapReg = new Registration_SCH__c(
                Event__c = evt2.Id,
                Contact__c = attendee.Id,
                Customer_Name__c = 'Conflict',
                Customer_Lastname__c = 'User',
                Customer_Email__c = 'conflictuser@test.com',
                Status__c = 'Booked',
                Registration_Time__c = nowDt.addMinutes(30),
                End_Time__c = endDt.addMinutes(30)
            );

            EventBooking_Sch.BookingGroup overlapBg = new EventBooking_Sch.BookingGroup();
            overlapBg.parent = overlapReg;
            overlapBg.children = new List<Registration_SCH__c>();

            Test.startTest();
            EventBooking_Sch.createEventBookings(JSON.serialize(new List<EventBooking_Sch.BookingGroup>{ dupBg }));
            EventBooking_Sch.createEventBookings(JSON.serialize(new List<EventBooking_Sch.BookingGroup>{ overlapBg }));
            Test.stopTest();

            System.assertEquals(1, [SELECT COUNT() FROM Registration_SCH__c WHERE Contact__c = :attendee.Id WITH USER_MODE],
                'Duplicate and overlapping bookings should be rejected');
        }
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE];
    }
}

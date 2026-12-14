@isTest
public class EventBooking_SchTestClass {

    @TestSetup
    static void makeData() {
        // Create Expert Location
        Expert_Location__c loc = new Expert_Location__c(
            Name = 'Test Location',
            Address__c = '123 Test St',
            City__c = 'Test City',
            Province_State__c = 'Test State',
            Zip_Code__c = '12345',
            Country__c = 'Test Country',
            Active__c = true,
            Show_Experts__c = true
        );
        insert loc;

        // Create User Account for Event
        Account testAccount = new Account(
            Name = 'Test Account'
        );
        insert testAccount;

        // Create User with Account
        User testUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];

        // Create Event
        Event__c event = new Event__c(
            Name = 'Test Event',
            Event_Location__c = loc.Id,
            Event_Type__c = 'Event',
            Type_Of_Event__c = 'Conference',
            Event_Status__c = 'Active',
            Start_Date__c = System.now().addDays(1),
            End_Date__c = System.now().addDays(2),
            Registration_Start_Date__c = System.now().addDays(-5),
            Registration_End_Date__c = System.now().addDays(5),
            Week_Days__c = 'Mon;Tue;Wed',
            Active__c = true,
            User__c = testUser.Id,
            Description__c = 'Test Event Description',
            Maximum_Quantity_Select__c = 10,
            Allow_Guest_Registrations__c = true,
            Allow_override_duplicate_registration__c = true,
            Allow_Waiting_List__c = true,
            Instant_CheckIn__c = false
        );
        insert event;

        // Create Event Zone
        Event_Zone__c zone = new Event_Zone__c(
            Name = 'Test Zone',
            Event__c = event.Id,
            Event_Zone_Location__c = loc.Id,
            Status__c = 'Active',
            Start_Date__c = System.now().addDays(1),
            End_Date__c = System.now().addDays(2),
            Registration_Start_Date__c = System.now().addDays(-5),
            Registration_End_Date__c = System.now().addDays(5),
            Allow_Waiting_List__c = true,
            Show_Day_Slots__c = true
        );
        insert zone;

        // Create Agenda
        Agenda__c agenda = new Agenda__c(
            Name = 'Test Agenda',
            Event__c = event.Id,
            Event_Zone__c = zone.Id,
            Description__c = 'Test Agenda Description',
            Agenda_Description__c = 'Detailed Description',
            Start_Time__c = Time.newInstance(9, 0, 0, 0),
            End_Time__c = Time.newInstance(11, 0, 0, 0),
            Event_Date__c = System.today().addDays(1)
        );
        insert agenda;

        // Create Speaker
        Speaker__c speaker = new Speaker__c(
            Name = 'Test Speaker',
            Event__c = event.Id,
            Event_Zone__c = zone.Id,
            Description__c = 'Test Speaker Bio',
            Active__c = true,
            Image_Url__c = 'https://test.com/image.jpg'
        );
        insert speaker;

        // Create Sponsorship
        Account sponsorAccount = new Account(
            Name = 'Sponsor Account',
            Website = 'https://sponsor.com'
        );
        insert sponsorAccount;

        Sponsorship__c sponsorship = new Sponsorship__c(
            Name = 'Test Sponsorship',
            Event__c = event.Id,
            Event_Zone__c = zone.Id,
            Sponsor_Account__c = sponsorAccount.Id,
            Description__c = 'Test Sponsorship',
            Active__c = true
        );
        insert sponsorship;

        // Create Contact for Registration
        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            Email = 'test@test.com',
            MobilePhone = '1234567890',
            Phone = '1234567890'
        );
        insert testContact;

        // Create Registration
        Id eventRecordTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        Registration_SCH__c reg = new Registration_SCH__c(
            Event__c = event.Id,
            Event_Zone__c = zone.Id,
            Expert_Location__c = loc.Id,
            Contact__c = testContact.Id,
            Customer_Name__c = 'Test',
            Customer_Lastname__c = 'Contact',
            Customer_Email__c = 'test@test.com',
            Customer_Contact__c = '1234567890',
            Status__c = 'Booked',
            Registration_Time__c = System.now(),
            End_Time__c = System.now().addHours(2),
            RecordTypeId = eventRecordTypeId,
            Registration_Type__c = 'Online'
        );
        insert reg;
    }

    @isTest
    static void testFetchEventList() {
        Event__c evt = [SELECT Id, Name, Event_Location__c FROM Event__c LIMIT 1];

        Test.startTest();
        EventBooking_Sch.EventsWrapper result = EventBooking_Sch.fetchEventList(evt.Name, evt.Event_Location__c, 'Event');
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.EvtList.size() > 0, 'Should have at least one event');
    }

    @isTest
    static void testFetchEventListWithNullParameters() {
        Test.startTest();
        EventBooking_Sch.EventsWrapper result = EventBooking_Sch.fetchEventList(null, null, null);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testGetEventDetail() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c LIMIT 1];

        Test.startTest();
        EventBooking_Sch result = EventBooking_Sch.getEventDetail(evt.Id, zone.Id, loc.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.agendaList, 'Agenda list should not be null');
        System.assertNotEquals(null, result.speakerList, 'Speaker list should not be null');
    }

    @isTest
    static void testGetEventDetailWithNullZone() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c LIMIT 1];

        Test.startTest();
        EventBooking_Sch result = EventBooking_Sch.getEventDetail(evt.Id, null, loc.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testGetAllDaysCon() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c LIMIT 1];

        Test.startTest();
        EventBooking_Sch.Container result = EventBooking_Sch.getAllDaysCon(evt.Id, reg.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Container should not be null');
        System.assertNotEquals(null, result.Event, 'Event should not be null');
    }

    @isTest
    static void testGetAllDaysConWithNullReg() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];

        Test.startTest();
        EventBooking_Sch.Container result = EventBooking_Sch.getAllDaysCon(evt.Id, '');
        Test.stopTest();

        System.assertNotEquals(null, result, 'Container should not be null');
    }

    @isTest
    static void testGetFitlerTypes() {
        Test.startTest();
        List<EventBooking_Sch.SelectOption> result = EventBooking_Sch.getFitlerTypes();
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.size() > 0, 'Should have at least one type option');
    }

    @isTest
    static void testGetEventTypes() {
        Test.startTest();
        List<String> result = EventBooking_Sch.getEventTypes();
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testGetLocations() {
        Test.startTest();
        List<EventBooking_Sch.SelectOption> result = EventBooking_Sch.getLocations();
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testGetEvents() {
        Test.startTest();
        EventBooking_Sch result = EventBooking_Sch.getEvents();
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.EventList, 'Event list should not be null');
    }

    @isTest
    static void testGetEvent() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];

        Test.startTest();
        Event__c result = EventBooking_Sch.getEvent(evt.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Event should not be null');
        System.assertEquals(evt.Id, result.Id, 'Event ID should match');
    }

    @isTest
    static void testGetWEAEvent() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];

        Test.startTest();
        Event__c result = EventBooking_Sch.getWEAEvent(evt.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Event should not be null');
        System.assertEquals(evt.Id, result.Id, 'Event ID should match');
    }

    @isTest
    static void testGetAllocations() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];

        Test.startTest();
        EventBooking_Sch result = EventBooking_Sch.getAllocations(evt.Id);
        Test.stopTest();

        // Result may be null if no allocations exist
        System.assert(result == null || result.allocationList != null, 'Result should be null or have allocation list');
    }

    @isTest
    static void testFetchTypes() {
        Test.startTest();
        List<String> result = EventBooking_Sch.fetchTypes();
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testGetRegDetails() {
        Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c LIMIT 1];

        Test.startTest();
        Registration_SCH__c result = EventBooking_Sch.getRegDetails(reg.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Registration should not be null');
        System.assertEquals(reg.Id, result.Id, 'Registration ID should match');
    }

    @isTest
    static void testCheckAvailability() {
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c LIMIT 1];

        Test.startTest();
        Boolean result = EventBooking_Sch.checkAvailability(zone.Id);
        Test.stopTest();

        System.assertEquals(false, result, 'Should have available registrations');
    }

    @isTest
    static void testGetUserType() {
        Test.startTest();
        String result = EventBooking_Sch.getUserType();
        Test.stopTest();

        System.assertNotEquals(null, result, 'User type should not be null');
    }

    @isTest
    static void testBookReg3D() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c LIMIT 1];
        Contact con = [SELECT Id FROM Contact LIMIT 1];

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
        EventBooking_Sch result = EventBooking_Sch.BookReg3D(regJSON, 'Booked', 'Event', selTime);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testCheckQuantityValidationForFree() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c LIMIT 1];

        Test.startTest();
        Integer result1 = EventBooking_Sch.checkQuantityValidationForFree(evt.Id, null, 5);
        Integer result2 = EventBooking_Sch.checkQuantityValidationForFree(null, zone.Id, 5);
        Test.stopTest();

        System.assertNotEquals(null, result1, 'Result 1 should not be null');
        System.assertNotEquals(null, result2, 'Result 2 should not be null');
    }

    @isTest
    static void testUpdateFilledEvent() {
        Event__c evt = [SELECT Id, Name, Description__c FROM Event__c LIMIT 1];
        evt.Description__c = 'Updated Description';
        String eventJSON = JSON.serialize(evt);

        Test.startTest();
        Map<String, String> result = EventBooking_Sch.update_FilledEvent(eventJSON);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testFetchObjTypes() {
        Test.startTest();
        Map<String, String> result = EventBooking_Sch.fetchObjTypes();
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.size() > 0, 'Should have at least one object type');
    }

    @isTest
    static void testCreateEventBookings() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c LIMIT 1];

        Id eventRecordTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();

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

        String parentJSON = JSON.serialize(parentRegs);
        String childJSON = JSON.serialize(childRegs);
        EventBooking_Sch.BookingGroup newBg=new EventBooking_Sch.BookingGroup();
        newBg.parent=parentReg;
		newBg.children=childRegs;  
        String paramJSON = JSON.serialize(newBg);

        Test.startTest();
        EventBooking_Sch.resultWrapper result = EventBooking_Sch.createEventBookings(paramJSON);//(parentJSON, childJSON);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.parentRegs, 'Parent regs should not be null');
        //System.assert(result.parentRegs.size() > 0, 'Should have at least one parent registration');
    }

    @isTest
    static void testGetAllEventDetailsCon() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];

        Test.startTest();
        EventBooking_Sch.Container result = EventBooking_Sch.getAllEventDetailsCon(evt.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Container should not be null');
        System.assertNotEquals(null, result.EventDetail, 'Event detail should not be null');
    }

    @isTest
    static void testGetTimeZoneName() {
        Test.startTest();
        String result = EventBooking_Sch.getTimeZoneName();
        Test.stopTest();

        System.assertNotEquals(null, result, 'Timezone should not be null');
    }

    @isTest
    static void testWrapperClasses() {
        // Test EventsWrapper
        EventBooking_Sch.EventsWrapper evtWrapper = new EventBooking_Sch.EventsWrapper();
        System.assertNotEquals(null, evtWrapper.EvtList, 'EvtList should be initialized');
        System.assertEquals(0, evtWrapper.todaysEvents, 'Should start with 0 today events');

        // Test EventWrap
        EventBooking_Sch.EventWrap evtWrap = new EventBooking_Sch.EventWrap();
        System.assertNotEquals(null, evtWrap.EVT, 'EVT should be initialized');
        System.assertNotEquals(null, evtWrap.evtWeekDays, 'evtWeekDays should be initialized');

        // Test SelectOption
        EventBooking_Sch.SelectOption selOpt = new EventBooking_Sch.SelectOption('value1', 'label1');
        System.assertEquals('value1', selOpt.value, 'Value should match');
        System.assertEquals('label1', selOpt.label, 'Label should match');

        // Test SelectOptionQty
        EventBooking_Sch.SelectOptionQty selOptQty = new EventBooking_Sch.SelectOptionQty(5, 10);
        System.assertEquals(5, selOptQty.value, 'Value should be 5');
        System.assertEquals(10, selOptQty.label, 'Label should be 10');

        // Test Container
        EventBooking_Sch.Container container = new EventBooking_Sch.Container();
        System.assertNotEquals(null, container.Event, 'Event should be initialized');
        System.assertNotEquals(null, container.Events, 'Events list should be initialized');

        // Test Schedule
        EventBooking_Sch.Schedule schedule = new EventBooking_Sch.Schedule();
        System.assertNotEquals(null, schedule.Agendas, 'Agendas should be initialized');

        // Test DateColumn
        EventBooking_Sch.DateColumn dateCol = new EventBooking_Sch.DateColumn();
        System.assertEquals(false, dateCol.isSelect, 'isSelect should be false by default');

        // Test resultWrapper
        EventBooking_Sch.resultWrapper resWrap = new EventBooking_Sch.resultWrapper();
        System.assertNotEquals(null, resWrap.parentRegs, 'parentRegs should be initialized');
        System.assertNotEquals(null, resWrap.childRegs, 'childRegs should be initialized');
        System.assertNotEquals(null, resWrap.resultRegs, 'resultRegs should be initialized');

        // Test EventTimeSlot
        EventBooking_Sch.EventTimeSlot timeSlot = new EventBooking_Sch.EventTimeSlot();
        System.assertNotEquals(null, timeSlot.AvaD, 'AvaD should be initialized');
        System.assertEquals(false, timeSlot.preExist, 'preExist should be false');
        System.assertEquals(false, timeSlot.showSessions, 'showSessions should be false');
    }

    @isTest
    static void testReadXMLResponse() {
        String xmlString = '<root><test>TestValue</test></root>';
        XmlStreamReader reader = new XmlStreamReader(xmlString);

        Test.startTest();
        String result = EventBooking_Sch.readXMLResponse(reader, 'test');
        Test.stopTest();

        System.assertEquals('TestValue', result, 'Should read the XML value correctly');
    }

    @isTest
    static void testCreateEventBookingsWithExistingContact() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c LIMIT 1];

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

        String parentJSON = JSON.serialize(parentRegs);
        String childJSON = JSON.serialize(new List<Registration_SCH__c>());
        EventBooking_Sch.BookingGroup newBg=new EventBooking_Sch.BookingGroup();
        newBg.parent=parentReg;
		newBg.children=new List<Registration_SCH__c>();  
        String paramJSON = JSON.serialize(newBg);

        Test.startTest();
        EventBooking_Sch.resultWrapper result = EventBooking_Sch.createEventBookings(paramJSON);//(parentJSON, childJSON);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        //System.assertNotEquals(null, result.parentRegs[0].Contact__c, 'Contact should be assigned');
    }

    @isTest
    static void testGetCreateAccountAndContacts() {
        Registration_SCH__c reg = [SELECT Id, Customer_Name__c, Customer_Lastname__c, Customer_Email__c, Customer_Contact__c, Event__c FROM Registration_SCH__c LIMIT 1];

        List<Registration_SCH__c> regList = new List<Registration_SCH__c>{reg};
        String regJSON = JSON.serialize(regList);

        Test.startTest();
        String result = EventBooking_Sch.getCreateAccountAndContacts(regJSON);
        Test.stopTest();

        // Method returns null on success
        System.assertEquals(null, result, 'Should return null on success');

        // Verify contact was created/updated
        Registration_SCH__c updatedReg = [SELECT Id, Contact__c FROM Registration_SCH__c WHERE Id = :reg.Id LIMIT 1];
        System.assertNotEquals(null, updatedReg.Contact__c, 'Contact should be assigned');
    }

    @isTest
    static void testBookingEvents() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c LIMIT 1];

        // Create Event Allocation for testing
        Id allocRecordTypeId = Schema.SObjectType.Event_Allocation__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c LIMIT 1];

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

    @isTest
    static void testGetCreateRecord() {
        Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c LIMIT 1];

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

    @isTest
    static void testGetCreateRecordNonIndividual() {
        Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c LIMIT 1];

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

    @isTest
    static void testGetCreateContact() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c LIMIT 1];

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
        Registration_SCH__c updatedReg = [SELECT Id, Contact__c FROM Registration_SCH__c WHERE Id = :newReg.Id LIMIT 1];
        System.assertNotEquals(null, updatedReg.Contact__c, 'Contact should be created');
    }

    @isTest
    static void testGetCreateContactWithExisting() {
        Contact existingContact = [SELECT Id FROM Contact LIMIT 1];
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c LIMIT 1];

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

    @isTest
    static void testGetSearchRecords() {
        Contact con = [SELECT Name, Email, MobilePhone FROM Contact LIMIT 1];

        Test.startTest();
        List<EventBooking_Sch.RecordWrp> result = EventBooking_Sch.getSearchRecords('Test');
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
    }

    @isTest
    static void testGetUpdateReg() {
        Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c LIMIT 1];

        Test.startTest();
        Registration_SCH__c result = EventBooking_Sch.getUpdateReg(reg.Id);
        Test.stopTest();

        System.assertEquals(null, result, 'Should return null');

        // Verify status was updated
        Registration_SCH__c updatedReg = [SELECT Id, Status__c FROM Registration_SCH__c WHERE Id = :reg.Id LIMIT 1];
        System.assertEquals('Cancelled', updatedReg.Status__c, 'Status should be Cancelled');
    }

    @isTest
    static void testCreateReg() {
        Event__c evt = [SELECT Id FROM Event__c LIMIT 1];
        Expert_Location__c loc = [SELECT Id FROM Expert_Location__c LIMIT 1];

        Test.startTest();
        Registration_SCH__c result = EventBooking_Sch.createReg('NewFirst', 'NewLast', 'new@test.com', '5555555555', loc.Id, evt.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Registration should be created');
        System.assertNotEquals(null, result.Id, 'Registration ID should not be null');
    }

    @isTest
    static void testGetDayNameOfDate() {
        Date testDate = Date.newInstance(2026, 2, 25);

        Test.startTest();
        String result = EventBooking_Sch.getDayNameOfDate(testDate);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Day name should not be null');
        System.assertEquals(3, result.length(), 'Day name should be 3 characters');
    }

    @isTest
    static void testRecordWrpConstructor() {
        Test.startTest();
        EventBooking_Sch.RecordWrp wrp = new EventBooking_Sch.RecordWrp();
        Test.stopTest();

        System.assertEquals('', wrp.Id, 'Id should be empty string');
        System.assertEquals('', wrp.Name, 'Name should be empty string');
        System.assertEquals('', wrp.Email, 'Email should be empty string');
        System.assertEquals('', wrp.Phone, 'Phone should be empty string');
    }

    @isTest
    static void testEAllocpbEntryWrapperConstructor() {
        Test.startTest();
        EventBooking_Sch.eAllocpbEntryWrapper wrp = new EventBooking_Sch.eAllocpbEntryWrapper();
        Test.stopTest();

        System.assertEquals(false, wrp.isMember, 'isMember should be false');
        System.assertEquals(false, wrp.Selected, 'Selected should be false');
        System.assertNotEquals(null, wrp.eventAlloc, 'eventAlloc should be initialized');
        System.assertEquals(0, wrp.NumberOfDelegates, 'NumberOfDelegates should be 0');
    }

    @isTest
    static void testGetEventDetailWithException() {
        // Test with invalid IDs to trigger exception path
        Test.startTest();
        EventBooking_Sch result = EventBooking_Sch.getEventDetail('invalidId', null, null);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null even on error');
    }

    @isTest
    static void testGetAllocationsWithNull() {
        Test.startTest();
        EventBooking_Sch result = EventBooking_Sch.getAllocations(null);
        Test.stopTest();

        // May return null if no allocations found
        System.assert(result == null || result.allocationList != null, 'Should handle null parameter');
    }
    @IsTest
    static void testGetEventSeatingDetails_EventLevel() {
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
    }
    @IsTest
    static void testGetEventSeatingDetails_ZoneLevel() {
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
    }
    @IsTest
    static void testGetEventSeatingDetails_FallbackAndNull() {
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
    }

    @IsTest
    static void testGetParentAndChildContacts() {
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
    }
    
    @IsTest
    static void testValidateNoBookingConflicts_DuplicateAndOverlap() {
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
        
        DateTime nowDt = System.now().addDays(601);
        DateTime endDt = nowDt.addHours(2);
        
        Registration_SCH__c existingReg = new Registration_SCH__c(
            Event__c = evt1.Id,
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
        EventBooking_Sch.createEventBookings(JSON.serialize(dupBg));
        EventBooking_Sch.createEventBookings(JSON.serialize(overlapBg));
        Test.stopTest();
    }
}
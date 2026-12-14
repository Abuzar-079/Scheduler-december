/**
 * @description Runs the booking, check-in, queue and calendar flows as a staff member who holds only the
 *              Axolt Scheduler permission set, so that access enforcement never blocks the people who use the app.
 */
@IsTest
private class SchedulerStaffAccessTest {
    private static final String STAFF_ALIAS = 'axstaff';
    private static final String OWNER_ALIAS = 'axowner';

    @TestSetup
    static void setupData() {
        User admin = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE];
        System.runAs(admin) {
            Id profileId = [
                SELECT Id FROM Profile
                WHERE Name IN ('Minimum Access - Salesforce', 'Standard User')
                WITH USER_MODE
                ORDER BY Name
                LIMIT 1
            ].Id;
            List<User> users = new List<User>{
                newUser(STAFF_ALIAS, profileId),
                newUser(OWNER_ALIAS, profileId)
            };
            insert users;
            insert new PermissionSetAssignment(
                AssigneeId = users[0].Id,
                PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = 'Axolt_Scheduler_PS' WITH USER_MODE LIMIT 1].Id
            );
        }

        EventBooking_SchTestDataFactory.createBaseData();
        Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
        evt.Week_Days__c = 'Mon;Tue;Wed;Thu;Fri;Sat;Sun';
        evt.Maximum_Registrations__c = 50;
        update evt;
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];
        zone.Maximum_Registrations__c = 40;
        update zone;
        Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c WITH USER_MODE LIMIT 1];
        reg.Booked_Seats__c = 'A1,A2';
        update reg;
        insert new Event_Allocation__c(
            Event__c = evt.Id,
            Event_Zone__c = zone.Id,
            Location__c = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1].Id,
            Active__c = true,
            RecordTypeId = Schema.SObjectType.Event_Allocation__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId()
        );
        insert new Event_FAQ__c(Name = 'Parking', Event__c = evt.Id, Question__c = 'Is there parking?', Answer__c = 'Yes', Is_Active__c = true);
        insert new Event_Seating_Plan__c(Event__c = evt.Id, Layout_JSON__c = '{}', Is_Primary__c = true, Active__c = true);
        insert new Attachment(Name = 'logo.png', Body = Blob.valueOf('logo'), ParentId = [SELECT Id FROM Sponsorship__c WITH USER_MODE LIMIT 1].Id);
        ContentVersion photo = new ContentVersion(Title = 'photo', PathOnClient = 'photo.png', VersionData = Blob.valueOf('photo'));
        insert photo;
        insert new ContentDocumentLink(
            ContentDocumentId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :photo.Id WITH USER_MODE].ContentDocumentId,
            LinkedEntityId = [SELECT Id FROM Speaker__c WITH USER_MODE LIMIT 1].Id,
            ShareType = 'V'
        );
        // An administrator creates the first check-in code; it also creates the signing key.
        CheckinTokenService.generateToken(evt.Id);
    }

    // ---- Event booking ----

    @IsTest
    static void shouldListBookableEvents() {
        Event__c evt = getEvent();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.EventsWrapper result = EventBooking_Sch.fetchEventList('Test', evt.Event_Location__c, 'Event');
            Test.stopTest();
            Assert.areEqual(1, result.EvtList.size(), 'Staff should see the active event');
            Assert.areEqual('Test Location', result.EvtList[0].EVT.Event_Location__r.Name, 'The location should be loaded');
        }
    }

    @IsTest
    static void shouldLoadEventDetail() {
        Event__c evt = getEvent();
        Id zoneId = getZoneId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch withZone = EventBooking_Sch.getEventDetail(evt.Id, zoneId, evt.Event_Location__c);
            EventBooking_Sch withoutZone = EventBooking_Sch.getEventDetail(evt.Id, null, null);
            Test.stopTest();
            Assert.isNull(withZone.expMsg, 'The event detail should load without an error');
            Assert.isNull(withoutZone.expMsg, 'The event detail should load without a zone');
            Assert.areEqual(1, withZone.agendaList.size(), 'The agenda should be loaded');
            Assert.areEqual(1, withZone.sponsorshipList.size(), 'The sponsor should be loaded');
            Assert.areEqual(1, withZone.speakerList.size(), 'The speaker should be loaded');
            Assert.areEqual(1, withZone.faqList.size(), 'The question should be loaded');
            Assert.areEqual('Test Location', withZone.Location.Name, 'The location should be loaded');
        }
    }

    @IsTest
    static void shouldBuildBookingCalendar() {
        Event__c evt = getEvent();
        Id regId = getRegistrationId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.Container result = EventBooking_Sch.getAllDaysCon(evt.Id, regId);
            Test.stopTest();
            Assert.areEqual(evt.Id, result.Event.Id, 'The event should be loaded');
            Assert.areEqual(regId, result.Registration.Id, 'The registration should be loaded');
            Assert.isFalse(result.DateColumnList.isEmpty(), 'The zone days should be offered: ' + result.errMsg);
            Assert.areEqual(1, result.DateColumnList[0].bookedQuantity, 'The existing booking should be counted');
        }
    }

    @IsTest
    static void shouldLoadEventsAndLocations() {
        Event__c evt = getEvent();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch events = EventBooking_Sch.getEvents();
            Event__c one = EventBooking_Sch.getEvent(evt.Id);
            Event__c page = EventBooking_Sch.getWEAEvent(evt.Id);
            EventBooking_Sch.Container details = EventBooking_Sch.getAllEventDetailsCon(evt.Id);
            List<EventBooking_Sch.SelectOption> locations = EventBooking_Sch.getLocations();
            EventBooking_Sch allocations = EventBooking_Sch.getAllocations(evt.Id);
            Event_Allocation__c booked = EventBooking_Sch.bookingEvents(
                evt.Id, evt.Event_Location__c, allocations.allocationList[0].Id
            );
            Test.stopTest();
            Assert.areEqual(allocations.allocationList[0].Id, booked.Id, 'The allocation should be loaded');
            Assert.areEqual(1, events.eventList.size(), 'The active event should be listed');
            Assert.areEqual(evt.Id, one.Id, 'The event should be loaded');
            Assert.areEqual(evt.Id, page.Id, 'The event page should be loaded');
            Assert.areEqual('', details.errMsg, 'The event details should load without an error');
            Assert.areEqual(1, details.agendas.size(), 'The agenda should be loaded');
            Assert.areEqual(2, locations.size(), 'The location and the choice for all regions should be offered');
        }
    }

    @IsTest
    static void shouldCheckAvailability() {
        Event__c evt = getEvent();
        Id zoneId = getZoneId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            Boolean available = EventBooking_Sch.checkAvailability(zoneId);
            Integer zoneShortage = EventBooking_Sch.checkQuantityValidationForFree(evt.Id, zoneId, 500);
            Integer eventShortage = EventBooking_Sch.checkQuantityValidationForFree(evt.Id, null, 1);
            EventBooking_Sch.SeatingDetails seating = EventBooking_Sch.getEventSeatingDetails(evt.Id, null);
            Test.stopTest();
            Assert.isTrue(available, 'The zone has free seats');
            Assert.isTrue(zoneShortage > 0, 'Too many seats should be refused');
            Assert.areEqual(0, eventShortage, 'One seat should be accepted');
            Assert.areEqual(new Set<String>{ 'A1', 'A2' }, new Set<String>(seating.bookedSeats), 'Taken seats should be reported');
        }
    }

    @IsTest
    static void shouldBookGroupWithNewContact() {
        Event__c evt = getEvent();
        Id zoneId = getZoneId();
        EventBooking_Sch.BookingGroup bookingGroup = new EventBooking_Sch.BookingGroup();
        bookingGroup.parent = newRegistration(evt, zoneId, 'Nora');
        bookingGroup.parent.Booked_Seats__c = 'B1,B2';
        bookingGroup.children = new List<Registration_SCH__c>{ newRegistration(evt, zoneId, 'Omar') };
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.ResultWrapper result = EventBooking_Sch.createEventBookings(
                JSON.serialize(new List<EventBooking_Sch.BookingGroup>{ bookingGroup })
            );
            Test.stopTest();
            Assert.areEqual(2, result.resultRegs.size(), 'Both attendees should be booked');
            Assert.isNotNull(result.parentRegs[0].Contact__c, 'The attendee should get a contact');
            Assert.areEqual(result.parentRegs[0].Id, result.childRegs[0].Registration_SCH__c, 'The guest should be linked');
        }
        Assert.areEqual(1, [SELECT COUNT() FROM Contact WHERE Email = 'nora@example.com' WITH USER_MODE], 'One contact should be created');
    }

    @IsTest
    static void shouldReuseContactAndRefuseDoubleBooking() {
        Event__c evt = getEvent();
        Registration_SCH__c known = newRegistration(evt, getZoneId(), 'Test');
        known.Customer_Email__c = 'test@test.com';
        known.Customer_Lastname__c = 'Contact';
        known.Customer_Contact__c = '1234567890';
        EventBooking_Sch.BookingGroup bookingGroup = new EventBooking_Sch.BookingGroup();
        bookingGroup.parent = known;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.ResultWrapper result = EventBooking_Sch.createEventBookings(
                JSON.serialize(new List<EventBooking_Sch.BookingGroup>{ bookingGroup })
            );
            Test.stopTest();
            Assert.areEqual(0, result.resultRegs.size(), 'The same attendee cannot book the event twice');
        }
        Assert.areEqual(1, [SELECT COUNT() FROM Contact WHERE Email = 'test@test.com' WITH USER_MODE], 'The known contact should be reused');
    }

    @IsTest
    static void shouldBookAndLinkContact() {
        Event__c evt = getEvent();
        Registration_SCH__c draft = newRegistration(evt, getZoneId(), 'Lena');
        draft.Send_Email__c = false;
        draft.Override_duplicate_registration__c = true;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch result = EventBooking_Sch.bookReg3D(
                JSON.serialize(draft), 'Booked', 'Event', String.valueOf(Date.today().addDays(1))
            );
            Test.stopTest();
            Assert.isNotNull(result.Registration, 'The registration should be saved: ' + result.expMsg);
            Assert.areEqual('Booked', result.Registration.Status__c, 'The registration should be booked');
        }
        Assert.areEqual(1, [SELECT COUNT() FROM Contact WHERE Email = 'lena@example.com' WITH USER_MODE], 'The contact should be created');
    }

    @IsTest
    static void shouldCreateAdditionalAttendees() {
        Id regId = getRegistrationId();
        String people = JSON.serialize(new List<Registration_SCH__c>{ new Registration_SCH__c(Status__c = 'Booked') });
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            Registration_SCH__c result = EventBooking_Sch.getCreateRecord(people, regId, 'Event', false, null);
            Test.stopTest();
            Assert.areEqual(1, result.Number_of_other_persons__c, 'The main registration should count its guests');
        }
        Assert.areEqual(1, [SELECT COUNT() FROM Registration_SCH__c WHERE Registration_SCH__c = :regId WITH USER_MODE], 'The guest should be saved');
    }

    @IsTest
    static void shouldLinkContactToRegistration() {
        Registration_SCH__c reg = [SELECT Id, Event__c, Customer_Name__c, Customer_Lastname__c, Customer_Email__c, Customer_Contact__c FROM Registration_SCH__c WITH USER_MODE LIMIT 1];
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.getCreateAccountAndContacts(JSON.serialize(new List<Registration_SCH__c>{ reg }));
            Test.stopTest();
        }
        Assert.isNotNull([SELECT Contact__c FROM Registration_SCH__c WHERE Id = :reg.Id WITH USER_MODE].Contact__c, 'The contact should be linked');
    }

    @IsTest
    static void shouldCreateAndCancelRegistration() {
        Event__c evt = getEvent();
        Id regId;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            regId = EventBooking_Sch.createReg('Ivy', 'Stone', 'ivy@example.com', '5550100', evt.Event_Location__c, evt.Id).Id;
            // The screen cancels with Lightning Data Service, which saves with the access of the user
            update as user new Registration_SCH__c(Id = regId, Status__c = 'Cancelled');
            Test.stopTest();
            Assert.areEqual(regId, EventBooking_Sch.getRegDetails(regId).Id, 'Staff should be able to open the registration');
        }
        Assert.areEqual('Cancelled', [SELECT Status__c FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE].Status__c, 'The registration should be cancelled');
    }

    @IsTest
    static void shouldRefuseCancellationWithoutPermission() {
        Id regId = getRegistrationId();
        Boolean refused = false;
        System.runAs(getUser(OWNER_ALIAS)) {
            Test.startTest();
            try {
                update as user new Registration_SCH__c(Id = regId, Status__c = 'Cancelled');
            } catch (Exception e) {
                refused = true;
            }
            Test.stopTest();
        }
        Assert.isTrue(refused, 'A user without access to registrations should be refused');
        Assert.areEqual('Booked', [SELECT Status__c FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE].Status__c, 'The registration should be unchanged');
    }

    @IsTest
    static void shouldSearchContactsAndUpdateEvent() {
        Event__c evt = getEvent();
        Id contactId = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1].Id;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            List<EventBooking_Sch.RecordWrp> found = EventBooking_Sch.getSearchRecords('Contact');
            List<EventBooking_Sch.RecordWrp> family = EventBooking_Sch.getParentAndChildContacts(contactId);
            Map<String, String> saved = EventBooking_Sch.updateFilledEvent(
                JSON.serialize(new Event__c(Id = evt.Id, Description__c = 'Changed by staff'))
            );
            Test.stopTest();
            Assert.areEqual(1, found.size(), 'The contact should be found');
            Assert.areEqual('Parent Contact', family[0].Family, 'The family should be listed');
            Assert.areEqual('success', saved.get('type'), 'The event should be saved');
        }
    }

    // ---- Self check-in ----

    @IsTest
    static void shouldCheckAttendeesInAndOut() {
        Event__c evt = getEvent();
        evt.Start_Date__c = System.now().addDays(-1);
        evt.Check_In_Start_Time__c = null;
        update evt;
        Contact person = [SELECT Id, MobilePhone, Email FROM Contact WITH USER_MODE LIMIT 1];
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            List<Id> byPhone = SelfCheckInAndCheckOut.checkRegMobile(person.MobilePhone);
            SelfCheckInAndCheckOut byEmail = SelfCheckInAndCheckOut.checkRegEmail(person.Email, JSON.serialize(byPhone));
            Assert.isNotNull(SelfCheckInAndCheckOut.fetchActiveEvents('Test'), 'The active events should load');
            SelfCheckInAndCheckOut opened = SelfCheckInAndCheckOut.fetchEventandRegs(evt.Id);
            List<SelfCheckInAndCheckOut.RegWrap> searched = SelfCheckInAndCheckOut.fetchSearchRegs('Test', evt.Id);
            String selected = JSON.serialize(new List<SelfCheckInAndCheckOut.RegWrap>{
                new SelfCheckInAndCheckOut.RegWrap(
                    [SELECT Id, Event__c FROM Registration_SCH__c WITH USER_MODE LIMIT 1]
                )
            });
            SelfCheckInAndCheckOut.saveCheckInRegs(selected);
            SelfCheckInAndCheckOut.saveCheckOutRegs(selected);
            Test.stopTest();
            Assert.areEqual(person.Id, byEmail.parentCon.Id, 'The contact should be recognised');
            Assert.areEqual(1, opened.evtZones.size(), 'The zone should be loaded');
            Assert.areEqual(1, opened.Regs.size(), 'The registration should be listed');
            Assert.areEqual(1, searched.size(), 'The registration should be found');
        }
        Assert.areEqual('Checked Out', [SELECT Status__c FROM Registration_SCH__c WITH USER_MODE LIMIT 1].Status__c, 'The attendee should be checked out');
    }

    @IsTest
    static void shouldManageRegistration() {
        Id regId = getRegistrationId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            Registration_SCH__c reg = SelfCheckInAndCheckOut.getRegistration(regId);
            update as user new Registration_SCH__c(
                Id = regId, Customer_Name__c = 'Renamed', Customer_Lastname__c = reg.Customer_Lastname__c,
                Customer_Email__c = reg.Customer_Email__c, Customer_Contact__c = reg.Customer_Contact__c, Purpose__c = 'Visit'
            );
            List<Registration_SCH__c> siblings = SelfCheckInAndCheckOut.getSiblingRegistrations(regId, regId);
            SelfCheckInAndCheckOut.cancelRegistrations(new List<Id>{ regId }, 'Weather (I cannot attend due to bad weather)');
            Test.stopTest();
            Assert.areEqual(regId, reg.Id, 'The registration should be loaded');
            Assert.areEqual(0, siblings.size(), 'There are no other registrations');
        }
        Registration_SCH__c saved = [SELECT Status__c, Customer_Name__c, Cancellation_Reasons__c FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE];
        Assert.areEqual('Cancelled', saved.Status__c, 'The registration should be cancelled');
        Assert.areEqual('Renamed', saved.Customer_Name__c, 'The change should be saved');
        Assert.isNotNull(saved.Cancellation_Reasons__c, 'The reason should be stored');
    }

    @IsTest
    static void shouldIssueAndReadCheckinToken() {
        Event__c evt = getEvent();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            String token = ClientRegistration.generateCheckinToken(evt.Id);
            Map<String, Object> result = RegistrationDashboardController.processCheckin(token, 'test@test.com');
            Test.stopTest();
            Assert.areEqual(true, result.get('success'), 'Staff should be able to issue a working code: ' + result.get('message'));
        }
    }

    @IsTest
    static void shouldAskForAdministratorWhenCodesAreNotSetUp() {
        Event__c evt = getEvent();
        delete CredentialsSCH__c.getInstance('SchedulerCheckinSigningKey');
        String message;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            try {
                ClientRegistration.generateCheckinToken(evt.Id);
            } catch (AuraHandledException e) {
                message = e.getMessage();
            }
            Test.stopTest();
        }
        Assert.isTrue(message != null && message.contains('administrator'), 'Staff should be told what to do: ' + message);
        Assert.isNull(CredentialsSCH__c.getInstance('SchedulerCheckinSigningKey'), 'Staff must not write protected settings');
    }

    @IsTest
    static void shouldReturnCheckinPageAddress() {
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            String address = ClientRegistration.getCheckinPageUrl();
            Test.stopTest();
            Assert.isTrue(address.startsWith('https://') && address.endsWith('/lightning/n/SelfCheckIn'), 'The address should open the page: ' + address);
        }
    }

    // ---- Payments ----

    private class ApprovedStripeMock implements HttpCalloutMock {
        /**
         * @description Approves the payment.
         * @param req HTTP request.
         * @return Approved payment.
         */
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"id":"pi_1","status":"succeeded"}');
            return res;
        }
    }

    @IsTest
    static void shouldTakePayment() {
        CredentialsSCH__c gateway = newGateway();
        insert gateway;
        Id regId = getRegistrationId();
        String result;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.setMock(HttpCalloutMock.class, new ApprovedStripeMock());
            Test.startTest();
            RegistrationPaymentController.CardDetails options = RegistrationPaymentController.fetchInitialCardDetails();
            RegistrationPaymentController.GatewayConfigWrapper config = RegistrationPaymentController.getGatewayConfiguration(gateway.Id, null);
            RegistrationPaymentController.RegistrationPaymentWrapper opened = RegistrationPaymentController.getRegistrationForPayment(regId);
            result = RegistrationPaymentController.createCardPayment(JSON.serialize(newPayment(regId, gateway.Id)));
            Test.stopTest();
            Assert.areEqual(1, options.paymentGateways.size(), 'The gateway should be offered');
            Assert.areEqual('Stripe Live', config.gatewayName, 'The gateway settings should load');
            Assert.areEqual('Test Event', opened.registration.Event__r.Name, 'The event should be loaded');
        }
        Assert.areEqual('Payment Created Successfully', result, 'Staff should be able to take a payment');
        Payment_SCH__c saved = [SELECT Amount__c, Status__c, Transaction_ID__c FROM Payment_SCH__c WHERE Registration__c = :regId WITH USER_MODE];
        Assert.areEqual(25, saved.Amount__c, 'The amount should be stored');
        Assert.areEqual('Paid', saved.Status__c, 'The payment should be marked as paid');
        Assert.areEqual('pi_1', saved.Transaction_ID__c, 'The transaction should be stored');
    }

    @IsTest
    static void shouldRefusePaymentBeforeCharging() {
        CredentialsSCH__c gateway = newGateway();
        insert gateway;
        Id regId = getRegistrationId();
        String result;
        Integer callouts;
        System.runAs(getUser(OWNER_ALIAS)) {
            Test.setMock(HttpCalloutMock.class, new ApprovedStripeMock());
            Test.startTest();
            result = RegistrationPaymentController.createCardPayment(JSON.serialize(newPayment(regId, gateway.Id)));
            callouts = Limits.getCallouts();
            Test.stopTest();
        }
        Assert.isTrue(result.contains('not charged'), 'A user who cannot record payments should be refused: ' + result);
        Assert.areEqual(0, callouts, 'The gateway must not be contacted');
        Assert.areEqual(0, [SELECT COUNT() FROM Payment_SCH__c WITH USER_MODE], 'No payment should be stored');
    }

    private static CredentialsSCH__c newGateway() {
        return new CredentialsSCH__c(
            Name = 'Stripe Live', Active__c = true, Type__c = 'Payment', Priority__c = 1,
            Encrypted_Key__c = 'test-key', URL__c = 'https://api.stripe.com'
        );
    }

    private static RegistrationPaymentController.PaymentRequest newPayment(Id regId, Id gatewayId) {
        RegistrationPaymentController.PaymentRequest request = new RegistrationPaymentController.PaymentRequest();
        request.registrationId = regId;
        request.selectedGateway = gatewayId;
        request.cardHolderName = 'Ivy Stone';
        request.paymentToken = 'pm_1';
        request.amount = 25;
        request.curr = 'USD';
        request.email = 'ivy@example.com';
        return request;
    }

    // ---- Event builder ----

    @IsTest
    static void shouldMaintainEventRecords() {
        Event__c evt = getEvent();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            // The event builder saves these records with Lightning Data Service, with the access of the user
            Expert_Location__c location = new Expert_Location__c(
                Name = 'Waterfront Hall', Active__c = true, Address__c = '1 Pier Road', City__c = 'Seattle',
                Province_State__c = 'WA', Country__c = 'USA', Zip_Code__c = '98101'
            );
            insert as user location;
            Event_Zone__c zone = new Event_Zone__c(
                Name = 'Zone A', Event__c = evt.Id, Status__c = 'Active', Maximum_Registrations__c = 10, Minimum_Registrations__c = 1,
                Start_Date__c = evt.Start_Date__c, End_Date__c = evt.Start_Date__c.addHours(2),
                Registration_Start_Date__c = System.now(), Registration_End_Date__c = evt.Start_Date__c,
                Event_Zone_Location__c = location.Id, Description__c = 'Main room', Has_Seating__c = false
            );
            insert as user zone;
            update as user new Event_Zone__c(Id = zone.Id, Has_Seating__c = true);
            Speaker__c speaker = new Speaker__c(
                Name = 'Ivy Stone', Event__c = evt.Id, Event_Zone__c = zone.Id, Email__c = 'ivy@example.com', Phone__c = '5550100',
                Contact__c = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1].Id, Active__c = true, Description__c = 'Guest speaker'
            );
            insert as user speaker;
            Agenda__c agenda = new Agenda__c(
                Name = 'Opening', Event__c = evt.Id, Speaker__c = speaker.Id, Event_Zone__c = zone.Id, Event_Date__c = System.today(),
                Start_Time__c = Time.newInstance(9, 0, 0, 0), End_Time__c = Time.newInstance(10, 0, 0, 0), Description__c = 'Welcome'
            );
            insert as user agenda;
            Event_FAQ__c question = new Event_FAQ__c(
                Name = 'Food', Event__c = evt.Id, Category__c = 'General', Sort_Order__c = 2, Is_Active__c = true,
                Question__c = 'Is there food?', Answer__c = 'Yes'
            );
            insert as user question;
            Session_Exception__c moved = new Session_Exception__c(
                Name = 'Moved', Event__c = evt.Id, Original_Date__c = System.today(), New_Date__c = System.today().addDays(1),
                Exception_Type__c = 'Rescheduled'
            );
            insert as user moved;
            Event_Zone__c listed = EventBuilder.getZone(zone.Id);
            delete as user new List<SObject>{ moved, question, agenda, speaker };
            delete as user zone;
            Test.stopTest();
            Assert.areEqual('Waterfront Hall', listed.Event_Zone_Location__r.Name, 'The location of the zone should be loaded');
            Assert.areEqual(10, listed.Available_Registrations__c, 'All places of a new zone are free');
            Assert.isTrue(listed.Has_Seating__c, 'The seating mark should be saved');
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Event_Zone__c WHERE Name = 'Zone A' WITH USER_MODE], 'The zone should be deleted');
        Assert.areEqual(0, [SELECT COUNT() FROM Speaker__c WHERE Name = 'Ivy Stone' WITH USER_MODE], 'The speaker should be deleted');
    }

    // ---- Client registration ----

    @IsTest
    static void shouldLoadContactAndReasons() {
        Id contactId = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1].Id;
        Id recordTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            ClientRegistration.Container result = ClientRegistration.getContactDetailsEO(contactId);
            List<ClientRegistration.SelectOptions> reasons = ClientRegistration.getCancellationReasons(recordTypeId);
            Test.stopTest();
            Assert.areEqual(contactId, result.ParentClient.Contact.Id, 'The contact should be loaded');
            Assert.areEqual(11, reasons.size(), 'Every cancellation reason and the empty choice should be offered');
        }
        Assert.areEqual(1, [SELECT COUNT() FROM Registration_SCH__c WITH USER_MODE], 'Loading the reasons should not leave records behind');
    }

    // ---- Queue expert ----

    @IsTest
    static void shouldSaveAndDeleteNotesAndFiles() {
        Id regId = getRegistrationId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            // The screen saves notes and deletes notes and files with Lightning Data Service, with the access of the user
            insert as user new Note(Title = 'First', Body = 'Text', IsPrivate = false, ParentId = regId);
            List<Note> notes = Queue_Expert_Sch.getNotesByParent(regId);
            QueueExpertUploadFileRequest request = new QueueExpertUploadFileRequest();
            request.parent = regId;
            request.fileName = 'plan.txt';
            request.base64Data = EncodingUtil.base64Encode(Blob.valueOf('plan'));
            request.contentType = 'text/plain';
            List<Attachment> files = Queue_Expert_Sch.uploadFile(request);
            Assert.areEqual('First', notes[0].Title, 'The note should be listed');
            Assert.areEqual(1, files.size(), 'The file should be saved');
            delete as user notes;
            delete as user files;
            Test.stopTest();
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Note WHERE ParentId = :regId WITH USER_MODE], 'The note should be deleted');
        Assert.areEqual(0, [SELECT COUNT() FROM Attachment WHERE ParentId = :regId WITH USER_MODE], 'The file should be deleted');
    }

    @IsTest
    static void shouldStoreExceededWaitWhenServingStarts() {
        Id regId = getRegistrationId();
        Product2 service = new Product2(Name = 'Consultation', IsActive = true, SCH_Wait_Threshold__c = 15);
        insert service;
        Registration_SCH__c late = new Registration_SCH__c(Id = regId, Product2__c = service.Id, Checked_in_Date_Time__c = System.now().addMinutes(-30));
        update late;
        Registration_SCH__c original = [SELECT Id, Event__c FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE];
        Registration_SCH__c punctual = original.clone(false, true);
        punctual.Product2__c = service.Id;
        punctual.Customer_Email__c = 'early@example.com';
        punctual.Checked_in_Date_Time__c = System.now().addMinutes(-5);
        punctual.Status__c = 'Booked';
        insert punctual;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            Queue_Expert_Sch.popUpRecordsOfId(regId, null, '0h 30m 0s');
            Queue_Expert_Sch.setStatus(punctual.Id, null, 'Cancelled', '');
            Test.stopTest();
        }
        Assert.isTrue([SELECT Wait_Time_Exceeded__c FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE].Wait_Time_Exceeded__c, 'A wait over the limit should be stored');
        Assert.isFalse([SELECT Wait_Time_Exceeded__c FROM Registration_SCH__c WHERE Id = :punctual.Id WITH USER_MODE].Wait_Time_Exceeded__c, 'A short wait should not be marked');
    }

    @IsTest
    static void shouldCancelFromQueue() {
        Id regId = getRegistrationId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_Support.updateCancelReg(regId, 'Weather (I cannot attend due to bad weather)');
            Test.stopTest();
            Assert.isTrue(String.isBlank(result.errMsg), 'The cancellation should be saved: ' + result.errMsg);
        }
        Assert.areEqual('Cancelled', [SELECT Status__c FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE].Status__c, 'The registration should be cancelled');
    }

    // ---- Calendar sync ----

    @IsTest
    static void shouldCreateAndUpdateCalendarOfAnotherUser() {
        User owner = getUser(OWNER_ALIAS);
        Event__c evt = getEvent();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            update new Event__c(Id = evt.Id, User__c = owner.Id, Create_Calendar_Events__c = true);
            update new Event__c(Id = evt.Id, Name = 'Renamed Event');
            Test.stopTest();
        }
        List<Event> entries = [SELECT Subject, OwnerId FROM Event WHERE WhatId = :evt.Id WITH USER_MODE];
        Assert.areEqual(2, entries.size(), 'Each scheduled day should have one entry');
        Assert.areEqual('Renamed Event', entries[0].Subject, 'Existing entries should follow the event');
        Assert.areEqual(owner.Id, entries[0].OwnerId, 'The entries belong to the event user');
    }

    @IsTest
    static void shouldClearCalendarOfAnotherUser() {
        User owner = getUser(OWNER_ALIAS);
        Event__c evt = getEvent();
        update new Event__c(Id = evt.Id, User__c = owner.Id, Create_Calendar_Events__c = true);
        Integer before = [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id WITH USER_MODE];
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            update new Event__c(Id = evt.Id, Create_Calendar_Events__c = false);
            Test.stopTest();
        }
        Assert.areEqual(2, before, 'The calendar should be filled first');
        Assert.areEqual(0, [SELECT COUNT() FROM Event WHERE WhatId = :evt.Id WITH USER_MODE], 'Switching the sync off should clear the calendar');
    }

    private static Event__c getEvent() {
        return [SELECT Id, Event_Location__c, Start_Date__c FROM Event__c WITH USER_MODE LIMIT 1];
    }

    private static Id getZoneId() {
        return [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1].Id;
    }

    private static Id getRegistrationId() {
        return [SELECT Id FROM Registration_SCH__c WITH USER_MODE LIMIT 1].Id;
    }

    private static User getUser(String userAlias) {
        return [SELECT Id FROM User WHERE Alias = :userAlias AND IsActive = TRUE WITH USER_MODE LIMIT 1];
    }

    private static Registration_SCH__c newRegistration(Event__c evt, Id zoneId, String firstName) {
        return new Registration_SCH__c(
            Event__c = evt.Id,
            Event_Zone__c = zoneId,
            Expert_Location__c = evt.Event_Location__c,
            Customer_Name__c = firstName,
            Customer_Lastname__c = 'Guest',
            Customer_Email__c = firstName.toLowerCase() + '@example.com',
            Customer_Contact__c = '5550199',
            Status__c = 'Booked',
            Registration_Type__c = 'Online',
            Registration_Time__c = System.now().addDays(1),
            End_Time__c = System.now().addDays(1).addHours(1)
        );
    }

    private static User newUser(String userAlias, Id profileId) {
        return new User(
            Alias = userAlias,
            LastName = userAlias,
            Email = userAlias + '@example.com',
            Username = userAlias + UserInfo.getOrganizationId() + '@example.com.scheduler',
            ProfileId = profileId,
            TimeZoneSidKey = 'GMT',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
    }
}

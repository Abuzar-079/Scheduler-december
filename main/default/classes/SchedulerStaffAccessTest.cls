/**
 * @description Runs the booking, check-in, queue and calendar flows as a staff member who holds only the
 *              Axolt Scheduler permission set, so that access enforcement never blocks the people who use the app.
 *              Flows that look up clients added by colleagues also use the All Clients permission set.
 */
@IsTest
private class SchedulerStaffAccessTest {
    private static final String STAFF_ALIAS = SchedulerStaffTestData.STAFF_ALIAS;
    private static final String OWNER_ALIAS = SchedulerStaffTestData.OWNER_ALIAS;

    @TestSetup
    static void setupData() {
        SchedulerStaffTestData.create();
    }

    // ---- Event booking ----

    @IsTest
    static void shouldListBookableEvents() {
        Event__c evt = getEvent();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.EventsWrapper result = EventBooking_Sch.fetchEventList('Test', evt.Event_Location__c, 'Event');
            Test.stopTest();
            Assert.areEqual(1, result.evtList.size(), 'Staff should see the active event');
            Assert.areEqual('Test Location', result.evtList[0].evt.Event_Location__r.Name, 'The location should be loaded');
        }
    }

    @IsTest
    static void shouldLoadEventDetail() {
        Event__c evt = getEvent();
        Id zoneId = getZoneId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventDetailService.EventDetails withZone = EventBooking_Sch.getEventDetail(evt.Id, zoneId, evt.Event_Location__c);
            EventDetailService.EventDetails withoutZone = EventBooking_Sch.getEventDetail(evt.Id, null, null);
            Test.stopTest();
            Assert.areEqual(1, withoutZone.speakerList.size(), 'The event detail should load without a zone');
            Assert.areEqual(1, withZone.agendaList.size(), 'The agenda should be loaded');
            Assert.areEqual(1, withZone.sponsorshipList.size(), 'The sponsor should be loaded');
            Assert.areEqual(1, withZone.speakerList.size(), 'The speaker should be loaded');
            Assert.areEqual(1, withZone.faqList.size(), 'The question should be loaded');
            Assert.areEqual('Test Location', withZone.location.Name, 'The location should be loaded');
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
            Assert.areEqual(evt.Id, result.event.Id, 'The event should be loaded');
            Assert.areEqual(regId, result.registration.Id, 'The registration should be loaded');
            Assert.isFalse(result.dateColumnList.isEmpty(), 'The zone days should be offered: ' + result.errMsg);
            Assert.areEqual(1, result.dateColumnList[0].bookedQuantity, 'The existing booking should be counted');
        }
    }

    @IsTest
    static void shouldReportTakenSeats() {
        Event__c evt = getEvent();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            EventBooking_Sch.SeatingDetails seating = EventBooking_Sch.getEventSeatingDetails(evt.Id, null);
            Test.stopTest();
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
        SchedulerStaffTestData.showAllClients();
        Event__c evt = getEvent();
        Registration_SCH__c known = newRegistration(evt, getZoneId(), 'Test');
        known.Customer_Email__c = 'test@test.com';
        known.Customer_Lastname__c = 'Contact';
        known.Customer_Contact__c = '1234567890';
        EventBooking_Sch.BookingGroup bookingGroup = new EventBooking_Sch.BookingGroup();
        bookingGroup.parent = known;
        String message;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            try {
                EventBooking_Sch.createEventBookings(JSON.serialize(new List<EventBooking_Sch.BookingGroup>{ bookingGroup }));
            } catch (AuraHandledException e) {
                message = e.getMessage();
            }
            Test.stopTest();
        }
        Assert.isTrue(message.contains('is already registered for'), 'The same attendee cannot book the event twice: ' + message);
        Assert.areEqual(1, [SELECT COUNT() FROM Contact WHERE Email = 'test@test.com' WITH USER_MODE], 'The known contact should be reused');
    }

    @IsTest
    static void shouldCreateAndCancelRegistration() {
        Event__c evt = getEvent();
        Id regId;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            Registration_SCH__c reg = newRegistration(evt, getZoneId(), 'Ivy');
            insert as user reg;
            regId = reg.Id;
            // The screen cancels with Lightning Data Service, which saves with the access of the user
            update as user new Registration_SCH__c(Id = regId, Status__c = 'Cancelled');
            Test.stopTest();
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
    static void shouldSearchContacts() {
        SchedulerStaffTestData.showAllClients();
        Id contactId = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1].Id;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            List<EventBooking_Sch.RecordWrp> found = EventBooking_Sch.getSearchRecords('Contact');
            List<EventBooking_Sch.RecordWrp> family = EventBooking_Sch.getParentAndChildContacts(contactId);
            Test.stopTest();
            Assert.areEqual(1, found.size(), 'The contact should be found');
            Assert.areEqual('Parent Contact', family[0].family, 'The family should be listed');
        }
    }

    // ---- Self check-in ----

    @IsTest
    static void shouldCheckAttendeesInAndOut() {
        Event__c evt = getEvent();
        evt.Start_Date__c = System.now().addDays(-1);
        evt.Check_In_Start_Time__c = null;
        update evt;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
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
            Assert.areEqual(1, opened.evtZones.size(), 'The zone should be loaded');
            Assert.areEqual(1, opened.regs.size(), 'The registration should be listed');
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
            Assert.isTrue(
                address.startsWith('https://') && address.endsWith('/lightning/n/' + GatewayKeyStore.getFullName('SelfCheckIn')),
                'The address should open the tab of this org: ' + address
            );
        }
    }

    @IsTest
    static void shouldReturnCheckinPageOfSite() {
        insert new List<SystemCode__c>{
            new SystemCode__c(Name = 'Insecure', Check_In_Page_URL__c = 'http://example.com/check-in'),
            new SystemCode__c(Name = 'Scheduler', Check_In_Page_URL__c = 'https://example.com/check-in')
        };
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            String address = ClientRegistration.getCheckinPageUrl();
            Test.stopTest();
            Assert.areEqual('https://example.com/check-in', address, 'The secure page of the administrator should be used');
        }
    }

    // ---- Payments ----

    private class ApprovedPaymentMock implements HttpCalloutMock {
        /**
         * @description Approves the payment.
         * @param req HTTP request.
         * @return Approved payment.
         */
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"messages":{"resultCode":"Ok"},"transactionResponse":{"transId":"AN1","responseCode":"1"}}');
            return res;
        }
    }

    @IsTest
    static void shouldTakePayment() {
        CredentialsSCH__c gateway = newGateway();
        insert gateway;
        update new Event__c(Id = getEvent().Id, Entry_Fee__c = 25);
        Id regId = getRegistrationId();
        String result;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.setMock(HttpCalloutMock.class, new ApprovedPaymentMock());
            Test.startTest();
            RegistrationPaymentController.CardDetails options = RegistrationPaymentController.fetchInitialCardDetails();
            RegistrationPaymentController.RegistrationPaymentWrapper opened = RegistrationPaymentController.getRegistrationForPayment(regId);
            result = RegistrationPaymentController.createCardPayment(JSON.serialize(newPayment(regId, gateway.Id)));
            Test.stopTest();
            Assert.areEqual(1, options.paymentGateways.size(), 'The gateway should be offered');
            Assert.areEqual(25, opened.amountDue, 'The entry fee should be due');
            Assert.areEqual('Test Event', opened.registration.Event__r.Name, 'The event should be loaded');
        }
        Assert.areEqual('Payment Created Successfully', result, 'Staff should be able to take a payment');
        Payment_SCH__c saved = [SELECT Amount__c, Status__c, Transaction_ID__c FROM Payment_SCH__c WHERE Registration__c = :regId WITH USER_MODE];
        Assert.areEqual(25, saved.Amount__c, 'The amount should be stored');
        Assert.areEqual('Paid', saved.Status__c, 'The payment should be marked as paid');
        Assert.areEqual('AN1', saved.Transaction_ID__c, 'The transaction should be stored');
    }

    @IsTest
    static void shouldRefusePaymentBeforeCharging() {
        CredentialsSCH__c gateway = newGateway();
        insert gateway;
        Id regId = getRegistrationId();
        String result;
        Integer callouts;
        System.runAs(getUser(OWNER_ALIAS)) {
            Test.setMock(HttpCalloutMock.class, new ApprovedPaymentMock());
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
            Name = 'Authorize.Net', Active__c = true, Type__c = 'Payment', Priority__c = 1, Username_Login__c = 'login',
            Password_Transkey__c = 'key', URL__c = 'https://apitest.authorize.net/xml/v1/request.api'
        );
    }

    private static RegistrationPaymentController.PaymentRequest newPayment(Id regId, Id gatewayId) {
        RegistrationPaymentController.PaymentRequest request = new RegistrationPaymentController.PaymentRequest();
        request.registrationId = regId;
        request.selectedGateway = gatewayId;
        request.cardHolderName = 'Ivy Stone';
        request.cardNumber = '4111111111111111';
        request.expiryMonth = '12';
        request.expiryYear = String.valueOf(System.today().year() + 1);
        request.amount = 25;
        request.curr = 'USD';
        request.email = 'ivy@example.com';
        return request;
    }

    // ---- Event builder ----

    @IsTest
    static void shouldMaintainEventRecords() {
        SchedulerStaffTestData.showAllClients();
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

    @IsTest
    static void shouldDeleteProgrammeOfColleague() {
        Event__c evt = getEvent();
        insert new Session_Exception__c(Name = 'Moved', Event__c = evt.Id, Original_Date__c = System.today());
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            // The event builder deletes these records with Lightning Data Service, with the access of the user
            delete as user [SELECT Id FROM Session_Exception__c WITH USER_MODE];
            delete as user [SELECT Id FROM Event_FAQ__c WITH USER_MODE];
            delete as user [SELECT Id FROM Agenda__c WITH USER_MODE];
            delete as user [SELECT Id FROM Speaker__c WITH USER_MODE];
            delete as user [SELECT Id FROM Event_Zone__c WITH USER_MODE];
            Test.stopTest();
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Speaker__c WITH USER_MODE], 'Staff should be able to delete what a colleague added');
        Assert.areEqual(0, [SELECT COUNT() FROM Event_Zone__c WITH USER_MODE], 'The zone should be deleted');
    }

    @IsTest
    static void shouldNotGiveStaffMoreThanTheyNeed() {
        Map<String, ObjectPermissions> granted = new Map<String, ObjectPermissions>();
        User currentUser = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE];
        System.runAs(currentUser) {
            Test.startTest();
            for (ObjectPermissions permission : [
                SELECT SobjectType, PermissionsCreate, PermissionsModifyAllRecords, PermissionsViewAllRecords
                FROM ObjectPermissions
                WHERE Parent.Name = 'Axolt_Scheduler_PS' AND SobjectType IN ('Account', 'Contact', 'UserExternalCredential')
            ]) {
                granted.put(permission.SobjectType, permission);
            }
            Test.stopTest();
        }
        ObjectPermissions keys = granted.get('UserExternalCredential');
        Assert.isTrue(keys.PermissionsModifyAllRecords, 'Salesforce renews the access token of a gateway for the person who takes the payment');
        Assert.isFalse(keys.PermissionsCreate, 'Only administrators may enter keys');
        Assert.isFalse(granted.get('Account').PermissionsViewAllRecords, 'The sharing of accounts should be respected');
        Assert.isFalse(granted.get('Contact').PermissionsViewAllRecords, 'The sharing of contacts should be respected');
    }

    // ---- Client registration ----

    @IsTest
    static void shouldLoadContact() {
        SchedulerStaffTestData.showAllClients();
        Id contactId = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1].Id;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            ClientFormData.Container result = ClientRegistration.getContactDetailsEO(contactId);
            Test.stopTest();
            Assert.areEqual(contactId, result.parentClient.contact.Id, 'The contact should be loaded');
        }
    }

    @IsTest
    static void shouldSaveClientWithFamily() {
        ClientFormData.Client parent = new ClientFormData.Client();
        parent.contact = new Contact(FirstName = 'Staff', LastName = 'Client', Email = 'staff.client@test.com', MobilePhone = '5550199');
        parent.day = '3';
        parent.month = '5';
        parent.year = '1980';
        ClientFormData.Client child = new ClientFormData.Client();
        child.contact = new Contact(FirstName = 'Staff', LastName = 'Child', Email = 'staff.child@test.com');
        ClientFormData.SaveRequest request = new ClientFormData.SaveRequest();
        request.parentClient = JSON.serialize(parent);
        request.childClients = new List<String>{ JSON.serialize(child) };
        request.consentGiven = true;
        request.consentMessage = 'Consent';
        ClientFormData.Container result;
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            result = ClientRegistration.saveContactsEO(request);
            Test.stopTest();
        }
        Assert.areEqual('', result.errMsg, 'A staff member should be able to save the form');
        Contact saved = [SELECT Birthdate, Account.Phone FROM Contact WHERE Id = :result.parentClient.contact.Id WITH USER_MODE];
        Assert.areEqual(Date.newInstance(1980, 5, 3), saved.Birthdate, 'The birth date should be saved');
        Assert.areEqual('5550199', saved.Account.Phone, 'The account should take the mobile phone');
        Contact savedChild = [SELECT ReportsToId FROM Contact WHERE Id = :result.childClients[0].contact.Id WITH USER_MODE];
        Assert.areEqual(saved.Id, savedChild.ReportsToId, 'The family member should report to the client');
    }

    // ---- Queue expert ----

    @IsTest
    static void shouldSaveAndDeleteNotesAndFiles() {
        Id regId = getRegistrationId();
        System.runAs(getUser(STAFF_ALIAS)) {
            Test.startTest();
            // The screen saves and deletes notes and files with Lightning Data Service, with the access of the user
            insert as user new Note(Title = 'First', Body = 'Text', IsPrivate = false, ParentId = regId);
            insert as user new Attachment(Name = 'plan.txt', ContentType = 'text/plain', Body = Blob.valueOf('plan'), ParentId = regId);
            QueueExpertWrapper details = Queue_Expert_Sch.getRegDetails(regId);
            List<Note> notes = details.notes;
            List<Attachment> files = details.attachments;
            Assert.areEqual('First', notes[0].Title, 'The note should be listed');
            Assert.areEqual('plan.txt', files[0].Name, 'The file should be listed');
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
            Queue_Expert_Sch.popUpRecordsOfId(regId, '0h 30m 0s');
            Queue_Expert_Sch.setStatus(punctual.Id, 'Cancelled', '');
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
}

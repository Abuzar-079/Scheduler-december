@IsTest
public class Queue_Expert_SchTestClass {

    @TestSetup
    static void makeData() {
        Queue_SchTestDataFactory.createQueueData();
    }

    private static User getRunAsUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE];
    }

    private static Id getRegistrationId(String email) {
        return [SELECT Id FROM Registration_SCH__c WHERE Customer_Email__c = :email WITH USER_MODE LIMIT 1].Id;
    }

    private static Registration_SCH__c getRegistration(Id registrationId) {
        return [
            SELECT Status__c, Booked_Current_Status__c, waiting_Time__c, Serve_Start_Time__c, Serve_Finished_Time__c,
                   Cancellation_Reason__c, Customer_Name__c, Customer_Status__c, Meeting_Status__c, Contact__c
            FROM Registration_SCH__c
            WHERE Id = :registrationId
            WITH USER_MODE
        ];
    }

    /**
     * Gives every registration to the current user. Checked-in registrations start at noon GMT today, so that
     * Appointment_DateDt__c (the GMT date of the start time) is today in every time zone.
     */
    private static void assignQueueToCurrentUser() {
        List<Registration_SCH__c> registrations = [SELECT Id, Check_In__c, Registration_Time__c FROM Registration_SCH__c WITH USER_MODE LIMIT 100];
        for (Registration_SCH__c registration : registrations) {
            registration.User__c = UserInfo.getUserId();
            registration.Registration_Time__c = registration.Check_In__c
                ? DateTime.newInstanceGmt(Date.today(), Time.newInstance(12, 0, 0, 0))
                : registration.Registration_Time__c;
        }
        update as user registrations;
    }

    private static QueueExpertLocationLoadRequest newFilter(String category) {
        QueueExpertLocationLoadRequest request = new QueueExpertLocationLoadRequest();
        request.locationId = QueueSchInsertRecordsTestSupport.getLocationId();
        request.serviceId = QueueSchInsertRecordsTestSupport.getServiceId();
        request.category = category;
        return request;
    }

    private static String getDetailsError(String registrationId) {
        try {
            Queue_Expert_Sch.getRegDetails(registrationId);
            return null;
        } catch (AuraHandledException e) {
            return e.getMessage();
        }
    }

    private static String getSaveError(String registrationId, String formValues) {
        try {
            Queue_Expert_Sch.updateRecordValues(registrationId, formValues);
            return null;
        } catch (AuraHandledException e) {
            return e.getMessage();
        }
    }

    @IsTest
    static void shouldOpenOnCheckedInAppointments() {
        System.runAs(getRunAsUser()) {
            assignQueueToCurrentUser();
            Test.startTest();
            QueueExpertWrapper result = Queue_Expert_Sch.initSetUp();
            Test.stopTest();
            // Inside the package the field set key carries the namespace, so this lookup finds nothing, as in QueueExpertSchSupport.
            Schema.FieldSet appointmentFieldSet = Registration_SCH__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).fieldSets.getMap().get('WB_Appointment_Details');
            Integer appointmentFieldCount = appointmentFieldSet == null ? 0 : appointmentFieldSet.getFields().size();
            Assert.isNull(result.errmsg, 'The screen should load');
            Assert.areEqual(QueueExpertSchSupport.CHECK_IN_APPOINTMENTS, result.appointmentFiler, 'Checked-in customers should be shown first');
            Assert.areEqual(2, result.records.size(), 'Jane and Charlie are checked in');
            Assert.areEqual(2, result.mapOfRecords.size(), 'The queue should be keyed by position');
            Assert.isTrue(result.inProgress, 'Charlie is being served');
            Assert.areEqual(getRegistrationId('charlie.brown@test.com'), result.objectValues[0].Id, 'The customer being served should be shown');
            Assert.areEqual(1, result.userName.size(), 'The owner of the registration should be loaded');
            Assert.areEqual(5, result.allCategory.size(), 'Every category should be offered');
            Assert.areEqual(UserInfo.getName(), result.selectedUserName, 'The current user should be named');
            Assert.areEqual(appointmentFieldCount, result.appointmentFields.size(), 'The appointment field set should be returned');
        }
    }

    @IsTest
    static void shouldOpenOnTodaysAppointmentsWithoutCheckIns() {
        System.runAs(getRunAsUser()) {
            Test.startTest();
            QueueExpertWrapper result = Queue_Expert_Sch.initSetUp();
            Test.stopTest();
            Assert.isNull(result.errmsg, 'The screen should load');
            Assert.areEqual(QueueExpertSchSupport.TODAYS_APPOINTMENTS, result.appointmentFiler, 'Without check-ins today should be shown');
            Assert.isTrue(result.records.isEmpty(), 'No registration belongs to the current user');
            Assert.isFalse(result.inProgress, 'Nobody is being served');
        }
    }

    @IsTest
    static void shouldFilterQueue() {
        System.runAs(getRunAsUser()) {
            assignQueueToCurrentUser();
            update as user new Registration_SCH__c(Id = getRegistrationId('alice.williams@test.com'), Status__c = 'Completed');
            QueueExpertLocationLoadRequest otherStaff = newFilter(null);
            otherStaff.resourceId = [SELECT Id FROM User WHERE Id != :UserInfo.getUserId() WITH USER_MODE LIMIT 1].Id;
            Test.startTest();
            QueueExpertWrapper completed = Queue_Expert_Sch.getRecordsOfLocationsonLoad(newFilter('Completed Appointments'));
            QueueExpertWrapper unfiltered = Queue_Expert_Sch.getRecordsOfLocationsonLoad(newFilter(''));
            QueueExpertWrapper ofOtherStaff = Queue_Expert_Sch.getRecordsOfLocationsonLoad(otherStaff);
            Test.stopTest();
            Assert.areEqual(1, completed.records.size(), 'Only Alice is completed');
            Assert.areEqual(5, unfiltered.records.size(), 'Without a category every registration should be listed');
            Assert.isTrue(ofOtherStaff.records.isEmpty(), 'Another staff member has no queue');
        }
    }

    @IsTest
    static void shouldRefuseUnknownCategory() {
        System.runAs(getRunAsUser()) {
            Test.startTest();
            try {
                Queue_Expert_Sch.getRecordsOfLocationsonLoad(newFilter('Bogus'));
                Assert.fail('An unknown category should be refused');
            } catch (AuraHandledException e) {
                Assert.areEqual('Invalid category: Bogus', e.getMessage(), 'The category should be named');
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void shouldShowDetailsWithNotesAndFiles() {
        System.runAs(getRunAsUser()) {
            Id regId = getRegistrationId('jane.smith@test.com');
            insert as user new Note(Title = 'Follow up', Body = 'Call back', ParentId = regId);
            insert as user new Attachment(Name = 'form.txt', ContentType = 'text/plain', Body = Blob.valueOf('form'), ParentId = regId);
            Test.startTest();
            QueueExpertWrapper result = Queue_Expert_Sch.getRegDetails(regId);
            Test.stopTest();
            Assert.areEqual(regId, result.objectValues[0].Id, 'The registration should be shown');
            Assert.areEqual('Follow up', result.notes[0].Title, 'The note should be listed');
            Assert.areEqual('form.txt', result.attachments[0].Name, 'The file should be listed');
            Assert.areEqual(1, result.userName.size(), 'The owner should be loaded');
        }
    }

    @IsTest
    static void shouldRefuseInvalidRegistrationIds() {
        System.runAs(getRunAsUser()) {
            Contact other = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1];
            Id removedId = getRegistrationId('bob.johnson@test.com');
            delete as user new Registration_SCH__c(Id = removedId);
            Test.startTest();
            String blankError = getDetailsError(' ');
            String textError = getDetailsError('not-an-id');
            String contactError = getDetailsError(other.Id);
            String removedError = getDetailsError(removedId);
            Test.stopTest();
            Assert.areEqual('Invalid registration record id.', blankError, 'A blank Id should be refused');
            Assert.areEqual('Invalid registration record id.', textError, 'Text that is not an Id should be refused');
            Assert.areEqual('The target record must be a registration.', contactError, 'Another kind of record should be refused');
            Assert.areEqual('Registration record is not accessible.', removedError, 'A deleted registration should be reported');
        }
    }

    @IsTest
    static void shouldStartServing() {
        System.runAs(getRunAsUser()) {
            Id regId = getRegistrationId('jane.smith@test.com');
            Test.startTest();
            QueueExpertWrapper result = Queue_Expert_Sch.popUpRecordsOfId(regId, ' 0h 30m 0s ');
            Test.stopTest();
            Registration_SCH__c served = getRegistration(regId);
            Assert.areEqual(regId, result.objectValues[0].Id, 'The registration should be shown');
            Assert.areEqual('InProgress', served.Booked_Current_Status__c, 'The customer should be in progress');
            Assert.areEqual('0h 30m 0s', served.waiting_Time__c, 'The wait should be stored without spaces around it');
            Assert.isNotNull(served.Serve_Start_Time__c, 'The start of serving should be stored');
        }
    }

    @IsTest
    static void shouldFinishAndCancel() {
        System.runAs(getRunAsUser()) {
            Id servedId = getRegistrationId('charlie.brown@test.com');
            Id cancelledId = getRegistrationId('alice.williams@test.com');
            Test.startTest();
            Queue_Expert_Sch.setStatus(servedId, 'Completed', '');
            Queue_Expert_Sch.setStatus(cancelledId, 'Cancelled', ' No longer needed ');
            try {
                Queue_Expert_Sch.setStatus(servedId, ' ', '');
                Assert.fail('A blank status should be refused');
            } catch (AuraHandledException e) {
                Assert.areEqual('Status is required.', e.getMessage(), 'The missing status should be reported');
            }
            Test.stopTest();
            Registration_SCH__c finished = getRegistration(servedId);
            Registration_SCH__c cancelled = getRegistration(cancelledId);
            Assert.areEqual('Completed', finished.Status__c, 'The registration should be completed');
            Assert.areEqual('Completed', finished.Booked_Current_Status__c, 'Serving should be finished');
            Assert.isNotNull(finished.Serve_Finished_Time__c, 'The end of serving should be stored');
            Assert.areEqual('Cancelled', cancelled.Status__c, 'The registration should be cancelled');
            Assert.areEqual('No longer needed', cancelled.Cancellation_Reason__c, 'The reason should be stored');
        }
    }

    @IsTest
    static void shouldSaveDetailsForm() {
        System.runAs(getRunAsUser()) {
            Id regId = getRegistrationId('jane.smith@test.com');
            Contact customer = [SELECT Id FROM Contact WITH USER_MODE LIMIT 1];
            List<String> form = new List<String>{
                'Attended', 'Consumer', 'Walk in', 'Fully resolved', 'Resolved', 'Advice',
                'UpdatedFirst', 'UpdatedLast', 'updated@test.com', '9999999999', '', '', '', '', '', customer.Id
            };
            Test.startTest();
            QueueExpertWrapper result = Queue_Expert_Sch.updateRecordValues(regId, JSON.serialize(form));
            Test.stopTest();
            Registration_SCH__c saved = getRegistration(regId);
            Assert.isNull(result.errmsg, 'The form should be saved');
            Assert.areEqual('UpdatedFirst', saved.Customer_Name__c, 'The first name should be saved');
            Assert.areEqual('Fully resolved', saved.Meeting_Status__c, 'The meeting status should be saved');
            Assert.areEqual('Completed', saved.Status__c, 'A complete form should complete the registration');
            Assert.areEqual(customer.Id, saved.Contact__c, 'The contact should be linked');
        }
    }

    @IsTest
    static void shouldRefuseInvalidForm() {
        System.runAs(getRunAsUser()) {
            Id regId = getRegistrationId('jane.smith@test.com');
            Contact removed = new Contact(LastName = 'Removed');
            insert as user removed;
            delete as user removed;
            List<String> form = new List<String>{ 'Attended', '', '', '', '', '', '', '', '', '', '', '', '', '', '', removed.Id };
            Test.startTest();
            String notJson = getSaveError(regId, 'not json');
            String blank = getSaveError(regId, '');
            String saveFailure = getSaveError(regId, JSON.serialize(form));
            Test.stopTest();
            Assert.areEqual('Invalid record update payload.', notJson, 'Text that is not a list should be refused');
            Assert.areEqual('Invalid record update payload.', blank, 'An empty form should be refused');
            Assert.isTrue(saveFailure.startsWith('Unable to update the registration.'), 'A failed save should be reported: ' + saveFailure);
            Assert.areEqual('Jane', getRegistration(regId).Customer_Name__c, 'The registration should not change');
        }
    }

    @IsTest
    static void shouldBuildScreenModels() {
        System.runAs(getRunAsUser()) {
            Test.startTest();
            QueueExpertSelectOptions option = new QueueExpertSelectOptions('Label', 'Value');
            QueueExpertWrapper wrapper = new QueueExpertWrapper();
            Test.stopTest();
            Assert.areEqual('Label', option.label, 'The label should be kept');
            Assert.areEqual('Value', option.value, 'The value should be kept');
            Assert.isFalse(wrapper.inProgress, 'Nobody is being served in a new result');
            Assert.areEqual('Todays Appointments', wrapper.appointmentFiler, 'Today should be the default category');
        }
    }
}

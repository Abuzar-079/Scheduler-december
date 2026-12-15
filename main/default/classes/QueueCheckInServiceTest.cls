@IsTest
private class QueueCheckInServiceTest {
    private static final String RESCHEDULE_REASON = 'Medical (I am sick)';

    @TestSetup
    static void makeData() {
        Queue_SchTestDataFactory.createQueueData();
    }

    private static User getRunAsUser() {
        return [SELECT Id, Email FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE];
    }

    private static Registration_SCH__c getRegistration(String email) {
        return [
            SELECT Id, Customer_Email__c, Registration_Time__c, End_Time__c, Check_In__c, Queue_Number__c, Status__c,
                   Booked_Current_Status__c, Customer_Status__c, Registration_Type__c, Queue__c, User__c, Resource_Email__c,
                   Contact__c, Contact__r.Email, Cancellation_Reasons__c
            FROM Registration_SCH__c
            WHERE Customer_Email__c = :email
            WITH USER_MODE
            LIMIT 1
        ];
    }

    private static Integer countRegistrations(String email) {
        return [SELECT COUNT() FROM Registration_SCH__c WHERE Customer_Email__c = :email WITH USER_MODE];
    }

    private static DateTime tomorrowAtTen() {
        return DateTime.newInstance(Date.today().addDays(1), Time.newInstance(10, 0, 0, 0));
    }

    @IsTest
    static void shouldAddWalkInWithNextToken() {
        User staff = getRunAsUser();
        System.runAs(staff) {
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_RecordHelper.insertRecords(QueueSchInsertRecordsTestSupport.newWalkIn('new@test.com', tomorrowAtTen()));
            Test.stopTest();
            Registration_SCH__c walkIn = getRegistration('new@test.com');
            Assert.isNull(result.errMsg, 'The walk-in should be added');
            Assert.areEqual('Walk in', walkIn.Registration_Type__c, 'The registration should be a walk-in');
            Assert.isTrue(walkIn.Check_In__c, 'The walk-in should be checked in');
            Assert.areEqual('03', walkIn.Queue_Number__c, 'Two customers are checked in, so the walk-in gets token 03');
            Assert.areEqual('Booked', walkIn.Status__c, 'The walk-in should be booked');
            Assert.areEqual([SELECT Id FROM Queue__c WITH USER_MODE LIMIT 1].Id, walkIn.Queue__c, 'The active queue should be used');
            Assert.areEqual(staff.Id, walkIn.User__c, 'The staff member should be assigned');
            Assert.areEqual(staff.Email, walkIn.Resource_Email__c, 'The staff email should be stored');
            Assert.areEqual('new@test.com', walkIn.Contact__r.Email, 'A contact should be created for a new customer');
        }
    }

    @IsTest
    static void shouldLinkWalkInToExistingContact() {
        System.runAs(getRunAsUser()) {
            Contact existing = [SELECT Id, Email, MobilePhone FROM Contact WITH USER_MODE LIMIT 1];
            Queue_Sch_InsertRecordsRequest sameEmailAndPhone = QueueSchInsertRecordsTestSupport.newWalkIn(existing.Email, tomorrowAtTen());
            sameEmailAndPhone.phone = existing.MobilePhone;
            Queue_Sch_InsertRecordsRequest samePhone = QueueSchInsertRecordsTestSupport.newWalkIn('', tomorrowAtTen());
            samePhone.phone = existing.MobilePhone;
            Test.startTest();
            Queue_Sch_RecordHelper.insertRecords(sameEmailAndPhone);
            Queue_Sch_RecordHelper.insertRecords(samePhone);
            Test.stopTest();
            Assert.areEqual(1, [SELECT COUNT() FROM Contact WITH USER_MODE], 'No contact should be created');
            Assert.areEqual(2, [SELECT COUNT() FROM Registration_SCH__c WHERE Contact__c = :existing.Id AND Registration_Type__c = 'Walk in' WITH USER_MODE], 'Both walk-ins should use the existing contact');
        }
    }

    @IsTest
    static void shouldNotAddWalkInForPastTime() {
        System.runAs(getRunAsUser()) {
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_RecordHelper.insertRecords(QueueSchInsertRecordsTestSupport.newWalkIn('past@test.com', System.now().addHours(-2)));
            Test.stopTest();
            Assert.areEqual(QueueCheckInService.PAST_TIME, result.errMsg, 'A past time should be refused');
            Assert.areEqual(0, countRegistrations('past@test.com'), 'Nothing should be saved for a past time');
        }
    }

    @IsTest
    static void shouldNotAddWalkInWithoutQueueOrService() {
        System.runAs(getRunAsUser()) {
            Expert_Location__c noQueue = new Expert_Location__c(Name = 'Location Without Queue', Address__c = '789 Test Blvd');
            insert as user noQueue;
            Product2 removed = new Product2(Name = 'Removed Service', IsActive = true);
            insert as user removed;
            delete as user removed;
            Queue_Sch_InsertRecordsRequest withoutQueue = QueueSchInsertRecordsTestSupport.newWalkIn('noqueue@test.com', tomorrowAtTen());
            withoutQueue.location = noQueue.Id;
            Queue_Sch_InsertRecordsRequest withoutService = QueueSchInsertRecordsTestSupport.newWalkIn('noservice@test.com', tomorrowAtTen());
            withoutService.service = removed.Id;
            Test.startTest();
            Queue_Sch_Wrapper queueResult = Queue_Sch_RecordHelper.insertRecords(withoutQueue);
            Queue_Sch_Wrapper serviceResult = Queue_Sch_RecordHelper.insertRecords(withoutService);
            Test.stopTest();
            Assert.areEqual(QueueCheckInService.NO_QUEUE, queueResult.errMsg, 'A location without a queue should be refused');
            Assert.areEqual(QueueCheckInService.NO_SERVICE, serviceResult.errMsg, 'A service that does not exist should be refused');
            Assert.areEqual(0, countRegistrations('noqueue@test.com') + countRegistrations('noservice@test.com'), 'Nothing should be saved');
        }
    }

    @IsTest
    static void shouldBookAndCheckInListedRegistration() {
        System.runAs(getRunAsUser()) {
            Id regId = getRegistration('alice.williams@test.com').Id;
            DateTime startTime = tomorrowAtTen();
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_RecordHelper.updateExistRecords(QueueSchInsertRecordsTestSupport.newBooking(regId, startTime));
            Test.stopTest();
            Registration_SCH__c booked = getRegistration('updated@test.com');
            Assert.isNull(result.errMsg, 'The booking should be saved');
            Assert.areEqual(regId, booked.Id, 'The listed registration should be updated');
            Assert.areEqual(startTime, booked.Registration_Time__c, 'The start time should be stored');
            Assert.areEqual(startTime.addMinutes(30), booked.End_Time__c, 'The end time should follow the 30 minute service');
            Assert.isTrue(booked.Check_In__c, 'The registration should be checked in');
            Assert.areEqual('03', booked.Queue_Number__c, 'Two customers are checked in, so the next token is 03');
            Assert.areEqual('NotInProgress', booked.Booked_Current_Status__c, 'The customer should be waiting');
            Assert.areEqual('Attended', booked.Customer_Status__c, 'The customer should be marked as attended');
        }
    }

    @IsTest
    static void shouldKeepTokenWhenRescheduling() {
        System.runAs(getRunAsUser()) {
            Id regId = getRegistration('jane.smith@test.com').Id;
            Queue_Sch_UpdateExistRecordsRequest request = QueueSchInsertRecordsTestSupport.newBooking(regId, tomorrowAtTen());
            request.reschedule = RESCHEDULE_REASON;
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_RecordHelper.updateExistRecords(request);
            Test.stopTest();
            Registration_SCH__c rescheduled = getRegistration('updated@test.com');
            Assert.isNull(result.errMsg, 'The new time should be saved');
            Assert.areEqual('01', rescheduled.Queue_Number__c, 'A checked-in customer should keep the token');
            Assert.areEqual(RESCHEDULE_REASON, rescheduled.Cancellation_Reasons__c, 'The reschedule reason should be stored');
        }
    }

    @IsTest
    static void shouldNotBookEarlierDayOrMissingTime() {
        System.runAs(getRunAsUser()) {
            Id regId = getRegistration('alice.williams@test.com').Id;
            Queue_Sch_UpdateExistRecordsRequest withoutTime = QueueSchInsertRecordsTestSupport.newBooking(regId, null);
            Test.startTest();
            Queue_Sch_Wrapper past = Queue_Sch_RecordHelper.updateExistRecords(QueueSchInsertRecordsTestSupport.newBooking(regId, System.now().addDays(-2)));
            Queue_Sch_Wrapper noTime = Queue_Sch_RecordHelper.updateExistRecords(withoutTime);
            Test.stopTest();
            Assert.areEqual(QueueCheckInService.PAST_TIME, past.errMsg, 'An earlier day should be refused');
            Assert.isNull(noTime.errMsg, 'Without a time nothing should happen');
            Assert.isNull(getRegistration('alice.williams@test.com').Registration_Time__c, 'The registration should not change');
        }
    }

    @IsTest
    static void shouldNotBookAtLocationWithoutQueue() {
        System.runAs(getRunAsUser()) {
            Expert_Location__c noQueue = new Expert_Location__c(Name = 'Location Without Queue', Address__c = '456 Test Ave');
            insert as user noQueue;
            Queue_Sch_UpdateExistRecordsRequest request = QueueSchInsertRecordsTestSupport.newBooking(getRegistration('alice.williams@test.com').Id, tomorrowAtTen());
            request.location = noQueue.Id;
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_RecordHelper.updateExistRecords(request);
            Test.stopTest();
            Assert.areEqual(QueueCheckInService.NO_QUEUE, result.errMsg, 'A location without a queue should be refused');
        }
    }

    @IsTest
    static void shouldReportSaveError() {
        System.runAs(getRunAsUser()) {
            Queue_Sch_UpdateExistRecordsRequest request = QueueSchInsertRecordsTestSupport.newBooking(getRegistration('alice.williams@test.com').Id, tomorrowAtTen());
            request.reschedule = 'Not a picklist value';
            Test.startTest();
            try {
                Queue_Sch_RecordHelper.updateExistRecords(request);
                Assert.fail('A value outside the restricted picklist should not be saved');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()), 'The save error should be shown');
            }
            Test.stopTest();
            Assert.isNull(getRegistration('alice.williams@test.com').Registration_Time__c, 'The registration should not change');
        }
    }
}

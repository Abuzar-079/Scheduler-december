@IsTest
public class Queue_SchTestClass {
    private static final String CANCELLATION_REASON = 'Weather (I cannot attend due to bad weather)';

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

    private static Id newLocationWithoutQueue() {
        Expert_Location__c location = new Expert_Location__c(Name = 'Location Without Queue', Address__c = '456 Test Ave');
        insert as user location;
        return location.Id;
    }

    private static Queue_Sch_GetBookedRegsListRequest newSearch(String dateFilter, String searchText) {
        Queue_Sch_GetBookedRegsListRequest request = new Queue_Sch_GetBookedRegsListRequest();
        request.location = QueueSchInsertRecordsTestSupport.getLocationId();
        request.service = QueueSchInsertRecordsTestSupport.getServiceId();
        request.datefilterby = dateFilter;
        request.searchfilterby = searchText;
        return request;
    }

    @IsTest
    static void shouldListCheckedInCustomersWithTokenBeingServed() {
        System.runAs(getRunAsUser()) {
            // Appointment_DateDt__c is the GMT date of the start time; noon GMT of today keeps it on today in every time zone.
            DateTime noonToday = DateTime.newInstanceGmt(Date.today(), Time.newInstance(12, 0, 0, 0));
            List<Registration_SCH__c> checkedIn = [SELECT Id FROM Registration_SCH__c WHERE Check_In__c = TRUE WITH USER_MODE];
            for (Registration_SCH__c registration : checkedIn) {
                registration.Registration_Time__c = noonToday;
            }
            update as user checkedIn;
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_Support.getTodayQueueSummary(QueueSchInsertRecordsTestSupport.getLocationId());
            Test.stopTest();
            Assert.areEqual(2, result.records.size(), 'Jane and Charlie are checked in today');
            Assert.areEqual('Charlie', result.tokenReg.Customer_Name__c, 'Charlie is being served');
            Assert.areEqual('03', result.nextTokenNumber, 'Two customers are checked in, so the next token is 03');
            Assert.isNull(result.errMsg, 'No error is expected');
        }
    }

    @IsTest
    static void shouldReturnEmptyQueueForLocationWithoutQueue() {
        System.runAs(getRunAsUser()) {
            Id locationId = newLocationWithoutQueue();
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_Support.getQueueRecords(locationId);
            Test.stopTest();
            Assert.isTrue(result.records.isEmpty(), 'A location without an active queue has no queue');
            Assert.isNull(result.errMsg, 'An empty queue is not an error');
        }
    }

    @IsTest
    static void shouldOpenOnGivenLocation() {
        System.runAs(getRunAsUser()) {
            Id locationId = QueueSchInsertRecordsTestSupport.getLocationId();
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_Support.setLocations(locationId);
            Queue_Sch_Wrapper latest = Queue_Sch_Support.setLocations(null);
            Test.stopTest();
            Assert.areEqual(locationId, result.floc, 'The screen should open on the location');
            Assert.areEqual(1, result.getLocation.size(), 'The active queue of the location should be returned');
            Assert.areEqual(2, result.records.size(), 'John and Alice are waiting for a time; Bob is cancelled');
            Assert.areEqual(2, result.mapOfRecords.size(), 'Waiting registrations should be keyed by position');
            Assert.areEqual(2, result.bookedAppointment.size(), 'Jane and Charlie have booked appointments');
            Assert.areEqual(locationId, latest.floc, 'Without a location the latest active queue should be used');
        }
    }

    @IsTest
    static void shouldFilterBookedAppointments() {
        System.runAs(getRunAsUser()) {
            Test.startTest();
            List<Registration_SCH__c> all = Queue_Sch_QueryHelper.getBookedRegsList(newSearch('', ''));
            List<Registration_SCH__c> jane = Queue_Sch_QueryHelper.getBookedRegsList(newSearch(null, 'Jane'));
            List<Registration_SCH__c> today = Queue_Sch_QueryHelper.getBookedRegsList(newSearch('Today', null));
            List<Registration_SCH__c> future = Queue_Sch_QueryHelper.getBookedRegsList(newSearch('Future', null));
            List<Registration_SCH__c> past = Queue_Sch_QueryHelper.getBookedRegsList(newSearch('Past', null));
            List<Registration_SCH__c> unfiltered = Queue_Sch_QueryHelper.getBookedRegsList(null);
            Test.stopTest();
            Assert.areEqual(2, all.size(), 'Jane and Charlie have booked appointments');
            Assert.areEqual(1, jane.size(), 'The search should find Jane only');
            Assert.areEqual('Jane', jane[0].Customer_Name__c, 'The search should find Jane');
            Assert.areEqual(2, today.size() + future.size(), 'Both appointments start within the next hours');
            Assert.areEqual(0, past.size(), 'No appointment is in the past');
            Assert.areEqual(2, unfiltered.size(), 'Without filters every booked appointment should be returned');
        }
    }

    @IsTest
    static void shouldListQueueOfLocation() {
        System.runAs(getRunAsUser()) {
            Id locationId = QueueSchInsertRecordsTestSupport.getLocationId();
            Id serviceId = QueueSchInsertRecordsTestSupport.getServiceId();
            Test.startTest();
            Queue_Sch_Wrapper byService = Queue_Sch_QueryHelper.getRegLocationqueueRecords(locationId, serviceId, null);
            Queue_Sch_Wrapper byStaff = Queue_Sch_QueryHelper.getRegLocationqueueRecords(locationId, null, UserInfo.getUserId());
            Test.stopTest();
            Assert.areEqual(2, byService.records.size(), 'John and Alice are waiting for a time');
            Assert.areEqual(2, byService.mapOfRecords.size(), 'Waiting registrations should be keyed by position');
            Assert.areEqual(2, byService.bookedAppointment.size(), 'Jane and Charlie have booked appointments');
            Assert.areEqual('Test Location', byService.locationName, 'The location name should be returned');
            Assert.isTrue(byStaff.records.isEmpty(), 'No registration is assigned to the current user');
            Assert.areEqual('Test Location', byStaff.locationName, 'The location name should be returned without a service');
        }
    }

    @IsTest
    static void shouldCancelWithReason() {
        System.runAs(getRunAsUser()) {
            Id regId = getRegistrationId('jane.smith@test.com');
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_Support.updateCancelReg(regId, CANCELLATION_REASON);
            Queue_Sch_Wrapper blank = Queue_Sch_Support.updateCancelReg('', '');
            Test.stopTest();
            Registration_SCH__c updated = [SELECT Status__c, Cancellation_Reasons__c FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE];
            Assert.isNull(result.errMsg, 'The cancellation should be saved');
            Assert.areEqual('Cancelled', updated.Status__c, 'Status should be Cancelled');
            Assert.areEqual(CANCELLATION_REASON, updated.Cancellation_Reasons__c, 'The reason should be stored');
            Assert.isNull(blank.errMsg, 'Without a registration nothing should happen');
        }
    }

    @IsTest
    static void shouldRefuseUnknownCancellationReason() {
        System.runAs(getRunAsUser()) {
            Id regId = getRegistrationId('jane.smith@test.com');
            Test.startTest();
            Queue_Sch_Wrapper result = Queue_Sch_Support.updateCancelReg(regId, 'Not a reason');
            Test.stopTest();
            Assert.areEqual('Invalid cancellation reason.', result.errMsg, 'Only picklist reasons are accepted');
            Assert.areEqual('Booked', [SELECT Status__c FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE].Status__c, 'The registration should stay booked');
        }
    }

    @IsTest
    static void shouldListCancellationReasons() {
        System.runAs(getRunAsUser()) {
            Test.startTest();
            List<Queue_Sch_SelectOption> reasons = Queue_Sch_Support.getCancellationReasons();
            Test.stopTest();
            Integer picklistSize = Registration_SCH__c.Cancellation_Reasons__c.getDescribe().getPicklistValues().size();
            Assert.areEqual(picklistSize + 1, reasons.size(), 'Every reason should be listed after the empty entry');
            Assert.areEqual('--none--', reasons[0].label, 'The first entry should be empty');
            Assert.areEqual('', reasons[0].value, 'The first entry should have no value');
        }
    }

    @IsTest
    static void shouldBuildScreenModels() {
        System.runAs(getRunAsUser()) {
            Test.startTest();
            Queue_Sch_SelectOptions option = new Queue_Sch_SelectOptions('Label', 'Value');
            Queue_Sch_TimeSlot slot = new Queue_Sch_TimeSlot();
            Queue_Sch_Wrapper wrapper = new Queue_Sch_Wrapper();
            Test.stopTest();
            Assert.isFalse(option.selected, 'A new entry is not chosen');
            Assert.areEqual('Value', option.value, 'The value should be kept');
            Assert.areEqual('', slot.userId, 'A new slot has no user');
            Assert.isTrue(wrapper.records.isEmpty(), 'A new wrapper has no records');
            Assert.areEqual('', wrapper.floc, 'A new wrapper has no location');
        }
    }
}

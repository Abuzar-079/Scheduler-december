/**
 * @description Loads the Queue Expert screen: the queue of a staff member by appointment category, and the details,
 *              notes, files, owner and record type of a registration. Everything is read with the access of the
 *              current user.
 */
public with sharing class QueueExpertSchSupport {
    @TestVisible private static final String TODAYS_APPOINTMENTS = 'Todays Appointments';
    @TestVisible private static final String CHECK_IN_APPOINTMENTS = 'Check In Appointments';
    private static final String FUTURE_APPOINTMENTS = 'Future Appointments';
    private static final String PAST_APPOINTMENTS = 'Past Appointments';
    private static final String COMPLETED_APPOINTMENTS = 'Completed Appointments';
    private static final List<String> CATEGORIES = new List<String>{
        TODAYS_APPOINTMENTS, CHECK_IN_APPOINTMENTS, FUTURE_APPOINTMENTS, PAST_APPOINTMENTS, COMPLETED_APPOINTMENTS
    };
    private static final Map<String, String> CATEGORY_FILTERS = new Map<String, String>{
        CHECK_IN_APPOINTMENTS => ' AND Appointment_DateDt__c = TODAY AND Status__c = \'Booked\' AND Check_In__c = TRUE',
        TODAYS_APPOINTMENTS => ' AND Appointment_DateDt__c = TODAY AND Status__c = \'Booked\' AND Registration_Time__c >= :nowTime',
        PAST_APPOINTMENTS => ' AND Check_In__c = FALSE AND Registration_Time__c <= :nowTime',
        COMPLETED_APPOINTMENTS => ' AND Status__c = \'Completed\'',
        FUTURE_APPOINTMENTS => ' AND Appointment_DateDt__c > TODAY AND Status__c = \'Booked\' AND Registration_Time__c >= :nowTime'
    };
    private static final String QUEUE_QUERY =
        'SELECT Id, Name, OwnerId, RecordTypeId, Status__c, Appointment_DateDt__c, Check_In__c, Registration_Time__c, '
        + 'Booked_Date__c, Expert_Location__c, Product2__c, User__c, Account__r.Flagged__c, Contact__r.Flagged__c, '
        + 'Product2__r.SCH_Wait_Threshold__c, Contact__r.Name, Booked_Current_Status__c, Checked_in_Date_Time__c '
        + 'FROM Registration_SCH__c WHERE Product2__c != null AND User__c = :staffId';

    /**
     * @description Opens the screen for the current user: the checked-in appointments of today, or today's
     *              appointments when nobody is checked in, with the categories, field sets and the user's name.
     * @return Queue and setup of the screen.
     */
    public static QueueExpertWrapper loadInitial() {
        QueueExpertWrapper result = loadQueue(newRequest(CHECK_IN_APPOINTMENTS));
        if (result.records.isEmpty()) {
            result = loadQueue(newRequest(TODAYS_APPOINTMENTS));
        }
        result.selectedUserName = UserInfo.getName();
        for (String category : CATEGORIES) {
            result.allCategory.add(new QueueExpertSelectOptions(category, category));
        }
        result.appointmentFields = getFieldSet('WB_Appointment_Details');
        result.customerFields = getFieldSet('WB_Customer_Details');
        result.meetingFields = getFieldSet('WB_Meeting_Details');
        return result;
    }

    /**
     * @description Returns the queue that matches the filters, oldest booking first. The registration being served is
     *              returned in objectValues with its notes, files, owner and record type.
     * @param request Location, staff member, service and category. A blank staff member means the current user.
     * @return Queue of up to 1000 registrations.
     */
    public static QueueExpertWrapper loadQueue(QueueExpertLocationLoadRequest request) {
        String category = String.isBlank(request.category) ? null : request.category;
        if (category != null && !CATEGORY_FILTERS.containsKey(category)) {
            throw new Queue_Sch_CustomException('Invalid category: ' + category);
        }
        Map<String, Object> binds = new Map<String, Object>{
            'nowTime' => System.now(),
            'staffId' => String.isBlank(request.resourceId) ? UserInfo.getUserId() : request.resourceId
        };
        String soql = QUEUE_QUERY + (category == null ? '' : CATEGORY_FILTERS.get(category));
        if (String.isNotBlank(request.locationId)) {
            soql += ' AND Expert_Location__c = :locationId';
            binds.put('locationId', request.locationId);
        }
        if (String.isNotBlank(request.serviceId)) {
            soql += ' AND Product2__c = :serviceId';
            binds.put('serviceId', request.serviceId);
        }
        QueueExpertWrapper result = toQueue(
            (List<Registration_SCH__c>) Database.queryWithBinds(soql + ' ORDER BY Booked_Date__c ASC LIMIT 1000', binds, AccessLevel.USER_MODE)
        );
        result.appointmentFiler = category;
        addRelatedRecords(result);
        return result;
    }

    /**
     * @description Returns a registration with its notes, files, owner and record type for the detail panel.
     * @param registrationId Id of the registration.
     * @return The registration in objectValues.
     */
    public static QueueExpertWrapper loadDetails(Id registrationId) {
        QueueExpertWrapper result = new QueueExpertWrapper();
        result.objectValues = [
            SELECT Id, User__c, Name, OwnerId, RecordTypeId, Wait_Time_Exceeded__c, Contact__c, Account__c, Account__r.Flagged__c, Account__r.Name,
                   Expert_Location__c, Company__c, Customer_Status__c, Is_Amount_Refunded__c, Twilio_Message__c, Queue__c, Queue__r.Name, Customer_Type__c,
                   Status__c, Registration_Type__c, Registration_Time__c, Registration_End_Time__c, Product2__r.SCH_Wait_Threshold__c, End_Time__c,
                   Meeting_Status__c, Meeting_outcome__c, Purpose__c, Customer_Name__c, Customer_Lastname__c, Customer_Email__c, Customer_Contact__c,
                   waiting_Time__c, Registration_Price__c, Total_Tax_Amount__c, Discount__c, Booked_Current_Status__c, LastModifiedDate
            FROM Registration_SCH__c
            WHERE Id = :registrationId
            WITH USER_MODE
            LIMIT 1
        ];
        if (result.objectValues.isEmpty()) {
            throw new Queue_Sch_CustomException('Registration record is not accessible.');
        }
        addRelatedRecords(result);
        return result;
    }

    private static QueueExpertWrapper toQueue(List<Registration_SCH__c> registrations) {
        QueueExpertWrapper result = new QueueExpertWrapper();
        result.records = registrations;
        for (Integer index = 0; index < registrations.size(); index++) {
            result.mapOfRecords.put(String.valueOf(index), registrations[index]);
            if (registrations[index].Booked_Current_Status__c == 'InProgress') {
                result.objectValues.add(registrations[index]);
                result.inProgress = true;
            }
        }
        return result;
    }

    private static QueueExpertLocationLoadRequest newRequest(String category) {
        QueueExpertLocationLoadRequest request = new QueueExpertLocationLoadRequest();
        request.category = category;
        return request;
    }

    private static void addRelatedRecords(QueueExpertWrapper result) {
        if (result.objectValues.isEmpty()) {
            return;
        }
        Registration_SCH__c shown = result.objectValues[0];
        result.notes = [SELECT Id, Title, ParentId FROM Note WHERE ParentId = :shown.Id WITH USER_MODE ORDER BY CreatedDate ASC LIMIT 1000];
        result.attachments = [
            SELECT Id, Name, ParentId, ContentType FROM Attachment WHERE ParentId = :shown.Id WITH USER_MODE ORDER BY CreatedDate ASC LIMIT 1000
        ];
        if (Schema.SObjectType.User.fields.Name.isAccessible()) {
            result.userName = [SELECT Name FROM User WHERE Id = :shown.OwnerId WITH USER_MODE LIMIT 1];
        }
        if (Schema.SObjectType.RecordType.fields.Name.isAccessible()) {
            result.recordTypeName = [SELECT Id, Name FROM RecordType WHERE Id = :shown.RecordTypeId WITH USER_MODE LIMIT 1];
        }
    }

    private static List<String> getFieldSet(String fieldSetName) {
        List<String> fieldPaths = new List<String>();
        Schema.FieldSet fieldSet = Registration_SCH__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).fieldSets.getMap().get(fieldSetName);
        for (Schema.FieldSetMember member : fieldSet == null ? new List<Schema.FieldSetMember>() : fieldSet.getFields()) {
            fieldPaths.add(member.getFieldPath());
        }
        return fieldPaths;
    }
}

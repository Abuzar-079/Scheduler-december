/**
 * @description Loads the queue screen: the queue of a location, today's checked-in customers and the cancellation
 *              reasons, and cancels registrations. Everything is read with the access of the current user.
 */
public with sharing class Queue_Sch_Support {

    /**
     * @description Returns the customers checked in today at a location and the registration being served.
     * @param location Id of the location.
     * @return Checked-in registrations and tokenReg. Empty when the location has no active queue; errMsg is set when
     *         the registrations cannot be read.
     */
    @AuraEnabled(cacheable=true)
    public static Queue_Sch_Wrapper getQueueRecords(String location) {
        Queue_Sch_Wrapper result = new Queue_Sch_Wrapper();
        try {
            if ([SELECT COUNT() FROM Queue__c WHERE Location__c = :location AND Status__c = 'Active' WITH USER_MODE] == 0) {
                return result;
            }
            result.records = [
                SELECT Id, Name, Customer_Name__c, Expert_Location__r.Image__c, Queue_Number__c, Customer_Lastname__c, Customer_Email__c,
                       Customer_Contact__c, Expert_Location__c, Expert_Location__r.Name, Product2__r.Name, Company__c, Status__c, waiting_Time__c,
                       Booked_Date__c, RecordTypeId, Product2__r.SCH_Wait_Threshold__c, Booked_Current_Status__c, Registration_Time__c,
                       Checked_in_Date_Time__c, User__c
                FROM Registration_SCH__c
                WHERE Status__c = 'Booked'
                  AND Appointment_DateDt__c = TODAY
                  AND Expert_Location__c = :location
                  AND Product2__c != null
                  AND Check_In__c = TRUE
                WITH USER_MODE
                ORDER BY Booked_Date__c ASC
                LIMIT 1000
            ];
            result.tokenReg = findTokenRegistration(result.records);
        } catch (Exception e) {
            result.errMsg = e.getMessage();
        }
        return result;
    }

    /**
     * @description Returns the customers checked in today at a location, with the token being served and the next token.
     *              Unlike getQueueRecords this is not cached, so the screen always shows the current queue.
     * @param location Id of the location.
     * @return Queue records, current token registration and next token number.
     */
    @AuraEnabled
    public static Queue_Sch_Wrapper getTodayQueueSummary(String location) {
        Queue_Sch_Wrapper summary = getQueueRecords(location);
        summary.nextTokenNumber = QueueCheckInService.getNextTokenNumber(location);
        return summary;
    }

    /**
     * @description Opens the queue screen on a location: its active queue, the registrations still waiting for a time
     *              and the booked appointments.
     * @param location Id of the location, or blank for the location whose queue changed last.
     * @return Queue, location Id, registrations and booked appointments. Empty when there is no active queue.
     */
    @AuraEnabled
    public static Queue_Sch_Wrapper setLocations(String location) {
        Queue_Sch_Wrapper result = new Queue_Sch_Wrapper();
        try {
            result.getLocation = getActiveQueue(location);
            if (!result.getLocation.isEmpty()) {
                result.floc = result.getLocation[0].Location__c;
                result.records = getWaitingRegistrations(result.floc);
                result.bookedAppointment = getBookedRegistrations(result.floc);
                result.indexRecords();
            }
        } catch (Exception e) {
            throw toAuraError(e.getMessage());
        }
        return result;
    }

    /**
     * @description Cancels a registration from the queue screen.
     * @param reg Id of the registration.
     * @param cancelReason Reason from the Cancellation Reasons picklist, or blank.
     * @return errMsg set when the registration could not be cancelled.
     */
    @AuraEnabled
    public static Queue_Sch_Wrapper updateCancelReg(String reg, String cancelReason) {
        Queue_Sch_Wrapper result = new Queue_Sch_Wrapper();
        try {
            Queue_Sch.cancelRegistration(reg, cancelReason);
        } catch (Exception e) {
            result.errMsg = e.getMessage();
        }
        return result;
    }

    /**
     * @description Returns the reasons a registration can be cancelled for, after an empty first entry.
     * @return Entries of the Cancellation Reasons picklist.
     */
    @AuraEnabled(cacheable=true)
    public static List<Queue_Sch_SelectOption> getCancellationReasons() {
        List<Queue_Sch_SelectOption> reasons = new List<Queue_Sch_SelectOption>{ new Queue_Sch_SelectOption('', '--none--') };
        for (Schema.PicklistEntry entry : Registration_SCH__c.Cancellation_Reasons__c.getDescribe().getPicklistValues()) {
            reasons.add(new Queue_Sch_SelectOption(entry.getValue(), entry.getValue()));
        }
        return reasons;
    }

    private static Registration_SCH__c findTokenRegistration(List<Registration_SCH__c> records) {
        Registration_SCH__c token = records.isEmpty() ? new Registration_SCH__c() : records[0];
        for (Registration_SCH__c registration : records) {
            if (registration.Booked_Current_Status__c == 'InProgress') {
                token = registration;
            }
        }
        return token;
    }

    private static List<Queue__c> getActiveQueue(String location) {
        if (!Schema.SObjectType.Queue__c.isAccessible()) {
            return new List<Queue__c>();
        }
        if (String.isNotEmpty(location)) {
            return [
                SELECT Id, Location__c, Location__r.Name FROM Queue__c
                WHERE Location__c = :location AND Status__c = 'Active' AND Location__c != null
                WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 1
            ];
        }
        return [
            SELECT Id, Location__c, Location__r.Name FROM Queue__c
            WHERE Status__c = 'Active' AND Location__c != null
            WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 1
        ];
    }

    private static List<Registration_SCH__c> getWaitingRegistrations(String locationId) {
        if (!Schema.SObjectType.Registration_SCH__c.isAccessible()) {
            return new List<Registration_SCH__c>();
        }
        return [
            SELECT Id, Name, User__c, Customer_Name__c, Wait_Time_Exceeded__c, Queue_Number__c, Customer_Lastname__c, Customer_Email__c,
                   Customer_Contact__c, Expert_Location__c, Expert_Location__r.Name, Product2__r.Name, Company__c, Status__c, waiting_Time__c,
                   Booked_Date__c, RecordTypeId, Product2__r.SCH_Wait_Threshold__c, Booked_Current_Status__c, Registration_Time__c, Checked_in_Date_Time__c
            FROM Registration_SCH__c
            WHERE Expert_Location__c = :locationId AND Registration_Time__c = null AND Status__c != 'Cancelled'
            WITH USER_MODE
            ORDER BY Booked_Date__c ASC
            LIMIT 500
        ];
    }

    private static List<Registration_SCH__c> getBookedRegistrations(String locationId) {
        if (!Schema.SObjectType.Registration_SCH__c.isAccessible()) {
            return new List<Registration_SCH__c>();
        }
        return [
            SELECT Id, Name, User__c, Purpose__c, Information__c, Account__c, Category_of_registration__c, Customer_Email__c, Customer_Name__c, Customer_Lastname__c, Customer_Contact__c,
                   Customer_Status__c, Customer_Type__c, Discount__c, Event_Zone__c, Event_Zone__r.Name, Expert__c, Expert_Location__c, Meeting_Status__c,
                   Membership_Amount__c, Membership_Points__c, Product2__c, Registration_DateD__c, Registration_End_Time__c, Registration_Price__c, Registration_DateT__c, Registration_Type__c,
                   Registration_Time__c, Status__c, Total_Due_Amount__c, Event_Zone__r.Event_Zone_Location__c, Event_Zone__r.Event_Zone_Location__r.Name, Expert_Location__r.Show_Experts__c,
                   Expert_Location__r.Name, Expert_Location__r.Address__c, Expert_Location__r.City__c, Expert_Location__r.Province_State__c, Expert_Location__r.Country__c, Expert_Location__r.Zip_Code__c,
                   Product2__r.Name, Registration_SCH__c, End_Time__c, Contact__c, Contact__r.MailingCity, Contact__r.MailingState, Contact__r.MailingCountry, Contact__r.MailingPostalCode,
                   Where_Location_Voice_Video__c, Appointment_DateDt__c, Contact__r.Name
            FROM Registration_SCH__c
            WHERE Appointment_DateDt__c != null
              AND Expert_Location__c = :locationId
              AND Status__c = 'Booked'
              AND Registration_Time__c != null
              AND End_Time__c != null
            WITH USER_MODE
            ORDER BY LastModifiedDate DESC
            LIMIT 100
        ];
    }

    private static AuraHandledException toAuraError(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }
}

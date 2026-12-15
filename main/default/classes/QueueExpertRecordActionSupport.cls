/**
 * @description Saves what a staff member does on the Queue Expert screen: starting to serve a customer, finishing or
 *              cancelling the registration, and saving the details form. Registrations are read and saved with the
 *              access of the current user; a failed save is raised with the reason.
 */
public with sharing class QueueExpertRecordActionSupport {
    private static final Map<Integer, Schema.SObjectField> FORM_FIELDS = new Map<Integer, Schema.SObjectField>{
        0 => Registration_SCH__c.Customer_Status__c,
        1 => Registration_SCH__c.Customer_Type__c,
        2 => Registration_SCH__c.Registration_Type__c,
        3 => Registration_SCH__c.Meeting_Status__c,
        4 => Registration_SCH__c.Meeting_outcome__c,
        5 => Registration_SCH__c.Purpose__c,
        6 => Registration_SCH__c.Customer_Name__c,
        7 => Registration_SCH__c.Customer_Lastname__c,
        8 => Registration_SCH__c.Customer_Email__c,
        9 => Registration_SCH__c.Customer_Contact__c,
        15 => Registration_SCH__c.Contact__c
    };
    private static final Integer FULL_FORM_SIZE = 15;

    /**
     * @description Marks a registration as being served and stores how long the customer waited. The wait is also
     *              marked as exceeded when it is longer than the wait threshold of the service.
     * @param registrationId Id of the registration.
     * @param waitingTime Wait shown on the screen, such as 0h 30m 0s.
     */
    public static void startServing(Id registrationId, String waitingTime) {
        Registration_SCH__c change = new Registration_SCH__c(
            Id = registrationId,
            Booked_Current_Status__c = 'InProgress',
            waiting_Time__c = trimToNull(waitingTime),
            Serve_Start_Time__c = System.now()
        );
        if (hasExceededWait(getRegistration(registrationId))) {
            change.Wait_Time_Exceeded__c = true;
        }
        try {
            update as user change;
        } catch (DmlException e) {
            throw saveFailure('Unable to mark the registration as in progress.', e);
        }
    }

    /**
     * @description Finishes or cancels a registration and records when serving ended.
     * @param registrationId Id of the registration.
     * @param status New status, such as Completed or Cancelled.
     * @param purpose Reason given when cancelling, or blank.
     */
    public static void finish(Id registrationId, String status, String purpose) {
        if (String.isBlank(status)) {
            throw new Queue_Sch_CustomException('Status is required.');
        }
        Registration_SCH__c change = new Registration_SCH__c(
            Id = registrationId,
            Status__c = status.trim(),
            Booked_Current_Status__c = 'Completed',
            Cancellation_Reason__c = trimToNull(purpose),
            Serve_Finished_Time__c = System.now()
        );
        if (hasExceededWait(getRegistration(registrationId))) {
            change.Wait_Time_Exceeded__c = true;
        }
        try {
            update as user change;
        } catch (DmlException e) {
            throw saveFailure('Unable to update the registration status.', e);
        }
    }

    /**
     * @description Saves the details form of a registration. The values come in the order of the screen's form;
     *              a complete form also marks the registration as Completed.
     * @param registrationId Id of the registration.
     * @param values Customer status, customer type, registration type, meeting status, meeting outcome, purpose,
     *        first name, last name, email and phone, then six more entries of which the last is the contact Id.
     */
    public static void saveDetails(Id registrationId, List<String> values) {
        getRegistration(registrationId);
        Registration_SCH__c change = newDetailsChange(registrationId, values);
        try {
            update as user change;
        } catch (DmlException e) {
            throw saveFailure('Unable to update the registration.', e);
        }
    }

    private static Registration_SCH__c newDetailsChange(Id registrationId, List<String> values) {
        Registration_SCH__c change = new Registration_SCH__c(Id = registrationId);
        for (Integer position : FORM_FIELDS.keySet()) {
            if (values.size() > position) {
                change.put(FORM_FIELDS.get(position), trimToNull(values[position]));
            }
        }
        if (values.size() >= FULL_FORM_SIZE) {
            change.Status__c = 'Completed';
        }
        return change;
    }

    private static Registration_SCH__c getRegistration(Id registrationId) {
        List<Registration_SCH__c> found = [
            SELECT Id, Booked_Current_Status__c, Checked_in_Date_Time__c, Product2__r.SCH_Wait_Threshold__c
            FROM Registration_SCH__c
            WHERE Id = :registrationId
            WITH USER_MODE
            LIMIT 1
        ];
        if (found.isEmpty()) {
            throw new Queue_Sch_CustomException('Registration record is not accessible.');
        }
        return found[0];
    }

    private static Boolean hasExceededWait(Registration_SCH__c current) {
        Decimal threshold = current.Product2__r?.SCH_Wait_Threshold__c;
        Boolean isWaiting = current.Booked_Current_Status__c != 'InProgress' && current.Checked_in_Date_Time__c != null;
        if (!isWaiting || threshold == null || threshold <= 0 || !Schema.SObjectType.Registration_SCH__c.fields.Wait_Time_Exceeded__c.isUpdateable()) {
            return false;
        }
        Long waitedMinutes = (System.now().getTime() - current.Checked_in_Date_Time__c.getTime()) / 60000;
        return waitedMinutes >= threshold;
    }

    private static String trimToNull(String value) {
        return String.isBlank(value) ? null : value.trim();
    }

    private static Queue_Sch_CustomException saveFailure(String message, DmlException cause) {
        return new Queue_Sch_CustomException(message + ' ' + cause.getDmlMessage(0));
    }
}

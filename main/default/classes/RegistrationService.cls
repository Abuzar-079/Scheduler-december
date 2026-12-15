/**
 * @description Saves changes to registrations and the attendance and feedback that belong to them. The booking, queue,
 *              attendance and check-in screens call it through their controllers. Records are saved with the access of
 *              the current user.
 */
public with sharing class RegistrationService {

    /**
     * @description Saves a registration that was changed on the queue screen. A failure is raised to the caller, so the
     *              screen never reports a change that was not saved.
     * @param registration Registration with its new values.
     */
    public static void updateRegistration(Registration_SCH__c registration) {
        update as user registration;
    }

    /**
     * @description Cancels registrations together: either all of them or, when one fails, none.
     * @param regIds Ids of the registrations.
     * @param reason Reason entered by the user.
     */
    public static void cancelRegistrations(List<Id> regIds, String reason) {
        List<Registration_SCH__c> regs = [
            SELECT Id, Status__c, Cancellation_Reasons__c
            FROM Registration_SCH__c
            WHERE Id IN :regIds
            WITH USER_MODE
        ];
        for (Registration_SCH__c reg : regs) {
            reg.Status__c = 'Cancelled';
            reg.Cancellation_Reasons__c = reason;
        }
        update as user regs;
    }

    /**
     * @description Saves attendance, updating a record that already exists for the same registration and date.
     * @param records Attendance records to save.
     */
    public static void saveAttendance(List<Attendance__c> records) {
        for (Attendance__c record : records) {
            record.Duplicate_Check__c = record.Registration__c + '_' + String.valueOf(record.Attendance_Date__c);
        }
        upsert as user records Duplicate_Check__c;
    }

    /**
     * @description Marks an attendee as present today. Checking in twice on one day keeps one record.
     * @param registration Registration with its name and event.
     */
    public static void checkIn(Registration_SCH__c registration) {
        String today = String.valueOf(Date.today());
        Attendance__c attendance = new Attendance__c(
            Registration__c = registration.Id,
            Event__c = registration.Event__c,
            Attendance_Date__c = Date.today(),
            Status__c = 'Present',
            Duplicate_Check__c = registration.Id + '_' + today,
            Name = registration.Name + '_' + today
        );
        upsert as user attendance Duplicate_Check__c;
    }

    /**
     * @description Saves the feedback of a registration. Sending it again replaces the previous answer.
     * @param feedback Feedback with its registration, event, rating and comments.
     */
    public static void saveFeedback(Event_Feedback__c feedback) {
        feedback.Duplicate_Check__c = feedback.Registration__c;
        upsert as user feedback Duplicate_Check__c;
    }
}

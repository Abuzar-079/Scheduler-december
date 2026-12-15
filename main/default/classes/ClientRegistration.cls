/**
 * @description Server side of the client registration and attendance screens. The work is done in
 * ClientProfileService, ClientSaveService, AttendanceService, SessionScheduleService, RegistrationService and
 * CheckinTokenService.
 */
public with sharing class ClientRegistration {

    /**
     * @description Returns an empty registration form with its options.
     * @return New form.
     */
    @AuraEnabled
    public static ClientFormData.Container getAllInitDetails() {
        return ClientProfileService.newForm();
    }

    /**
     * @description Loads a contact and its family for the registration form.
     * @param conId Id of the contact.
     * @return Form filled with the contact.
     */
    @AuraEnabled
    public static ClientFormData.Container getContactDetailsEO(String conId) {
        try {
            return ClientProfileService.getDetails(conId);
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    /**
     * @description Saves the main client and the family members entered on the registration form.
     * @param request JSON of the clients, the consent answer and the consent text.
     * @return Form with the saved records, or with errMsg set when the form cannot be saved.
     */
    @AuraEnabled
    public static ClientFormData.Container saveContactsEO(ClientFormData.SaveRequest request) {
        try {
            return ClientSaveService.save(request);
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    /**
     * @description Searches contacts by name, email or mobile phone.
     * @param searchString Text to search for.
     * @return Matching contacts.
     */
    @AuraEnabled
    public static List<ClientFormData.SearchRow> getSearchRecord(String searchString) {
        return ClientProfileService.search(searchString);
    }

    /**
     * @description Returns the consent settings of the organization.
     * @return Consent settings.
     */
    @AuraEnabled
    public static ClientFormData.ConsentSettings getConsentSettings() {
        return ClientProfileService.getConsentSettings();
    }

    /**
     * @description Returns the active events, newest first.
     * @return Up to 100 events.
     */
    @AuraEnabled(cacheable=true)
    public static List<Event__c> getEvents() {
        return [
            SELECT Id, Name, Start_Date__c, End_Date__c, Week_Days__c
            FROM Event__c WHERE Active__c = true WITH USER_MODE ORDER BY Start_Date__c DESC LIMIT 100
        ];
    }

    /**
     * @description Returns the registrations expected at an event on a date.
     * @param eventId Id of the event.
     * @param attendanceDate Date of attendance.
     * @return Registrations.
     */
    @AuraEnabled
    public static List<Registration_SCH__c> getRegistrations(Id eventId, Date attendanceDate) {
        return AttendanceService.getRegistrations(eventId, attendanceDate);
    }

    /**
     * @description Returns the attendance recorded for an event on a date.
     * @param eventId Id of the event.
     * @param attendanceDate Date of attendance.
     * @return Attendance records.
     */
    @AuraEnabled(cacheable=true)
    public static List<Attendance__c> getAttendanceForDate(Id eventId, Date attendanceDate) {
        return [
            SELECT Id, Registration__c, Status__c, Notes__c FROM Attendance__c
            WHERE Registration__r.Event__c = :eventId AND Attendance_Date__c = :attendanceDate WITH USER_MODE
        ];
    }

    /**
     * @description Saves attendance, updating a record that already exists for the same registration and date.
     * @param records Attendance records to save.
     */
    @AuraEnabled
    public static void saveAttendance(List<Attendance__c> records) {
        RegistrationService.saveAttendance(records);
    }

    /**
     * @description Counts attendance by day and status for one week.
     * @param eventId Id of the event.
     * @param weekStart First day of the week.
     * @return Counts by date and status.
     */
    @AuraEnabled(cacheable=true)
    public static Map<String, Map<String, Integer>> getWeeklyAttendanceSummary(Id eventId, Date weekStart) {
        return AttendanceService.getWeeklySummary(eventId, weekStart);
    }

    /**
     * @description Returns the attendance recorded for an event between two dates.
     * @param eventId Id of the event.
     * @param startDate First date, inclusive.
     * @param endDate Last date, inclusive.
     * @return Attendance records.
     */
    @AuraEnabled(cacheable=true)
    public static List<Attendance__c> getAttendanceForDateRange(Id eventId, Date startDate, Date endDate) {
        return [
            SELECT Id, Attendance_Date__c, Status__c, Notes__c, Registration__c, Registration__r.Name,
                Registration__r.Customer_Name__c, Registration__r.Customer_Lastname__c, Registration__r.Customer_Email__c
            FROM Attendance__c
            WHERE Registration__r.Event__c = :eventId AND Attendance_Date__c >= :startDate AND Attendance_Date__c <= :endDate
            WITH USER_MODE
            ORDER BY Attendance_Date__c ASC, Registration__r.Name ASC
        ];
    }

    /**
     * @description Creates the signed token used in the check-in link of an event.
     * @param eventId Id of the event.
     * @return Signed token.
     */
    @AuraEnabled
    public static String generateCheckinToken(Id eventId) {
        return CheckinTokenService.generateToken(eventId);
    }

    /**
     * @description Returns the address of the self check-in page in this org, without a token.
     * @return Page address.
     */
    @AuraEnabled(cacheable=true)
    public static String getCheckinPageUrl() {
        return 'https://' + DomainCreator.getLightningHostname() + '/lightning/n/SelfCheckIn';
    }

    /**
     * @description Tells whether a session can be moved to a date.
     * @param eventId Id of the event.
     * @param onDate Date to check.
     * @return True when no session takes place on that date.
     */
    @AuraEnabled
    public static Boolean checkDateAvailability(Id eventId, Date onDate) {
        return !SessionScheduleService.hasSession(eventId, onDate);
    }

    /**
     * @description Moves one session of an event to another date. Only the event, the two dates and the reason are
     * taken from the request.
     * @param change Session exception with Event__c, Original_Date__c, New_Date__c and Reason__c.
     * @return Id of the saved session exception.
     */
    @AuraEnabled
    public static String rescheduleSession(Session_Exception__c change) {
        try {
            return SessionScheduleService.rescheduleSession(new Session_Exception__c(
                Event__c = change.Event__c,
                Original_Date__c = change.Original_Date__c,
                New_Date__c = change.New_Date__c,
                Reason__c = change.Reason__c
            ));
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    /**
     * @description Returns the cancellation or move that applies to a session.
     * @param eventId Id of the event.
     * @param attendanceDate Date of attendance.
     * @return The change, or null when the session is unchanged.
     */
    @AuraEnabled
    public static AttendanceService.SessionChange getSessionException(Id eventId, Date attendanceDate) {
        return AttendanceService.getSessionChange(eventId, attendanceDate);
    }

    private static AuraHandledException toAuraError(Exception error) {
        AuraHandledException auraError = new AuraHandledException(error.getMessage());
        auraError.setMessage(error.getMessage());
        return auraError;
    }
}

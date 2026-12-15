/**
 * @description Builds the "My Registrations" dashboard shown after self check-in and saves the feedback given on it.
 *              Only registrations of an event are included. Records are read and saved with the access of the
 *              current user.
 */
public with sharing class AttendanceDashboardService {

    /**
     * @description Raised when feedback cannot be saved.
     */
    public class DashboardException extends Exception {}

    /**
     * @description Returns the event registrations of a person with their attendance, streaks, badges and feedback.
     * @param email Email of the person; every registration with this email is included. Takes precedence over
     *        registrationId.
     * @param registrationId Id of one registration, used when no email is given.
     * @return Dashboard figures. Empty when nothing matches.
     */
    public static RegistrationDashboardController.DashboardResult build(String email, String registrationId) {
        RegistrationDashboardController.DashboardResult result = new RegistrationDashboardController.DashboardResult();
        List<Registration_SCH__c> registrations = findRegistrations(email, registrationId);
        if (registrations.isEmpty()) {
            return result;
        }
        Set<Id> registrationIds = new Map<Id, Registration_SCH__c>(registrations).keySet();
        Map<Id, List<Date>> attendedDates = getAttendedDates(registrationIds);
        Map<Id, Event_Feedback__c> feedback = getFeedback(registrationIds);
        result.customerName = registrations[0].Customer_Name__c;
        for (Registration_SCH__c registration : registrations) {
            RegistrationDashboardController.RegistrationSummary summary = toSummary(registration, attendedDates.get(registration.Id));
            addFeedback(summary, feedback.get(registration.Id));
            result.registrations.add(summary);
            result.totalDaysAttended += summary.daysAttended;
            result.bestCurrentStreak = Math.max(result.bestCurrentStreak, summary.currentStreak);
        }
        result.totalRegistrations = result.registrations.size();
        return result;
    }

    /**
     * @description Saves the feedback of a registration for its event. Sending it again replaces the previous answer.
     * @param registrationId Id of the registration.
     * @param rating Rating from 1 to 5.
     * @param comments Optional text.
     */
    public static void saveFeedback(String registrationId, Integer rating, String comments) {
        List<Registration_SCH__c> found = [
            SELECT Id, Event__c FROM Registration_SCH__c WHERE Id = :registrationId AND Event__c != null WITH USER_MODE LIMIT 1
        ];
        if (found.isEmpty()) {
            throw new DashboardException('Missing registration or event.');
        }
        RegistrationService.saveFeedback(new Event_Feedback__c(
            Registration__c = found[0].Id,
            Event__c = found[0].Event__c,
            Rating__c = rating,
            Comments__c = comments
        ));
    }

    private static List<Registration_SCH__c> findRegistrations(String email, String registrationId) {
        if (String.isNotBlank(email)) {
            String normalizedEmail = email.trim().toLowerCase();
            return [
                SELECT Id, Name, Customer_Name__c, Event__c, Event__r.Name, Event__r.Start_Date__c, Event__r.End_Date__c, Event__r.Week_Days__c
                FROM Registration_SCH__c
                WHERE Customer_Email__c = :normalizedEmail AND Event__c != null
                WITH USER_MODE
            ];
        }
        if (String.isNotBlank(registrationId)) {
            return [
                SELECT Id, Name, Customer_Name__c, Event__c, Event__r.Name, Event__r.Start_Date__c, Event__r.End_Date__c, Event__r.Week_Days__c
                FROM Registration_SCH__c
                WHERE Id = :registrationId AND Event__c != null
                WITH USER_MODE
            ];
        }
        return new List<Registration_SCH__c>();
    }

    private static Map<Id, List<Date>> getAttendedDates(Set<Id> registrationIds) {
        Map<Id, List<Date>> datesByRegistration = new Map<Id, List<Date>>();
        for (Id registrationId : registrationIds) {
            datesByRegistration.put(registrationId, new List<Date>());
        }
        for (Attendance__c attendance : [
            SELECT Registration__c, Attendance_Date__c
            FROM Attendance__c
            WHERE Registration__c IN :registrationIds AND Status__c = 'Present'
            WITH USER_MODE
            ORDER BY Attendance_Date__c ASC
        ]) {
            datesByRegistration.get(attendance.Registration__c).add(attendance.Attendance_Date__c);
        }
        return datesByRegistration;
    }

    private static Map<Id, Event_Feedback__c> getFeedback(Set<Id> registrationIds) {
        Map<Id, Event_Feedback__c> feedbackByRegistration = new Map<Id, Event_Feedback__c>();
        for (Event_Feedback__c feedback : [
            SELECT Registration__c, Rating__c, Comments__c FROM Event_Feedback__c WHERE Registration__c IN :registrationIds WITH USER_MODE
        ]) {
            feedbackByRegistration.put(feedback.Registration__c, feedback);
        }
        return feedbackByRegistration;
    }

    private static RegistrationDashboardController.RegistrationSummary toSummary(Registration_SCH__c registration, List<Date> attended) {
        List<Date> scheduled = AttendanceStreaks.getScheduledDates(registration.Event__r);
        RegistrationDashboardController.RegistrationSummary summary = new RegistrationDashboardController.RegistrationSummary();
        summary.registrationId = registration.Id;
        summary.registrationNumber = registration.Name;
        summary.eventId = registration.Event__c;
        summary.eventName = registration.Event__r.Name;
        summary.scheduledSoFar = scheduled.size();
        summary.daysAttended = attended.size();
        summary.attendancePct = scheduled.isEmpty() ? 0 : (Decimal.valueOf(attended.size()) / scheduled.size() * 100).setScale(0);
        summary.currentStreak = AttendanceStreaks.getCurrentStreak(scheduled, attended);
        summary.longestStreak = AttendanceStreaks.getLongestStreak(scheduled, attended);
        summary.lastAttendedDate = attended.isEmpty() ? null : attended[attended.size() - 1];
        summary.badges = AttendanceStreaks.getBadges(summary);
        return summary;
    }

    private static void addFeedback(RegistrationDashboardController.RegistrationSummary summary, Event_Feedback__c feedback) {
        summary.feedbackSubmitted = feedback != null;
        if (feedback != null) {
            summary.existingRating = Integer.valueOf(feedback.Rating__c);
            summary.existingComments = feedback.Comments__c;
        }
    }
}

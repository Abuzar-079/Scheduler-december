/**
 * @description Server side of the self check-in page and the "My Registrations" dashboard shown after it: checks
 *              check-in tokens, checks attendees in, shows their attendance streaks and badges, and saves their
 *              feedback. The dashboard is built by AttendanceDashboardService.
 */
public with sharing class RegistrationDashboardController {

    /**
     * @description Badge earned through attendance.
     */
    public class Badge {
        @AuraEnabled public String label;
        @AuraEnabled public String icon;
        @AuraEnabled public String variant;

        /**
         * @description Creates a badge.
         * @param label Text of the badge.
         * @param icon Lightning utility icon, such as utility:check.
         * @param variant Colour of the badge: success, warning or inverse.
         */
        public Badge(String label, String icon, String variant) {
            this.label = label;
            this.icon = icon;
            this.variant = variant;
        }
    }

    /**
     * @description One registration with its attendance figures and the feedback given.
     */
    public class RegistrationSummary {
        @AuraEnabled public String registrationId;
        @AuraEnabled public String registrationNumber;
        @AuraEnabled public String eventId;
        @AuraEnabled public String eventName;
        @AuraEnabled public Integer scheduledSoFar;
        @AuraEnabled public Integer daysAttended;
        @AuraEnabled public Decimal attendancePct;
        @AuraEnabled public Integer currentStreak;
        @AuraEnabled public Integer longestStreak;
        @AuraEnabled public Date lastAttendedDate;
        @AuraEnabled public List<Badge> badges;
        @AuraEnabled public Boolean feedbackSubmitted;
        @AuraEnabled public Integer existingRating;
        @AuraEnabled public String existingComments;
    }

    /**
     * @description Data of the registration dashboard.
     */
    public class DashboardResult {
        @AuraEnabled public String customerName;
        @AuraEnabled public Integer totalRegistrations;
        @AuraEnabled public Integer totalDaysAttended = 0;
        @AuraEnabled public Integer bestCurrentStreak = 0;
        @AuraEnabled public List<RegistrationSummary> registrations = new List<RegistrationSummary>();
    }

    /**
     * @description Loads the dashboard of a person.
     * @param email Email of the person; every event registration with this email is shown. Takes precedence over
     *        registrationId.
     * @param registrationId Id of one registration, used when no email is given.
     * @return Data of the registration dashboard. Empty when nothing matches.
     */
    @AuraEnabled
    public static DashboardResult getDashboard(String email, String registrationId) {
        return AttendanceDashboardService.build(email, registrationId);
    }

    /**
     * @description Saves the feedback of a registration for its event. Sending it again replaces the previous answer.
     * @param registrationId Id of the registration.
     * @param rating Rating from 1 to 5.
     * @param comments Optional text.
     */
    @AuraEnabled
    public static void submitFeedback(String registrationId, Integer rating, String comments) {
        if (String.isBlank(registrationId)) {
            throw toAuraError('Missing registration or event.');
        }
        if (rating == null || rating < 1 || rating > 5) {
            throw toAuraError('Rating must be between 1 and 5.');
        }
        try {
            AttendanceDashboardService.saveFeedback(registrationId, rating, comments);
        } catch (Exception e) {
            throw toAuraError('Could not save your feedback: ' + e.getMessage());
        }
    }

    /**
     * @description Checks a check-in token.
     * @param token Signed check-in token.
     * @return Result of the check and the event it belongs to.
     */
    @AuraEnabled
    public static Map<String, Object> validateCheckinToken(String token) {
        Map<String, Object> validation = CheckinTokenService.validateToken(token);
        if (!(Boolean) validation.get('valid')) {
            return validation;
        }
        Id eventId = (Id) validation.get('eventId');
        List<Event__c> events = [SELECT Id, Name FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1];
        if (events.isEmpty()) {
            validation.put('valid', false);
            validation.put('reason', 'Event not found for ID: ' + eventId);
            return validation;
        }
        validation.put('eventName', events[0].Name);
        return validation;
    }

    /**
     * @description Checks an attendee in with a token.
     * @param token Signed check-in token.
     * @param email Email address of the attendee.
     * @return Result of the check-in.
     */
    @AuraEnabled
    public static Map<String, Object> processCheckin(String token, String email) {
        Map<String, Object> result = new Map<String, Object>{ 'success' => false };
        Map<String, Object> validation = CheckinTokenService.validateToken(token);
        if (!(Boolean) validation.get('valid')) {
            result.put('message', 'Invalid or expired QR code.');
            return result;
        }
        Id eventId = (Id) validation.get('eventId');
        String normalizedEmail = String.isBlank(email) ? '' : email.trim().toLowerCase();
        List<Registration_SCH__c> registrations = [
            SELECT Id, Name, Customer_Name__c, Event__c
            FROM Registration_SCH__c
            WHERE Event__c = :eventId AND Customer_Email__c = :normalizedEmail
            WITH USER_MODE
            LIMIT 1
        ];
        if (registrations.isEmpty()) {
            result.put('message', 'No registration found for this email and event.');
            return result;
        }
        Registration_SCH__c registration = registrations[0];
        try {
            RegistrationService.checkIn(registration);
            result.put('success', true);
            result.put('message', 'Welcome, ' + registration.Customer_Name__c + '! You\'re checked in.');
            result.put('registrantName', registration.Customer_Name__c);
        } catch (Exception e) {
            result.put('message', 'Check-in failed: ' + e.getMessage());
        }
        return result;
    }

    private static AuraHandledException toAuraError(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }
}

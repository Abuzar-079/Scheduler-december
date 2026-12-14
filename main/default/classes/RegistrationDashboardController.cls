// Code-style metrics are accepted for this class: its @AuraEnabled methods and their data shapes are the contract with the Lightning components. No security rule is suppressed.
/**
* Aggregates a registrant's registrations across events and computes
* attendance streaks + gamification badges for the "My Registrations"
* dashboard shown right after self check-in.
*
* NOTE ON ASSUMED FIELD NAMES (adjust to match your actual schema):
*   Event__c.Start_Date__c / End_Date__c  -> event's scheduled window
*   Event__c.Week_Days__c                 -> semicolon-separated 3-letter
*                                             day abbrevs, e.g. "Mon;Wed;Fri"
*                                             (same pattern already used in
*                                             EventAttendanceTracker)
*/
@SuppressWarnings('PMD.CognitiveComplexity,PMD.CyclomaticComplexity,PMD.ExcessiveParameterList,PMD.NcssCount')
public without sharing class RegistrationDashboardController {

    // ---------------------------------------------------------------
    // Wrapper classes
    // ---------------------------------------------------------------

    /**
     * @description Badge earned through attendance.
     */
    public class Badge {
        @AuraEnabled public String label;
        @AuraEnabled public String icon;      // lightning utility icon name
        @AuraEnabled public String variant;   // success | warning | inverse
    }

    /**
     * @description One registration with its attendance figures.
     */
    public class RegistrationSummary {
        @AuraEnabled public String registrationId;
        @AuraEnabled public String registrationNumber; // Registration_SCH__c.Name
        @AuraEnabled public String eventId;
        @AuraEnabled public String eventName;
        @AuraEnabled public Integer scheduledSoFar;
        @AuraEnabled public Integer daysAttended;
        @AuraEnabled public Decimal attendancePct;
        @AuraEnabled public Integer currentStreak;
        @AuraEnabled public Integer longestStreak;
        @AuraEnabled public Date lastAttendedDate;
        @AuraEnabled public List<Badge> badges;

        // Post-event survey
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
        @AuraEnabled public Integer totalDaysAttended;
        @AuraEnabled public Integer bestCurrentStreak;
        @AuraEnabled public List<RegistrationSummary> registrations;
    }

    private class StreakResult {
        Integer scheduledSoFar = 0;
        Integer currentStreak  = 0;
        Integer longestStreak  = 0;
    }

    // ---------------------------------------------------------------
    // Entry point
    // ---------------------------------------------------------------

    /**
     * @description Loads the dashboard. Pass either email (preferred — pulls every registration tied to that
     *              person across all events) or a single registrationId as a fallback.
     * @param email Email address of the attendee.
     * @param registrationId Id of the registration.
     * @return Data of the registration dashboard.
     */
    @AuraEnabled
    public static DashboardResult getDashboard(String email, String registrationId) {
        DashboardResult result   = new DashboardResult();
        result.registrations     = new List<RegistrationSummary>();
        result.totalDaysAttended = 0;
        result.bestCurrentStreak = 0;

        if (String.isBlank(email) && String.isBlank(registrationId)) {
            return result;
        }

        List<Registration_SCH__c> regs;
        if (String.isNotBlank(email)) {
            regs = [
                SELECT Id, Name, Customer_Name__c, Customer_Email__c, Event__c,
                Event__r.Name, Event__r.Start_Date__c, Event__r.End_Date__c, Event__r.Week_Days__c
                FROM Registration_SCH__c
                WHERE Customer_Email__c = :email.trim().toLowerCase() WITH USER_MODE
            ];
        } else {
            regs = [
                SELECT Id, Name, Customer_Name__c, Customer_Email__c, Event__c,
                Event__r.Name, Event__r.Start_Date__c, Event__r.End_Date__c, Event__r.Week_Days__c
                FROM Registration_SCH__c
                WHERE Id = :registrationId WITH USER_MODE
            ];
        }

        if (regs.isEmpty()) {
            return result;
        }

        result.customerName = regs[0].Customer_Name__c;

        Set<Id> regIds = new Map<Id, Registration_SCH__c>(regs).keySet();

        Map<Id, List<Date>> attendanceByReg = new Map<Id, List<Date>>();
        for (Attendance__c att : [
            SELECT Registration__c, Attendance_Date__c
            FROM Attendance__c
            WHERE Registration__c IN :regIds
            AND   Status__c = 'Present'
            WITH USER_MODE
            ORDER BY Attendance_Date__c ASC
        ]) {
            if (!attendanceByReg.containsKey(att.Registration__c)) {
                attendanceByReg.put(att.Registration__c, new List<Date>());
            }
            attendanceByReg.get(att.Registration__c).add(att.Attendance_Date__c);
        }

        // One feedback record per registration (Duplicate_Check__c = Registration__c Id)
        Map<Id, Event_Feedback__c> feedbackByReg = new Map<Id, Event_Feedback__c>();
        for (Event_Feedback__c fb : [
            SELECT Registration__c, Rating__c, Comments__c
            FROM Event_Feedback__c
            WHERE Registration__c IN :regIds WITH USER_MODE
        ]) {
            feedbackByReg.put(fb.Registration__c, fb);
        }

        for (Registration_SCH__c reg : regs) {
            RegistrationSummary summary = new RegistrationSummary();
            summary.registrationId     = reg.Id;
            summary.registrationNumber = reg.Name;
            summary.eventId            = reg.Event__c;
            summary.eventName          = reg.Event__r.Name;

            List<Date> attendedDates = attendanceByReg.containsKey(reg.Id)
                ? attendanceByReg.get(reg.Id)
                : new List<Date>();

            Date eventStartDate = reg.Event__r.Start_Date__c != null ? reg.Event__r.Start_Date__c.date() : null;
            Date eventEndDate   = reg.Event__r.End_Date__c   != null ? reg.Event__r.End_Date__c.date()   : null;

            List<Date> scheduledDates = buildScheduledDates(
                eventStartDate,
                eventEndDate,
                reg.Event__r.Week_Days__c
            );

            StreakResult streaks = computeStreaks(scheduledDates, attendedDates);

            summary.scheduledSoFar   = streaks.scheduledSoFar;
            summary.daysAttended     = attendedDates.size();
            summary.attendancePct    = streaks.scheduledSoFar > 0
                ? (Decimal.valueOf(attendedDates.size()) / streaks.scheduledSoFar * 100).setScale(0)
                : 0;
            summary.currentStreak    = streaks.currentStreak;
            summary.longestStreak    = streaks.longestStreak;
            summary.lastAttendedDate = attendedDates.isEmpty() ? null : attendedDates[attendedDates.size() - 1];
            summary.badges           = buildBadges(summary);

            Event_Feedback__c fb = feedbackByReg.get(reg.Id);
            summary.feedbackSubmitted = fb != null;
            summary.existingRating    = fb != null ? Integer.valueOf(fb.Rating__c) : null;
            summary.existingComments  = fb != null ? fb.Comments__c : null;

            result.registrations.add(summary);
            result.totalDaysAttended += summary.daysAttended;
            if (summary.currentStreak > result.bestCurrentStreak) {
                result.bestCurrentStreak = summary.currentStreak;
            }
        }

        result.totalRegistrations = result.registrations.size();
        return result;
    }

    /**
     * @description Upserts a single feedback record per registration (one survey per
     *              registration — resubmitting overwrites the previous answer).
     * @param registrationId Id of the registration.
     * @param eventId Id of the event.
     * @param rating Rating from 1 to 5.
     * @param comments Optional free text.
     */
    @AuraEnabled
    public static void submitFeedback(String registrationId, String eventId, Integer rating, String comments) {
        if (String.isBlank(registrationId) || String.isBlank(eventId)) {
            throw new AuraHandledException('Missing registration or event.');
        }
        if (rating == null || rating < 1 || rating > 5) {
            throw new AuraHandledException('Rating must be between 1 and 5.');
        }

        Event_Feedback__c fb = new Event_Feedback__c(
            Registration__c = registrationId,
            Event__c        = eventId,
            Rating__c       = rating,
            Comments__c     = comments,
            Duplicate_Check__c   = registrationId
        );

        try {
            upsert as user fb Duplicate_Check__c;
        } catch (Exception e) {
            throw new AuraHandledException('Could not save your feedback: ' + e.getMessage());
        }
    }

    // ---------------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------------

    // Builds every scheduled occurrence between start/end that matches the
    // event's Week_Days__c pattern, capped at today (future dates don't
    // count against the streak yet).
    private static List<Date> buildScheduledDates(Date startDate, Date endDate, String weekDays) {
        List<Date> dates = new List<Date>();
        if (startDate == null) {
            return dates;
        }

        Date cappedEnd = (endDate == null || endDate > Date.today()) ? Date.today() : endDate;
        if (cappedEnd < startDate) {
            return dates;
        }

        Set<String> allowedDays = new Set<String>();
        if (String.isNotBlank(weekDays)) {
            for (String d : weekDays.split(';')) {
                allowedDays.add(d.trim().toLowerCase());
            }
        }

        for (Date d = startDate; d <= cappedEnd; d = d.addDays(1)) {
            if (allowedDays.isEmpty() || allowedDays.contains(dayOfWeekLabel(d))) {
                dates.add(d);
            }
        }
        return dates;
    }

    private static String dayOfWeekLabel(Date d) {
        Datetime dt = Datetime.newInstance(d, Time.newInstance(0, 0, 0, 0));
        return dt.format('EEE').toLowerCase();
    }

    private static StreakResult computeStreaks(List<Date> scheduledDates, List<Date> attendedDates) {
        StreakResult r = new StreakResult();
        r.scheduledSoFar = scheduledDates.size();
        if (scheduledDates.isEmpty()) {
            return r;
        }

        Set<Date> attendedSet = new Set<Date>(attendedDates);

        Integer running = 0;
        Integer longest = 0;
        for (Date d : scheduledDates) {
            if (attendedSet.contains(d)) {
                running++;
                if (running > longest) {
                    longest = running;
                }
            } else {
                running = 0;
            }
        }
        longest = Math.max(longest, running);

        // Current streak = consecutive attended days ending at the most
        // recent scheduled date; breaks the moment we hit a missed day
        // walking backward from today.
        Integer current = 0;
        for (Integer i = scheduledDates.size() - 1; i >= 0; i--) {
            if (attendedSet.contains(scheduledDates[i])) {
                current++;
            } else {
                break;
            }
        }

        r.currentStreak = current;
        r.longestStreak = longest;
        return r;
    }

    private static List<Badge> buildBadges(RegistrationSummary s) {
        List<Badge> badges = new List<Badge>();

        if (s.daysAttended >= 1) {
            badges.add(makeBadge('First Check-in', 'utility:check', 'success'));
        }
        if (s.currentStreak >= 3) {
            badges.add(makeBadge('3-Day Streak', 'utility:favorite', 'warning'));
        }
        if (s.currentStreak >= 7) {
            badges.add(makeBadge('7-Day Streak', 'utility:trending', 'warning'));
        }
        if (s.currentStreak >= 14) {
            badges.add(makeBadge('14-Day Streak', 'utility:trophy', 'inverse'));
        }
        if (s.currentStreak >= 30) {
            badges.add(makeBadge('30-Day Streak', 'utility:world', 'inverse'));
        }
        if (s.scheduledSoFar > 0 && s.daysAttended == s.scheduledSoFar) {
            badges.add(makeBadge('Perfect Attendance', 'utility:like', 'success'));
        }
        return badges;
    }

    private static Badge makeBadge(String label, String icon, String variant) {
        Badge b = new Badge();
        b.label   = label;
        b.icon    = icon;
        b.variant = variant;
        return b;
    }

    /**
     * @description Checks a check-in token.
     * @param token Signed check-in token.
     * @return Result of the check and the event it belongs to.
     */
    @AuraEnabled
    public static Map<String, Object> validateCheckinToken(String token) {
        Map<String, Object> validation = ClientRegistration.validateToken(token);
        if (!(Boolean)validation.get('valid')) {
            return validation;
        }

        Id eventId = (Id)validation.get('eventId');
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

            // Re-validate token
            Map<String, Object> validation = ClientRegistration.validateToken(token);
        if (!(Boolean)validation.get('valid')) {
            result.put('message', 'Invalid or expired QR code.');
            return result;
        }

        Id eventId = (Id)validation.get('eventId');
        String today = String.valueOf(Date.today());

        // Find registration by email + event
        List<Registration_SCH__c> regs = [
            SELECT Id, Name, Customer_Name__c
            FROM Registration_SCH__c
            WHERE Event__c        = :eventId
            AND   Customer_Email__c = :email.trim().toLowerCase()
            WITH USER_MODE
            LIMIT 1
        ];

        if (regs.isEmpty()) {
            result.put('message', 'No registration found for this email and event.');
            return result;
        }

        Registration_SCH__c reg = regs[0];

        // Upsert attendance
        Attendance__c att = new Attendance__c(
            Registration__c    = reg.Id,
            Event__c           = eventId,
            Attendance_Date__c = Date.today(),
            Status__c          = 'Present',
            Duplicate_Check__c      = reg.Id + '_' + today,
            Name               = reg.Name + '_' + today
        );

        try {
            upsert as user att Duplicate_Check__c;
            result.put('success',      true);
            result.put('message',      'Welcome, ' + reg.Customer_Name__c + '! You\'re checked in.');
            result.put('registrantName', reg.Customer_Name__c);
        } catch (Exception e) {
            result.put('message', 'Check-in failed: ' + e.getMessage());
        }
        return result;
    }
}

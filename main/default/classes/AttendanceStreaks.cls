/**
 * @description Attendance figures of one registration: the session days scheduled so far, the attendance streaks and
 *              the badges earned. Session days run from the event's start date to its end date or today, whichever
 *              comes first, on the week days in Week_Days__c (for example Mon;Wed;Fri; every day when it is blank).
 */
public with sharing class AttendanceStreaks {

    /**
     * @description Returns the session days of an event from its start up to today.
     * @param evt Event with Start_Date__c, End_Date__c and Week_Days__c.
     * @return Session days in date order. Empty when the event has not started.
     */
    public static List<Date> getScheduledDates(Event__c evt) {
        List<Date> dates = new List<Date>();
        if (evt.Start_Date__c == null) {
            return dates;
        }
        Date lastDay = evt.End_Date__c == null || evt.End_Date__c.date() > Date.today() ? Date.today() : evt.End_Date__c.date();
        Set<String> weekDays = toWeekDays(evt.Week_Days__c);
        for (Date day = evt.Start_Date__c.date(); day <= lastDay; day = day.addDays(1)) {
            if (weekDays.isEmpty() || weekDays.contains(EventScheduleDays.getDayName(day).toLowerCase())) {
                dates.add(day);
            }
        }
        return dates;
    }

    /**
     * @description Returns the longest run of session days attended without a miss.
     * @param scheduled Session days in date order.
     * @param attended Days the attendee was present.
     * @return Number of days in the longest run.
     */
    public static Integer getLongestStreak(List<Date> scheduled, List<Date> attended) {
        Set<Date> attendedDays = new Set<Date>(attended);
        Integer running = 0;
        Integer longest = 0;
        for (Date day : scheduled) {
            running = attendedDays.contains(day) ? running + 1 : 0;
            longest = Math.max(longest, running);
        }
        return longest;
    }

    /**
     * @description Returns the run of session days attended that ends with the latest session day.
     * @param scheduled Session days in date order.
     * @param attended Days the attendee was present.
     * @return Number of days in the current run; 0 when the latest session day was missed.
     */
    public static Integer getCurrentStreak(List<Date> scheduled, List<Date> attended) {
        Set<Date> attendedDays = new Set<Date>(attended);
        Integer current = 0;
        for (Integer index = scheduled.size() - 1; index >= 0 && attendedDays.contains(scheduled[index]); index--) {
            current++;
        }
        return current;
    }

    /**
     * @description Returns the badges earned: first check-in, streaks of 3, 7, 14 and 30 days, and perfect attendance.
     * @param summary Attendance figures of the registration.
     * @return Badges in the order they are earned.
     */
    public static List<RegistrationDashboardController.Badge> getBadges(RegistrationDashboardController.RegistrationSummary summary) {
        List<RegistrationDashboardController.Badge> badges = new List<RegistrationDashboardController.Badge>();
        if (summary.daysAttended >= 1) {
            badges.add(new RegistrationDashboardController.Badge('First Check-in', 'utility:check', 'success'));
        }
        if (summary.currentStreak >= 3) {
            badges.add(new RegistrationDashboardController.Badge('3-Day Streak', 'utility:favorite', 'warning'));
        }
        if (summary.currentStreak >= 7) {
            badges.add(new RegistrationDashboardController.Badge('7-Day Streak', 'utility:trending', 'warning'));
        }
        if (summary.currentStreak >= 14) {
            badges.add(new RegistrationDashboardController.Badge('14-Day Streak', 'utility:trophy', 'inverse'));
        }
        if (summary.currentStreak >= 30) {
            badges.add(new RegistrationDashboardController.Badge('30-Day Streak', 'utility:world', 'inverse'));
        }
        if (summary.scheduledSoFar > 0 && summary.daysAttended == summary.scheduledSoFar) {
            badges.add(new RegistrationDashboardController.Badge('Perfect Attendance', 'utility:like', 'success'));
        }
        return badges;
    }

    private static Set<String> toWeekDays(String weekDays) {
        Set<String> days = new Set<String>();
        for (String day : String.isBlank(weekDays) ? new List<String>() : weekDays.split(';')) {
            days.add(day.trim().toLowerCase());
        }
        return days;
    }
}

/**
 * @description Read side of the attendance screens: who is expected on a day, the weekly counts and whether a
 * session was cancelled or moved. Every query runs in user mode.
 */
public with sharing class AttendanceService {

    private static final List<String> STATUSES = new List<String>{ 'Present', 'Absent', 'Late', 'Unmarked' };

    /**
     * @description Cancellation or move of one session.
     */
    public class SessionChange {
        /**
         * @description Cancelled, Rescheduled or Added.
         */
        @AuraEnabled public String exceptionType { get; set; }
        /**
         * @description Original date of the session.
         */
        @AuraEnabled public Date originalDate { get; set; }
        /**
         * @description New date of the session.
         */
        @AuraEnabled public Date newDate { get; set; }
        /**
         * @description Reason for the change.
         */
        @AuraEnabled public String reason { get; set; }
    }

    /**
     * @description Returns the registrations expected at an event on a date. There are none when the session of that
     * day was cancelled or moved away, or when the day is not a session day and no session was moved to it.
     * @param eventId Id of the event.
     * @param onDate Date of attendance.
     * @return Registrations that cover the date.
     */
    public static List<Registration_SCH__c> getRegistrations(Id eventId, Date onDate) {
        if (eventId == null || onDate == null || !isSessionDay(eventId, onDate)) {
            return new List<Registration_SCH__c>();
        }
        DateTime dayStart = DateTime.newInstance(onDate, Time.newInstance(0, 0, 0, 0));
        DateTime dayEnd = DateTime.newInstance(onDate, Time.newInstance(23, 59, 59, 0));
        return [
            SELECT Id, Name, Customer_Name__c, Customer_Lastname__c, Customer_Email__c, Booked_Current_Status__c
            FROM Registration_SCH__c
            WHERE Event__c = :eventId AND Registration_Time__c <= :dayEnd AND End_Time__c >= :dayStart
            WITH USER_MODE
        ];
    }

    /**
     * @description Counts attendance by day and status for the seven days from the given date.
     * @param eventId Id of the event.
     * @param weekStart First day of the week.
     * @return Counts of Present, Absent, Late and Unmarked by date.
     */
    public static Map<String, Map<String, Integer>> getWeeklySummary(Id eventId, Date weekStart) {
        Map<String, Map<String, Integer>> summary = new Map<String, Map<String, Integer>>();
        for (Integer offset = 0; offset < 7; offset++) {
            summary.put(String.valueOf(weekStart.addDays(offset)), newCounts());
        }
        Date weekEnd = weekStart.addDays(6);
        for (Attendance__c attendance : [
            SELECT Attendance_Date__c, Status__c FROM Attendance__c
            WHERE Registration__r.Event__c = :eventId AND Attendance_Date__c >= :weekStart AND Attendance_Date__c <= :weekEnd
            WITH USER_MODE
        ]) {
            Map<String, Integer> counts = summary.get(String.valueOf(attendance.Attendance_Date__c));
            String status = attendance.Status__c == null ? 'Unmarked' : attendance.Status__c;
            if (counts.containsKey(status)) {
                counts.put(status, counts.get(status) + 1);
            }
        }
        return summary;
    }

    /**
     * @description Returns the cancellation or move that applies to a session date: first one that moved the session
     * away from the date, then one that moved or added a session to it.
     * @param eventId Id of the event.
     * @param onDate Date of attendance.
     * @return The change, or null when the session is unchanged or no event or date is given.
     */
    public static SessionChange getSessionChange(Id eventId, Date onDate) {
        if (eventId == null || onDate == null) {
            return null;
        }
        List<Session_Exception__c> changes = getMovedAway(eventId, onDate);
        if (changes.isEmpty()) {
            changes = getMovedTo(eventId, onDate);
        }
        return changes.isEmpty() ? null : toSessionChange(changes[0]);
    }

    private static Boolean isSessionDay(Id eventId, Date onDate) {
        if (!getMovedAway(eventId, onDate).isEmpty()) {
            return false;
        }
        Event__c event = [SELECT Id, Week_Days__c FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1];
        if (event.Week_Days__c == null) {
            return false;
        }
        return isWeekDay(event.Week_Days__c, onDate) || !getMovedTo(eventId, onDate).isEmpty();
    }

    private static Boolean isWeekDay(String weekDays, Date onDate) {
        String dayName = DateTime.newInstance(onDate, Time.newInstance(0, 0, 0, 0)).format('EEE');
        Set<String> days = new Set<String>();
        for (String day : weekDays.split(';')) {
            days.add(day.trim());
        }
        return days.contains(dayName);
    }

    private static List<Session_Exception__c> getMovedAway(Id eventId, Date onDate) {
        return [
            SELECT Exception_Type__c, Original_Date__c, New_Date__c, Reason__c FROM Session_Exception__c
            WHERE Event__c = :eventId AND Original_Date__c = :onDate AND Exception_Type__c IN ('Cancelled', 'Rescheduled')
            WITH USER_MODE LIMIT 1
        ];
    }

    private static List<Session_Exception__c> getMovedTo(Id eventId, Date onDate) {
        return [
            SELECT Exception_Type__c, Original_Date__c, New_Date__c, Reason__c FROM Session_Exception__c
            WHERE Event__c = :eventId AND New_Date__c = :onDate AND Exception_Type__c IN ('Rescheduled', 'Added')
            WITH USER_MODE LIMIT 1
        ];
    }

    private static SessionChange toSessionChange(Session_Exception__c record) {
        SessionChange change = new SessionChange();
        change.exceptionType = record.Exception_Type__c;
        change.originalDate = record.Original_Date__c;
        change.newDate = record.New_Date__c;
        change.reason = record.Reason__c;
        return change;
    }

    private static Map<String, Integer> newCounts() {
        Map<String, Integer> counts = new Map<String, Integer>();
        for (String status : STATUSES) {
            counts.put(status, 0);
        }
        return counts;
    }
}

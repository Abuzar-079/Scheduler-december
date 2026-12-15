/**
 * @description Looks up and moves the sessions of an event for the attendance screens. Records are saved with the access
 *              of the current user.
 */
public with sharing class SessionScheduleService {

    private static final Integer MAX_NAME_LENGTH = 80;

    /**
     * @description Raised when a session cannot be moved.
     */
    public class ScheduleException extends Exception {}

    /**
     * @description Tells whether a session of an event takes place on a date.
     * @param eventId Id of the event.
     * @param onDate Date to check.
     * @return True for a regular session day that was not cancelled or moved, and for a day a session was moved to.
     */
    public static Boolean hasSession(Id eventId, Date onDate) {
        // Something already moved TO this date (Rescheduled or Added)
        List<Session_Exception__c> movedTo = [
            SELECT Id FROM Session_Exception__c
            WHERE Event__c = :eventId
            AND New_Date__c = :onDate
            AND Exception_Type__c IN ('Rescheduled', 'Added')
            WITH USER_MODE
            LIMIT 1
        ];
        if (!movedTo.isEmpty()) {
            return true;
        }

        // Is this a normal weekly class day, and NOT cancelled/moved away?
        Event__c evt = [SELECT Week_Days__c FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1];
        if (evt.Week_Days__c == null || !isWeekDay(evt.Week_Days__c, onDate)) {
            return false;
        }
        List<Session_Exception__c> movedAway = [
            SELECT Id FROM Session_Exception__c
            WHERE Event__c = :eventId
            AND Original_Date__c = :onDate
            AND Exception_Type__c IN ('Cancelled', 'Rescheduled')
            WITH USER_MODE
            LIMIT 1
        ];
        return movedAway.isEmpty();
    }

    /**
     * @description Moves one session of an event to another date.
     * @param move Session exception with the event, the original and the new date and the reason.
     * @return Id of the saved session exception.
     */
    public static Id rescheduleSession(Session_Exception__c move) {
        if (move.Event__c == null || move.Original_Date__c == null || move.New_Date__c == null) {
            throw new ScheduleException('Event, original date and new date are all required.');
        }
        Event__c evt = [SELECT Name, Start_Date__c, End_Date__c FROM Event__c WHERE Id = :move.Event__c WITH USER_MODE LIMIT 1];
        if (!isWithinEvent(evt, move.New_Date__c)) {
            throw new ScheduleException('The new date must fall within the event\'s active dates.');
        }
        if (hasSession(move.Event__c, move.New_Date__c)) {
            throw new ScheduleException('That date already has a session scheduled. Please pick a different date.');
        }
        move.Exception_Type__c = 'Rescheduled';
        move.Name = getSessionName(evt.Name, move.New_Date__c);
        insert as user move;
        return move.Id;
    }

    private static Boolean isWithinEvent(Event__c evt, Date onDate) {
        return (evt.Start_Date__c == null || onDate >= evt.Start_Date__c)
            && (evt.End_Date__c == null || onDate <= evt.End_Date__c);
    }

    private static Boolean isWeekDay(String weekDays, Date onDate) {
        String selectedDay = DateTime.newInstance(onDate, Time.newInstance(0, 0, 0, 0)).format('EEE');
        for (String day : weekDays.split(';')) {
            if (day.trim().equals(selectedDay)) {
                return true;
            }
        }
        return false;
    }

    private static String getSessionName(String eventName, Date onDate) {
        String suffix = ' - ' + String.valueOf(onDate.day()).leftPad(2, '0') + '-'
            + String.valueOf(onDate.month()).leftPad(2, '0') + '-' + String.valueOf(onDate.year());
        Integer maxLength = MAX_NAME_LENGTH - suffix.length();
        return (eventName.length() > maxLength ? eventName.substring(0, maxLength - 3) + '...' : eventName) + suffix;
    }
}

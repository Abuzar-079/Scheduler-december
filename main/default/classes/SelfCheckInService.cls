/**
 * @description Data of the self check-in and check-out screen: the events open for check-in now, their zones and
 *              registrations, and the changes that check registrations in or out. Records are read with the access of
 *              the current user.
 */
public with sharing class SelfCheckInService {

    /**
     * @description Status of a registration whose attendee has arrived.
     */
    public static final String CHECKED_IN = 'Checked In';

    /**
     * @description Status of a registration whose attendee has left.
     */
    public static final String CHECKED_OUT = 'Checked Out';

    /**
     * @description Raised when a check-in or check-out cannot be completed.
     */
    public class CheckInException extends Exception {}

    /**
     * @description Returns the active events that run today and are open for check-in now: check-in has started and
     *              the event has not ended, comparing hours and minutes in the time zone of the user.
     * @param eventName Text to look for in the event name; every event when blank.
     * @return Open events, most recently changed first.
     */
    public static List<Event__c> getOpenEvents(String eventName) {
        DateTime nowTime = System.now();
        String dayName = EventScheduleDays.getDayName(nowTime.date());
        String namePattern = toPattern(eventName);
        List<Event__c> openEvents = new List<Event__c>();
        for (Event__c evt : [
            SELECT Id, Name, Start_Date__c, End_Date__c, Event_Location__c, Event_Location__r.Name, Event_Type__c, User__c,
                User__r.Name, Week_Days__c, Available_Registrations__c, Picture__c, Description__c, Check_In_Start_Time__c,
                Check_In_End_Time__c
            FROM Event__c
            WHERE Week_Days__c INCLUDES (:dayName) AND Event_Status__c = 'Active' AND Start_Date__c <= :nowTime
                AND End_Date__c >= :nowTime AND Check_In_Start_Time__c <= :nowTime AND Name LIKE :namePattern
            WITH USER_MODE
            ORDER BY LastModifiedDate DESC
        ]) {
            if (minuteOfDay(evt.Check_In_Start_Time__c) <= minuteOfDay(nowTime) && minuteOfDay(evt.End_Date__c) >= minuteOfDay(nowTime)) {
                openEvents.add(evt);
            }
        }
        return openEvents;
    }

    /**
     * @description Loads an event.
     * @param eventId Id of the event.
     * @return Event with its dates, location and week days.
     */
    public static Event__c getEvent(String eventId) {
        List<Event__c> events = [
            SELECT Id, Name, Start_Date__c, End_Date__c, Event_Location__c, Event_Location__r.Name, Available_Registrations__c, Week_Days__c
            FROM Event__c
            WHERE Id = :eventId
            WITH USER_MODE
            LIMIT 1
        ];
        if (events.isEmpty()) {
            throw new CheckInException('Event not found.');
        }
        return events[0];
    }

    /**
     * @description Tells whether an event runs on today's week day.
     * @param evt Event with Week_Days__c.
     * @return True when today's week day is one of the event's week days.
     */
    public static Boolean runsToday(Event__c evt) {
        return String.isNotBlank(evt.Week_Days__c) && evt.Week_Days__c.contains(EventScheduleDays.getDayName(System.now().date()));
    }

    /**
     * @description Returns the active zones of an event.
     * @param eventId Id of the event.
     * @return Active zones.
     */
    public static List<Event_Zone__c> getActiveZones(Id eventId) {
        return [
            SELECT Id, Name, Event__c, Status__c
            FROM Event_Zone__c
            WHERE Event__c = :eventId AND Status__c = 'Active'
            WITH USER_MODE
        ];
    }

    /**
     * @description Returns the registrations of an event made from its start on, that have an email and a status.
     * @param evt Event with Start_Date__c.
     * @param searchText Text to look for in the registration number, first name or last name; every registration when
     *        blank.
     * @return Registrations, most recently changed first.
     */
    public static List<Registration_SCH__c> getRegistrations(Event__c evt, String searchText) {
        Id eventId = evt.Id;
        DateTime startTime = evt.Start_Date__c;
        String searchPattern = toPattern(searchText);
        return [
            SELECT Id, Name, Contact__c, Event__c, Status__c, Customer_Status__c, Customer_Email__c, Customer_Name__c,
                Customer_Contact__c, Customer_Lastname__c, Appointment_DateDt__c, Product2__c, Product2__r.Name, Registration_Time__c
            FROM Registration_SCH__c
            WHERE Event__c = :eventId AND Customer_Email__c != null AND Status__c != null AND Registration_Time__c >= :startTime
                AND (Name LIKE :searchPattern OR Customer_Name__c LIKE :searchPattern OR Customer_Lastname__c LIKE :searchPattern)
            WITH USER_MODE
            ORDER BY LastModifiedDate DESC
        ];
    }

    /**
     * @description Builds the changes that check registrations in or out. Only the Id of each registration is taken
     *              from the screen; the status fields are set here.
     * @param selected Registrations selected on the screen.
     * @param newStatus CHECKED_IN or CHECKED_OUT.
     * @return Changes to save.
     */
    public static List<Registration_SCH__c> toStatusChanges(List<SelfCheckInAndCheckOut.RegWrap> selected, String newStatus) {
        if (selected == null || selected.isEmpty()) {
            throw new CheckInException('No registrations were selected.');
        }
        if (!Schema.SObjectType.Registration_SCH__c.isUpdateable()) {
            throw new CheckInException('Insufficient Permissions');
        }
        DateTime nowTime = System.now();
        List<Registration_SCH__c> changes = new List<Registration_SCH__c>();
        for (SelfCheckInAndCheckOut.RegWrap wrap : selected) {
            Registration_SCH__c change = new Registration_SCH__c(Id = wrap.regn.Id, Status__c = newStatus, Check_In__c = true);
            if (newStatus == CHECKED_IN) {
                change.Customer_Status__c = 'Attended';
                change.Checked_in_Date_Time__c = nowTime;
            } else {
                change.Checked_Out_Time__c = nowTime;
            }
            changes.add(change);
        }
        return changes;
    }

    private static String toPattern(String searchText) {
        return String.isBlank(searchText) ? '%' : '%' + searchText.trim() + '%';
    }

    private static Integer minuteOfDay(DateTime value) {
        return value.hour() * 60 + value.minute();
    }
}

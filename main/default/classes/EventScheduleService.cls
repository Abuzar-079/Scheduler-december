/**
 * @description Builds the booking calendar of an event: the days of its open zones, or of the
 * event itself when it has no open zone.
 */
public with sharing class EventScheduleService {

    private static final String NO_SLOTS = 'Sorry slots not available for registration';

    /**
     * @description Builds the calendar of available days and slots of an event.
     * @param eventId Id of the event.
     * @param regId Id of the registration being changed, or blank for a new booking.
     * @return Container with the available days, or a message when no day can be booked.
     */
    public static EventBooking_Sch.Container getSchedule(String eventId, String regId) {
        EventBooking_Sch.Container schedule = new EventBooking_Sch.Container();
        if (String.isNotEmpty(regId)) {
            schedule.registration = getRegistration(regId);
        }
        setPortalContact(schedule);
        List<Event__c> events = getEvent(eventId);
        if (!events.isEmpty()) {
            schedule.event = events[0];
        }
        schedule.dateColumnList = getDays(schedule.event, eventId);
        if (schedule.dateColumnList.isEmpty()) {
            schedule.errMsg = NO_SLOTS;
        }
        return schedule;
    }

    private static Registration_SCH__c getRegistration(String regId) {
        return [
            SELECT LastModified__c, Account__c, Category_of_registration__c, Customer_Email__c, Customer_Name__c,
                Customer_Lastname__c, Customer_Contact__c, Customer_Status__c, Customer_Type__c, Event__c,
                Event_Zone__c, Expert_Location__c, Meeting_Status__c, Membership_Points__c, Product2__c,
                Registration_DateD__c, Registration_End_Time__c, Registration_DateT__c, Registration_Type__c,
                Registration_Time__c, End_Time__c, Status__c, Number_of_other_persons__c, Expert__c, Contact__c,
                Expert_Location__r.Name, Expert_Location__r.Address__c, Expert_Location__r.City__c,
                Expert_Location__r.Province_State__c, Expert_Location__r.Zip_Code__c, Expert_Location__r.Country__c,
                Event__r.Name
            FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE LIMIT 1
        ];
    }

    private static void setPortalContact(EventBooking_Sch.Container schedule) {
        User currentUser = [SELECT Id, ContactId FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE LIMIT 1];
        if (currentUser.ContactId != null) {
            schedule.portalUser = true;
            schedule.contact = [SELECT Id, Name, AccountId FROM Contact WHERE Id = :currentUser.ContactId WITH USER_MODE LIMIT 1];
        }
    }

    private static List<Event__c> getEvent(String eventId) {
        return [
            SELECT Id, User__c, Week_Days__c, Event_Location__c, Event_Status__c, End_Date__c,
                Registration_End_Date__c, Registration_Start_Date__c, Start_Date__c, Event_Type__c,
                Available_Registrations__c, Picture__c, Description__c, Type_Of_Event__c,
                Maximum_Quantity_Select__c, Allow_Guest_Registrations__c, Allow_override_duplicate_registration__c,
                Organisers__c, Expert_Location__c, Is_Expert_Required__c, Active__c, Booked_Registrations__c,
                Allow_Waiting_List__c, Instant_CheckIn__c, Event_Location__r.Name, Event_Location__r.Address__c,
                Event_Location__r.City__c, Event_Location__r.Province_State__c, Event_Location__r.Zip_Code__c,
                Event_Location__r.Country__c
            FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1
        ];
    }

    private static List<Event_Zone__c> getOpenZones(String eventId) {
        DateTime nowTime = System.now();
        return [
            SELECT Event_Zone_Location__c, Event__c, Status__c, Allow_Waiting_List__c, Available_Registrations__c,
                Start_Date__c, End_Date__c, Show_Day_Slots__c, Registration_Start_Date__c, Registration_End_Date__c,
                Event_Zone_Location__r.Name, Event_Zone_Location__r.Address__c, Event_Zone_Location__r.City__c,
                Event_Zone_Location__r.Zip_Code__c, Event_Zone_Location__r.Country__c,
                Event_Zone_Location__r.Province_State__c
            FROM Event_Zone__c
            WHERE Event__c = :eventId AND Status__c = 'Active'
                AND (Allow_Waiting_List__c = true OR Available_Registrations__c > 0)
                AND Start_Date__c != null AND End_Date__c != null AND End_Date__c >= :nowTime
                AND Registration_Start_Date__c != null AND Registration_End_Date__c != null
                AND Registration_Start_Date__c <= :nowTime AND Registration_End_Date__c >= :nowTime
            WITH USER_MODE ORDER BY Start_Date__c ASC LIMIT 1000
        ];
    }

    private static List<Registration_SCH__c> getRegistrations(String eventId) {
        return [
            SELECT Id, Name, Event__c, Event_Zone__c, Registration_Time__c, End_Time__c
            FROM Registration_SCH__c WHERE Event__c = :eventId WITH USER_MODE LIMIT 1000
        ];
    }

    private static List<EventBooking_Sch.DateColumn> getDays(Event__c event, String eventId) {
        Set<String> weekDays = new Set<String>();
        if (event.Week_Days__c != null) {
            weekDays.addAll(event.Week_Days__c.split(';'));
        }
        List<Registration_SCH__c> registrations = getRegistrations(eventId);
        List<Event_Zone__c> zones = getOpenZones(eventId);
        List<EventBooking_Sch.DateColumn> days = new List<EventBooking_Sch.DateColumn>();
        if (zones.isEmpty()) {
            if (isOpen(event)) {
                days.addAll(EventScheduleDays.forEvent(new EventScheduleDays.DayRange(event, weekDays), registrations));
            }
            return days;
        }
        Map<Id, List<Registration_SCH__c>> registrationsByZone = groupByZone(registrations);
        for (Event_Zone__c zone : zones) {
            if (isOpen(zone)) {
                EventScheduleDays.DayRange range = new EventScheduleDays.DayRange(event, weekDays).withZone(zone);
                days.addAll(EventScheduleDays.forZone(range, registrationsByZone.get(zone.Id)));
            }
        }
        return days;
    }

    private static Map<Id, List<Registration_SCH__c>> groupByZone(List<Registration_SCH__c> registrations) {
        Map<Id, List<Registration_SCH__c>> registrationsByZone = new Map<Id, List<Registration_SCH__c>>();
        for (Registration_SCH__c registration : registrations) {
            if (registration.Event_Zone__c == null) {
                continue;
            }
            if (!registrationsByZone.containsKey(registration.Event_Zone__c)) {
                registrationsByZone.put(registration.Event_Zone__c, new List<Registration_SCH__c>());
            }
            registrationsByZone.get(registration.Event_Zone__c).add(registration);
        }
        return registrationsByZone;
    }

    private static Boolean isOpen(Event_Zone__c zone) {
        DateTime nowTime = System.now();
        return zone.Start_Date__c != null && zone.End_Date__c != null
            && zone.Registration_Start_Date__c != null && zone.Registration_End_Date__c != null
            && nowTime >= zone.Registration_Start_Date__c && zone.Registration_End_Date__c >= nowTime;
    }

    private static Boolean isOpen(Event__c event) {
        return event.Start_Date__c != null && event.End_Date__c != null
            && event.End_Date__c > event.Start_Date__c && event.End_Date__c >= System.today()
            && isRegistrationOpen(event);
    }

    private static Boolean isRegistrationOpen(Event__c event) {
        DateTime nowTime = System.now();
        return event.Registration_Start_Date__c != null && event.Registration_End_Date__c != null
            && event.Registration_End_Date__c > event.Registration_Start_Date__c
            && nowTime >= event.Registration_Start_Date__c && event.Registration_End_Date__c >= nowTime;
    }
}

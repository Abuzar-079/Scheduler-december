/**
 * @description Finds the events a user can book now and groups them by week.
 */
public with sharing class EventCatalogService {

    private static final String EVENT_QUERY = 'SELECT Id, Name, Start_Date__c, Entry_Fee__c, End_Date__c, Event_Location__c, '
        + 'Event_Location__r.Name, Event_Location__r.Address__c, Event_Location__r.City__c, '
        + 'Event_Location__r.Province_State__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, '
        + 'Event_Type__c, User__c, User__r.Name, Week_Days__c, Available_Registrations__c, Picture__c, '
        + 'Description__c, Type_Of_Event__c, Maximum_Quantity_Select__c, Allow_Guest_Registrations__c, '
        + 'Allow_override_duplicate_registration__c, Instant_CheckIn__c FROM Event__c WHERE Id IN :eventIds';

    /**
     * @description Returns the active events the user can edit and book now, grouped by week.
     * @param eventName Text to match in the event name, or blank.
     * @param eventLocation Id of the location to filter by, or blank.
     * @param eventType Event type to filter by, or blank.
     * @return Events of today, this week, next week and later.
     */
    public static EventBooking_Sch.EventsWrapper getBookableEvents(String eventName, String eventLocation, String eventType) {
        Map<String, Object> binds = new Map<String, Object>{ 'eventIds' => getBookableEventIds() };
        String query = EVENT_QUERY;
        if (String.isNotEmpty(eventName)) {
            query += ' AND Name LIKE :eventName';
            binds.put('eventName', '%' + eventName + '%');
        }
        if (String.isNotEmpty(eventLocation)) {
            query += ' AND Event_Location__c = :eventLocation';
            binds.put('eventLocation', eventLocation);
        }
        if (String.isNotEmpty(eventType)) {
            query += ' AND Event_Type__c = :eventType';
            binds.put('eventType', eventType);
        }
        query += ' ORDER BY LastModifiedDate DESC LIMIT 1000';
        EventBooking_Sch.EventsWrapper result = new EventBooking_Sch.EventsWrapper();
        for (Event__c event : (List<Event__c>) Database.queryWithBinds(query, binds, AccessLevel.USER_MODE)) {
            EventBooking_Sch.EventWrap wrap = toEventWrap(event);
            result.evtList.add(wrap);
            addToWeekGroups(result, wrap);
        }
        return result;
    }

    private static Set<Id> getBookableEventIds() {
        DateTime nowTime = System.now();
        Map<Id, Event__c> events = new Map<Id, Event__c>([
            SELECT Id, Name FROM Event__c
            WHERE User__c != null AND Week_Days__c != null AND Event_Location__c != null
            AND Event_Status__c = 'Active' AND End_Date__c >= :nowTime
            AND Registration_End_Date__c >= :nowTime AND Registration_Start_Date__c <= :nowTime
            WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 1000
        ]);
        Map<Id, UserRecordAccess> editable = new Map<Id, UserRecordAccess>([
            SELECT RecordId FROM UserRecordAccess
            WHERE UserId = :UserInfo.getUserId() AND HasEditAccess = true AND RecordId IN :events.keySet()
            WITH USER_MODE LIMIT 1000
        ]);
        return editable.keySet();
    }

    private static EventBooking_Sch.EventWrap toEventWrap(Event__c event) {
        EventBooking_Sch.EventWrap wrap = new EventBooking_Sch.EventWrap();
        wrap.evt = event;
        if (event.Week_Days__c != null) {
            wrap.evtWeekDays.addAll(event.Week_Days__c.split(';'));
        }
        return wrap;
    }

    private static void addToWeekGroups(EventBooking_Sch.EventsWrapper result, EventBooking_Sch.EventWrap wrap) {
        Date today = System.today();
        Date startDate = wrap.evt.Start_Date__c.date();
        Date endDate = wrap.evt.End_Date__c.date();
        Date thisWeekEnd = today.toStartOfWeek().addDays(7);
        Date nextWeekStart = thisWeekEnd.addDays(1);
        Date nextWeekEnd = nextWeekStart.addDays(7);
        if (startDate <= today && endDate >= today) {
            result.todaysEvents++;
            result.todaysEvtList.add(wrap);
        }
        if (endDate >= today && endDate <= thisWeekEnd) {
            result.thisWeeksEvents++;
            result.thisWeeksEvtList.add(wrap);
        }
        if (endDate >= nextWeekStart && endDate <= nextWeekEnd) {
            result.nextWeeksEvents++;
            result.nextWeeksEvtList.add(wrap);
        }
        if (endDate > nextWeekEnd) {
            result.futureEvents++;
            result.futureEvtList.add(wrap);
        }
    }
}

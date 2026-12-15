/**
 * @description Read-only work of the Search Events, Get Event Schedule and Find Contact agent actions.
 * The global action classes only pass their requests here.
 */
public with sharing class AgentLookupService {

    /**
     * @description Finds the bookable events whose name contains the given text.
     * @param request Search request of the agent.
     * @return Matching events.
     */
    public static List<SearchEventsAction.EventSummary> searchEvents(SearchEventsAction.EventSearchRequest request) {
        List<SearchEventsAction.EventSummary> summaries = new List<SearchEventsAction.EventSummary>();
        for (EventBooking_Sch.EventWrap wrap : EventCatalogService.getBookableEvents(request.eventName, '', '').evtList) {
            summaries.add(toSummary(wrap.evt));
        }
        return summaries;
    }

    /**
     * @description Returns the bookable slots of an event.
     * @param eventId Id of the event.
     * @return One slot per bookable day.
     */
    public static List<GetEventScheduleAction.ScheduleSlot> getSchedule(String eventId) {
        List<GetEventScheduleAction.ScheduleSlot> slots = new List<GetEventScheduleAction.ScheduleSlot>();
        for (EventBooking_Sch.DateColumn day : EventScheduleService.getSchedule(eventId, null).dateColumnList) {
            slots.add(toSlot(day));
        }
        return slots;
    }

    /**
     * @description Finds a contact by email, phone or name and returns it with its family members.
     * @param request Search request of the agent.
     * @return The first match and its family members; no match when nothing was given or found.
     */
    public static FindContactAction.ContactSearchResult findContact(FindContactAction.ContactSearchRequest request) {
        FindContactAction.ContactSearchResult result = new FindContactAction.ContactSearchResult();
        result.matches = new List<FindContactAction.ContactMatch>();
        result.hasError = false;
        List<Contact> found = searchContacts(request);
        if (!found.isEmpty()) {
            for (EventBooking_Sch.RecordWrp row : BookingContactService.getFamily(found[0].Id)) {
                result.matches.add(toMatch(row));
            }
        }
        return result;
    }

    private static List<Contact> searchContacts(FindContactAction.ContactSearchRequest request) {
        List<String> conditions = new List<String>();
        Map<String, Object> binds = new Map<String, Object>();
        if (String.isNotBlank(request.email)) {
            conditions.add('Email = :emailFilter');
            binds.put('emailFilter', request.email);
        }
        if (String.isNotBlank(request.phone)) {
            conditions.add('(Phone = :phoneFilter OR MobilePhone = :phoneFilter)');
            binds.put('phoneFilter', request.phone);
        }
        if (String.isNotBlank(request.name)) {
            conditions.add('Name LIKE :nameLike');
            binds.put('nameLike', '%' + String.escapeSingleQuotes(request.name) + '%');
        }
        if (conditions.isEmpty()) {
            return new List<Contact>();
        }
        return Database.queryWithBinds(
            'SELECT Id, Name, Email, Phone, MobilePhone FROM Contact WHERE (' + String.join(conditions, ' OR ') + ') LIMIT 20',
            binds,
            AccessLevel.USER_MODE
        );
    }

    private static SearchEventsAction.EventSummary toSummary(Event__c event) {
        SearchEventsAction.EventSummary summary = new SearchEventsAction.EventSummary();
        summary.eventId = event.Id;
        summary.eventName = event.Name;
        summary.startDate = String.valueOf(event.Start_Date__c);
        summary.endDate = String.valueOf(event.End_Date__c);
        summary.locationName = event.Event_Location__r != null ? event.Event_Location__r.Name : '';
        summary.availableSpots = Integer.valueOf(event.Available_Registrations__c);
        return summary;
    }

    private static GetEventScheduleAction.ScheduleSlot toSlot(EventBooking_Sch.DateColumn day) {
        GetEventScheduleAction.ScheduleSlot slot = new GetEventScheduleAction.ScheduleSlot();
        if (day.zone != null && day.zone.Id != null) {
            slot.zoneId = day.zone.Id;
            slot.locationId = day.zone.Event_Zone_Location__c;
            slot.locationName = day.zone.Event_Zone_Location__r != null ? day.zone.Event_Zone_Location__r.Name : '';
        } else {
            slot.locationId = day.event.Event_Location__c;
            slot.locationName = day.event.Event_Location__r != null ? day.event.Event_Location__r.Name : '';
        }
        slot.startDateTime = String.valueOf(day.availableDate1);
        slot.endDateTime = String.valueOf(day.availableDate2);
        slot.availableSpots = day.availableQuantity;
        return slot;
    }

    private static FindContactAction.ContactMatch toMatch(EventBooking_Sch.RecordWrp row) {
        FindContactAction.ContactMatch match = new FindContactAction.ContactMatch();
        match.contactId = row.id;
        match.name = row.name;
        match.email = row.email;
        match.phone = row.phone;
        match.relationship = row.family;
        return match;
    }
}

// global is required: subscriber orgs add these invocable actions to their own Agentforce agents and flows. No security rule is suppressed.
/**
 * @description Agent action that searches events open for booking.
 */
@SuppressWarnings('PMD.AvoidGlobalModifier')
global with sharing class SearchEventsAction {
    /**
     * @description Search criteria.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class EventSearchRequest {
        @InvocableVariable(required=false description='Event name or partial name to search for')
        global String eventName;
        @InvocableVariable(required=false description='Filter by location name')
        global String locationName;
    }
    /**
     * @description One event in the search results.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class EventSummary {
        @InvocableVariable global String eventId;
        @InvocableVariable global String eventName;
        @InvocableVariable global String startDate;
        @InvocableVariable global String endDate;
        @InvocableVariable global String locationName;
        @InvocableVariable global Integer availableSpots;
    }

    /**
     * @description Searches events that match the criteria.
     * @param requests Requests passed in by the agent or flow.
     * @return Events for each request.
     */
    @InvocableMethod(label='Search Events' description='Finds upcoming events a customer can register for, optionally filtered by name or location.')
    global static List<List<EventSummary>> searchEvents(List<EventSearchRequest> requests) {
        EventSearchRequest req = requests[0];
        EventBooking_Sch.EventsWrapper result = EventBooking_Sch.fetchEventList(
            req.eventName, '', ''
        );
        List<EventSummary> out = new List<EventSummary>();
        for (EventBooking_Sch.EventWrap w : result.EvtList) {
            EventSummary s = new EventSummary();  s.eventId = w.EVT.Id; s.eventName = w.EVT.Name;  s.startDate = String.valueOf(w.EVT.Start_Date__c);s.endDate = String.valueOf(w.EVT.End_Date__c);  s.locationName = w.EVT.Event_Location__r != null ? w.EVT.Event_Location__r.Name : '';s.availableSpots = Integer.valueOf(w.EVT.Available_Registrations__c); out.add(s);
        }
        return new List<List<EventSummary>>{ out };
            }
}

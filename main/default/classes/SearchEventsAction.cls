/**
 * @description Agent action that searches events open for booking.
 * It is global because Agentforce runs an Apex action of a managed package only when its class,
 * method and variables are global ("Design Managed Apex for Agentforce"). The work is done in public classes.
 */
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
        return new List<List<EventSummary>>{ AgentLookupService.searchEvents(requests[0]) };
    }
}

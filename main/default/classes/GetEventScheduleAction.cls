/**
 * @description Agent action that lists the bookable slots of an event.
 * It is global because Agentforce runs an Apex action of a managed package only when its class,
 * method and variables are global ("Design Managed Apex for Agentforce"). The work is done in public classes.
 */
global with sharing class GetEventScheduleAction {
    /**
     * @description Event whose schedule is requested.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class ScheduleRequest {
        @InvocableVariable(required=true description='The Event Id the user has chosen, from a prior Search Events result.')
        global String eventId;
    }
    /**
     * @description One bookable slot.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class ScheduleSlot {
        @InvocableVariable global String zoneId;
        @InvocableVariable global String locationId;
        @InvocableVariable global String locationName;
        @InvocableVariable global String startDateTime;
        @InvocableVariable global String endDateTime;
        @InvocableVariable global Integer availableSpots;
    }

    /**
     * @description Returns the bookable slots of each requested event.
     * @param requests Requests passed in by the agent or flow.
     * @return Slots for each request.
     */
    @InvocableMethod(label='Get Event Schedule' description='Given an event Id, returns the available date/time slots and locations a customer can choose from to register for that event.')
    global static List<List<ScheduleSlot>> getEventSchedule(List<ScheduleRequest> requests) {
        return new List<List<ScheduleSlot>>{ AgentLookupService.getSchedule(requests[0].eventId) };
    }
}

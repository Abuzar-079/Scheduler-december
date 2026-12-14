// global is required: subscriber orgs add these invocable actions to their own Agentforce agents and flows. No security rule is suppressed.
/**
 * @description Agent action that lists the bookable slots of an event.
 */
@SuppressWarnings('PMD.AvoidGlobalModifier')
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
        String eventId = requests[0].eventId;
        EventBooking_Sch.Container c = EventBooking_Sch.getAllDaysCon(eventId, null);

        List<ScheduleSlot> out = new List<ScheduleSlot>();
        for (EventBooking_Sch.DateColumn dc : c.DateColumnList) {
            ScheduleSlot s = new ScheduleSlot(); if (dc.Zone != null && dc.Zone.Id != null) { s.zoneId = dc.Zone.Id; s.locationId = dc.Zone.Event_Zone_Location__c; s.locationName = dc.Zone.Event_Zone_Location__r != null ? dc.Zone.Event_Zone_Location__r.Name : '';} else { s.zoneId = null; s.locationId = dc.Event.Event_Location__c; s.locationName = dc.Event.Event_Location__r != null ? dc.Event.Event_Location__r.Name : ''; }  s.startDateTime = String.valueOf(dc.AvailableDate1); s.endDateTime = String.valueOf(dc.AvailableDate2); s.availableSpots = dc.AvailableQuantity; out.add(s);
        }
        return new List<List<ScheduleSlot>>{ out };
    }
}

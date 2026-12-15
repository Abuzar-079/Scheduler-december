/**
 * @description Finds the seating plan that applies to an event or zone and the seats already booked on it.
 */
public with sharing class EventSeatingService {

    /**
     * @description Returns the seating layout of an event or zone and the seats already booked.
     * A primary event plan applies to all zones; otherwise the plan of the zone is used.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null for the event itself.
     * @return Seating details; the layout is empty when no active plan applies.
     */
    public static EventBooking_Sch.SeatingDetails getDetails(Id eventId, Id eventZoneId) {
        EventBooking_Sch.SeatingDetails details = new EventBooking_Sch.SeatingDetails();
        Event_Seating_Plan__c plan = findPlan(details, eventId, eventZoneId);
        if (plan != null) {
            details.layoutJson = plan.Layout_JSON__c;
            details.bookedSeats.addAll(getBookedSeats(eventId, details.isPrimary ? null : eventZoneId));
        }
        return details;
    }

    private static Event_Seating_Plan__c findPlan(EventBooking_Sch.SeatingDetails details, Id eventId, Id eventZoneId) {
        List<Event_Seating_Plan__c> eventPlans = [
            SELECT Layout_JSON__c, Is_Primary__c FROM Event_Seating_Plan__c
            WHERE Event__c = :eventId AND Event_Zone__c = null AND Active__c = true
            WITH USER_MODE ORDER BY Is_Primary__c DESC LIMIT 1
        ];
        if (!eventPlans.isEmpty() && (eventPlans[0].Is_Primary__c || eventZoneId == null)) {
            details.isPrimary = true;
            return eventPlans[0];
        }
        if (eventZoneId == null) {
            return null;
        }
        List<Event_Seating_Plan__c> zonePlans = [
            SELECT Layout_JSON__c, Is_Primary__c FROM Event_Seating_Plan__c
            WHERE Event_Zone__c = :eventZoneId AND Active__c = true WITH USER_MODE LIMIT 1
        ];
        return zonePlans.isEmpty() ? null : zonePlans[0];
    }

    private static Set<String> getBookedSeats(Id eventId, Id zoneId) {
        Map<String, Object> binds = new Map<String, Object>{ 'eventId' => eventId };
        String query = 'SELECT Booked_Seats__c FROM Registration_SCH__c '
            + 'WHERE Status__c != \'Cancelled\' AND Booked_Seats__c != null AND Event__c = :eventId';
        if (zoneId != null) {
            query += ' AND Event_Zone__c = :zoneId';
            binds.put('zoneId', zoneId);
        }
        Set<String> seats = new Set<String>();
        for (Registration_SCH__c registration : (List<Registration_SCH__c>) Database.queryWithBinds(query, binds, AccessLevel.USER_MODE)) {
            if (String.isNotBlank(registration.Booked_Seats__c)) {
                seats.addAll(trimAll(registration.Booked_Seats__c.split(',')));
            }
        }
        return seats;
    }

    private static Set<String> trimAll(List<String> values) {
        Set<String> trimmed = new Set<String>();
        for (String value : values) {
            trimmed.add(value.trim());
        }
        return trimmed;
    }
}

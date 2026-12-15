/**
 * @description Reads the seating plan and the capacity shown in the seating designer of the event builder.
 */
public with sharing class SeatingPlanReader {

    /**
     * @description Returns the seating plan that applies to an event or zone: the active primary plan of the
     * event if there is one, otherwise the active plan of the zone, or of the event when no zone is given.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null for the event itself.
     * @return Seating plan; the layout is '[]' when no readable plan applies.
     */
    public static EventBuilder.SeatingPlanWrapper getDetails(Id eventId, Id eventZoneId) {
        EventBuilder.SeatingPlanWrapper details = new EventBuilder.SeatingPlanWrapper();
        try {
            Event_Seating_Plan__c primaryPlan = getPrimaryEventPlan(eventId);
            if (primaryPlan != null) {
                details.layoutJson = primaryPlan.Layout_JSON__c;
                details.isPrimary = true;
                details.isOverriddenByPrimary = eventZoneId != null;
                details.primaryPlanName = eventZoneId != null ? primaryPlan.Name : '';
                return details;
            }
            Event_Seating_Plan__c plan = eventZoneId != null ? getZonePlan(eventZoneId) : getEventPlan(eventId);
            if (plan != null && String.isNotBlank(plan.Layout_JSON__c)) {
                details.layoutJson = plan.Layout_JSON__c;
            }
        } catch (QueryException e) {
            return details; // No readable plan: the screen shows an empty layout.
        }
        return details;
    }

    /**
     * @description Returns the maximum number of registrations of a zone, or of the event when no zone is given.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null.
     * @return Maximum registrations, or 0 when none is set or the record cannot be read.
     */
    public static Integer getMaxRegistrations(Id eventId, Id eventZoneId) {
        try {
            Decimal maximum = eventZoneId != null ? getZoneMaximum(eventZoneId) : getEventMaximum(eventId);
            return maximum != null ? Integer.valueOf(maximum) : 0;
        } catch (QueryException e) {
            return 0; // No readable record: no limit is known.
        }
    }

    private static Event_Seating_Plan__c getPrimaryEventPlan(Id eventId) {
        if (eventId == null) {
            return null;
        }
        List<Event_Seating_Plan__c> plans = [
            SELECT Id, Name, Layout_JSON__c, Is_Primary__c FROM Event_Seating_Plan__c
            WHERE Event__c = :eventId AND Event_Zone__c = null AND Is_Primary__c = true AND Active__c = true
            WITH USER_MODE LIMIT 1
        ];
        return plans.isEmpty() ? null : plans[0];
    }

    private static Event_Seating_Plan__c getEventPlan(Id eventId) {
        if (eventId == null) {
            return null;
        }
        List<Event_Seating_Plan__c> plans = [
            SELECT Id, Name, Layout_JSON__c, Is_Primary__c FROM Event_Seating_Plan__c
            WHERE Event__c = :eventId AND Event_Zone__c = null AND Active__c = true WITH USER_MODE LIMIT 1
        ];
        return plans.isEmpty() ? null : plans[0];
    }

    private static Event_Seating_Plan__c getZonePlan(Id eventZoneId) {
        List<Event_Seating_Plan__c> plans = [
            SELECT Id, Name, Layout_JSON__c, Is_Primary__c FROM Event_Seating_Plan__c
            WHERE Event_Zone__c = :eventZoneId AND Active__c = true WITH USER_MODE LIMIT 1
        ];
        return plans.isEmpty() ? null : plans[0];
    }

    private static Decimal getZoneMaximum(Id eventZoneId) {
        return [SELECT Maximum_Registrations__c FROM Event_Zone__c WHERE Id = :eventZoneId WITH USER_MODE LIMIT 1].Maximum_Registrations__c;
    }

    private static Decimal getEventMaximum(Id eventId) {
        if (eventId == null) {
            return null;
        }
        return [SELECT Maximum_Registrations__c FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1].Maximum_Registrations__c;
    }
}

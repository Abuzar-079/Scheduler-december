/**
 * @description Saves seating plans for the event builder. There is one plan per event and one per zone. Records are saved
 *              with the access of the current user.
 */
public with sharing class SeatingPlanService {

    /**
     * @description Saves the seating plan of an event or zone.
     * @param plan Plan with its layout, the event or zone it belongs to and, optionally, a name. The primary flag only
     *             counts for the plan of an event.
     * @return Id of the saved plan.
     */
    public static Id savePlan(Event_Seating_Plan__c plan) {
        validatePlan(plan);
        plan.Active__c = true;
        plan.Is_Primary__c = plan.Event_Zone__c == null && plan.Is_Primary__c == true;
        if (plan.Is_Primary__c) {
            Database.update(getClearedPrimaryPlans(plan.Event__c), false, AccessLevel.USER_MODE);
        }

        Event_Seating_Plan__c existing = findPlan(plan.Event__c, plan.Event_Zone__c);
        if (existing == null) {
            if (String.isBlank(plan.Name)) {
                plan.Name = 'Seating Plan - ' + System.now().format();
            }
            Database.insert(plan, false, AccessLevel.USER_MODE);
            return plan.Id;
        }
        applyChanges(existing, plan);
        Database.update(existing, false, AccessLevel.USER_MODE);
        return existing.Id;
    }

    private static void validatePlan(Event_Seating_Plan__c plan) {
        if (String.isBlank(plan.Layout_JSON__c)) {
            throw new AuraHandledException('Layout cannot be blank.');
        }
        if (plan.Event__c == null && plan.Event_Zone__c == null) {
            throw new AuraHandledException('Either Event Id or Event Zone Id is required.');
        }
    }

    private static List<Event_Seating_Plan__c> getClearedPrimaryPlans(Id eventId) {
        List<Event_Seating_Plan__c> plans = [
            SELECT Id, Is_Primary__c
            FROM Event_Seating_Plan__c
            WHERE Event__c = :eventId AND Event_Zone__c = NULL AND Is_Primary__c = TRUE
            WITH USER_MODE
        ];
        for (Event_Seating_Plan__c plan : plans) {
            plan.Is_Primary__c = false;
        }
        return plans;
    }

    private static Event_Seating_Plan__c findPlan(Id eventId, Id eventZoneId) {
        List<Event_Seating_Plan__c> found = eventZoneId != null
            ? [SELECT Id, Name, Is_Primary__c FROM Event_Seating_Plan__c WHERE Event_Zone__c = :eventZoneId WITH USER_MODE LIMIT 1]
            : [SELECT Id, Name, Is_Primary__c FROM Event_Seating_Plan__c WHERE Event__c = :eventId AND Event_Zone__c = NULL WITH USER_MODE LIMIT 1];
        return found.isEmpty() ? null : found[0];
    }

    private static void applyChanges(Event_Seating_Plan__c existing, Event_Seating_Plan__c plan) {
        existing.Layout_JSON__c = plan.Layout_JSON__c;
        existing.Active__c = plan.Active__c;
        if (String.isNotBlank(plan.Name)) {
            existing.Name = plan.Name;
        }
        if (plan.Event_Zone__c == null) {
            existing.Is_Primary__c = plan.Is_Primary__c;
        }
    }
}

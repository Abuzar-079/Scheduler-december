/**
 * @description Checks, saves and copies events for the event builder. Records are saved with the access of the current
 *              user.
 */
public with sharing class EventService {

    /**
     * @description Checks an event and saves it.
     * @param eventRecord Event to save.
     * @return Id of the saved event.
     */
    public static Id saveEvent(Event__c eventRecord) {
        validateEvent(eventRecord);
        upsert as user eventRecord;
        return eventRecord.Id;
    }

    /**
     * @description Copies an event with its related records.
     * @param eventId Id of the event.
     * @return Id of the new event.
     */
    public static Id cloneEvent(Id eventId) {
        Event__c original = [
            SELECT Name, Event_Type__c, Event_Status__c, User__c, Event_Location__c, Week_Days__c, Maximum_Registrations__c,
                   Minimum_Registrations__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c,
                   Description__c, Organisers__c, Create_Calendar_Events__c
            FROM Event__c
            WHERE Id = :eventId
            WITH USER_MODE
            LIMIT 1
        ];
        Event__c cloned = original.clone(false, true, false, false);
        cloned.Name = 'Clone - ' + original.Name;
        insert as user cloned;
        EventCloneService.copyRelatedRecords(eventId, cloned.Id);
        return cloned.Id;
    }

    private static void validateEvent(Event__c eventRecord) {
        if (String.isBlank(eventRecord.Name)) {
            throw new AuraHandledException('Event Name is required');
        }
        if (isAfter(eventRecord.Start_Date__c, eventRecord.End_Date__c)) {
            throw new AuraHandledException('End Date must be after Start Date');
        }
        if (isAfter(eventRecord.Registration_Start_Date__c, eventRecord.Registration_End_Date__c)) {
            throw new AuraHandledException('Registration End Date must be after Registration Start Date');
        }
        validateOrganizerAvailability(eventRecord);
    }

    private static Boolean isAfter(DateTime first, DateTime second) {
        return first != null && second != null && first > second;
    }

    private static void validateOrganizerAvailability(Event__c eventRecord) {
        List<Event__c> conflicts = [
            SELECT Id, Name, Start_Date__c, End_Date__c, Create_Calendar_Events__c
            FROM Event__c
            WHERE User__c = :eventRecord.User__c
              AND Event_Status__c != 'Completed'
              AND Id != :eventRecord.Id
              AND Start_Date__c < :eventRecord.End_Date__c
              AND End_Date__c > :eventRecord.Start_Date__c
            WITH USER_MODE
            LIMIT 1
        ];
        if (!conflicts.isEmpty()) {
            throw new AuraHandledException(
                'This organizer is already hosting "' + conflicts[0].Name +
                '" from ' + conflicts[0].Start_Date__c.format() + ' to ' + conflicts[0].End_Date__c.format() +
                ', which overlaps with this event.'
            );
        }
    }
}

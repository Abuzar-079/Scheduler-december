/**
 * @description Copies the zones, speakers, agenda items and questions of an event to its copy. Only the fields
 * the user can create are copied (Security.stripInaccessible), and records are saved in user mode. A related
 * object the user cannot read or create is skipped, so the copy never fails because of it.
 */
public with sharing class EventCloneService {

    /**
     * @description Copies the related records of an event. Speakers and agenda items keep their zone and
     * speaker, pointing to the copied records. Saving an empty list does nothing, so an event without
     * related records is copied without extra work.
     * @param oldEventId Id of the event that was copied.
     * @param newEventId Id of the copy.
     */
    public static void copyRelatedRecords(Id oldEventId, Id newEventId) {
        if (oldEventId == null || newEventId == null) {
            return;
        }
        List<Event_Zone__c> oldZones = getZones(oldEventId);
        List<Event_Zone__c> newZones = copyZones(oldZones, newEventId);
        if (Schema.SObjectType.Event_Zone__c.isCreateable()) {
            insert as user newZones;
        }
        Map<Id, Id> newIds = getNewIds(oldZones, newZones);

        List<Speaker__c> oldSpeakers = getSpeakers(oldEventId);
        List<Speaker__c> newSpeakers = copySpeakers(oldSpeakers, newEventId, newIds);
        if (Schema.SObjectType.Speaker__c.isCreateable()) {
            insert as user newSpeakers;
        }
        newIds.putAll(getNewIds(oldSpeakers, newSpeakers));

        List<Agenda__c> newAgenda = copyAgenda(getAgenda(oldEventId), newEventId, newIds);
        if (Schema.SObjectType.Agenda__c.isCreateable()) {
            insert as user newAgenda;
        }
        List<Event_FAQ__c> newFaqs = copyFaqs(getFaqs(oldEventId), newEventId);
        if (Schema.SObjectType.Event_FAQ__c.isCreateable()) {
            insert as user newFaqs;
        }
    }

    private static List<Event_Zone__c> getZones(Id eventId) {
        if (!Schema.SObjectType.Event_Zone__c.isAccessible()) {
            return new List<Event_Zone__c>();
        }
        return [
            SELECT Id, Name, Minimum_Registrations__c, Event_Zone_Location__c, Status__c, Type__c, Start_Date__c,
                End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Show_Day_Slots__c, Description__c,
                Maximum_Registrations__c, RecordTypeId
            FROM Event_Zone__c WHERE Event__c = :eventId WITH USER_MODE ORDER BY Name ASC
        ];
    }

    private static List<Speaker__c> getSpeakers(Id eventId) {
        if (!Schema.SObjectType.Speaker__c.isAccessible()) {
            return new List<Speaker__c>();
        }
        return [
            SELECT Id, Name, Active__c, Description__c, Email__c, Image_Url__c, Phone__c, Event_Zone__c
            FROM Speaker__c WHERE Event__c = :eventId WITH USER_MODE ORDER BY Name ASC
        ];
    }

    private static List<Agenda__c> getAgenda(Id eventId) {
        if (!Schema.SObjectType.Agenda__c.isAccessible()) {
            return new List<Agenda__c>();
        }
        return [
            SELECT Id, Name, Description__c, Agenda_Description__c, Event_Zone__c, Speaker__c, Expert__c,
                Start_Time__c, End_Time__c, Picture__c, Event_Date__c
            FROM Agenda__c WHERE Event__c = :eventId WITH USER_MODE ORDER BY Name ASC
        ];
    }

    private static List<Event_FAQ__c> getFaqs(Id eventId) {
        if (!Schema.SObjectType.Event_FAQ__c.isAccessible()) {
            return new List<Event_FAQ__c>();
        }
        return [
            SELECT Id, Name, Question__c, Answer__c, Category__c, Sort_Order__c, Is_Active__c
            FROM Event_FAQ__c WHERE Event__c = :eventId WITH USER_MODE ORDER BY Sort_Order__c ASC NULLS LAST
        ];
    }

    private static List<Event_Zone__c> copyZones(List<Event_Zone__c> zones, Id newEventId) {
        List<Event_Zone__c> copies = new List<Event_Zone__c>();
        for (Event_Zone__c zone : zones) {
            Event_Zone__c copy = zone.clone(false, true, false, false);
            copy.Event__c = newEventId;
            copies.add(copy);
        }
        return (List<Event_Zone__c>) creatableOnly(copies);
    }

    private static List<Speaker__c> copySpeakers(List<Speaker__c> speakers, Id newEventId, Map<Id, Id> newIds) {
        List<Speaker__c> copies = new List<Speaker__c>();
        for (Speaker__c speaker : speakers) {
            Speaker__c copy = speaker.clone(false, true, false, false);
            copy.Event__c = newEventId;
            copy.Event_Zone__c = newIds.get(speaker.Event_Zone__c);
            copies.add(copy);
        }
        return (List<Speaker__c>) creatableOnly(copies);
    }

    private static List<Agenda__c> copyAgenda(List<Agenda__c> items, Id newEventId, Map<Id, Id> newIds) {
        List<Agenda__c> copies = new List<Agenda__c>();
        for (Agenda__c item : items) {
            Agenda__c copy = item.clone(false, true, false, false);
            copy.Event__c = newEventId;
            copy.Event_Zone__c = newIds.get(item.Event_Zone__c);
            copy.Speaker__c = newIds.get(item.Speaker__c);
            copies.add(copy);
        }
        return (List<Agenda__c>) creatableOnly(copies);
    }

    private static List<Event_FAQ__c> copyFaqs(List<Event_FAQ__c> faqs, Id newEventId) {
        List<Event_FAQ__c> copies = new List<Event_FAQ__c>();
        for (Event_FAQ__c faq : faqs) {
            Event_FAQ__c copy = faq.clone(false, true, false, false);
            copy.Event__c = newEventId;
            copies.add(copy);
        }
        return (List<Event_FAQ__c>) creatableOnly(copies);
    }

    private static List<SObject> creatableOnly(List<SObject> records) {
        return Security.stripInaccessible(AccessType.CREATABLE, records).getRecords();
    }

    private static Map<Id, Id> getNewIds(List<SObject> originals, List<SObject> copies) {
        Map<Id, Id> newIds = new Map<Id, Id>();
        for (Integer i = 0; i < copies.size(); i++) {
            if (copies[i].Id != null) {
                newIds.put(originals[i].Id, copies[i].Id);
            }
        }
        return newIds;
    }
}

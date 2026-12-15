/**
 * @description Keeps the standard calendar entries (Event) of an Event__c in line with its weekly schedule and its
 *              session exceptions, for the user in Event__c.User__c. Called from EventTrigger and
 *              SessionExceptionTrigger. EventCalendarPlan works out the entries an event should have; an existing entry
 *              is matched on its event (WhatId) and day (ActivityDate), so no extra field is needed.
 *
 *              This class runs with sharing and only works out what has to change; it neither reads nor saves records.
 *              The calendar entries belong to Event__c.User__c, so whoever edits the schedule usually cannot change them
 *              through sharing. The two triggers therefore read and save them in system context, only for the events
 *              of the records being saved and only after this class has checked that the current user may maintain
 *              calendar entries.
 */
public with sharing class EventCalendarSyncHandler {

    private static final String NO_CALENDAR_ACCESS = 'You need the Edit Events permission to change an event that creates calendar entries.';

    /**
     * @description Raised when the current user may not maintain calendar entries.
     */
    public class CalendarAccessException extends Exception {}

    /**
     * @description Calendar entries the triggers have to save.
     */
    public class CalendarChanges {
        /**
         * @description Entries to delete.
         */
        public List<Event> toDelete = new List<Event>();
        /**
         * @description Entries to create.
         */
        public List<Event> toInsert = new List<Event>();
        /**
         * @description Entries to update.
         */
        public List<Event> toUpdate = new List<Event>();
    }

    /**
     * @description Returns the events whose calendar entries may be out of date after a save: the sync was switched on
     *              or off, or the schedule, user or name changed while it is on. Events without the sync are left alone,
     *              because their calendar entries were logged by hand.
     * @param newRecords Saved events.
     * @param oldRecords Previous values by event Id, or null for new events.
     * @return Events to synchronise, with their current values.
     */
    public static List<Event__c> getEventsToSync(List<Event__c> newRecords, Map<Id, Event__c> oldRecords) {
        List<Event__c> eventsToSync = new List<Event__c>();
        for (Event__c evt : newRecords) {
            Event__c oldEvt = oldRecords == null ? new Event__c() : oldRecords.get(evt.Id);
            Boolean isSyncing = evt.Create_Calendar_Events__c == true;
            if (isSyncing != (oldEvt.Create_Calendar_Events__c == true) || (isSyncing && hasScheduleChanged(evt, oldEvt))) {
                eventsToSync.add(evt);
            }
        }
        return eventsToSync;
    }

    /**
     * @description Returns the events of saved or deleted session exceptions, covering both the previous and the new
     *              event when an exception is moved.
     * @param newRecords Saved session exceptions, or null when they were deleted.
     * @param oldRecords Previous session exceptions, or null when they are new.
     * @return Ids of the events.
     */
    public static Set<Id> getEventIds(List<Session_Exception__c> newRecords, List<Session_Exception__c> oldRecords) {
        Set<Id> eventIds = new Set<Id>();
        for (List<Session_Exception__c> records : new List<List<Session_Exception__c>>{ newRecords, oldRecords }) {
            for (Session_Exception__c sessionException : records == null ? new List<Session_Exception__c>() : records) {
                eventIds.add(sessionException.Event__c);
            }
        }
        eventIds.remove(null);
        return eventIds;
    }

    /**
     * @description Compares the calendar entries of events with their schedule.
     * @param events Events to synchronise.
     * @param exceptions Session exceptions of these events.
     * @param entries Calendar entries of these events. Entries of other events are ignored.
     * @return Entries to delete, create and update.
     */
    public static CalendarChanges getCalendarChanges(List<Event__c> events, List<Session_Exception__c> exceptions, List<Event> entries) {
        Map<String, Event> desired = EventCalendarPlan.getEntries(events, exceptions);
        Map<String, Event> existing = indexEntries(new Map<Id, Event__c>(events).keySet(), entries);
        CalendarChanges changes = new CalendarChanges();
        for (String key : desired.keySet()) {
            Event have = existing.get(key);
            if (have == null) {
                changes.toInsert.add(desired.get(key));
            } else if (copyChanges(desired.get(key), have)) {
                changes.toUpdate.add(have);
            }
        }
        for (String key : existing.keySet()) {
            if (!desired.containsKey(key)) {
                changes.toDelete.add(existing.get(key));
            }
        }
        assertCalendarAccess(changes);
        return changes;
    }

    private static Boolean hasScheduleChanged(Event__c evt, Event__c oldEvt) {
        return evt.Start_Date__c != oldEvt.Start_Date__c
            || evt.End_Date__c != oldEvt.End_Date__c
            || evt.Week_Days__c != oldEvt.Week_Days__c
            || evt.User__c != oldEvt.User__c
            || evt.Name != oldEvt.Name;
    }

    // ActivityDate is read-only and derived from StartDateTime, so it is the day the entry was planned for.
    private static Map<String, Event> indexEntries(Set<Id> eventIds, List<Event> entries) {
        Map<String, Event> entriesByKey = new Map<String, Event>();
        for (Event entry : entries) {
            if (eventIds.contains(entry.WhatId)) {
                entriesByKey.put(EventCalendarPlan.toKey(entry.WhatId, entry.ActivityDate), entry);
            }
        }
        return entriesByKey;
    }

    private static Boolean copyChanges(Event want, Event have) {
        Boolean changed = have.OwnerId != want.OwnerId
            || have.Subject != want.Subject
            || have.StartDateTime != want.StartDateTime
            || have.EndDateTime != want.EndDateTime;
        if (changed) {
            have.OwnerId = want.OwnerId;
            have.Subject = want.Subject;
            have.StartDateTime = want.StartDateTime;
            have.EndDateTime = want.EndDateTime;
        }
        return changed;
    }

    private static void assertCalendarAccess(CalendarChanges changes) {
        Boolean allowed = (changes.toDelete.isEmpty() || Schema.SObjectType.Event.isDeletable())
            && (changes.toInsert.isEmpty() || canCreateEntries())
            && (changes.toUpdate.isEmpty() || canUpdateEntries());
        if (!allowed) {
            throw new CalendarAccessException(NO_CALENDAR_ACCESS);
        }
    }

    private static Boolean canCreateEntries() {
        return Schema.SObjectType.Event.isCreateable()
            && Schema.SObjectType.Event.fields.WhatId.isCreateable()
            && Schema.SObjectType.Event.fields.OwnerId.isCreateable()
            && Schema.SObjectType.Event.fields.Subject.isCreateable()
            && Schema.SObjectType.Event.fields.IsAllDayEvent.isCreateable()
            && Schema.SObjectType.Event.fields.StartDateTime.isCreateable()
            && Schema.SObjectType.Event.fields.EndDateTime.isCreateable();
    }

    private static Boolean canUpdateEntries() {
        return Schema.SObjectType.Event.isUpdateable()
            && Schema.SObjectType.Event.fields.OwnerId.isUpdateable()
            && Schema.SObjectType.Event.fields.Subject.isUpdateable()
            && Schema.SObjectType.Event.fields.StartDateTime.isUpdateable()
            && Schema.SObjectType.Event.fields.EndDateTime.isUpdateable();
    }
}

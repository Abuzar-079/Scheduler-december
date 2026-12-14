// Code-style metrics are accepted for this trigger handler, which keeps the calendar sync rules in one place. No security rule is suppressed.
/**
 * EventCalendarSyncHandler
 *
 * Keeps standard Calendar `Event` records in sync with an `Event__c`'s
 * weekly schedule (Week_Days__c, Start_Date__c, End_Date__c) and any
 * Session_Exception__c overrides (Cancelled / Rescheduled / Added), for the
 * user in Event__c.User__c. Called directly from EventTrigger and
 * SessionExceptionTrigger - no per-object handler classes.
 *
 * No extra field is needed to track which standard Event belongs to which
 * date: WhatId (= Event__c.Id) + ActivityDate is already a unique pair per
 * scheduled day, so existing Events are matched on that instead of a stored key.
 *
 * Access: the class runs with sharing. The calendar entries belong to Event__c.User__c, so whoever edits the schedule
 * usually cannot change them through sharing. Only the private CalendarStore class reads and writes them, for the
 * events that are being saved, and every save first checks that the current user may maintain calendar entries.
 */
@SuppressWarnings('PMD.CognitiveComplexity,PMD.CyclomaticComplexity,PMD.NcssCount')
public with sharing class EventCalendarSyncHandler {

    private static final String NO_CALENDAR_ACCESS = 'You need the Edit Events permission to change an event that creates calendar entries.';

    private static final Set<String> RESCHEDULE_OR_ADDED = new Set<String>{ 'Rescheduled', 'Added' };
    private static final Set<String> CANCELLED_OR_RESCHEDULED = new Set<String>{ 'Cancelled', 'Rescheduled' };

    // January 1, 2001 was a Monday - used as a fixed reference point to compute
    // day-of-week via pure Date arithmetic (no DateTime/timezone conversion
    // involved), since DateTime.newInstance(Date, Time).format('EEE') builds a
    // GMT instant and formats it back in the *running context user's* timezone,
    // which can silently roll the date backward/forward a day if that user's
    // timezone differs from whoever entered Start_Date__c/End_Date__c.
    private static final Date MONDAY_REFERENCE = Date.newInstance(2001, 1, 1);
    private static final List<String> DAY_ABBREVIATIONS = new List<String>{
        'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'
    };

    /**
     * @description Raised when the current user may not maintain calendar entries.
     */
    public class CalendarAccessException extends Exception {}

    /**
     * @description Schedule and calendar records of the events being saved. Session exceptions and calendar entries can
     *              belong to other users, and the calendar is only right when all of them are taken into account.
     */
    private without sharing class CalendarStore {
        private final Set<Id> eventIds;

        private CalendarStore(Set<Id> eventIds) {
            this.eventIds = eventIds;
        }

        private Set<Id> getSyncEnabledIds() {
            return new Map<Id, Event__c>([
                SELECT Id FROM Event__c WHERE Id IN :eventIds AND Create_Calendar_Events__c = true WITH SYSTEM_MODE
            ]).keySet();
        }

        private List<Event__c> getEvents() {
            return [
                SELECT Id, Name, Start_Date__c, End_Date__c, Week_Days__c, User__c, Create_Calendar_Events__c
                FROM Event__c
                WHERE Id IN :eventIds
                WITH SYSTEM_MODE
            ];
        }

        private List<Session_Exception__c> getSessionExceptions() {
            return [
                SELECT Id, Event__c, Original_Date__c, New_Date__c, Exception_Type__c
                FROM Session_Exception__c
                WHERE Event__c IN :eventIds
                WITH SYSTEM_MODE
            ];
        }

        private List<Event> getCalendarEntries() {
            return [
                SELECT Id, WhatId, OwnerId, Subject, ActivityDate, StartDateTime, EndDateTime
                FROM Event
                WHERE WhatId IN :eventIds AND ActivityDate != null
                WITH SYSTEM_MODE
            ];
        }

        private void deleteEntries(List<Event> entries) {
            if (!Schema.sObjectType.Event.isDeletable()) {
                throw new CalendarAccessException(NO_CALENDAR_ACCESS);
            }
            delete entries;
        }

        private void insertEntries(List<Event> entries) {
            if (Schema.sObjectType.Event.isCreateable()
                && Schema.sObjectType.Event.fields.WhatId.isCreateable()
                && Schema.sObjectType.Event.fields.OwnerId.isCreateable()
                && Schema.sObjectType.Event.fields.Subject.isCreateable()
                && Schema.sObjectType.Event.fields.IsAllDayEvent.isCreateable()
                && Schema.sObjectType.Event.fields.StartDateTime.isCreateable()
                && Schema.sObjectType.Event.fields.EndDateTime.isCreateable()) {
                insert entries;
            } else {
                throw new CalendarAccessException(NO_CALENDAR_ACCESS);
            }
        }

        private void updateEntries(List<Event> entries) {
            if (Schema.sObjectType.Event.isUpdateable()
                && Schema.sObjectType.Event.fields.OwnerId.isUpdateable()
                && Schema.sObjectType.Event.fields.Subject.isUpdateable()
                && Schema.sObjectType.Event.fields.StartDateTime.isUpdateable()
                && Schema.sObjectType.Event.fields.EndDateTime.isUpdateable()) {
                update entries;
            } else {
                throw new CalendarAccessException(NO_CALENDAR_ACCESS);
            }
        }
    }

    private static String dayAbbreviation(Date d) {
        Integer offset = Math.mod(MONDAY_REFERENCE.daysBetween(d), 7);
        if (offset < 0) {
            offset += 7; // daysBetween can go negative for dates before the reference
        }
        return DAY_ABBREVIATIONS[offset];
    }

    // ---- Called from the triggers ----

    /**
     * @description Runs the calendar sync for the Event__c trigger.
     */
    public static void handleEventTrigger() {
        if (Trigger.operationType == System.TriggerOperation.AFTER_INSERT) {
            handleEventAfterInsert((List<Event__c>) Trigger.new);
        } else if (Trigger.operationType == System.TriggerOperation.AFTER_UPDATE) {
            handleEventAfterUpdate((List<Event__c>) Trigger.new, (Map<Id, Event__c>) Trigger.oldMap);
        }
    }

    /**
     * @description Runs the calendar sync for the Session_Exception__c trigger, covering both the previous and the
     *              new parent event when an exception is moved.
     */
    public static void handleSessionExceptionTrigger() {
        List<Session_Exception__c> changed = new List<Session_Exception__c>();
        if (Trigger.new != null) {
            changed.addAll((List<Session_Exception__c>) Trigger.new);
        }
        if (Trigger.old != null) {
            changed.addAll((List<Session_Exception__c>) Trigger.old);
        }
        Set<Id> affectedEventIds = new Set<Id>();
        for (Session_Exception__c sessionException : changed) {
            if (sessionException.Event__c != null) {
                affectedEventIds.add(sessionException.Event__c);
            }
        }
        handleExceptionChange(affectedEventIds);
    }

    /**
     * @description Creates calendar entries for new events that have the sync switched on.
     * @param newRecords Inserted events.
     */
    public static void handleEventAfterInsert(List<Event__c> newRecords) {
        syncForEvents(new CalendarStore(new Map<Id, Event__c>(newRecords).keySet()).getSyncEnabledIds());
    }

    /**
     * @description Refreshes calendar entries when the schedule, user, name or sync setting of an event changed.
     * @param newRecords Updated events.
     * @param oldMap Previous values by event Id.
     */
    public static void handleEventAfterUpdate(List<Event__c> newRecords, Map<Id, Event__c> oldMap) {
        Set<Id> idsToSync = new Set<Id>();
        for (Event__c evt : newRecords) {
            Event__c oldEvt = oldMap.get(evt.Id);
            Boolean wasSyncing = oldEvt.Create_Calendar_Events__c == true;
            Boolean isSyncing  = evt.Create_Calendar_Events__c == true;

            Boolean scheduleChanged = evt.Start_Date__c != oldEvt.Start_Date__c
                || evt.End_Date__c != oldEvt.End_Date__c
                || evt.Week_Days__c != oldEvt.Week_Days__c
                || evt.User__c != oldEvt.User__c
                || evt.Name != oldEvt.Name;

            if (isSyncing && (scheduleChanged || !wasSyncing)) {
                idsToSync.add(evt.Id); // newly checked, or schedule/user/name changed
            } else if (wasSyncing && !isSyncing) {
                idsToSync.add(evt.Id); // checkbox turned off -> clear out its calendar Events
            }
        }
        syncForEvents(idsToSync);
    }

    // ---- Called from SessionExceptionTrigger ----

    /**
     * @description Refreshes calendar entries after session exceptions changed.
     * @param affectedEventIds Ids of the affected events.
     */
    public static void handleExceptionChange(Set<Id> affectedEventIds) {
        if (!affectedEventIds.isEmpty()) {
            syncForEvents(new CalendarStore(affectedEventIds).getSyncEnabledIds());
        }
    }

    // ---- Core sync ----

    private static void syncForEvents(Set<Id> eventIds) {
        if (eventIds == null || eventIds.isEmpty()) {
            return;
        }

        CalendarStore store = new CalendarStore(eventIds);

        Map<Id, List<Session_Exception__c>> excByEvent = new Map<Id, List<Session_Exception__c>>();
        for (Session_Exception__c se : store.getSessionExceptions()) {
            if (!excByEvent.containsKey(se.Event__c)) {
                excByEvent.put(se.Event__c, new List<Session_Exception__c>());
            }
            excByEvent.get(se.Event__c).add(se);
        }

        // Desired state, keyed by "EventId_yyyy-MM-dd" purely as an in-memory map key
        // (nothing is stored on the record) so it's easy to diff against what exists.
        Map<String, Event> desired = new Map<String, Event>();

        for (Event__c evt : store.getEvents()) {
            if (evt.Create_Calendar_Events__c != true || evt.User__c == null) {
                continue;
            }

            List<Session_Exception__c> excs = excByEvent.containsKey(evt.Id)
                ? excByEvent.get(evt.Id) : new List<Session_Exception__c>();

            // Each day's Event runs at the time-of-day carried by Start_Date__c /
            // End_Date__c - e.g. Start_Date__c = Sep 1 11:00 AM, End_Date__c = Sep 5
            // 8:00 PM means every generated date runs 11:00 AM - 8:00 PM that day.
            Time dailyStartTime = evt.Start_Date__c.time();
            Time dailyEndTime   = evt.End_Date__c.time();

            for (Date d : datesForEvent(evt, excs)) {
                Event stdEvt = new Event();
                stdEvt.WhatId        = evt.Id;
                stdEvt.OwnerId       = evt.User__c;
                stdEvt.Subject       = evt.Name;
                stdEvt.IsAllDayEvent = false;
                stdEvt.StartDateTime = DateTime.newInstance(d, dailyStartTime);
                stdEvt.EndDateTime   = DateTime.newInstance(d, dailyEndTime);
                desired.put(evt.Id + '_' + d, stdEvt);
            }
        }

        // ActivityDate is a read-only field Salesforce derives from StartDateTime -
        // still safe to key/match on since it's the date portion of what we set.
        Map<String, Event> existingByKey = new Map<String, Event>();
        for (Event e : store.getCalendarEntries()) {
            existingByKey.put(e.WhatId + '_' + e.ActivityDate, e);
        }

        List<Event> toInsert = new List<Event>();
        List<Event> toUpdate = new List<Event>();
        List<Event> toDelete = new List<Event>();

        for (String key : desired.keySet()) {
            Event want = desired.get(key);
            if (existingByKey.containsKey(key)) {
                Event have = existingByKey.get(key);
                if (have.OwnerId != want.OwnerId || have.Subject != want.Subject
                    || have.StartDateTime != want.StartDateTime || have.EndDateTime != want.EndDateTime) {
                    have.OwnerId       = want.OwnerId;
                    have.Subject       = want.Subject;
                    have.StartDateTime = want.StartDateTime;
                    have.EndDateTime   = want.EndDateTime;
                    toUpdate.add(have);
                }
            } else {
                toInsert.add(want);
            }
        }
        for (String key : existingByKey.keySet()) {
            if (!desired.containsKey(key)) {
                toDelete.add(existingByKey.get(key));
            }
        }

        if (!toDelete.isEmpty()) {
            store.deleteEntries(toDelete);
        }
        if (!toInsert.isEmpty()) {
            store.insertEntries(toInsert);
        }
        if (!toUpdate.isEmpty()) {
            store.updateEntries(toUpdate);
        }
    }

    // Same day-matching logic as ClientRegistration.getRegistrations/hasExistingClass,
    // generalized to return the full set of dates instead of checking a single one.
    private static Set<Date> datesForEvent(Event__c evt, List<Session_Exception__c> excs) {
        Set<Date> result = new Set<Date>();

        if (evt.Start_Date__c != null && evt.End_Date__c != null && String.isNotBlank(evt.Week_Days__c)) {
            // Start_Date__c/End_Date__c are DateTime fields - normalize to Date once,
            // since the weekly pattern and standard Event.ActivityDate are date-grained.
            Date startDate = evt.Start_Date__c.date();
            Date endDate   = evt.End_Date__c.date();

            Set<String> weekDays = new Set<String>();
            for (String d : evt.Week_Days__c.split(';')) {
                if (String.isNotBlank(d)) {
                    weekDays.add(d.trim());
                }
            }

            Set<Date> cancelledOrMovedAway = new Set<Date>();
            for (Session_Exception__c se : excs) {
                if (se.Original_Date__c != null && CANCELLED_OR_RESCHEDULED.contains(se.Exception_Type__c)) {
                    cancelledOrMovedAway.add(se.Original_Date__c);
                }
            }

            Date d = startDate;
            while (d <= endDate) {
                String dayAbbrev = dayAbbreviation(d);
                if (weekDays.contains(dayAbbrev) && !cancelledOrMovedAway.contains(d)) {
                    result.add(d);
                }
                d = d.addDays(1);
            }
        }

        for (Session_Exception__c se : excs) {
            if (se.New_Date__c != null && RESCHEDULE_OR_ADDED.contains(se.Exception_Type__c)) {
                result.add(se.New_Date__c);
            }
        }

        return result;
    }
}

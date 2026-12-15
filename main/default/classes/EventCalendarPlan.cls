/**
 * @description Works out the calendar entries an event should have: one entry for the user of the event on every day of
 *              its weekly schedule (Week_Days__c between Start_Date__c and End_Date__c), without the days a session
 *              exception cancels or moves away, plus the days a session exception adds or moves to. Each entry runs at
 *              the times of day of Start_Date__c and End_Date__c. Only events with Create_Calendar_Events__c, a user, a
 *              start and an end get entries. Nothing is read or saved here.
 */
public with sharing class EventCalendarPlan {

    private static final Set<String> CANCELLED_OR_RESCHEDULED = new Set<String>{ 'Cancelled', 'Rescheduled' };
    private static final Set<String> RESCHEDULED_OR_ADDED = new Set<String>{ 'Rescheduled', 'Added' };

    /**
     * @description Returns the calendar entries the events should have.
     * @param events Events with Name, User__c, Start_Date__c, End_Date__c, Week_Days__c and Create_Calendar_Events__c.
     * @param exceptions Session exceptions of these events.
     * @return Entries by key, as toKey builds it.
     */
    public static Map<String, Event> getEntries(List<Event__c> events, List<Session_Exception__c> exceptions) {
        Map<Id, List<Session_Exception__c>> exceptionsByEvent = groupByEvent(exceptions);
        Map<String, Event> entries = new Map<String, Event>();
        for (Event__c evt : events) {
            if (hasCalendar(evt)) {
                List<Session_Exception__c> eventExceptions = exceptionsByEvent.get(evt.Id);
                for (Date day : getDates(evt, eventExceptions == null ? new List<Session_Exception__c>() : eventExceptions)) {
                    entries.put(toKey(evt.Id, day), newEntry(evt, day));
                }
            }
        }
        return entries;
    }

    /**
     * @description Returns the key that pairs a calendar entry with its event and day.
     * @param eventId Id of the event.
     * @param day Day of the entry.
     * @return Key of the entry.
     */
    public static String toKey(Id eventId, Date day) {
        return eventId + '_' + day;
    }

    private static Boolean hasCalendar(Event__c evt) {
        return evt.Create_Calendar_Events__c == true && evt.User__c != null && evt.Start_Date__c != null && evt.End_Date__c != null;
    }

    private static Event newEntry(Event__c evt, Date day) {
        return new Event(
            WhatId = evt.Id,
            OwnerId = evt.User__c,
            Subject = evt.Name,
            IsAllDayEvent = false,
            StartDateTime = DateTime.newInstance(day, evt.Start_Date__c.time()),
            EndDateTime = DateTime.newInstance(day, evt.End_Date__c.time())
        );
    }

    private static Set<Date> getDates(Event__c evt, List<Session_Exception__c> exceptions) {
        Set<Date> skipped = getExceptionDates(exceptions, CANCELLED_OR_RESCHEDULED, Session_Exception__c.Original_Date__c);
        Set<String> weekDays = toWeekDays(evt.Week_Days__c);
        Set<Date> dates = new Set<Date>();
        for (Date day = evt.Start_Date__c.date(); day <= evt.End_Date__c.date(); day = day.addDays(1)) {
            if (weekDays.contains(EventScheduleDays.getDayName(day)) && !skipped.contains(day)) {
                dates.add(day);
            }
        }
        dates.addAll(getExceptionDates(exceptions, RESCHEDULED_OR_ADDED, Session_Exception__c.New_Date__c));
        return dates;
    }

    private static Set<Date> getExceptionDates(List<Session_Exception__c> exceptions, Set<String> types, Schema.SObjectField dateField) {
        Set<Date> dates = new Set<Date>();
        for (Session_Exception__c sessionException : exceptions) {
            if (types.contains(sessionException.Exception_Type__c)) {
                dates.add((Date) sessionException.get(dateField));
            }
        }
        dates.remove(null);
        return dates;
    }

    private static Set<String> toWeekDays(String weekDays) {
        Set<String> days = new Set<String>();
        for (String day : String.isBlank(weekDays) ? new List<String>() : weekDays.split(';')) {
            days.add(day.trim());
        }
        return days;
    }

    private static Map<Id, List<Session_Exception__c>> groupByEvent(List<Session_Exception__c> exceptions) {
        Map<Id, List<Session_Exception__c>> exceptionsByEvent = new Map<Id, List<Session_Exception__c>>();
        for (Session_Exception__c sessionException : exceptions) {
            if (!exceptionsByEvent.containsKey(sessionException.Event__c)) {
                exceptionsByEvent.put(sessionException.Event__c, new List<Session_Exception__c>());
            }
            exceptionsByEvent.get(sessionException.Event__c).add(sessionException);
        }
        return exceptionsByEvent;
    }
}

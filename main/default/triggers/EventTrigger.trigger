/**
 * Keeps the calendar entries of an event in line with its schedule. EventCalendarSyncHandler works out the changes and
 * checks the permissions of the user. Reading and saving stays here in system context, because the calendar entries
 * belong to the user of the event and whoever edits the schedule usually has no sharing access to them.
 */
trigger EventTrigger on Event__c (after insert, after update) {
    List<Event__c> events = EventCalendarSyncHandler.getEventsToSync(Trigger.new, Trigger.oldMap);
    EventCalendarSyncHandler.CalendarChanges changes = EventCalendarSyncHandler.getCalendarChanges(
        events,
        [SELECT Event__c, Original_Date__c, New_Date__c, Exception_Type__c
         FROM Session_Exception__c WHERE Event__c IN :events WITH SYSTEM_MODE],
        [SELECT WhatId, OwnerId, Subject, ActivityDate, StartDateTime, EndDateTime
         FROM Event WHERE WhatId IN :events AND ActivityDate != NULL WITH SYSTEM_MODE]
    );
    delete as system changes.toDelete;
    insert as system changes.toInsert;
    update as system changes.toUpdate;
}

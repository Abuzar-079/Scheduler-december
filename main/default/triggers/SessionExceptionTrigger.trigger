/**
 * Keeps the calendar entries of an event in line with its cancelled, moved and added sessions. Only events with the
 * calendar sync switched on are touched. EventCalendarSyncHandler works out the changes and checks the permissions of
 * the user. Reading and saving stays here in system context, because the calendar entries belong to the user of the
 * event and whoever edits the schedule usually has no sharing access to them.
 */
trigger SessionExceptionTrigger on Session_Exception__c (after insert, after update, after delete) {
    Set<Id> eventIds = EventCalendarSyncHandler.getEventIds(Trigger.new, Trigger.old);
    EventCalendarSyncHandler.CalendarChanges changes = EventCalendarSyncHandler.getCalendarChanges(
        [SELECT Name, Start_Date__c, End_Date__c, Week_Days__c, User__c, Create_Calendar_Events__c
         FROM Event__c WHERE Id IN :eventIds AND Create_Calendar_Events__c = TRUE WITH SYSTEM_MODE],
        [SELECT Event__c, Original_Date__c, New_Date__c, Exception_Type__c
         FROM Session_Exception__c WHERE Event__c IN :eventIds WITH SYSTEM_MODE],
        [SELECT WhatId, OwnerId, Subject, ActivityDate, StartDateTime, EndDateTime
         FROM Event WHERE WhatId IN :eventIds AND ActivityDate != NULL WITH SYSTEM_MODE]
    );
    delete as system changes.toDelete;
    insert as system changes.toInsert;
    update as system changes.toUpdate;
}

trigger EventTrigger on Event__c (after insert, after update) {
    EventCalendarSyncHandler.handleEventTrigger();
}

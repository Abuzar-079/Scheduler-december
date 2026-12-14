trigger SessionExceptionTrigger on Session_Exception__c (after insert, after update, after delete) {
    EventCalendarSyncHandler.handleSessionExceptionTrigger();
}

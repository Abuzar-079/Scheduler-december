trigger SessionExceptionTrigger on Session_Exception__c (after insert, after update, after delete) {
    Set<Id> affectedEventIds = new Set<Id>();
    
    if (Trigger.isInsert || Trigger.isUpdate) {
        for (Session_Exception__c se : Trigger.new) {
            if (se.Event__c != null) affectedEventIds.add(se.Event__c);
        }
    }
    if (Trigger.isUpdate || Trigger.isDelete) {
        for (Session_Exception__c se : Trigger.old) {
            if (se.Event__c != null) affectedEventIds.add(se.Event__c);
        }
    }
    
    EventCalendarSyncHandler.handleExceptionChange(affectedEventIds);
}
trigger EventTrigger on Event__c (after insert, after update) {
    if (Trigger.isAfter && Trigger.isInsert) {
        EventCalendarSyncHandler.handleEventAfterInsert(Trigger.new);
    }
    if (Trigger.isAfter && Trigger.isUpdate) {
        EventCalendarSyncHandler.handleEventAfterUpdate(Trigger.new, Trigger.oldMap);
    }
}
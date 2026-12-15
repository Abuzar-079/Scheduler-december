/**
 * @description Cancels registrations from the queue screen. Only reasons from the Cancellation Reasons picklist are
 *              accepted, and the registration is read and saved with the access of the current user.
 */
public with sharing class Queue_Sch {

    /**
     * @description Cancels a registration and stores the reason when one is given.
     * @param regId Id of the registration. Nothing happens when it is blank.
     * @param cancelReason Reason picked by the user, or blank.
     */
    public static void cancelRegistration(String regId, String cancelReason) {
        if (String.isBlank(regId)) {
            return;
        }
        String reason = getValidReason(cancelReason);
        checkAccess(reason);
        Registration_SCH__c registration = [SELECT Id FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE LIMIT 1];
        Registration_SCH__c change = new Registration_SCH__c(Id = registration.Id, Status__c = 'Cancelled');
        if (reason != null) {
            change.Cancellation_Reasons__c = reason;
        }
        try {
            update as user change;
        } catch (DmlException e) {
            throw new Queue_Sch_CustomException('Unable to cancel the registration. ' + e.getDmlMessage(0));
        }
    }

    private static String getValidReason(String cancelReason) {
        if (String.isBlank(cancelReason)) {
            return null;
        }
        for (Schema.PicklistEntry entry : Registration_SCH__c.Cancellation_Reasons__c.getDescribe().getPicklistValues()) {
            if (entry.getValue() == cancelReason) {
                return cancelReason;
            }
        }
        throw new Queue_Sch_CustomException('Invalid cancellation reason.');
    }

    private static void checkAccess(String reason) {
        Boolean canCancel = Schema.SObjectType.Registration_SCH__c.isUpdateable()
            && Schema.SObjectType.Registration_SCH__c.fields.Status__c.isUpdateable();
        Boolean canStoreReason = reason == null || Schema.SObjectType.Registration_SCH__c.fields.Cancellation_Reasons__c.isUpdateable();
        if (!canCancel || !canStoreReason) {
            throw new Queue_Sch_CustomException('Insufficient access to cancel registrations.');
        }
    }
}

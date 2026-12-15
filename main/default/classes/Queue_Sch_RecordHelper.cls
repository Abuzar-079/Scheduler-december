/**
 * @description Saves what is entered on the queue screen: walk-ins and times for registrations that are already
 *              listed. The checks and the saving are done by QueueCheckInService.
 */
public with sharing class Queue_Sch_RecordHelper {

    /**
     * @description Books a time for a registration that is already listed and checks it in.
     * @param request Registration, customer details, location, service, start time and reschedule reason. Nothing is
     *        saved when it has no start time.
     * @return errMsg set when the time cannot be booked, for example when it is on an earlier day.
     */
    @AuraEnabled
    public static Queue_Sch_Wrapper updateExistRecords(Queue_Sch_UpdateExistRecordsRequest request) {
        Queue_Sch_Wrapper result = new Queue_Sch_Wrapper();
        if (request == null || request.selSlotST == null) {
            return result;
        }
        try {
            result.errMsg = QueueCheckInService.bookExisting(request);
        } catch (Exception e) {
            throw toAuraError(e);
        }
        return result;
    }

    /**
     * @description Adds a walk-in customer to the queue and checks them in.
     * @param request Customer, location, service, staff member and time entered on the screen.
     * @return errMsg set when the walk-in cannot be added, for example when the time has passed. Nothing is saved then.
     */
    @AuraEnabled
    public static Queue_Sch_Wrapper insertRecords(Queue_Sch_InsertRecordsRequest request) {
        Queue_Sch_Wrapper result = new Queue_Sch_Wrapper();
        try {
            result.errMsg = QueueCheckInService.addWalkIn(request);
        } catch (Exception e) {
            throw toAuraError(e);
        }
        return result;
    }

    private static AuraHandledException toAuraError(Exception cause) {
        String message = cause instanceof DmlException ? ((DmlException) cause).getDmlMessage(0) : cause.getMessage();
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }
}

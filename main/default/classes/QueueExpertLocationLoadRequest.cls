/**
 * @description Filters of the Queue Expert screen's queue. Blank filters are ignored.
 */
public class QueueExpertLocationLoadRequest {
    /**
     * @description Id of the location.
     */
    @AuraEnabled public String locationId { get; set; }
    /**
     * @description Id of the staff member (User__c). Blank means the current user.
     */
    @AuraEnabled public String resourceId { get; set; }
    /**
     * @description Id of the service.
     */
    @AuraEnabled public String serviceId { get; set; }
    /**
     * @description Appointment category, such as Todays Appointments.
     */
    @AuraEnabled public String category { get; set; }
}

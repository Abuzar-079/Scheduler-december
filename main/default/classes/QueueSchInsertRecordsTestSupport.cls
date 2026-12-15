/**
 * @description Builds the requests the queue screen sends for walk-ins and bookings, using the records of
 *              Queue_SchTestDataFactory.
 */
@IsTest
public class QueueSchInsertRecordsTestSupport {

    /**
     * @description Returns the location the test data factory creates.
     * @return Id of 'Test Location'.
     */
    public static Id getLocationId() {
        return [SELECT Id FROM Expert_Location__c WHERE Name = 'Test Location' LIMIT 1].Id;
    }

    /**
     * @description Returns the service the test data factory creates.
     * @return Id of 'Test Service'.
     */
    public static Id getServiceId() {
        return [SELECT Id FROM Product2 WHERE Name = 'Test Service' LIMIT 1].Id;
    }

    /**
     * @description Builds a walk-in for the test location and service, handled by the current user.
     * @param email Email of the customer.
     * @param startTime Time picked on the screen.
     * @return Request as the screen sends it.
     */
    public static Queue_Sch_InsertRecordsRequest newWalkIn(String email, DateTime startTime) {
        Queue_Sch_InsertRecordsRequest request = new Queue_Sch_InsertRecordsRequest();
        request.fname = 'Walk';
        request.lname = 'In';
        request.email = email;
        request.phone = '5550100';
        request.location = getLocationId();
        request.service = getServiceId();
        request.serviceId = request.service;
        request.res = UserInfo.getUserId();
        request.selSlotST = startTime;
        request.selSlotET = startTime.addMinutes(30);
        return request;
    }

    /**
     * @description Builds a booking for a registration that is already listed, at the test location and service.
     * @param registrationId Id of the registration.
     * @param startTime Time picked on the screen.
     * @return Request as the screen sends it.
     */
    public static Queue_Sch_UpdateExistRecordsRequest newBooking(Id registrationId, DateTime startTime) {
        Queue_Sch_UpdateExistRecordsRequest request = new Queue_Sch_UpdateExistRecordsRequest();
        request.qId = registrationId;
        request.fname = 'Updated';
        request.lname = 'Customer';
        request.email = 'updated@test.com';
        request.phone = '9999999999';
        request.location = getLocationId();
        request.service = getServiceId();
        request.selSlotST = startTime;
        return request;
    }
}

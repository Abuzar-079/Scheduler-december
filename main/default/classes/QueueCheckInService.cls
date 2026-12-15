/**
 * @description Checks customers in on the queue screen: adds walk-ins and books a time for registrations that are
 *              already listed. Every request is checked before anything is saved, and records are read and saved with
 *              the access of the current user.
 */
public with sharing class QueueCheckInService {
    @TestVisible private static final String PAST_TIME = 'This booking cannot be added for the past time.';
    @TestVisible private static final String NO_QUEUE = 'No Queue record available for selected location.';
    @TestVisible private static final String NO_SERVICE = 'The selected service is not available.';
    private static final Integer DEFAULT_MINUTES = 30;

    /**
     * @description Adds a walk-in customer to the queue of a location and checks them in with the next token number.
     *              The customer is linked to a contact with the same email and phone, the same email or the same
     *              phone, in that order; when none exists a contact is created.
     * @param request Customer, location, service, staff member and time entered on the queue screen.
     * @return Why the walk-in cannot be added, or null when it was saved.
     */
    public static String addWalkIn(Queue_Sch_InsertRecordsRequest request) {
        if (request.selSlotST != null && request.selSlotST < System.now()) {
            return PAST_TIME;
        }
        Id queueId = getActiveQueueId(request.location);
        String problem = checkServiceAndQueue(request.service, queueId);
        if (problem != null) {
            return problem;
        }
        Registration_SCH__c walkIn = newWalkIn(request, queueId);
        walkIn.Contact__c = findOrCreateContact(request);
        insert as user walkIn;
        return null;
    }

    /**
     * @description Books a time for a registration that is already listed and checks it in with the next token number
     *              when it was not checked in yet. The end time follows the duration of the service, or 30 minutes.
     * @param request Registration, customer details, location, service, start time and reschedule reason.
     * @return Why the registration cannot be booked, or null when it was saved.
     */
    public static String bookExisting(Queue_Sch_UpdateExistRecordsRequest request) {
        if (request.selSlotST.date() < Date.today()) {
            return PAST_TIME;
        }
        Id queueId = getActiveQueueId(request.location);
        String problem = checkServiceAndQueue(request.service, queueId);
        if (problem != null) {
            return problem;
        }
        Registration_SCH__c current = [SELECT Id, Check_In__c FROM Registration_SCH__c WHERE Id = :request.qId WITH USER_MODE LIMIT 1];
        Registration_SCH__c change = newBooking(request, queueId);
        if (!current.Check_In__c) {
            change.Booked_Current_Status__c = 'NotInProgress';
            change.Check_In__c = true;
            change.Customer_Status__c = 'Attended';
            change.Queue_Number__c = getNextTokenNumber(request.location);
        }
        change.Id = current.Id;
        RegistrationService.updateRegistration(change);
        return null;
    }

    /**
     * @description Returns the token number the next check-in of today at a location will get.
     * @param locationId Id of the location.
     * @return Token number with at least two digits, such as 03.
     */
    public static String getNextTokenNumber(String locationId) {
        Integer checkedIn = [
            SELECT COUNT()
            FROM Registration_SCH__c
            WHERE Expert_Location__c = :locationId
              AND (Appointment_DateDt__c = TODAY OR Booked_Date__c = TODAY)
              AND Check_In__c = TRUE
            WITH USER_MODE
        ];
        return String.valueOf(checkedIn + 1).leftPad(2, '0');
    }

    private static String checkServiceAndQueue(String service, Id queueId) {
        if (String.isNotBlank(service) && [SELECT COUNT() FROM Product2 WHERE Id = :service WITH USER_MODE] == 0) {
            return NO_SERVICE;
        }
        return queueId == null ? NO_QUEUE : null;
    }

    private static Id getActiveQueueId(String location) {
        String locationId = String.isBlank(location) ? null : location;
        List<Queue__c> queues = [SELECT Id FROM Queue__c WHERE Location__c = :locationId AND Status__c = 'Active' WITH USER_MODE LIMIT 1];
        return queues.isEmpty() ? null : queues[0].Id;
    }

    private static Registration_SCH__c newWalkIn(Queue_Sch_InsertRecordsRequest request, Id queueId) {
        String locationId = String.isBlank(request.location) ? null : request.location;
        return new Registration_SCH__c(
            Customer_Name__c = request.fname,
            Customer_Lastname__c = request.lname,
            Customer_Email__c = request.email,
            Customer_Contact__c = request.phone,
            Registration_Time__c = request.selSlotST,
            End_Time__c = request.selSlotET,
            Expert_Location__c = locationId,
            Product2__c = String.isBlank(request.service) ? null : request.service,
            User__c = String.isBlank(request.res) ? null : request.res,
            Resource_Email__c = getUserEmail(request.res),
            Queue__c = queueId,
            Status__c = 'Booked',
            Booked_Current_Status__c = 'NotInProgress',
            Booked_Date__c = System.now(),
            Checked_in_Date_Time__c = System.now(),
            Check_In__c = true,
            Customer_Status__c = 'Attended',
            Registration_Type__c = 'Walk in',
            Queue_Number__c = getNextTokenNumber(locationId)
        );
    }

    private static Registration_SCH__c newBooking(Queue_Sch_UpdateExistRecordsRequest request, Id queueId) {
        Registration_SCH__c change = new Registration_SCH__c(
            Customer_Name__c = request.fname,
            Customer_Lastname__c = request.lname,
            Customer_Email__c = request.email,
            Customer_Contact__c = request.phone,
            Registration_Time__c = request.selSlotST,
            End_Time__c = request.selSlotST.addMinutes(getDurationMinutes(request.service)),
            Status__c = 'Booked',
            Queue__c = queueId,
            Booked_Date__c = System.now(),
            Checked_in_Date_Time__c = System.now()
        );
        if (String.isNotBlank(request.location)) {
            change.Expert_Location__c = request.location;
        }
        if (String.isNotBlank(request.service)) {
            change.Product2__c = request.service;
        }
        if (String.isNotBlank(request.reschedule)) {
            change.Cancellation_Reasons__c = request.reschedule;
        }
        return change;
    }

    private static Integer getDurationMinutes(String service) {
        if (String.isBlank(service)) {
            return DEFAULT_MINUTES;
        }
        List<Product2> services = [SELECT SCH_Duration__c FROM Product2 WHERE Id = :service AND SCH_Duration__c != null WITH USER_MODE LIMIT 1];
        return services.isEmpty() ? DEFAULT_MINUTES : services[0].SCH_Duration__c.intValue();
    }

    private static String getUserEmail(String userId) {
        if (String.isBlank(userId)) {
            return null;
        }
        List<User> users = [SELECT Email FROM User WHERE Id = :userId WITH USER_MODE LIMIT 1];
        return users.isEmpty() ? null : users[0].Email;
    }

    private static Id findOrCreateContact(Queue_Sch_InsertRecordsRequest request) {
        List<Contact> matches = findContacts(request.email, request.phone);
        if (!matches.isEmpty()) {
            return matches[0].Id;
        }
        Contact customer = new Contact(FirstName = request.fname, LastName = request.lname, Email = request.email, MobilePhone = request.phone);
        // The walk-in is still added when the contact cannot be created (for example a duplicate rule blocks it): the
        // registration keeps the customer's name, email and phone.
        Database.SaveResult saved = Database.insert(customer, false, AccessLevel.USER_MODE);
        return saved.isSuccess() ? saved.getId() : null;
    }

    private static List<Contact> findContacts(String email, String phone) {
        if (String.isNotBlank(email) && String.isNotBlank(phone)) {
            List<Contact> both = [SELECT Id FROM Contact WHERE Email = :email AND MobilePhone = :phone WITH USER_MODE LIMIT 1];
            if (!both.isEmpty()) {
                return both;
            }
        }
        if (String.isNotBlank(email)) {
            return [SELECT Id FROM Contact WHERE Email = :email WITH USER_MODE LIMIT 1];
        }
        if (String.isNotBlank(phone)) {
            return [SELECT Id FROM Contact WHERE MobilePhone = :phone WITH USER_MODE LIMIT 1];
        }
        return new List<Contact>();
    }
}

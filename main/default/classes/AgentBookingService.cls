/**
 * @description Work of the Create Booking agent action: books the attendees once the user has confirmed,
 * and returns the registration numbers. The global action class only passes its request here.
 */
public with sharing class AgentBookingService {

    /**
     * @description Books the attendees of a confirmed request.
     * @param request Booking request of the agent.
     * @return Registration numbers, or the reason the booking was not made.
     */
    public static CreateBookingAction.BookingResult book(CreateBookingAction.BookingRequest request) {
        if (request.confirmed != true) {
            return failed('Booking was not confirmed by the user.');
        }
        List<Registration_SCH__c> created = getCreated(EventBookingService.createFromAgent(request));
        if (created.isEmpty()) {
            return failed('Booking could not be completed.');
        }
        CreateBookingAction.BookingResult result = newResult();
        result.success = true;
        for (Registration_SCH__c registration : created) {
            CreateBookingAction.BookingConfirmation confirmation = new CreateBookingAction.BookingConfirmation();
            confirmation.registrationNumber = registration.Name;
            confirmation.attendeeName = (registration.Customer_Name__c + ' ' + registration.Customer_Lastname__c).trim();
            result.confirmations.add(confirmation);
        }
        return result;
    }

    /**
     * @description Returns a result that reports an error.
     * @param message Message for the agent.
     * @return Failed result.
     */
    public static CreateBookingAction.BookingResult failed(String message) {
        CreateBookingAction.BookingResult result = newResult();
        result.hasError = true;
        result.errorMessage = message;
        return result;
    }

    private static CreateBookingAction.BookingResult newResult() {
        CreateBookingAction.BookingResult result = new CreateBookingAction.BookingResult();
        result.confirmations = new List<CreateBookingAction.BookingConfirmation>();
        result.success = false;
        result.hasError = false;
        return result;
    }

    private static List<Registration_SCH__c> getCreated(EventBooking_Sch.ResultWrapper booking) {
        Set<Id> registrationIds = new Set<Id>();
        registrationIds.addAll(getIds(booking.parentRegs));
        registrationIds.addAll(getIds(booking.childRegs));
        registrationIds.remove(null);
        if (registrationIds.isEmpty()) {
            return new List<Registration_SCH__c>();
        }
        return [
            SELECT Id, Name, Customer_Name__c, Customer_Lastname__c FROM Registration_SCH__c
            WHERE Id IN :registrationIds WITH USER_MODE
        ];
    }

    private static Set<Id> getIds(List<Registration_SCH__c> registrations) {
        Set<Id> registrationIds = new Set<Id>();
        for (Registration_SCH__c registration : registrations == null ? new List<Registration_SCH__c>() : registrations) {
            registrationIds.add(registration.Id);
        }
        return registrationIds;
    }
}

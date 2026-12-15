/**
 * @description Agent action that books attendees into an event slot.
 * It is global because Agentforce runs an Apex action of a managed package only when its class,
 * method and variables are global ("Design Managed Apex for Agentforce"). The work is done in public classes.
 */
global with sharing class CreateBookingAction {
    /**
     * @description One attendee to register.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class AttendeeInput {
        @InvocableVariable(required=true description='Contact Id of this attendee, from a prior Find Contact result.')
        global String contactId;
        @InvocableVariable(required=true description='First name of this attendee.')
        global String firstName;
        @InvocableVariable(required=true description='Last name of this attendee.')
        global String lastName;
        @InvocableVariable(required=false description='Email of this attendee.')
        global String email;
        @InvocableVariable(required=false description='Phone of this attendee.')
        global String phone;
    }
    /**
     * @description Booking confirmed by the user.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class BookingRequest {
        @InvocableVariable(required=true description='The Event Id being registered for.')
        global String eventId;
        @InvocableVariable(required=false description='The Event Zone Id for the chosen slot, if the event uses zones/slots. Leave blank if not applicable.')
        global String zoneId;
        @InvocableVariable(required=true description='Start date/time of the chosen slot, in the same format returned by Get Event Schedule.')
        global String startDateTime;
        @InvocableVariable(required=true description='End date/time of the chosen slot.')
        global String endDateTime;
        @InvocableVariable(required=true description='Location Id for the chosen slot.')
        global String locationId;
        @InvocableVariable(required=true description='The primary attendee (first in the list) plus any additional attendees to register together.')
        global List<AttendeeInput> attendees;
        @InvocableVariable(required=true description='Must be true. Only call this action after the user has explicitly confirmed the booking details.')
        global Boolean confirmed;
    }
    /**
     * @description Confirmation of one registration.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class BookingConfirmation {
        @InvocableVariable global String registrationNumber;
        @InvocableVariable global String attendeeName;
    }
    /**
     * @description Outcome of the booking.
     */
    @JsonAccess(serializable='always' deserializable='always')
    global class BookingResult {
        @InvocableVariable global List<BookingConfirmation> confirmations;
        @InvocableVariable global Boolean success;
        @InvocableVariable global Boolean hasError;
        @InvocableVariable global String errorMessage;
    }

    /**
     * @description Books one or more attendees into an event slot after the user confirmed the details.
     * @param requests Requests passed in by the agent or flow.
     * @return One result per request.
     */
    @InvocableMethod(label='Create Booking' description='Books one or more attendees into an event slot. Only call this after the user has explicitly confirmed all details — never call it speculatively.')
    global static List<BookingResult> createBooking(List<BookingRequest> requests) {
        BookingResult result;
        try {
            result = AgentBookingService.book(requests[0]);
        } catch (Exception e) {
            result = AgentBookingService.failed('An error occurred while booking. Please try again.');
        }
        return new List<BookingResult>{ result };
    }
}

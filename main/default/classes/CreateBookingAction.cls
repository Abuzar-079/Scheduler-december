// global is required: subscriber orgs add these invocable actions to their own Agentforce agents and flows. Code-style metrics are accepted. No security rule is suppressed.
/**
 * @description Agent action that books attendees into an event slot.
 */
@SuppressWarnings('PMD.AvoidGlobalModifier,PMD.CognitiveComplexity,PMD.CyclomaticComplexity,PMD.NcssCount')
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
        BookingResult result = new BookingResult();
        result.confirmations = new List<BookingConfirmation>();
        result.success = false;
        result.hasError = false;

        BookingRequest req = requests[0];

        if (req.confirmed != true) {
            result.hasError = true;
            result.errorMessage = 'Booking was not confirmed by the user.';
            return new List<BookingResult>{ result };
                }

        try {
            List<EventBooking_Sch.BookingGroup> groups = new List<EventBooking_Sch.BookingGroup>();
            EventBooking_Sch.BookingGroup grp = new EventBooking_Sch.BookingGroup();

            List<Registration_SCH__c> regs = new List<Registration_SCH__c>();
            for (Integer i = 0; i < req.attendees.size(); i++) {
                AttendeeInput a = req.attendees[i];
                Registration_SCH__c r = new Registration_SCH__c();
                r.Event__c = req.eventId;
                r.Contact__c = a.contactId;
                r.Customer_Name__c = a.firstName;
                r.Customer_Lastname__c = a.lastName;
                r.Customer_Email__c = a.email;
                r.Customer_Contact__c = a.phone;
                r.Registration_Type__c = 'Online';
                r.Status__c = 'Booked';
                r.Customer_Status__c = 'Not Attended';
                r.Registration_Time__c = DateTime.valueOf(req.startDateTime.replace('T', ' '));
                r.End_Time__c = DateTime.valueOf(req.endDateTime.replace('T', ' '));
                r.Expert_Location__c = req.locationId;
                if (String.isNotBlank(req.zoneId)) {
                    r.Event_Zone__c = req.zoneId;
                }
                regs.add(r);
            }

            grp.parent = regs[0];
            grp.children = new List<Registration_SCH__c>();
            for (Integer i = 1; i < regs.size(); i++) {
                grp.children.add(regs[i]);
            }
            groups.add(grp);
            EventBooking_Sch.ResultWrapper wrapperResult = EventBooking_Sch.createEventBookings(JSON.serialize(groups));

            Set<Id> allRegIds = new Set<Id>();
            if (wrapperResult.parentRegs != null) {
                for (Registration_SCH__c r : wrapperResult.parentRegs) {
                    if (r.Id != null) {
                        allRegIds.add(r.Id);
                    }
                }
            }
            if (wrapperResult.childRegs != null) {
                for (Registration_SCH__c r : wrapperResult.childRegs) {
                    if (r.Id != null) {
                        allRegIds.add(r.Id);
                    }
                }
            }

            if (!allRegIds.isEmpty()) {
                List<Registration_SCH__c> allInserted = [SELECT Id, Name, Customer_Name__c, Customer_Lastname__c FROM Registration_SCH__c WHERE Id IN :allRegIds WITH USER_MODE];
                result.success = true;
                for (Registration_SCH__c reg : allInserted) {
                    BookingConfirmation c = new BookingConfirmation();
                    c.registrationNumber = reg.Name;
                    c.attendeeName = (reg.Customer_Name__c + ' ' + reg.Customer_Lastname__c).trim();
                    result.confirmations.add(c);
                }
            } else {
                result.hasError = true;
                result.errorMessage = 'Booking could not be completed.';
            }
        } catch (Exception e) {
            result.hasError = true;
            result.errorMessage = 'An error occurred while booking. Please try again.';
        }

        return new List<BookingResult>{ result };
            }
}

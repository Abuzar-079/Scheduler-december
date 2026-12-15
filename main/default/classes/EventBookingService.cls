/**
 * @description Creates the registrations of a booking. The booking screen and the booking agent action both save through
 *              this class, so they follow the same rules. Records are saved with the access of the current user.
 */
public with sharing class EventBookingService {

    private static final String EVENT_RECORD_TYPE = 'Event';

    /**
     * @description Books the groups put together on the booking screen.
     * @param bookingGroupsJson JSON list of booking groups.
     * @return Created registrations.
     */
    public static EventBooking_Sch.ResultWrapper createFromScreen(String bookingGroupsJson) {
        return createRegistrations(bookingGroupsJson, null);
    }

    /**
     * @description Books the attendees confirmed in a conversation with the agent.
     * @param request Confirmed booking.
     * @return Created registrations.
     */
    public static EventBooking_Sch.ResultWrapper createFromAgent(CreateBookingAction.BookingRequest request) {
        return createRegistrations(null, request);
    }

    private static EventBooking_Sch.ResultWrapper createRegistrations(String bookingGroupsJson, CreateBookingAction.BookingRequest request) {
        List<EventBooking_Sch.BookingGroup> groups = request == null
            ? (List<EventBooking_Sch.BookingGroup>) JSON.deserialize(bookingGroupsJson, List<EventBooking_Sch.BookingGroup>.class)
            : buildGroups(request);
        List<Registration_SCH__c> mainRegs = getMainRegistrations(groups);
        assertEventAccess();

        // The contact is found or created once and used for every main registration without one
        if (!mainRegs.isEmpty() && String.isBlank(mainRegs[0].Contact__c)) {
            Id contactId = findContactId(mainRegs[0]);
            if (contactId == null) {
                Contact newContact = buildContact(mainRegs[0]);
                insert as user newContact;
                contactId = newContact.Id;
            }
            applyContact(mainRegs, contactId);
        }

        BookingConflictService.assertNoConflicts(getAllRegistrations(groups));

        if (Schema.sObjectType.Registration_SCH__c.isCreateable()) {
            insert as user mainRegs;
        }

        // The additional attendees point to the main registration of their group, which has its Id now
        List<Registration_SCH__c> additionalRegs = linkAdditionalAttendees(groups);
        if (!additionalRegs.isEmpty() && Schema.sObjectType.Registration_SCH__c.isCreateable()) {
            insert as user additionalRegs;
        }
        return buildResult(mainRegs, additionalRegs);
    }

    private static List<EventBooking_Sch.BookingGroup> buildGroups(CreateBookingAction.BookingRequest request) {
        List<Registration_SCH__c> regs = new List<Registration_SCH__c>();
        for (CreateBookingAction.AttendeeInput attendee : request.attendees) {
            Registration_SCH__c reg = new Registration_SCH__c(
                Event__c = request.eventId,
                Contact__c = attendee.contactId,
                Customer_Name__c = attendee.firstName,
                Customer_Lastname__c = attendee.lastName,
                Customer_Email__c = attendee.email,
                Customer_Contact__c = attendee.phone,
                Registration_Type__c = 'Online',
                Status__c = 'Booked',
                Customer_Status__c = 'Not Attended',
                Registration_Time__c = DateTime.valueOf(request.startDateTime.replace('T', ' ')),
                End_Time__c = DateTime.valueOf(request.endDateTime.replace('T', ' ')),
                Expert_Location__c = request.locationId
            );
            if (String.isNotBlank(request.zoneId)) {
                reg.Event_Zone__c = request.zoneId;
            }
            regs.add(reg);
        }
        EventBooking_Sch.BookingGroup bookingGroup = new EventBooking_Sch.BookingGroup();
        bookingGroup.parent = regs.remove(0);
        bookingGroup.children = regs;
        return new List<EventBooking_Sch.BookingGroup>{ bookingGroup };
    }

    private static List<Registration_SCH__c> getMainRegistrations(List<EventBooking_Sch.BookingGroup> groups) {
        Id recordTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get(EVENT_RECORD_TYPE).getRecordTypeId();
        List<Registration_SCH__c> mainRegs = new List<Registration_SCH__c>();
        for (EventBooking_Sch.BookingGroup bookingGroup : groups) {
            bookingGroup.parent.Id = null;
            if (Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isCreateable()) {
                bookingGroup.parent.RecordTypeId = recordTypeId;
            }
            mainRegs.add(bookingGroup.parent);
        }
        return mainRegs;
    }

    private static void assertEventAccess() {
        if (!Schema.sObjectType.Event__c.isAccessible() || !Schema.sObjectType.Event__c.isCreateable()) {
            throw new EventBooking_Sch.CustomArshadException('Insufficient Permissions : No access to create Registrations');
        }
    }

    private static Id findContactId(Registration_SCH__c reg) {
        List<Contact> matches = [
            SELECT Id FROM Contact
            WHERE FirstName = :reg.Customer_Name__c
            AND LastName  = :reg.Customer_Lastname__c
            AND Email     = :reg.Customer_Email__c
            AND (MobilePhone = :reg.Customer_Contact__c OR Phone = :reg.Customer_Contact__c)
            WITH USER_MODE
            LIMIT 1
        ];
        return matches.isEmpty() ? null : matches[0].Id;
    }

    private static Contact buildContact(Registration_SCH__c reg) {
        return new Contact(
            FirstName = reg.Customer_Name__c,
            LastName  = reg.Customer_Lastname__c,
            Email     = reg.Customer_Email__c,
            MobilePhone = reg.Customer_Contact__c,
            Phone = reg.Customer_Contact__c
        );
    }

    private static void applyContact(List<Registration_SCH__c> regs, Id contactId) {
        for (Registration_SCH__c reg : regs) {
            if (String.isBlank(reg.Contact__c)) {
                reg.Contact__c = contactId;
            }
        }
    }

    private static List<Registration_SCH__c> getAllRegistrations(List<EventBooking_Sch.BookingGroup> groups) {
        List<Registration_SCH__c> mainRegs = new List<Registration_SCH__c>();
        List<Registration_SCH__c> additionalRegs = new List<Registration_SCH__c>();
        for (EventBooking_Sch.BookingGroup bookingGroup : groups) {
            mainRegs.add(bookingGroup.parent);
            if (bookingGroup.children != null) {
                additionalRegs.addAll(bookingGroup.children);
            }
        }
        mainRegs.addAll(additionalRegs);
        return mainRegs;
    }

    private static List<Registration_SCH__c> linkAdditionalAttendees(List<EventBooking_Sch.BookingGroup> groups) {
        List<Registration_SCH__c> additionalRegs = new List<Registration_SCH__c>();
        for (EventBooking_Sch.BookingGroup bookingGroup : groups) {
            if (bookingGroup.children == null) {
                continue;
            }
            for (Registration_SCH__c reg : bookingGroup.children) {
                if (Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isCreateable()) {
                    reg.Registration_SCH__c = bookingGroup.parent.Id;
                }
                additionalRegs.add(reg);
            }
        }
        return additionalRegs;
    }

    private static EventBooking_Sch.ResultWrapper buildResult(List<Registration_SCH__c> mainRegs, List<Registration_SCH__c> additionalRegs) {
        Set<Id> regIds = new Set<Id>();
        for (Registration_SCH__c reg : mainRegs) {
            regIds.add(reg.Id);
        }
        for (Registration_SCH__c reg : additionalRegs) {
            regIds.add(reg.Id);
        }
        EventBooking_Sch.ResultWrapper result = new EventBooking_Sch.ResultWrapper();
        result.parentRegs = mainRegs;
        result.childRegs = additionalRegs;
        result.resultRegs = [
            SELECT Id, Name, Registration_Time__c, End_Time__c, Event__r.Name, Event_Zone__r.Name,
                   Expert_Location__r.Name, Number_of_other_persons__c
            FROM Registration_SCH__c
            WHERE Id IN :regIds
            WITH USER_MODE
            LIMIT 1000
        ];
        return result;
    }
}

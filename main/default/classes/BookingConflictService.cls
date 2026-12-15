/**
 * @description Refuses bookings of people who are already registered for the event or booked elsewhere at that time.
 */
public with sharing class BookingConflictService {

    /**
     * @description Checks new registrations against the saved ones and against each other.
     * @param newRegs Registrations that are about to be saved.
     */
    public static void assertNoConflicts(List<Registration_SCH__c> newRegs) {
        Map<String, List<Registration_SCH__c>> knownByAttendee = getExistingRegistrations(newRegs);
        for (Registration_SCH__c newReg : newRegs) {
            String key = getAttendeeKey(newReg);
            if (!knownByAttendee.containsKey(key)) {
                knownByAttendee.put(key, new List<Registration_SCH__c>());
            }
            for (Registration_SCH__c known : knownByAttendee.get(key)) {
                assertNoConflict(newReg, known);
            }
            // Also catches conflicts within the same booking, when several schedules are picked at once
            knownByAttendee.get(key).add(newReg);
        }
    }

    private static String getAttendeeKey(Registration_SCH__c reg) {
        String identity;
        if (String.isNotBlank(reg.Customer_Email__c)) {
            identity = reg.Customer_Email__c.toLowerCase();
        } else if (String.isNotBlank(reg.Customer_Contact__c)) {
            identity = reg.Customer_Contact__c;
        } else {
            identity = (reg.Customer_Name__c == null ? '' : reg.Customer_Name__c) + '|'
                + (reg.Customer_Lastname__c == null ? '' : reg.Customer_Lastname__c);
        }
        return (reg.Contact__c == null ? '' : reg.Contact__c) + '::' + identity;
    }

    private static Map<String, List<Registration_SCH__c>> getExistingRegistrations(List<Registration_SCH__c> newRegs) {
        Map<String, List<Registration_SCH__c>> existingByAttendee = new Map<String, List<Registration_SCH__c>>();
        Set<Id> contactIds = new Set<Id>();
        Set<String> emails = new Set<String>();
        for (Registration_SCH__c reg : newRegs) {
            if (reg.Contact__c != null) {
                contactIds.add(reg.Contact__c);
            }
            if (String.isNotBlank(reg.Customer_Email__c)) {
                emails.add(reg.Customer_Email__c.toLowerCase());
            }
        }
        for (Registration_SCH__c existing : [
            SELECT Id, Contact__c, Event__c, Event__r.Name, Registration_Time__c, End_Time__c,
                   Customer_Email__c, Customer_Contact__c, Customer_Name__c, Customer_Lastname__c
            FROM Registration_SCH__c
            WHERE Status__c != 'Cancelled'
              AND (Contact__c IN :contactIds OR Customer_Email__c IN :emails)
            WITH USER_MODE
        ]) {
            String key = getAttendeeKey(existing);
            if (!existingByAttendee.containsKey(key)) {
                existingByAttendee.put(key, new List<Registration_SCH__c>());
            }
            existingByAttendee.get(key).add(existing);
        }
        return existingByAttendee;
    }

    private static void assertNoConflict(Registration_SCH__c newReg, Registration_SCH__c known) {
        String attendeeLabel = String.isNotBlank(newReg.Customer_Name__c)
            ? (newReg.Customer_Name__c + ' ' + newReg.Customer_Lastname__c).trim()
            : 'This attendee';
        if (known.Event__c == newReg.Event__c) {
            throw buildConflict(attendeeLabel + ' is already registered for "' + known.Event__r.Name + '".');
        }
        Boolean overlaps = newReg.Registration_Time__c != null && newReg.End_Time__c != null
            && known.Registration_Time__c != null && known.End_Time__c != null
            && newReg.Registration_Time__c < known.End_Time__c
            && newReg.End_Time__c > known.Registration_Time__c;
        if (overlaps) {
            throw buildConflict(attendeeLabel + ' is already booked for "' + known.Event__r.Name + '" at this time.');
        }
    }

    private static AuraHandledException buildConflict(String message) {
        AuraHandledException conflict = new AuraHandledException(message);
        conflict.setMessage(message);
        return conflict;
    }
}

/**
 * @description Finds the contacts offered in the booking screen and in the Find Contact agent action.
 */
public with sharing class BookingContactService {

    /**
     * @description Finds contacts by name, email or mobile phone.
     * @param searchString Text to search for.
     * @return Up to five matching contacts, with their mobile phone.
     */
    public static List<EventBooking_Sch.RecordWrp> search(String searchString) {
        String pattern = '%' + searchString + '%';
        List<EventBooking_Sch.RecordWrp> rows = new List<EventBooking_Sch.RecordWrp>();
        for (Contact person : [
            SELECT Id, Name, Email, MobilePhone FROM Contact
            WHERE Name LIKE :pattern OR Email LIKE :pattern OR MobilePhone LIKE :pattern
            WITH USER_MODE ORDER BY LastModifiedDate LIMIT 5
        ]) {
            EventBooking_Sch.RecordWrp row = toRow(person);
            row.phone = person.MobilePhone;
            rows.add(row);
        }
        return rows;
    }

    /**
     * @description Returns a contact and the contacts that report to it.
     * @param parentContactId Id of the parent contact.
     * @return The contact first, then its family members; empty when no Id is given.
     */
    public static List<EventBooking_Sch.RecordWrp> getFamily(String parentContactId) {
        List<EventBooking_Sch.RecordWrp> rows = new List<EventBooking_Sch.RecordWrp>();
        if (String.isBlank(parentContactId)) {
            return rows;
        }
        Id parentId = (Id) parentContactId;
        for (Contact person : [
            SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone, ReportsToId, ReportsTo.Name
            FROM Contact WHERE Id = :parentId OR ReportsToId = :parentId
            WITH USER_MODE ORDER BY ReportsToId NULLS FIRST, Name LIMIT 100
        ]) {
            EventBooking_Sch.RecordWrp row = toRow(person);
            row.phone = String.isNotBlank(person.MobilePhone) ? person.MobilePhone : person.Phone;
            row.family = getRelationship(person, parentId);
            rows.add(row);
        }
        return rows;
    }

    private static String getRelationship(Contact person, Id parentId) {
        if (person.Id == parentId) {
            return 'Parent Contact';
        }
        return person.ReportsTo != null ? 'Reports To: ' + person.ReportsTo.Name : 'Child Contact';
    }

    private static EventBooking_Sch.RecordWrp toRow(Contact person) {
        EventBooking_Sch.RecordWrp row = new EventBooking_Sch.RecordWrp();
        row.id = person.Id;
        row.name = person.Name;
        row.email = person.Email;
        return row;
    }
}

/**
 * @description Read side of client registration: the empty form, a client with its family, the contact search and
 * the consent settings. Every query runs in user mode.
 */
public with sharing class ClientProfileService {

    private static final String CONSENT_TEXT = 'I consent to the use of my data for Reports and Standard & Procedural documentations';
    private static final Set<String> SKIPPED_FIELDS = new Set<String>{ 'isemailbounced', 'ispriorityrecord', 'photourl' };
    private static final Integer YEARS_BACK = 100;

    /**
     * @description Returns an empty form with the relationship and birth date options.
     * @return New form.
     */
    public static ClientFormData.Container newForm() {
        ClientFormData.Container form = new ClientFormData.Container();
        Integer thisYear = System.today().year();
        form.days = numberOptions('Day', 1, 31);
        form.months = numberOptions('Month', 1, 12);
        form.years = numberOptions('Year', thisYear, thisYear - YEARS_BACK);
        form.relationships = getRelationshipOptions();
        return form;
    }

    /**
     * @description Loads a contact, its account, its consent state and the contacts that report to it.
     * @param contactId Id of the contact.
     * @return Form filled with the contact; an empty form when no Id is given.
     */
    public static ClientFormData.Container getDetails(String contactId) {
        ClientFormData.Container form = new ClientFormData.Container();
        if (String.isEmpty(contactId)) {
            return form;
        }
        ClientFormData.Client client = form.parentClient;
        client.contact = getContact(contactId);
        client.hasSignedConsent = hasActiveConsent(contactId);
        if (client.contact.AccountId != null) {
            client.account = [SELECT Id, Name, Phone FROM Account WHERE Id = :client.contact.AccountId WITH USER_MODE];
        }
        setBirthDate(client);
        form.childContacts = [
            SELECT Id, FirstName, LastName, Email, MobilePhone
            FROM Contact WHERE ReportsToId = :contactId WITH USER_MODE ORDER BY CreatedDate ASC
        ];
        return form;
    }

    /**
     * @description Finds contacts whose name, email or mobile phone contains the text.
     * @param searchString Text to search for.
     * @return Up to 25 contacts, most recently changed first.
     */
    public static List<ClientFormData.SearchRow> search(String searchString) {
        List<ClientFormData.SearchRow> rows = new List<ClientFormData.SearchRow>();
        String pattern = '%' + searchString + '%';
        for (Contact person : [
            SELECT Id, Name, Email, Phone FROM Contact
            WHERE (Name LIKE :pattern OR Email LIKE :pattern OR MobilePhone LIKE :pattern)
            WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 25
        ]) {
            ClientFormData.SearchRow row = new ClientFormData.SearchRow();
            row.id = person.Id;
            row.name = person.Name;
            row.email = person.Email;
            row.phone = person.Phone;
            rows.add(row);
        }
        return rows;
    }

    /**
     * @description Returns whether consent is required and the consent text.
     * @return Consent settings.
     */
    public static ClientFormData.ConsentSettings getConsentSettings() {
        ClientFormData.ConsentSettings settings = new ClientFormData.ConsentSettings();
        settings.requireConsent = isConsentRequired();
        settings.consentMessage = CONSENT_TEXT;
        return settings;
    }

    /**
     * @description Tells whether clients must sign a consent before they are saved.
     * @return Value of Require Consent on the first system code setting; false when there is none.
     */
    public static Boolean isConsentRequired() {
        List<SystemCode__c> settings = SystemCode__c.getAll().values();
        return !settings.isEmpty() && settings[0].Require_Consent__c;
    }

    private static Contact getContact(String contactId) {
        List<String> fields = new List<String>();
        for (String field : UtilClass_Sch.selectStarFromSObject('Contact').split(',')) {
            if (!SKIPPED_FIELDS.contains(field.trim().toLowerCase())) {
                fields.add(field.trim());
            }
        }
        // The record type relationship only exists in orgs that have record types on Contact.
        if (Schema.SObjectType.Contact.fields.getMap().containsKey('recordtypeid')) {
            fields.add('RecordType.DeveloperName');
        }
        String query = 'SELECT Account.Name, ' + String.escapeSingleQuotes(String.join(fields, ', '))
            + ' FROM Contact WHERE Id = :contactId';
        List<Contact> found = Database.queryWithBinds(query, new Map<String, Object>{ 'contactId' => contactId }, AccessLevel.USER_MODE);
        return found[0];
    }

    private static Boolean hasActiveConsent(String contactId) {
        Date today = Date.today();
        return [
            SELECT COUNT() FROM Consent__c
            WHERE Client__c = :contactId AND Active__c = true AND (Expiry_Date__c = null OR Expiry_Date__c >= :today)
            WITH USER_MODE
        ] > 0;
    }

    private static void setBirthDate(ClientFormData.Client client) {
        // Birthdate is only queried when the user can read it.
        Date birthDate = client.contact.isSet('Birthdate') ? client.contact.Birthdate : null;
        if (birthDate != null) {
            client.day = String.valueOf(birthDate.day());
            client.month = String.valueOf(birthDate.month());
            client.year = String.valueOf(birthDate.year());
        }
    }

    private static List<ClientFormData.Option> numberOptions(String placeholder, Integer first, Integer last) {
        List<ClientFormData.Option> options = new List<ClientFormData.Option>{ new ClientFormData.Option('', placeholder) };
        Integer step = first <= last ? 1 : -1;
        for (Integer value = first; value != last + step; value += step) {
            options.add(new ClientFormData.Option(String.valueOf(value), String.valueOf(value)));
        }
        return options;
    }

    private static List<ClientFormData.Option> getRelationshipOptions() {
        List<ClientFormData.Option> options = new List<ClientFormData.Option>{ new ClientFormData.Option('', '--None--') };
        for (Schema.PicklistEntry entry : Contact.Relationship__c.getDescribe().getPicklistValues()) {
            options.add(new ClientFormData.Option(entry.getValue(), entry.getLabel()));
        }
        return options;
    }
}

/**
 * @description Saves the registration form: the account and contact of the main client, the family members and,
 * when consent is required, a consent for every client who has not signed one. Records are saved in user mode.
 */
public with sharing class ClientSaveService {

    private static final String CONSENT_MISSING = 'Consent must be signed before saving.';
    private static final Integer CONSENT_YEARS = 7;

    /**
     * @description Saves the main client and the family members of a form.
     * @param request JSON of the clients, the consent answer and the consent text.
     * @return Form with the saved records, or with errMsg set when consent is missing or a record cannot be saved.
     */
    public static ClientFormData.Container save(ClientFormData.SaveRequest request) {
        ClientFormData.Container form = new ClientFormData.Container();
        ClientFormData.Client parent = (ClientFormData.Client) JSON.deserialize(request.parentClient, ClientFormData.Client.class);
        List<ClientFormData.Client> children = readClients(request.childClients);
        Boolean consentRequired = ClientProfileService.isConsentRequired();
        Boolean parentNeedsConsent = consentRequired && parent.hasSignedConsent != true;
        List<Integer> unsignedChildren = consentRequired ? getUnsigned(children) : new List<Integer>();
        if ((parentNeedsConsent || !unsignedChildren.isEmpty()) && request.consentGiven != true) {
            form.errMsg = CONSENT_MISSING;
            return form;
        }

        Savepoint savepoint = Database.setSavepoint();
        try {
            Account account = toAccount(parent);
            upsert as user account;
            Contact contact = toContact(parent, account.Id);
            upsert as user contact;
            List<Contact> childContacts = toChildContacts(children, contact);
            upsert as user childContacts;
            List<Contact> unsigned = getConsentClients(parentNeedsConsent ? contact : null, childContacts, unsignedChildren);
            List<Consent__c> consents = newConsents(unsigned, request.consentMessage);
            insert as user consents;
            form.parentClient = parent;
            form.childClients = children;
        } catch (DmlException error) {
            Database.rollback(savepoint);
            form.errMsg = getDmlMessages(error);
        }
        return form;
    }

    private static List<ClientFormData.Client> readClients(List<String> clientsJson) {
        List<ClientFormData.Client> clients = new List<ClientFormData.Client>();
        for (String clientJson : clientsJson == null ? new List<String>() : clientsJson) {
            clients.add((ClientFormData.Client) JSON.deserialize(clientJson, ClientFormData.Client.class));
        }
        return clients;
    }

    private static List<Integer> getUnsigned(List<ClientFormData.Client> clients) {
        List<Integer> positions = new List<Integer>();
        for (Integer position = 0; position < clients.size(); position++) {
            if (clients[position].hasSignedConsent != true) {
                positions.add(position);
            }
        }
        return positions;
    }

    private static Account toAccount(ClientFormData.Client client) {
        Account account = client.account;
        String personName = client.contact.FirstName + ' ' + client.contact.LastName;
        Map<String, Schema.RecordTypeInfo> recordTypes = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName();
        if (client.isOrganization == true) {
            account.Name = account.Name == null ? personName : account.Name;
            account.RecordTypeId = recordTypes.get('Organization').getRecordTypeId();
        } else {
            account.Name = personName;
            account.Phone = client.contact.MobilePhone;
            account.RecordTypeId = recordTypes.get('Individual').getRecordTypeId();
        }
        return account;
    }

    private static Contact toContact(ClientFormData.Client client, Id accountId) {
        Contact contact = client.contact;
        contact.AccountId = accountId;
        contact.Birthdate = String.isBlank(client.day) || String.isBlank(client.month) || String.isBlank(client.year)
            ? null
            : Date.newInstance(Integer.valueOf(client.year), Integer.valueOf(client.month), Integer.valueOf(client.day));
        return contact;
    }

    private static List<Contact> toChildContacts(List<ClientFormData.Client> children, Contact parent) {
        List<Contact> contacts = new List<Contact>();
        for (ClientFormData.Client child : children) {
            child.contact.AccountId = parent.AccountId;
            child.contact.ReportsToId = parent.Id;
            contacts.add(child.contact);
        }
        return contacts;
    }

    private static List<Contact> getConsentClients(Contact parent, List<Contact> children, List<Integer> unsignedChildren) {
        List<Contact> clients = new List<Contact>();
        if (parent != null) {
            clients.add(parent);
        }
        for (Integer position : unsignedChildren) {
            clients.add(children[position]);
        }
        return clients;
    }

    private static List<Consent__c> newConsents(List<Contact> clients, String message) {
        List<Consent__c> consents = new List<Consent__c>();
        for (Contact client : clients) {
            consents.add(new Consent__c(
                Client__c = client.Id,
                Consent_Message__c = message,
                Date_Of_Consent__c = System.today(),
                Active__c = true,
                Expiry_Date__c = System.today().addYears(CONSENT_YEARS)
            ));
        }
        return consents;
    }

    private static String getDmlMessages(DmlException error) {
        String messages = '';
        for (Integer index = 0; index < error.getNumDml(); index++) {
            messages += error.getDmlMessage(index) + ' ';
        }
        return messages;
    }
}

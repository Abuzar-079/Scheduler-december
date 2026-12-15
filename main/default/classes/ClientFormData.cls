/**
 * @description Data exchanged between the client registration screens and ClientRegistration: the form, one
 * person on it, a search result, a picklist option, the consent settings and a save request.
 */
public with sharing class ClientFormData {

    /**
     * @description Data of the registration form.
     */
    public class Container {
        /**
         * @description Main client.
         */
        @AuraEnabled public Client parentClient { get; set; }
        /**
         * @description Contacts of the family members of a loaded client.
         */
        @AuraEnabled public List<Contact> childContacts { get; set; }
        /**
         * @description Family members after a save.
         */
        @AuraEnabled public List<Client> childClients { get; set; }
        /**
         * @description Relationship options.
         */
        @AuraEnabled public List<Option> relationships { get; set; }
        /**
         * @description Day options of the birth date.
         */
        @AuraEnabled public List<Option> days { get; set; }
        /**
         * @description Month options of the birth date.
         */
        @AuraEnabled public List<Option> months { get; set; }
        /**
         * @description Year options of the birth date.
         */
        @AuraEnabled public List<Option> years { get; set; }
        /**
         * @description Error message for the user; empty when there is none.
         */
        @AuraEnabled public String errMsg { get; set; }

        /**
         * @description Creates an empty form.
         */
        public Container() {
            parentClient = new Client();
            childContacts = new List<Contact>();
            childClients = new List<Client>();
            relationships = new List<Option>();
            days = new List<Option>();
            months = new List<Option>();
            years = new List<Option>();
            errMsg = '';
        }
    }

    /**
     * @description One person on the registration form.
     */
    public class Client {
        /**
         * @description True when the client is an organization.
         */
        @AuraEnabled public Boolean isOrganization;
        /**
         * @description True when the client is not saved yet.
         */
        @AuraEnabled public Boolean isNew;
        /**
         * @description True when the client has an active consent.
         */
        @AuraEnabled public Boolean hasSignedConsent;
        /**
         * @description Account of the client.
         */
        @AuraEnabled public Account account { get; set; }
        /**
         * @description Contact of the client.
         */
        @AuraEnabled public Contact contact { get; set; }
        /**
         * @description Day of birth.
         */
        @AuraEnabled public String day { get; set; }
        /**
         * @description Month of birth.
         */
        @AuraEnabled public String month { get; set; }
        /**
         * @description Year of birth.
         */
        @AuraEnabled public String year { get; set; }

        /**
         * @description Creates a new, empty client.
         */
        public Client() {
            isOrganization = false;
            isNew = true;
            hasSignedConsent = false;
            account = new Account();
            contact = new Contact(
                FirstName = '', LastName = '', Phone = '', Email = '', MailingStreet = '', MailingCity = '',
                MailingState = '', MailingCountry = '', MailingPostalCode = ''
            );
            day = '';
            month = '';
            year = '';
        }
    }

    /**
     * @description One contact in the search results.
     */
    public class SearchRow {
        /**
         * @description Id of the contact.
         */
        @AuraEnabled public String id { get; set; }
        /**
         * @description Name of the contact.
         */
        @AuraEnabled public String name { get; set; }
        /**
         * @description Email address.
         */
        @AuraEnabled public String email { get; set; }
        /**
         * @description Phone number.
         */
        @AuraEnabled public String phone { get; set; }
    }

    /**
     * @description One picklist option.
     */
    public class Option {
        /**
         * @description Option value.
         */
        @AuraEnabled public String value { get; set; }
        /**
         * @description Option label.
         */
        @AuraEnabled public String label { get; set; }

        /**
         * @description Creates an option.
         * @param value Option value.
         * @param label Option label.
         */
        public Option(String value, String label) {
            this.value = value;
            this.label = label;
        }
    }

    /**
     * @description Consent settings of the organization.
     */
    public class ConsentSettings {
        /**
         * @description True when consent is required.
         */
        @AuraEnabled public Boolean requireConsent;
        /**
         * @description Consent text.
         */
        @AuraEnabled public String consentMessage { get; set; }

        /**
         * @description Creates settings where no consent is required.
         */
        public ConsentSettings() {
            requireConsent = false;
            consentMessage = '';
        }
    }

    /**
     * @description What the registration form sends to be saved.
     */
    public class SaveRequest {
        /**
         * @description JSON of the main client.
         */
        @AuraEnabled public String parentClient { get; set; }
        /**
         * @description JSON of each family member.
         */
        @AuraEnabled public List<String> childClients { get; set; }
        /**
         * @description True when the client accepted the consent text.
         */
        @AuraEnabled public Boolean consentGiven;
        /**
         * @description Consent text that was shown.
         */
        @AuraEnabled public String consentMessage { get; set; }
    }
}

@IsTest
private class ClientRegistrationTest {

    private static final String CONSENT_TEXT = 'consent text';

    @TestSetup
    static void setup() {
        insert new SystemCode__c(Name = 'Test', Require_Consent__c = true);
        Account family = new Account(Name = 'Test Parent Account');
        insert family;
        Contact parent = new Contact(
            FirstName = 'Parent', LastName = 'Tester', Email = 'parent@test.com', MobilePhone = '1234567890',
            AccountId = family.Id, Birthdate = Date.newInstance(1985, 4, 9)
        );
        insert parent;
        insert new Contact(FirstName = 'Child', LastName = 'Tester', Email = 'child@test.com', ReportsToId = parent.Id, AccountId = family.Id);
        insert new Consent__c(Client__c = parent.Id, Active__c = true, Date_Of_Consent__c = System.today(), Expiry_Date__c = System.today().addYears(1));
    }

    @IsTest
    static void shouldOfferBirthDateAndRelationshipOptions() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientFormData.Container form = ClientRegistration.getAllInitDetails();
            Test.stopTest();

            Assert.areEqual(32, form.days.size(), 'Days 1 to 31 follow the empty choice');
            Assert.areEqual('12', form.months[12].value, 'Months 1 to 12 follow the empty choice');
            Assert.areEqual(String.valueOf(System.today().year()), form.years[1].value, 'Years start with this year');
            Assert.areEqual(102, form.years.size(), 'A hundred years back are offered');
            Assert.areEqual('--None--', form.relationships[0].label, 'The relationships start with an empty choice');
            Assert.isTrue(form.parentClient.isNew, 'The form starts with a new client');
        }
    }

    @IsTest
    static void shouldLoadClientWithFamilyAndConsent() {
        System.runAs(testUser()) {
            Id parentId = getParentId();
            Test.startTest();
            ClientFormData.Container form = ClientRegistration.getContactDetailsEO(parentId);
            Test.stopTest();

            Assert.areEqual(parentId, form.parentClient.contact.Id, 'The requested contact should be loaded');
            Assert.areEqual('Test Parent Account', form.parentClient.account.Name, 'The account should be loaded');
            Assert.isTrue(form.parentClient.hasSignedConsent, 'The active consent should be found');
            Assert.areEqual('9', form.parentClient.day, 'The birth day should be split out');
            Assert.areEqual('4', form.parentClient.month, 'The birth month should be split out');
            Assert.areEqual('1985', form.parentClient.year, 'The birth year should be split out');
            Assert.areEqual(1, form.childContacts.size(), 'The linked child should be loaded');
        }
    }

    @IsTest
    static void shouldReturnEmptyFormWithoutContact() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientFormData.Container form = ClientRegistration.getContactDetailsEO('');
            Test.stopTest();

            Assert.isNull(form.parentClient.contact.Id, 'No contact should be loaded');
            Assert.isTrue(form.childContacts.isEmpty(), 'No family should be loaded');
        }
    }

    @IsTest
    static void shouldReportUnknownContact() {
        System.runAs(testUser()) {
            Contact removed = new Contact(LastName = 'Removed');
            insert removed;
            delete removed;
            Boolean reported = false;
            Test.startTest();
            try {
                ClientRegistration.getContactDetailsEO(removed.Id);
            } catch (AuraHandledException error) {
                reported = true;
            }
            Test.stopTest();

            Assert.isTrue(reported, 'A contact that cannot be read should be reported to the screen');
        }
    }

    @IsTest
    static void shouldRefuseSaveWithoutConsent() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientFormData.SaveRequest request = newRequest(JSON.serialize(newClient()), new List<String>());
            request.consentGiven = false;
            ClientFormData.Container result = ClientRegistration.saveContactsEO(request);
            Test.stopTest();

            Assert.areEqual('Consent must be signed before saving.', result.errMsg, 'Consent is required in this org');
            Assert.areEqual(1, [SELECT COUNT() FROM Account], 'Nothing should be saved');
        }
    }

    @IsTest
    static void shouldSaveIndividualWithConsent() {
        System.runAs(testUser()) {
            Test.startTest();
            ClientFormData.Container result = ClientRegistration.saveContactsEO(newRequest(JSON.serialize(newClient()), new List<String>()));
            Test.stopTest();

            Contact saved = [SELECT Birthdate, AccountId, Account.Name, Account.Phone FROM Contact WHERE Id = :result.parentClient.contact.Id];
            Assert.areEqual('', result.errMsg, 'No error should be reported');
            Assert.areEqual(Date.newInstance(1990, 6, 15), saved.Birthdate, 'The birth date should be saved');
            Assert.areEqual('Save Parent', saved.Account.Name, 'An individual account is named after the person');
            Assert.areEqual('5551234567', saved.Account.Phone, 'An individual account takes the mobile phone');
            Assert.areEqual(1, [SELECT COUNT() FROM Consent__c WHERE Client__c = :result.parentClient.contact.Id], 'The consent should be saved');
        }
    }

    @IsTest
    static void shouldSaveOrganizationWithFamilyMember() {
        System.runAs(testUser()) {
            ClientFormData.Client organization = newClient();
            organization.isOrganization = true;
            organization.account = new Account(Name = 'Test Org Account');
            ClientFormData.Client child = new ClientFormData.Client();
            child.contact = new Contact(FirstName = 'New', LastName = 'Child', Email = 'newchild@test.com');

            Test.startTest();
            ClientFormData.Container result = ClientRegistration.saveContactsEO(
                newRequest(JSON.serialize(organization), new List<String>{ JSON.serialize(child) })
            );
            Test.stopTest();

            Contact savedChild = [SELECT ReportsToId, AccountId FROM Contact WHERE Id = :result.childClients[0].contact.Id];
            Assert.areEqual(result.parentClient.contact.Id, savedChild.ReportsToId, 'The family member reports to the client');
            Assert.areEqual(result.parentClient.account.Id, savedChild.AccountId, 'The family member shares the account');
            Assert.areEqual('Test Org Account', [SELECT Name FROM Account WHERE Id = :savedChild.AccountId].Name, 'The organization keeps its name');
            Assert.areEqual(2, [SELECT COUNT() FROM Consent__c WHERE Client__r.LastName IN ('Parent', 'Child')], 'Both clients sign the consent');
        }
    }

    @IsTest
    static void shouldAcceptFieldNamesSentByTheScreen() {
        System.runAs(testUser()) {
            String screenJson = '{"isOrganization":false,"isNew":true,"hasSignedConsent":false,"Day":"1","Month":"2","Year":"2000",'
                + '"Account":{},"Contact":{"FirstName":"Screen","LastName":"Client","MobilePhone":"5550001"}}';

            Test.startTest();
            ClientFormData.Container result = ClientRegistration.saveContactsEO(newRequest(screenJson, new List<String>()));
            Test.stopTest();

            Contact saved = [SELECT Birthdate, Account.Name FROM Contact WHERE Id = :result.parentClient.contact.Id];
            Assert.areEqual(Date.newInstance(2000, 2, 1), saved.Birthdate, 'The birth date parts sent by the screen should be read');
            Assert.areEqual('Screen Client', saved.Account.Name, 'The contact sent by the screen should be read');
        }
    }

    @IsTest
    static void shouldReportRecordThatCannotBeSaved() {
        System.runAs(testUser()) {
            ClientFormData.Client parent = newClient();
            parent.contact.LastName = null;

            Test.startTest();
            ClientFormData.Container result = ClientRegistration.saveContactsEO(newRequest(JSON.serialize(parent), null));
            Test.stopTest();

            Assert.isTrue(String.isNotBlank(result.errMsg), 'The save error should be reported');
            Assert.areEqual(1, [SELECT COUNT() FROM Account], 'The account saved first should be rolled back');
        }
    }

    @IsTest
    static void shouldSearchContactsAndReadSettings() {
        System.runAs(testUser()) {
            Test.startTest();
            List<ClientFormData.SearchRow> rows = ClientRegistration.getSearchRecord('Tester');
            ClientFormData.ConsentSettings settings = ClientRegistration.getConsentSettings();
            Test.stopTest();

            Assert.areEqual(2, rows.size(), 'Both contacts named Tester should be found');
            Assert.isTrue(settings.requireConsent, 'Consent is required in this org');
            Assert.isTrue(String.isNotBlank(settings.consentMessage), 'The consent text should be returned');
        }
    }

    private static ClientFormData.Client newClient() {
        ClientFormData.Client client = new ClientFormData.Client();
        client.contact = new Contact(FirstName = 'Save', LastName = 'Parent', Email = 'saveparent@test.com', MobilePhone = '5551234567');
        client.day = '15';
        client.month = '6';
        client.year = '1990';
        return client;
    }

    private static ClientFormData.SaveRequest newRequest(String parentJson, List<String> childrenJson) {
        ClientFormData.SaveRequest request = new ClientFormData.SaveRequest();
        request.parentClient = parentJson;
        request.childClients = childrenJson;
        request.consentGiven = true;
        request.consentMessage = CONSENT_TEXT;
        return request;
    }

    private static Id getParentId() {
        return [SELECT Id FROM Contact WHERE LastName = 'Tester' AND ReportsToId = null LIMIT 1].Id;
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

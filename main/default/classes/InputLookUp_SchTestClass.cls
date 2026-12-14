/**
 * @description Tests the lookup search endpoints in InputLookUp_Sch.
 */
@IsTest
private class InputLookUp_SchTestClass {
    private static final Integer ACCOUNT_COUNT = 25;

    @TestSetup
    static void createRecords() {
        List<SObject> records = new List<SObject>{ new Account(Name = 'Lookup') };
        for (Integer i = 1; i < ACCOUNT_COUNT; i++) {
            records.add(new Account(Name = 'Lookup account ' + i));
        }
        insert records;
        insert new Product2(Name = 'Lookup product');
    }

    @IsTest
    static void shouldLimitResultsAndPutShortestNameFirst() {
        System.runAs(currentUser()) {
            Test.startTest();
            List<SObject> results = InputLookUp_Sch.fetchLookUpValues(buildRequest('Lookup', 'Account', 'Name'));
            Test.stopTest();

            Assert.areEqual(20, results.size(), 'At most 20 matches should be returned');
            Assert.areEqual('Lookup', results[0].get('Name'), 'The closest match should come first');
        }
    }

    @IsTest
    static void shouldReturnAllMatchesWhenBelowLimit() {
        System.runAs(currentUser()) {
            Test.startTest();
            List<SObject> products = InputLookUp_Sch.fetchLookUpValues(buildRequest('Lookup', 'Product2', 'Name'));
            List<SObject> missing = InputLookUp_Sch.fetchLookUpValues(buildRequest('No such record', 'Account', 'Name'));
            Test.stopTest();

            Assert.areEqual(1, products.size(), 'The product should be found');
            Assert.isTrue(missing.isEmpty(), 'An unknown name should return no records');
        }
    }

    @IsTest
    static void shouldTreatQuotesInSearchTextAsData() {
        System.runAs(currentUser()) {
            Test.startTest();
            List<SObject> results = InputLookUp_Sch.fetchLookUpValues(
                buildRequest('x\' OR Name LIKE \'%', 'Account', 'Name')
            );
            Test.stopTest();

            Assert.isTrue(results.isEmpty(), 'Search text must never change the query');
        }
    }

    @IsTest
    static void shouldRejectInvalidCriteria() {
        System.runAs(currentUser()) {
            InputLookUp_Sch.LookupRequest filtered = buildRequest('Lookup', 'Account', 'Name');
            filtered.queryFilter = ' AND Name != null';

            Test.startTest();
            Assert.isTrue(isRejected(null), 'Missing criteria should be rejected');
            Assert.isTrue(isRejected(filtered), 'Free-form filters should be rejected');
            Assert.isTrue(isRejected(buildRequest('a', 'Not_An_Object__c', 'Name')), 'Unknown objects should be rejected');
            Assert.isTrue(isRejected(buildRequest('a', 'Account', 'Not_A_Field__c')), 'Unknown fields should be rejected');
            Test.stopTest();
        }
    }

    @IsTest
    static void shouldFindRecordById() {
        System.runAs(currentUser()) {
            Account expected = [SELECT Id FROM Account WHERE Name = 'Lookup' LIMIT 1];

            Test.startTest();
            SObject found = InputLookUp_Sch.fetchLookUpValueById('Account', 'Name', expected.Id);
            SObject missing = InputLookUp_Sch.fetchLookUpValueById('Product2', 'Name', expected.Id);
            Test.stopTest();

            Assert.areEqual('Lookup', found.get('Name'), 'The stored record should be returned');
            Assert.isNull(missing, 'An id of another object should return nothing');
        }
    }

    @IsTest
    static void shouldFindRecordsByNamePrefix() {
        System.runAs(currentUser()) {
            Test.startTest();
            List<SObject> accounts = InputLookUp_Sch.findRecords('Lookup', 'Account');
            List<SObject> products = InputLookUp_Sch.findRecords('product', 'Product2');
            Test.stopTest();

            Assert.areEqual(10, accounts.size(), 'At most 10 matches should be returned');
            Assert.isTrue(products.isEmpty(), 'Only names that start with the search text should match');
        }
    }

    @IsTest
    static void shouldFindContactsByNameEmailOrPhone() {
        System.runAs(currentUser()) {
            insert new List<Contact>{
                new Contact(FirstName = 'Ada', LastName = 'Lookup', Email = 'ada@example.com', Phone = '5550100'),
                new Contact(FirstName = 'Bob', LastName = 'Other', Email = 'bob@example.com', MobilePhone = '5550199')
            };

            Test.startTest();
            List<Contact> byName = InputLookUp_Sch.searchContacts('lookup');
            List<Contact> byEmail = InputLookUp_Sch.searchContacts('ada@');
            List<Contact> byMobile = InputLookUp_Sch.searchContacts('0199');
            List<Contact> blank = InputLookUp_Sch.searchContacts(null);
            Test.stopTest();

            Assert.areEqual(1, byName.size(), 'The name should match');
            Assert.areEqual('5550100', byName[0].Phone, 'The phone number fills in the check-in form');
            Assert.areEqual('Ada', byEmail[0].FirstName, 'The email should match');
            Assert.areEqual('Bob', byMobile[0].FirstName, 'The mobile number should match');
            Assert.areEqual(2, blank.size(), 'Blank text should list the latest contacts');
        }
    }

    private static Boolean isRejected(InputLookUp_Sch.LookupRequest request) {
        try {
            InputLookUp_Sch.fetchLookUpValues(request);
            return false;
        } catch (AuraHandledException e) {
            return true;
        }
    }

    private static InputLookUp_Sch.LookupRequest buildRequest(String keyWord, String objectName, String fieldName) {
        InputLookUp_Sch.LookupRequest request = new InputLookUp_Sch.LookupRequest();
        request.searchKeyWord = keyWord;
        request.objectName = objectName;
        request.searchField = fieldName;
        request.queryFilter = '';
        return request;
    }

    private static User currentUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

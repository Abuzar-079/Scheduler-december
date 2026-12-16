/**
 * @description Tests card payments through RegistrationPaymentController and the gateway credentials kept by
 *              CredentialsSetupController_Sch. The callouts of both gateways are answered by one mock that routes
 *              on the request endpoint.
 */
@IsTest
private class PaymentAndCredentialsControllerTest {
    // =========================================================================
    // Shared test data helpers
    // =========================================================================

    private static CredentialsSCH__c buildCredential(String gatewayLabelInName, String url) {
        return new CredentialsSCH__c(
            Named_Credential__c  = GatewayConnection.getKind(gatewayLabelInName) == GatewayConnection.CHASE ? 'Axolt_Chase' : null,
            Name                 = gatewayLabelInName,
            Active__c            = true,
            Type__c              = 'Payment',
            Priority__c          = 1,
            Username_Login__c    = 'testUser',
            Password_Transkey__c = 'testPass',
            Encrypted_Key__c     = 'merchant-1',
            URL__c               = url
        );
    }

    private static Registration_SCH__c createRegistration() {
        Account acc = new Account(Name = 'Test Account ' + Math.random());
        insert acc;

        Contact con = new Contact(
            FirstName = 'John',
            LastName  = 'Doe',
            AccountId = acc.Id,
            Email     = 'john.doe@example.com'
        );
        insert con;

        Event__c evt = new Event__c(
            Name          = 'Test Event',
            Entry_Fee__c  = 100
        );
        insert evt;

        Registration_SCH__c reg = new Registration_SCH__c(
            Customer_Name__c     = 'John',
            Customer_Lastname__c = 'Doe',
            Customer_Email__c    = 'john.doe@example.com',
            Customer_Contact__c  = '1234567890',
            Event__c             = evt.Id,
            Contact__c           = con.Id
        );
        insert reg;
        return reg;
    }

    private static RegistrationPaymentController.PaymentRequest buildPaymentRequest(Id regId, Id gatewayId) {
        RegistrationPaymentController.PaymentRequest req = new RegistrationPaymentController.PaymentRequest();
        req.registrationId = regId;
        req.selectedGateway = gatewayId;
        req.cardHolderName = 'John Doe';
        req.cardNumber = '4111111111111111';
        req.cardType = 'Visa';
        req.expiryMonth = '12';
        req.expiryYear = String.valueOf(System.today().year() + 2);
        req.cvv = '123';
        req.amount = 100;
        req.curr = 'USD';
        req.email = 'john.doe@example.com';
        req.addressLine1 = '123 Main St';
        req.city = 'Springfield';
        req.state = 'IL';
        req.zip = '62704';
        req.country = 'US';
        return req;
    }

    // =========================================================================
    // HTTP Mock: routes based on the endpoint being called
    // =========================================================================

    private class MultiGatewayHttpMock implements HttpCalloutMock {
        /**
         * @description Returns the mocked response.
         * @param req HTTP request.
         * @return Mocked response.
         */
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            String endpoint = req.getEndpoint();

            // ---- Authorize.Net: single transaction endpoint ----
            if (endpoint.contains('authorize')) {
                res.setStatusCode(200);
                res.setBody('{"messages":{"resultCode":"Ok"},"transactionResponse":{"transId":"AUTH123","responseCode":"1"}}');
            }
            // ---- Chase: payment ----
            else if (endpoint.endsWith('Axolt_Chase/api/v2/payments')) {
                res.setStatusCode(200);
                res.setBody('{"responseStatus":"SUCCESS","responseCode":"APPROVED","transactionId":"CHASE123"}');
            }
            else {
                res.setStatusCode(404);
                res.setBody('{"error":"not_found"}');
            }
            return res;
        }
    }

    // =========================================================================
    // RegistrationPaymentController - fetchInitialCardDetails
    // =========================================================================

    @IsTest
    static void testFetchInitialCardDetails() {
        System.runAs(testUser()) {
            insert new List<CredentialsSCH__c>{
                buildCredential('Chase Merchant', 'https://api-mock.payments.jpmorgan.com/api/v2/payments'),
                buildCredential('Authorize.Net', 'https://apitest.authorize.net/xml/v1/request.api'),
                buildCredential('Some Other Vendor', 'https://example.com') // should be filtered out
            };

            Test.startTest();
            RegistrationPaymentController.CardDetails details = RegistrationPaymentController.fetchInitialCardDetails();
            Test.stopTest();

            System.assertEquals(4, details.cardTypes.size(), 'Expected 4 card type options');
            System.assertEquals(12, details.expiryMonth.size(), 'Expected 12 month options');
            System.assertEquals(10, details.expiryYear.size(), 'Expected 10 year options');
            System.assertEquals(2, details.paymentGateways.size(), 'Only recognized gateways should be included');
        }
    }

    // =========================================================================
    // RegistrationPaymentController - getRegistrationForPayment
    // =========================================================================

    @IsTest
    static void testGetRegistrationForPayment() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = createRegistration();

            Test.startTest();
            RegistrationPaymentController.RegistrationPaymentWrapper result = RegistrationPaymentController.getRegistrationForPayment(reg.Id);
            Test.stopTest();

            System.assertEquals(reg.Id, result.registration.Id, 'The registration should be loaded');
            System.assertEquals(100, result.amountDue, 'The entry fee should be due');
        }
    }

    // =========================================================================
    // RegistrationPaymentController - createCardPayment (per gateway, happy path)
    // =========================================================================

    @IsTest
    static void testCreateCardPaymentAuthorizeNetSuccess() {
        System.runAs(testUser()) {
            Payment_SCH__c payment = payByCard('Authorize.Net Gateway', 'https://apitest.authorize.net/xml/v1/request.api');
            System.assertEquals('Paid', payment.Status__c);
            System.assertEquals('Authorize.Net', payment.Payment_Gateway__c);
        }
    }

    @IsTest
    static void testCreateCardPaymentChaseSuccess() {
        System.runAs(testUser()) {
            Payment_SCH__c payment = payByCard('Chase Merchant', 'https://api-mock.payments.jpmorgan.com/api/v2/payments');
            System.assertEquals('Paid', payment.Status__c);
            System.assertEquals('Chase', payment.Payment_Gateway__c);
        }
    }

    /**
     * @description Pays a new registration through one gateway.
     * @param gatewayName Name of the gateway setting.
     * @param url Address of the gateway.
     * @return Payment that was saved.
     */
    private static Payment_SCH__c payByCard(String gatewayName, String url) {
        Registration_SCH__c reg = createRegistration();
        CredentialsSCH__c cred = buildCredential(gatewayName, url);
        insert cred;

        Test.setMock(HttpCalloutMock.class, new MultiGatewayHttpMock());

        RegistrationPaymentController.PaymentRequest req = buildPaymentRequest(reg.Id, cred.Id);

        Test.startTest();
        String result = RegistrationPaymentController.createCardPayment(JSON.serialize(req));
        Test.stopTest();

        System.assertEquals('Payment Created Successfully', result);
        List<Payment_SCH__c> payments = [SELECT Id, Status__c, Payment_Gateway__c, Transaction_ID__c FROM Payment_SCH__c LIMIT 10];
        System.assertEquals(1, payments.size());
        return payments[0];
    }

    // =========================================================================
    // RegistrationPaymentController - createCardPayment (negative / edge paths)
    // =========================================================================

    @IsTest
    static void testCreateCardPaymentUnsupportedGateway() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = createRegistration();
            CredentialsSCH__c cred = buildCredential('Some Other Vendor', 'https://example.com');
            insert cred;

            RegistrationPaymentController.PaymentRequest req = buildPaymentRequest(reg.Id, cred.Id);

            Test.startTest();
            String result = RegistrationPaymentController.createCardPayment(JSON.serialize(req));
            Test.stopTest();

            System.assertEquals('Please select a supported payment gateway.', result);
            System.assertEquals(0, [SELECT COUNT() FROM Payment_SCH__c]);
        }
    }

    @IsTest
    static void testCreateCardPaymentCredentialNotFound() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = createRegistration();
            // A Contact Id is a validly-formatted Id but will not match any CredentialsSCH__c row
            Contact con = new Contact(FirstName = 'Jane', LastName = 'Roe');
            insert con;

            RegistrationPaymentController.PaymentRequest req = buildPaymentRequest(reg.Id, con.Id);

            Test.startTest();
            String result = RegistrationPaymentController.createCardPayment(JSON.serialize(req));
            Test.stopTest();

            System.assertEquals('Payment credential setup is not completed.', result);
            System.assertEquals(0, [SELECT COUNT() FROM Payment_SCH__c]);
        }
    }

    // =========================================================================
    // CredentialsSetupController_Sch
    // =========================================================================

    @IsTest
    static void testFetchCredential() {
        System.runAs(testUser()) {
            insert new CredentialsSCH__c(Name = 'TestCred', Type__c = 'Payment');
            insert new CredentialsSCH__c(Name = 'NonPaymentCred', Type__c = 'Other');

            Test.startTest();
            CredentialsSetupController_Sch.Wrapper wr = CredentialsSetupController_Sch.fetchCredential();
            Test.stopTest();

            System.assertEquals('', wr.errorMsg);
            System.assertEquals(1, wr.allCredentials.size(), 'Only Payment-type credentials should be returned');
        }
    }

    @IsTest
    static void testSaveCredential() {
        System.runAs(testUser()) {
            CredentialsSCH__c cs = new CredentialsSCH__c(Name = 'SaveCred', Type__c = 'Payment');
            String credentialJson = JSON.serialize(cs);

            Test.startTest();
            CredentialsSetupController_Sch.Wrapper wr = CredentialsSetupController_Sch.saveCredential(credentialJson);
            Test.stopTest();

            System.assertEquals('', wr.errorMsg);
            List<CredentialsSCH__c> saved = [SELECT Id, Type__c FROM CredentialsSCH__c WHERE Name = 'SaveCred'];
            System.assertEquals(1, saved.size());
            System.assertEquals('Payment', saved[0].Type__c);
        }
    }

    @IsTest
    static void testSaveCredentialNonPaymentTypeIsIgnored() {
        System.runAs(testUser()) {
            CredentialsSCH__c cs = new CredentialsSCH__c(Name = 'IgnoredCred', Type__c = 'Other');
            String credentialJson = JSON.serialize(cs);

            Test.startTest();
            CredentialsSetupController_Sch.Wrapper wr = CredentialsSetupController_Sch.saveCredential(credentialJson);
            Test.stopTest();

            System.assertEquals('', wr.errorMsg);
            System.assertEquals(0, [SELECT COUNT() FROM CredentialsSCH__c WHERE Name = 'IgnoredCred']);
        }
    }

    @IsTest
    static void testEditCredEncrp() {
        System.runAs(testUser()) {
            CredentialsSCH__c cs = new CredentialsSCH__c(Name = 'EditCred', Type__c = 'Payment',
                Username_Login__c = 'client-id', Password_Transkey__c = 'secret-1', Signature__c = 'sig-1');
            insert cs;

            Test.startTest();
            CredentialsSetupController_Sch.Wrapper wr = CredentialsSetupController_Sch.editCredEncrp(cs.Id);
            Test.stopTest();

            System.assertEquals(cs.Id, wr.editCredentials.Id, 'The credential should be opened for editing');
            System.assertEquals('client-id', wr.editCredentials.Username_Login__c, 'Non-secret fields are shown');
            System.assertEquals(null, wr.editCredentials.Password_Transkey__c, 'The password must not reach the browser');
            System.assertEquals(null, wr.editCredentials.Signature__c, 'The signature must not reach the browser');
            System.assertEquals(
                new Set<String>{ 'Password_Transkey__c', 'Signature__c' },
                new Set<String>(wr.savedSecrets),
                'The screen is told which secrets are saved, not their values'
            );
        }
    }

    @IsTest
    static void testFetchCredentialHidesSecrets() {
        System.runAs(testUser()) {
            insert new CredentialsSCH__c(Name = 'ListCred', Type__c = 'Payment', Password_Transkey__c = 'secret-1',
                Encrypted_Key__c = 'key-1', Parent_Password__c = 'parent-1', Parent_Key__c = 'public-1');

            Test.startTest();
            CredentialsSetupController_Sch.Wrapper wr = CredentialsSetupController_Sch.fetchCredential();
            Test.stopTest();

            CredentialsSCH__c listed = wr.allCredentials[0];
            Set<String> sentFields = listed.getPopulatedFieldsAsMap().keySet();
            for (String secretField : CredentialService.MASKED_FIELDS) {
                System.assert(!sentFields.contains(secretField), 'A secret must not reach the browser: ' + secretField);
            }
            System.assertEquals('public-1', listed.Parent_Key__c, 'The parent key is not a secret');
            System.assertEquals('secret-1', [SELECT Password_Transkey__c FROM CredentialsSCH__c WHERE Name = 'ListCred'].Password_Transkey__c, 'The stored value is unchanged');
        }
    }

    @IsTest
    static void testSaveCredentialKeepsBlankSecrets() {
        System.runAs(testUser()) {
            CredentialsSCH__c cs = new CredentialsSCH__c(Name = 'KeepCred', Type__c = 'Payment',
                Password_Transkey__c = 'secret-1', Signature__c = 'sig-1', URL__c = 'https://old.example.com');
            insert cs;
            CredentialsSCH__c edited = CredentialsSetupController_Sch.editCredEncrp(cs.Id).editCredentials;
            edited.URL__c = 'https://new.example.com';
            edited.Signature__c = 'sig-2';

            Test.startTest();
            CredentialsSetupController_Sch.Wrapper wr = CredentialsSetupController_Sch.saveCredential(JSON.serialize(edited));
            Test.stopTest();

            CredentialsSCH__c saved = [SELECT URL__c, Password_Transkey__c, Signature__c FROM CredentialsSCH__c WHERE Name = 'KeepCred'];
            System.assertEquals('', wr.errorMsg, 'Saving should succeed');
            System.assertEquals('https://new.example.com', saved.URL__c, 'The changed field is saved');
            System.assertEquals('secret-1', saved.Password_Transkey__c, 'A secret left blank keeps the stored value');
            System.assertEquals('sig-2', saved.Signature__c, 'A newly entered secret replaces the stored value');
        }
    }

    @IsTest
    static void testDeleteCred() {
        System.runAs(testUser()) {
            CredentialsSCH__c cs = new CredentialsSCH__c(Name = 'DeleteCred', Type__c = 'Payment');
            insert cs;

            Test.startTest();
            CredentialsSetupController_Sch.Wrapper wr = CredentialsSetupController_Sch.deleteCred(cs.Id);
            Test.stopTest();

            System.assertEquals('', wr.errorMsg);
            System.assertEquals(0, [SELECT COUNT() FROM CredentialsSCH__c WHERE Id = :cs.Id]);
        }
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

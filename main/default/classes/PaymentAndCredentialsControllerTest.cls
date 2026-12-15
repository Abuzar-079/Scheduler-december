/**
 * @description Tests card payments through RegistrationPaymentController, the PayPal card page and the gateway
 *              credentials kept by CredentialsSetupController_Sch. The callouts of the four gateways are answered by
 *              one mock that routes on the request endpoint.
 */
@IsTest
private class PaymentAndCredentialsControllerTest {
    private static final String MOCK_ORDER_ID = 'ORDER-MOCK-1';

    // =========================================================================
    // Shared test data helpers
    // =========================================================================

    private static CredentialsSCH__c buildCredential(String gatewayLabelInName, String url) {
        return new CredentialsSCH__c(
            Name                 = gatewayLabelInName,
            Active__c            = true,
            Type__c              = 'Payment',
            Priority__c          = 1,
            Username_Login__c    = 'testUser',
            Password_Transkey__c = 'testPass',
            Encrypted_Key__c     = 'sk_test_123456',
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

            // ---- PayPal: OAuth token ----
            if (endpoint.contains('paypal') && endpoint.contains('oauth2/token')) {
                res.setStatusCode(200);
                res.setBody('{"access_token":"ppToken123"}');
            }
            // ---- PayPal: create order (capture) ----
            else if (endpoint.contains('v2/checkout/orders')) {
                res.setStatusCode(201);
                res.setBody('{"id":"' + MOCK_ORDER_ID + '","status":"COMPLETED","purchase_units":[{"payments":{"captures":[{"id":"CAP123"}]}}]}');
            }
            // ---- Authorize.Net: single transaction endpoint ----
            else if (endpoint.contains('authorize')) {
                res.setStatusCode(200);
                res.setBody('{"messages":{"resultCode":"Ok"},"transactionResponse":{"transId":"AUTH123","responseCode":"1"}}');
            }
            // ---- Stripe: create payment method ----
            else if (endpoint == 'https://api.stripe.com/v1/payment_methods') {
                res.setStatusCode(200);
                res.setBody('{"id":"pm_123"}');
            }
            // ---- Stripe: create/confirm payment intent ----
            else if (endpoint == 'https://api.stripe.com/v1/payment_intents') {
                res.setStatusCode(200);
                res.setBody('{"id":"pi_123","status":"succeeded"}');
            }
            // ---- Chase: OAuth token ----
            else if (endpoint.contains('oauth2/alpha/access_token')) {
                res.setStatusCode(200);
                res.setBody('{"access_token":"chaseToken123"}');
            }
            // ---- Chase: payment (default mock endpoint used when URL__c is blank) ----
            else if (endpoint.contains('api-mock.payments.jpmorgan.com')) {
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
                buildCredential('Stripe Live', 'https://api.stripe.com'),
                    buildCredential('PayPal Sandbox', 'https://api-m.sandbox.paypal.com'),
                    buildCredential('Authorize.Net', 'https://apitest.authorize.net/xml/v1/request.api'),
                    //buildCredential('Chase Merchant', ''),
                    buildCredential('Some Other Vendor', 'https://example.com') // should be filtered out
                    };

                        Test.startTest();
            RegistrationPaymentController.CardDetails details = RegistrationPaymentController.fetchInitialCardDetails();
            Test.stopTest();

            System.assertEquals(4, details.cardTypes.size(), 'Expected 4 card type options');
            System.assertEquals(12, details.expiryMonth.size(), 'Expected 12 month options');
            System.assertEquals(10, details.expiryYear.size(), 'Expected 10 year options');
            //System.assertEquals(4, details.paymentGateways.size(), 'Only recognized gateways should be included');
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
        }
    }

    // =========================================================================
    // RegistrationPaymentController - createCardPayment (per gateway, happy path)
    // =========================================================================

    @IsTest
    static void testCreateCardPaymentPayPalSuccess() {
        System.runAs(testUser()) {
            // PayPal order id — required, capture URL is built from it
            Payment_SCH__c payment = payByCard('PayPal Sandbox', 'https://api-m.sandbox.paypal.com', 'ORDER-TEST-1');
            System.assertEquals('Paid', payment.Status__c);
            System.assertEquals('PayPal', payment.Payment_Gateway__c);
            System.assertEquals('CAP123', payment.Transaction_ID__c);
        }
    }

    @IsTest
    static void testCreateCardPaymentAuthorizeNetSuccess() {
        System.runAs(testUser()) {
            Payment_SCH__c payment = payByCard('Authorize.Net Gateway', 'https://apitest.authorize.net/xml/v1/request.api', null);
            System.assertEquals('Paid', payment.Status__c);
            System.assertEquals('Authorize.Net', payment.Payment_Gateway__c);
        }
    }

    @IsTest
    static void testCreateCardPaymentStripeSuccess() {
        System.runAs(testUser()) {
            // starts with pm_ -> payment_method= branch
            Payment_SCH__c payment = payByCard('Stripe Live', 'https://api.stripe.com', 'pm_test_123');
            System.assertEquals('Paid', payment.Status__c);
            System.assertEquals('Stripe', payment.Payment_Gateway__c);
            System.assertEquals('pi_123', payment.Transaction_ID__c);
        }
    }

    @IsTest
    static void testCreateCardPaymentChaseSuccess() {
        System.runAs(testUser()) {
            Payment_SCH__c payment = payByCard('Chase Merchant', 'https://api-mock.payments.jpmorgan.com/api/v2/payments', null);
            System.assertEquals('Paid', payment.Status__c);
            System.assertEquals('Chase', payment.Payment_Gateway__c);
        }
    }

    /**
     * @description Pays a new registration through one gateway.
     * @param gatewayName Name of the gateway setting.
     * @param url Address of the gateway.
     * @param paymentToken Token returned by the gateway form, or null.
     * @return Payment that was saved.
     */
    private static Payment_SCH__c payByCard(String gatewayName, String url, String paymentToken) {
        Registration_SCH__c reg = createRegistration();
        CredentialsSCH__c cred = buildCredential(gatewayName, url);
        insert cred;

        Test.setMock(HttpCalloutMock.class, new MultiGatewayHttpMock());

        RegistrationPaymentController.PaymentRequest req = buildPaymentRequest(reg.Id, cred.Id);
        req.paymentToken = paymentToken;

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
            req.paymentToken = 'TOKEN-1'; // without a token the request is rejected before the gateway is checked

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

    @IsTest
    static void testCreateCardPaymentStripeRawTokenBranch() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = createRegistration();
            CredentialsSCH__c cred = buildCredential('Stripe Live', 'https://api.stripe.com');
            insert cred;

            Test.setMock(HttpCalloutMock.class, new MultiGatewayHttpMock());

            RegistrationPaymentController.PaymentRequest req = buildPaymentRequest(reg.Id, cred.Id);
            req.paymentToken = 'tok_visa'; // does NOT start with pm_ -> other branch

            Test.startTest();
            String result = RegistrationPaymentController.createCardPayment(JSON.serialize(req));
            Test.stopTest();

            System.assertEquals('Payment Created Successfully', result);
        }
    }

    @IsTest
    static void testCreateCardPaymentPayPalDeclined() {
        System.runAs(testUser()) {
            Registration_SCH__c reg = createRegistration();
            CredentialsSCH__c cred = buildCredential('PayPal Sandbox', 'https://api-m.sandbox.paypal.com');
            insert cred;

            Test.setMock(HttpCalloutMock.class, new DeclinedPayPalMock());

            RegistrationPaymentController.PaymentRequest req = buildPaymentRequest(reg.Id, cred.Id);
            req.paymentToken = 'ORDER-TEST-DECLINE';

            Test.startTest();
            String result = RegistrationPaymentController.createCardPayment(JSON.serialize(req));
            Test.stopTest();

            System.assertEquals('PayPal payment was declined.', result);
            System.assertEquals(0, [SELECT COUNT() FROM Payment_SCH__c]);
        }
    }

    private class DeclinedPayPalMock implements HttpCalloutMock {
        /**
         * @description Returns the mocked response.
         * @param req HTTP request.
         * @return Mocked response.
         */
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            if (req.getEndpoint().contains('oauth2/token')) {
                res.setStatusCode(200);
                res.setBody('{"access_token":"ppToken123"}');
            } else {
                res.setStatusCode(201);
                res.setBody('{"status":"DECLINED","purchase_units":[]}');
            }
            return res;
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
                Encrypted_Key__c = 'sk_test_1', Parent_Password__c = 'parent-1', Parent_Key__c = 'pk_test_1');

            Test.startTest();
            CredentialsSetupController_Sch.Wrapper wr = CredentialsSetupController_Sch.fetchCredential();
            Test.stopTest();

            CredentialsSCH__c listed = wr.allCredentials[0];
            System.assertEquals(null, listed.Password_Transkey__c, 'The password must not reach the browser');
            System.assertEquals(null, listed.Encrypted_Key__c, 'The secret key must not reach the browser');
            System.assertEquals(null, listed.Parent_Password__c, 'The parent password must not reach the browser');
            System.assertEquals('pk_test_1', listed.Parent_Key__c, 'The publishable key is not a secret');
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

    @IsTest
    static void testGetGatewayConfigurationById() {
        System.runAs(testUser()) {
            CredentialsSCH__c cred = new CredentialsSCH__c(
                Name = 'Stripe Config Test',
                Active__c = true,
                Type__c = 'Payment',
                Username_Login__c = 'apiLoginXYZ',
                Password_Transkey__c = 'secret',
                Parent_Key__c = 'pk_test_publishable'
            );
            insert cred;

            Test.startTest();
            RegistrationPaymentController.GatewayConfigWrapper config =
                RegistrationPaymentController.getGatewayConfiguration(cred.Id, null);
            Test.stopTest();

            System.assertEquals(cred.Id, config.gatewayId);
            System.assertEquals('Stripe Config Test', config.gatewayName);
            System.assertEquals('pk_test_publishable', config.publishableKey);
            System.assertEquals('apiLoginXYZ', config.apiLoginId);
        }
    }

    @IsTest
    static void testGetGatewayConfigurationByNameNoParentKey() {
        System.runAs(testUser()) {
            CredentialsSCH__c cred = buildCredential('Authorize.Net Gateway', 'https://apitest.authorize.net/xml/v1/request.api');
            insert cred;

            Test.startTest();
            // gatewayId blank -> falls back to name match
            RegistrationPaymentController.GatewayConfigWrapper config =
                RegistrationPaymentController.getGatewayConfiguration(null, 'Authorize.Net Gateway');
            Test.stopTest();

            System.assertEquals(cred.Id, config.gatewayId);
            System.assertEquals('testUser', config.apiLoginId);
            System.assertEquals('testUser', config.publishableKey, 'No Parent_Key__c set, falls back to username');
        }
    }

    @IsTest
    static void testGetGatewayConfigurationNotFound() {
        System.runAs(testUser()) {
            Test.startTest();
            RegistrationPaymentController.GatewayConfigWrapper config =
                RegistrationPaymentController.getGatewayConfiguration('nonexistent-gw', null);
            Test.stopTest();

            System.assertEquals('nonexistent-gw', config.gatewayId, 'Falls back to input when no match found');
            System.assertEquals(null, config.publishableKey);
        }
    }

    @IsTest
    static void testGetGatewayConfigurationBlankInputs() {
        System.runAs(testUser()) {
            Test.startTest();
            RegistrationPaymentController.GatewayConfigWrapper config =
                RegistrationPaymentController.getGatewayConfiguration(null, null);
            Test.stopTest();

            System.assertEquals(null, config.gatewayId);
            System.assertEquals(null, config.publishableKey);
        }
    }

    @IsTest
    static void testPayPalPageReadsClientIdFromCredentials() {
        System.runAs(testUser()) {
            CredentialsSCH__c cred = buildCredential('PayPal Sandbox', 'https://api-m.sandbox.paypal.com');
            cred.Username_Login__c = 'AbC_123-x';
            insert cred;

            Test.startTest();
            PayPalCardPageController page = openPayPalPage(cred.Id, 'eur');
            PayPalCardPageController withoutCurrency = openPayPalPage(cred.Id, '');
            Test.stopTest();

            System.assertEquals('AbC_123-x', page.clientId, 'The client ID comes from the stored credential');
            System.assertEquals('EUR', page.currencyCode, 'The currency is normalised');
            System.assertEquals(true, page.isConfigured, 'The PayPal script can be loaded');
            System.assertEquals('USD', withoutCurrency.currencyCode, 'PayPal uses US dollars when no currency is given');
        }
    }

    @IsTest
    static void testPayPalPageRefusesMalformedValues() {
        System.runAs(testUser()) {
            CredentialsSCH__c cred = buildCredential('PayPal Sandbox', 'https://api-m.sandbox.paypal.com');
            cred.Username_Login__c = 'abc"><script>';
            insert cred;

            Test.startTest();
            PayPalCardPageController badClientId = openPayPalPage(cred.Id, 'USD');
            cred.Username_Login__c = 'abc';
            update cred;
            PayPalCardPageController badCurrency = openPayPalPage(cred.Id, 'USD&x=1');
            PayPalCardPageController unknownGateway = openPayPalPage('', 'USD');
            Test.stopTest();

            System.assertEquals(false, badClientId.isConfigured, 'A malformed client ID must not reach the script address');
            System.assertEquals(false, badCurrency.isConfigured, 'A malformed currency must not reach the script address');
            System.assertEquals(false, unknownGateway.isConfigured, 'Nothing is loaded without a gateway');
        }
    }

    private static PayPalCardPageController openPayPalPage(String gateway, String currencyCode) {
        PageReference paymentPage = Page.PayPalCardPaymentVFSCh;
        paymentPage.getParameters().put('gateway', gateway);
        paymentPage.getParameters().put('currency', currencyCode);
        Test.setCurrentPage(paymentPage);
        return new PayPalCardPageController();
    }

    @IsTest
    static void testCreatePayPalOrderSuccess() {
        System.runAs(testUser()) {
            CredentialsSCH__c cred = buildCredential('PayPal Sandbox', 'https://api-m.sandbox.paypal.com');
            insert cred;

            Test.setMock(HttpCalloutMock.class, new MultiGatewayHttpMock());

            Test.startTest();
            String orderId = RegistrationPaymentController.createPayPalOrder(orderRequest(50, cred.Id, 'USD'));
            Test.stopTest();

            System.assertEquals(MOCK_ORDER_ID, orderId, 'The id from the gateway response should be returned');
        }
    }

    @IsTest
    static void testCreatePayPalOrderInvalidAmount() {
        System.runAs(testUser()) {
            Test.startTest();
            try {
                RegistrationPaymentController.createPayPalOrder(orderRequest(0, 'anyGatewayId', 'USD'));
                System.assert(false, 'Expected AuraHandledException for non-positive amount');
            } catch (AuraHandledException ex) {
                System.assert(true);
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testCreatePayPalOrderNoCredentialsFound() {
        System.runAs(testUser()) {
            Test.startTest();
            try {
                RegistrationPaymentController.createPayPalOrder(orderRequest(25, 'doesNotExist', 'USD'));
                System.assert(false, 'Expected AuraHandledException when no PayPal credential matches');
            } catch (AuraHandledException ex) {
                System.assertNotEquals(null, ex.getMessage(), 'A handled error should be returned');
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testCreatePayPalOrderOAuthFailure() {
        System.runAs(testUser()) {
            CredentialsSCH__c cred = buildCredential('PayPal Sandbox', 'https://api-m.sandbox.paypal.com');
            insert cred;

            Test.setMock(HttpCalloutMock.class, new OAuthFailMock());

            Test.startTest();
            try {
                RegistrationPaymentController.createPayPalOrder(orderRequest(25, cred.Id, 'USD'));
                System.assert(false, 'Expected AuraHandledException on OAuth failure');
            } catch (AuraHandledException ex) {
                System.assertNotEquals(null, ex.getMessage(), 'A handled error should be returned');
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void testCreatePayPalOrderDefaultCurrencyFallback() {
        System.runAs(testUser()) {
            CredentialsSCH__c cred = buildCredential('PayPal Sandbox', 'https://api-m.sandbox.paypal.com');
            insert cred;

            Test.setMock(HttpCalloutMock.class, new MultiGatewayHttpMock());

            Test.startTest();
            // currencyCode blank, orgId blank -> falls through to UserInfo.getDefaultCurrency()
            String orderId = RegistrationPaymentController.createPayPalOrder(orderRequest(25, cred.Id, null));
            Test.stopTest();

            System.assertEquals(MOCK_ORDER_ID, orderId, 'The order should be created in the default currency');
        }
    }

    private class OAuthFailMock implements HttpCalloutMock {
        /**
         * @description Returns the mocked response.
         * @param req HTTP request.
         * @return Mocked response.
         */
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(401);
            res.setBody('{"error":"invalid_client"}');
            return res;
        }
    }

    private static RegistrationPaymentController.PayPalOrderRequest orderRequest(Decimal amount, String gatewayId, String currencyCode) {
        RegistrationPaymentController.PayPalOrderRequest request = new RegistrationPaymentController.PayPalOrderRequest();
        request.amount = amount;
        request.gatewayId = gatewayId;
        request.currencyCode = currencyCode;
        return request;
    }

    private static User testUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

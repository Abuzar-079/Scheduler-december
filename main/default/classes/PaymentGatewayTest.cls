/**
 * @description Tests which amount is charged and how each payment gateway's answer is recorded: payments under review,
 *              declines and errors, and that nothing is saved unless the gateway accepts the payment. The gateway answers are scripted per
 *              address.
 */
@IsTest
private class PaymentGatewayTest {
    private static final String AUTHORIZE_URL = 'https://apitest.authorize.net/xml/v1/request.api';
    private static final String CHASE_URL = 'https://api-mock.payments.jpmorgan.com/api/v2/payments';

    private class ScriptedGateway implements HttpCalloutMock {
        private final Map<String, HttpResponse> answers = new Map<String, HttpResponse>();
        /**
         * @description Requests received, in order.
         */
        public final List<HttpRequest> received = new List<HttpRequest>();

        /**
         * @description Scripts the answer to requests whose address contains a text.
         * @param addressPart Text in the address.
         * @param statusCode Status code of the answer.
         * @param body Body of the answer.
         * @return This mock, to script more answers.
         */
        public ScriptedGateway answer(String addressPart, Integer statusCode, String body) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(statusCode);
            response.setStatus(statusCode < 300 ? 'OK' : 'Refused');
            response.setBody(body);
            answers.put(addressPart, response);
            return this;
        }

        /**
         * @description Returns the answer scripted for the address of the request.
         * @param request Request sent to the gateway.
         * @return Scripted answer, or 404 when none matches.
         */
        public HttpResponse respond(HttpRequest request) {
            received.add(request);
            for (String addressPart : answers.keySet()) {
                if (request.getEndpoint().contains(addressPart)) {
                    return answers.get(addressPart);
                }
            }
            HttpResponse notFound = new HttpResponse();
            notFound.setStatusCode(404);
            notFound.setBody('{}');
            return notFound;
        }
    }

    @IsTest
    static void shouldRequireConnectionAndRequest() {
        CredentialsSCH__c gateway = newGateway('Chase Merchant', CHASE_URL);
        gateway.Named_Credential__c = null;
        insert gateway;
        RegistrationPaymentController.PaymentRequest request = newRequest(gateway.Id);
        String missingKeys;
        String missingRequest;
        Integer callouts;
        System.runAs(currentUser()) {
            Test.startTest();
            missingKeys = RegistrationPaymentController.createCardPayment(JSON.serialize(request));
            missingRequest = RegistrationPaymentController.createCardPayment('');
            callouts = Limits.getCallouts();
            Test.stopTest();
        }
        Assert.areEqual('The connection to Chase is not set up for this gateway.', missingKeys, 'Missing Chase keys should be reported');
        Assert.areEqual('Payment details are missing.', missingRequest, 'A missing request should be reported');
        Assert.areEqual(0, callouts, 'No gateway should be contacted');
    }

    // ---- Amount ----

    @IsTest
    static void shouldChargeTheAmountDueOnly() {
        RegistrationPaymentController.PaymentRequest request = newRequest(insertGateway('Authorize.Net', AUTHORIZE_URL));
        addGuests(request.registrationId);
        ScriptedGateway authorize = approvingAuthorizeNet();
        String changed;
        String paid;
        String again;
        Decimal shown;
        System.runAs(currentUser()) {
            Test.startTest();
            request.amount = 1;
            changed = pay(request, authorize);
            shown = RegistrationPaymentController.getRegistrationForPayment(request.registrationId).amountDue;
            request.amount = shown;
            paid = pay(request, authorize);
            again = pay(request, authorize);
            Test.stopTest();
        }
        Assert.isTrue(changed.startsWith('The amount due is 80.00.'), 'Another amount should be refused: ' + changed);
        Assert.areEqual(80, shown, 'The fee is due for the attendee and the guest who has not cancelled');
        Assert.areEqual(CardPaymentService.PAYMENT_CREATED, paid, 'The amount due should be charged');
        Assert.isTrue(again.startsWith('There is nothing left to pay'), 'A paid registration should not be charged again: ' + again);
        Assert.areEqual(1, authorize.received.size(), 'The gateway should only be contacted for the right amount');
        Assert.areEqual('80.00', getTransaction(authorize).get('amount'), 'The gateway should receive the amount due');
        Assert.areEqual(80, [SELECT Amount__c FROM Payment_SCH__c].Amount__c, 'The amount due should be recorded');
    }

    @IsTest
    static void shouldTakeEarlierPaymentsIntoAccount() {
        RegistrationPaymentController.PaymentRequest request = newRequest(insertGateway('Authorize.Net', AUTHORIZE_URL));
        insert new List<Payment_SCH__c>{
            new Payment_SCH__c(Registration__c = request.registrationId, Amount__c = 30, Status__c = 'Paid', Type__c = 'Debit'),
            new Payment_SCH__c(Registration__c = request.registrationId, Amount__c = 5, Status__c = 'Paid', Type__c = 'Credit'),
            new Payment_SCH__c(Registration__c = request.registrationId, Amount__c = 10, Status__c = 'Declined', Type__c = 'Debit')
        };
        Decimal rest;
        Decimal free;
        System.runAs(currentUser()) {
            Test.startTest();
            rest = RegistrationPaymentController.getRegistrationForPayment(request.registrationId).amountDue;
            update new Event__c(Id = [SELECT Event__c FROM Registration_SCH__c WHERE Id = :request.registrationId].Event__c, Entry_Fee__c = null);
            free = RegistrationPaymentController.getRegistrationForPayment(request.registrationId).amountDue;
            Test.stopTest();
        }
        Assert.areEqual(15, rest, 'Payments lower the amount due, credits raise it and declined payments do not count');
        Assert.areEqual(0, free, 'Nothing is due for an event without a fee');
    }

    @IsTest
    static void shouldUseTheCurrencyOfTheRegistration() {
        RegistrationPaymentController.PaymentRequest request = newRequest(insertGateway('Chase Merchant', CHASE_URL));
        request.curr = 'XXX';
        ScriptedGateway chase = new ScriptedGateway()
            .answer('/api/v2/payments', 200, '{"responseStatus":"SUCCESS","responseCode":"APPROVED","transactionId":"C1"}');
        String expected;
        System.runAs(currentUser()) {
            Test.startTest();
            expected = RegistrationPaymentController.getRegistrationForPayment(request.registrationId).currencyIsCode;
            pay(request, chase);
            Test.stopTest();
        }
        Map<String, Object> sent = (Map<String, Object>) JSON.deserializeUntyped(chase.received[0].getBody());
        Assert.areEqual(expected, sent.get('currency'), 'The currency of the browser should be ignored');
        Assert.areEqual(4000, sent.get('amount'), 'Chase should receive the amount due in cents');
    }

    @IsTest
    static void shouldRecordAuthorizeNetPaymentHeldForReview() {
        RegistrationPaymentController.PaymentRequest request = newRequest(insertGateway('Authorize.Net', AUTHORIZE_URL));
        ScriptedGateway authorize = new ScriptedGateway().answer(
            'authorize', 200, '\uFEFF{"messages":{"resultCode":"Ok"},"transactionResponse":{"transId":"AN7","responseCode":"4"}}'
        );
        String result;
        System.runAs(currentUser()) {
            Test.startTest();
            result = pay(request, authorize);
            Test.stopTest();
        }
        Payment_SCH__c saved = [SELECT Status__c, Transaction_ID__c, Transaction_Status__c FROM Payment_SCH__c];
        Map<String, Object> billTo = (Map<String, Object>) getTransaction(authorize).get('billTo');
        Assert.areEqual(CardPaymentService.PAYMENT_CREATED + ' and is currently under review.', result, 'The review should be reported');
        Assert.areEqual('Held for Review', saved.Transaction_Status__c, 'The gateway status should be stored');
        Assert.areEqual('AN7', saved.Transaction_ID__c, 'The transaction should be stored');
        Assert.areEqual('Ivy', billTo.get('firstName'), 'The first name should be sent');
        Assert.areEqual('Stone', billTo.get('lastName'), 'The last name should be sent');
    }

    @IsTest
    static void shouldNotRecordDeclinedAuthorizeNetPayment() {
        RegistrationPaymentController.PaymentRequest request = newRequest(insertGateway('Authorize.Net', AUTHORIZE_URL));
        String result;
        System.runAs(currentUser()) {
            Test.startTest();
            result = pay(request, new ScriptedGateway().answer('authorize', 200, '{"messages":{"resultCode":"Error"}}'));
            Test.stopTest();
        }
        Assert.areEqual('Authorize.Net transaction was declined.', result, 'The decline should be reported');
        Assert.areEqual(0, [SELECT COUNT() FROM Payment_SCH__c], 'Nothing should be saved');
    }

    @IsTest
    static void shouldReportChaseFailures() {
        RegistrationPaymentController.PaymentRequest request = newRequest(insertGateway('Chase Merchant', CHASE_URL));
        String noToken;
        String declined;
        String apiError;
        System.runAs(currentUser()) {
            Test.startTest();
            noToken = pay(request, new ScriptedGateway().answer('/api/v2/payments', 401, '{}'));
            declined = pay(request, new ScriptedGateway()
                .answer('/api/v2/payments', 200, '{"responseStatus":"DENIED","responseCode":"DECLINED","responseMessage":"Insufficient funds"}'));
            apiError = pay(request, new ScriptedGateway().answer('/api/v2/payments', 500, '{}'));
            Test.stopTest();
        }
        Assert.areEqual('Failed to authenticate with Chase: Refused', noToken, 'A failed login should be reported');
        Assert.areEqual('Chase payment declined: Insufficient funds', declined, 'A decline should be reported');
        Assert.areEqual('Chase API Error: Refused', apiError, 'An error should be reported');
        Assert.areEqual(0, [SELECT COUNT() FROM Payment_SCH__c], 'Nothing should be saved');
    }

    @IsTest
    static void shouldCallChaseThroughItsNamedCredential() {
        CredentialsSCH__c live = newGateway('Chase Live', 'https://api.payments.jpmorgan.com/api/v2/payments');
        live.Named_Credential__c = 'JPM_Live';
        insert live;
        RegistrationPaymentController.PaymentRequest testRequest = newRequest(insertGateway('Chase Merchant', CHASE_URL));
        RegistrationPaymentController.PaymentRequest liveRequest = newRequest(live.Id);
        ScriptedGateway chase = new ScriptedGateway().answer('/api/v2/payments', 500, '{}');
        System.runAs(currentUser()) {
            Test.startTest();
            pay(testRequest, chase);
            pay(liveRequest, chase);
            Test.stopTest();
        }
        Assert.areEqual(
            'POST|callout:' + GatewayKeyStore.getFullName('Axolt_Chase') + '/api/v2/payments|application/json',
            describe(chase.received[0]), 'The test address should be called through the packaged named credential'
        );
        Assert.areEqual(
            'POST|callout:JPM_Live/api/v2/payments|application/json',
            describe(chase.received[1]), 'A live account should be called through the named credential of the administrator'
        );
        Assert.areEqual('merchant-1', chase.received[0].getHeader('merchant-id'), 'Chase should receive the merchant');
        Assert.areEqual(2, chase.received.size(), 'Apex should not sign in itself');
    }

    private static void addGuests(Id registrationId) {
        Id eventId = [SELECT Event__c FROM Registration_SCH__c WHERE Id = :registrationId].Event__c;
        insert new List<Registration_SCH__c>{
            new Registration_SCH__c(Customer_Name__c = 'Omar', Event__c = eventId, Registration_SCH__c = registrationId),
            new Registration_SCH__c(Customer_Name__c = 'Nora', Event__c = eventId, Registration_SCH__c = registrationId, Status__c = 'Cancelled')
        };
    }

    private static ScriptedGateway approvingAuthorizeNet() {
        return new ScriptedGateway().answer(
            'authorize', 200, '{"messages":{"resultCode":"Ok"},"transactionResponse":{"transId":"AN1","responseCode":"1"}}'
        );
    }

    private static Map<String, Object> getTransaction(ScriptedGateway authorize) {
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(authorize.received[0].getBody());
        return (Map<String, Object>) ((Map<String, Object>) body.get('createTransactionRequest')).get('transactionRequest');
    }

    private static String describe(HttpRequest request) {
        Assert.isNull(request.getHeader('Authorization'), 'Apex must not add the authorization');
        return String.join(new List<String>{ request.getMethod(), request.getEndpoint(), request.getHeader('Content-Type') }, '|');
    }

    private static String pay(RegistrationPaymentController.PaymentRequest request, ScriptedGateway answers) {
        Test.setMock(HttpCalloutMock.class, answers);
        return RegistrationPaymentController.createCardPayment(JSON.serialize(request));
    }

    private static Id insertGateway(String name, String url) {
        CredentialsSCH__c gateway = newGateway(name, url);
        insert gateway;
        return gateway.Id;
    }

    private static CredentialsSCH__c newGateway(String name, String url) {
        return new CredentialsSCH__c(
            Name = name, Active__c = true, Type__c = 'Payment', Username_Login__c = 'client', URL__c = url,
            Password_Transkey__c = name.startsWith('Authorize') ? 'transaction-key' : null,
            Encrypted_Key__c = name.startsWith('Chase') ? 'merchant-1' : null,
            Named_Credential__c = name.startsWith('Chase') ? 'Axolt_Chase' : null
        );
    }

    private static RegistrationPaymentController.PaymentRequest newRequest(Id gatewayId) {
        Event__c evt = new Event__c(Name = 'Paid Event', Entry_Fee__c = 40);
        insert evt;
        Registration_SCH__c registration = new Registration_SCH__c(Customer_Name__c = 'Ivy', Customer_Email__c = 'ivy@example.com', Event__c = evt.Id);
        insert registration;
        RegistrationPaymentController.PaymentRequest request = new RegistrationPaymentController.PaymentRequest();
        request.registrationId = registration.Id;
        request.selectedGateway = gatewayId;
        request.cardHolderName = 'Ivy Stone';
        request.cardNumber = '4111111111111111';
        request.expiryMonth = '12';
        request.expiryYear = String.valueOf(System.today().year() + 2);
        request.cvv = '123';
        request.amount = 40;
        request.curr = 'USD';
        request.email = 'ivy@example.com';
        request.country = 'US';
        request.city = 'Springfield';
        return request;
    }

    private static User currentUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

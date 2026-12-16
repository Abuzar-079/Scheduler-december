/**
 * @description Tests how each payment gateway's answer is recorded: payments under review, declines and errors, and
 *              that nothing is saved unless the gateway accepts the payment. The gateway answers are scripted per
 *              address.
 */
@IsTest
private class PaymentGatewayTest {
    private static final String STRIPE_URL = 'https://api.stripe.com';
    private static final String AUTHORIZE_URL = 'https://apitest.authorize.net/xml/v1/request.api';
    private static final String CHASE_URL = 'https://api-mock.payments.jpmorgan.com/api/v2/payments';
    private static final String PAYPAL_URL = 'https://api-m.sandbox.paypal.com';
    private static final Map<String, String> NAMED_CREDENTIALS = new Map<String, String>{
        STRIPE_URL => 'Axolt_Stripe',
        CHASE_URL => 'Axolt_Chase',
        PAYPAL_URL => 'Axolt_PayPal_Sandbox',
        'https://api-m.paypal.com' => 'Axolt_PayPal'
    };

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
    static void shouldRecordStripePaymentUnderReview() {
        RegistrationPaymentController.PaymentRequest request = newRequest(insertGateway('Stripe Live', STRIPE_URL));
        ScriptedGateway stripe = new ScriptedGateway().answer('payment_intents', 200, '{"id":"pi_9","status":"requires_action"}');
        String result;
        System.runAs(currentUser()) {
            Test.startTest();
            result = pay(request, stripe);
            Test.stopTest();
        }
        Payment_SCH__c saved = [SELECT Status__c, Transaction_ID__c FROM Payment_SCH__c];
        Assert.areEqual(CardPaymentService.PAYMENT_CREATED + ' and is currently under review.', result, 'The review should be reported');
        Assert.areEqual('In Review', saved.Status__c, 'The payment should wait for review');
        Assert.areEqual('pi_9', saved.Transaction_ID__c, 'The transaction should be stored');
        Assert.isTrue(stripe.received[0].getBody().contains('payment_method=pm_card'), 'The token should be sent as payment method');
    }

    @IsTest
    static void shouldNotRecordFailedStripePayments() {
        RegistrationPaymentController.PaymentRequest request = newRequest(insertGateway('Stripe Live', STRIPE_URL));
        String declined;
        String cancelled;
        System.runAs(currentUser()) {
            Test.startTest();
            declined = pay(request, new ScriptedGateway().answer('payment_intents', 402, '{"error":{"message":"Your card was declined."}}'));
            cancelled = pay(request, new ScriptedGateway().answer('payment_intents', 200, '{"id":"pi_8","status":"canceled"}'));
            Test.stopTest();
        }
        Assert.areEqual('Stripe Error: Your card was declined.', declined, 'A decline should be reported');
        Assert.areEqual('Stripe payment failed with status: canceled', cancelled, 'A failed status should be reported');
        Assert.areEqual(0, [SELECT COUNT() FROM Payment_SCH__c], 'Nothing should be saved');
    }

    @IsTest
    static void shouldRequireSavedKeys() {
        RegistrationPaymentController.PaymentRequest stripeRequest = newRequest(insertGatewayWithoutKeys('Stripe Live', STRIPE_URL));
        RegistrationPaymentController.PaymentRequest payPalRequest = newRequest(insertGatewayWithoutKeys('PayPal Sandbox', PAYPAL_URL));
        RegistrationPaymentController.PaymentRequest chaseRequest = newRequest(insertGatewayWithoutKeys('Chase Merchant', CHASE_URL));
        String stripeResult;
        String payPalResult;
        String chaseResult;
        Integer callouts;
        System.runAs(currentUser()) {
            Test.startTest();
            stripeResult = RegistrationPaymentController.createCardPayment(JSON.serialize(stripeRequest));
            payPalResult = RegistrationPaymentController.createCardPayment(JSON.serialize(payPalRequest));
            chaseResult = RegistrationPaymentController.createCardPayment(JSON.serialize(chaseRequest));
            callouts = Limits.getCallouts();
            Test.stopTest();
        }
        Assert.areEqual('Stripe secret key is not configured for this gateway.', stripeResult, 'A missing Stripe key should be reported');
        Assert.areEqual('PayPal client ID and secret are not configured for this gateway.', payPalResult, 'Missing PayPal keys should be reported');
        Assert.areEqual('Chase client ID and secret are not configured for this gateway.', chaseResult, 'Missing Chase keys should be reported');
        Assert.areEqual(0, callouts, 'No gateway should be contacted');
    }

    @IsTest
    static void shouldRequireRequestAndToken() {
        RegistrationPaymentController.PaymentRequest withoutToken = newRequest(insertGateway('Stripe Live', STRIPE_URL));
        withoutToken.paymentToken = null;
        String missingToken;
        String missingRequest;
        System.runAs(currentUser()) {
            Test.startTest();
            missingToken = RegistrationPaymentController.createCardPayment(JSON.serialize(withoutToken));
            missingRequest = RegistrationPaymentController.createCardPayment('');
            Test.stopTest();
        }
        Assert.isTrue(missingToken.startsWith('Card details were not captured.'), 'A missing token should be reported');
        Assert.areEqual('Payment details are missing.', missingRequest, 'A missing request should be reported');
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
        Map<String, Object> sent = (Map<String, Object>) ((Map<String, Object>) JSON.deserializeUntyped(authorize.received[0].getBody())).get('createTransactionRequest');
        Map<String, Object> billTo = (Map<String, Object>) ((Map<String, Object>) sent.get('transactionRequest')).get('billTo');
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
    static void shouldReportPayPalCaptureFailures() {
        RegistrationPaymentController.PaymentRequest request = newRequest(insertGateway('PayPal Sandbox', PAYPAL_URL));
        ScriptedGateway refused = new ScriptedGateway().answer('/capture', 422, '{}');
        String noToken;
        String refusedCapture;
        System.runAs(currentUser()) {
            Test.startTest();
            noToken = pay(request, new ScriptedGateway().answer('/capture', 401, '{}'));
            refusedCapture = pay(request, refused);
            Test.stopTest();
        }
        Assert.areEqual('Failed to authenticate with PayPal: Refused', noToken, 'A failed login should be reported');
        Assert.areEqual('PayPal Error: Refused', refusedCapture, 'A refused capture should be reported');
        Assert.isTrue(refused.received[0].getEndpoint().endsWith('/v2/checkout/orders/pm_card/capture'), 'The approved order should be captured');
    }

    @IsTest
    static void shouldCreatePayPalOrderWithSelectedGateway() {
        Id chosen = insertGateway('PayPal Main', 'https://api-m.paypal.com');
        insertGateway('PayPal Other', PAYPAL_URL);
        ScriptedGateway paypal = new ScriptedGateway().answer('/v2/checkout/orders', 201, '{"id":"ORDER-7"}');
        RegistrationPaymentController.PayPalOrderRequest request = new RegistrationPaymentController.PayPalOrderRequest();
        request.amount = 12.5;
        request.gatewayId = chosen;
        request.currencyCode = 'eur';
        String orderId;
        System.runAs(currentUser()) {
            Test.setMock(HttpCalloutMock.class, paypal);
            Test.startTest();
            orderId = RegistrationPaymentController.createPayPalOrder(request);
            Test.stopTest();
        }
        Map<String, Object> unit = (Map<String, Object>) ((List<Object>) ((Map<String, Object>) JSON.deserializeUntyped(paypal.received[0].getBody())).get('purchase_units'))[0];
        Assert.areEqual('ORDER-7', orderId, 'The order Id should be returned');
        Assert.areEqual(
            'POST|callout:' + GatewayKeyStore.getFullName('Axolt_PayPal') + '/v2/checkout/orders|application/json',
            describe(paypal.received[0]), 'The named credential of the selected gateway should be used'
        );
        Assert.areEqual('EUR', ((Map<String, Object>) unit.get('amount')).get('currency_code'), 'The currency should be upper case');
    }

    @IsTest
    static void shouldReportPayPalOrderFailure() {
        insert newGateway('PayPal Sandbox', PAYPAL_URL);
        ScriptedGateway paypal = new ScriptedGateway().answer('/v2/checkout/orders', 500, '{"name":"INTERNAL_SERVER_ERROR"}');
        RegistrationPaymentController.PayPalOrderRequest request = new RegistrationPaymentController.PayPalOrderRequest();
        request.amount = 5;
        String message;
        System.runAs(currentUser()) {
            Test.setMock(HttpCalloutMock.class, paypal);
            Test.startTest();
            try {
                RegistrationPaymentController.createPayPalOrder(request);
            } catch (AuraHandledException e) {
                message = e.getMessage();
            }
            Test.stopTest();
        }
        Assert.areEqual('PayPal order creation failed: {"name":"INTERNAL_SERVER_ERROR"}', message, 'The failure should be reported');
    }

    @IsTest
    static void shouldSendEveryRequestThroughItsNamedCredential() {
        RegistrationPaymentController.PaymentRequest stripeRequest = newRequest(insertGateway('Stripe Live', STRIPE_URL));
        RegistrationPaymentController.PaymentRequest chaseRequest = newRequest(insertGateway('Chase Merchant', CHASE_URL));
        RegistrationPaymentController.PaymentRequest payPalRequest = newRequest(insertGateway('PayPal Sandbox', PAYPAL_URL));
        ScriptedGateway stripe = new ScriptedGateway().answer('payment_intents', 402, '{"error":{"message":"Declined"}}');
        ScriptedGateway chase = new ScriptedGateway().answer('/api/v2/payments', 500, '{}');
        ScriptedGateway payPal = new ScriptedGateway().answer('/capture', 422, '{}');
        System.runAs(currentUser()) {
            Test.startTest();
            pay(stripeRequest, stripe);
            pay(chaseRequest, chase);
            pay(payPalRequest, payPal);
            Test.stopTest();
        }
        Assert.areEqual(
            'POST|callout:' + GatewayKeyStore.getFullName('Axolt_Stripe') + '/v1/payment_intents|application/x-www-form-urlencoded',
            describe(stripe.received[0]), 'Stripe should be called through its named credential'
        );
        Assert.areEqual(
            'POST|callout:' + GatewayKeyStore.getFullName('Axolt_Chase') + '/api/v2/payments|application/json',
            describe(chase.received[0]), 'Chase should be called through its named credential'
        );
        Assert.areEqual('merchant-1', chase.received[0].getHeader('merchant-id'), 'Chase should receive the merchant');
        Assert.areEqual(
            'POST|callout:' + GatewayKeyStore.getFullName('Axolt_PayPal_Sandbox') + '/v2/checkout/orders/pm_card/capture|application/json',
            describe(payPal.received[0]), 'PayPal should be called through its named credential'
        );
        Assert.areEqual(3, stripe.received.size() + chase.received.size() + payPal.received.size(), 'Apex should not sign in itself');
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

    private static Id insertGatewayWithoutKeys(String name, String url) {
        CredentialsSCH__c gateway = newGateway(name, url);
        gateway.Named_Credential__c = null;
        insert gateway;
        return gateway.Id;
    }

    private static CredentialsSCH__c newGateway(String name, String url) {
        return new CredentialsSCH__c(
            Name = name, Active__c = true, Type__c = 'Payment', Username_Login__c = 'client', URL__c = url,
            Password_Transkey__c = name.startsWith('Authorize') ? 'transaction-key' : null,
            Encrypted_Key__c = name.startsWith('Chase') ? 'merchant-1' : null,
            Named_Credential__c = NAMED_CREDENTIALS.get(url)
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
        request.paymentToken = 'pm_card';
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

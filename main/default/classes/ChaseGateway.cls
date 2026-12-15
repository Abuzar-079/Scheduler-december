/**
 * @description Charges a card through J.P. Morgan Chase payments. An OAuth token is requested with the client ID and
 *              secret, then the card is charged with the merchant ID. These values are kept in the protected custom
 *              setting CredentialsSCH__c.
 */
public with sharing class ChaseGateway {

    private static final String IDENTITY_URL = 'https://id.payments.jpmorgan.com/am/oauth2/alpha/access_token';

    /**
     * @description Charges the card and fills in the gateway, transaction and status of the payment.
     * @param gateway Gateway setting with the client ID, secret, merchant ID (Encrypted_Key__c) and payment address.
     * @param payment Payment being recorded, with the name of the card holder.
     * @param req Payment data with the card and the billing address.
     * @return Empty when the payment was approved; otherwise the reason it failed.
     */
    public static String charge(CredentialsSCH__c gateway, Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        try {
            HttpResponse tokenResponse = requestToken(gateway);
            if (tokenResponse.getStatusCode() != 200) {
                return 'Failed to authenticate with Chase: ' + tokenResponse.getStatus();
            }
            String accessToken = (String) ((Map<String, Object>) JSON.deserializeUntyped(tokenResponse.getBody())).get('access_token');
            String body = JSON.serialize(getPayload(payment, req));
            HttpRequest paymentRequest = new HttpRequest();
            paymentRequest.setEndpoint(gateway.URL__c);
            paymentRequest.setMethod('POST');
            paymentRequest.setHeader('Authorization', 'Bearer ' + accessToken);
            paymentRequest.setHeader('Content-Type', 'application/json');
            paymentRequest.setHeader('Accept', 'application/json');
            paymentRequest.setHeader('merchant-id', gateway.Encrypted_Key__c);
            paymentRequest.setHeader('request-id', UUID.randomUUID().toString());
            paymentRequest.setBody(body);
            HttpResponse paymentResponse = new Http().send(paymentRequest);
            payment.Payment_Gateway__c = 'Chase';
            if (paymentResponse.getStatusCode() != 200 && paymentResponse.getStatusCode() != 201) {
                return 'Chase API Error: ' + paymentResponse.getStatus();
            }
            return applyResult(payment, (Map<String, Object>) JSON.deserializeUntyped(paymentResponse.getBody()));
        } catch (Exception ex) {
            return 'Chase Integration Error: ' + ex.getMessage();
        }
    }

    private static HttpResponse requestToken(CredentialsSCH__c gateway) {
        HttpRequest tokenRequest = new HttpRequest();
        tokenRequest.setEndpoint(IDENTITY_URL);
        tokenRequest.setMethod('POST');
        tokenRequest.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        tokenRequest.setBody(
            'grant_type=client_credentials&scope=jpm:payments:sandbox'
            + '&client_id=' + EncodingUtil.urlEncode(gateway.Username_Login__c, 'UTF-8')
            + '&client_secret=' + EncodingUtil.urlEncode(gateway.Password_Transkey__c, 'UTF-8')
        );
        return new Http().send(tokenRequest);
    }

    private static Map<String, Object> getPayload(Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        Map<String, Object> card = new Map<String, Object>{
            'accountNumber' => req.cardNumber,
            'expiry' => new Map<String, Object>{ 'month' => Integer.valueOf(req.expiryMonth), 'year' => Integer.valueOf(req.expiryYear) },
            'cvv' => req.cvv,
            'isBillPayment' => true
        };
        return new Map<String, Object>{
            'merchantOrderNumber' => req.registrationId,
            'captureMethod' => 'NOW',
            'amount' => (req.amount * 100).setScale(0).intValue(),
            'currency' => String.isNotBlank(req.curr) ? req.curr : '',
            'initiatorType' => 'CARDHOLDER',
            'accountOnFile' => 'NOT_STORED',
            'isAmountFinal' => true,
            'accountHolder' => getAccountHolder(payment, req),
            'merchant' => new Map<String, Object>{
                'merchantCategoryCode' => '4899',
                'merchantSoftware' => new Map<String, Object>{
                    'companyName' => 'Salesforce Org',
                    'productName' => 'Registration Checkout',
                    'version' => '1.0'
                }
            },
            'paymentMethodType' => new Map<String, Object>{ 'card' => card }
        };
    }

    private static Map<String, Object> getAccountHolder(Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        Map<String, Object> holder = new Map<String, Object>();
        putIfNotBlank(holder, 'firstName', payment.First_Name__c);
        putIfNotBlank(holder, 'lastName', payment.Last_Name__c);
        putIfNotBlank(holder, 'fullName', req.cardHolderName == null ? null : req.cardHolderName.trim());
        putIfNotBlank(holder, 'email', req.email);
        if (String.isNotBlank(req.country)) {
            Map<String, Object> address = new Map<String, Object>{ 'countryCode' => req.country };
            putIfNotBlank(address, 'line1', req.addressLine1);
            putIfNotBlank(address, 'city', req.city);
            putIfNotBlank(address, 'state', req.state);
            putIfNotBlank(address, 'postalCode', req.zip);
            holder.put('billingAddress', address);
        }
        return holder;
    }

    private static void putIfNotBlank(Map<String, Object> target, String key, String value) {
        if (String.isNotBlank(value)) {
            target.put(key, value);
        }
    }

    private static String applyResult(Payment_SCH__c payment, Map<String, Object> result) {
        String responseCode = (String) result.get('responseCode');
        String responseMessage = (String) result.get('responseMessage');
        payment.Transaction_ID__c = (String) result.get('transactionId');
        if ((String) result.get('responseStatus') == 'SUCCESS' || responseCode == 'APPROVED') {
            payment.Transaction_Status__c = 'Approved';
            payment.Status__c = 'Paid';
            return '';
        }
        payment.Transaction_Status__c = 'Declined';
        return 'Chase payment declined: ' + (String.isNotBlank(responseMessage) ? responseMessage : responseCode);
    }
}

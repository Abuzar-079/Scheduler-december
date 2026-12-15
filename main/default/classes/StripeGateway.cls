/**
 * @description Charges a card through Stripe. The card is entered in Stripe's own form, which hands back a payment
 *              method or card token; this class confirms a payment intent with it. The Stripe secret key is kept in
 *              the protected custom setting CredentialsSCH__c.
 */
public with sharing class StripeGateway {

    private static final String PAYMENT_INTENTS_URL = 'https://api.stripe.com/v1/payment_intents';

    /**
     * @description Charges the card and fills in the gateway, transaction and status of the payment.
     * @param gateway Gateway setting with the secret key in Encrypted_Key__c.
     * @param payment Payment being recorded.
     * @param req Payment data with the token and the amount.
     * @return Empty when the payment succeeded or is being processed; otherwise the reason it failed.
     */
    public static String charge(CredentialsSCH__c gateway, Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        payment.Payment_Gateway__c = 'Stripe';
        String secretKey = gateway.Encrypted_Key__c;
        if (String.isBlank(secretKey)) {
            return 'Stripe secret key is not configured for this gateway.';
        }
        HttpRequest intentRequest = new HttpRequest();
        intentRequest.setEndpoint(PAYMENT_INTENTS_URL);
        intentRequest.setMethod('POST');
        intentRequest.setHeader('Authorization', 'Bearer ' + secretKey);
        intentRequest.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        intentRequest.setBody(String.join(getIntentParameters(req), '&'));
        HttpResponse response = new Http().send(intentRequest);
        Map<String, Object> intent = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
        if (response.getStatusCode() >= 400) {
            Map<String, Object> error = (Map<String, Object>) intent.get('error');
            return 'Stripe Error: ' + (error != null ? (String) error.get('message') : 'payment failed');
        }
        return applyStatus(payment, intent);
    }

    private static List<String> getIntentParameters(RegistrationPaymentController.PaymentRequest req) {
        Integer amountInCents = (req.amount * 100).setScale(0).intValue();
        List<String> parameters = new List<String>{
            'amount=' + amountInCents,
            'currency=' + EncodingUtil.urlEncode(req.curr != null ? req.curr.toLowerCase() : '', 'UTF-8'),
            'confirm=true',
            'automatic_payment_methods[enabled]=true',
            'automatic_payment_methods[allow_redirects]=never'
        };
        String token = EncodingUtil.urlEncode(req.paymentToken, 'UTF-8');
        if (req.paymentToken.startsWith('pm_')) {
            parameters.add('payment_method=' + token);
        } else {
            parameters.add('payment_method_data[type]=card');
            parameters.add('payment_method_data[card][token]=' + token);
        }
        return parameters;
    }

    private static String applyStatus(Payment_SCH__c payment, Map<String, Object> intent) {
        String status = (String) intent.get('status');
        payment.Transaction_ID__c = (String) intent.get('id');
        payment.Transaction_Status__c = status;
        if (status == 'succeeded') {
            payment.Status__c = 'Paid';
            return '';
        }
        if (status == 'requires_action' || status == 'processing') {
            payment.Status__c = 'In Review';
            return '';
        }
        return 'Stripe payment failed with status: ' + status;
    }
}

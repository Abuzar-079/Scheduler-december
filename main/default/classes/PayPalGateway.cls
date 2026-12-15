/**
 * @description Captures PayPal orders. PayPal's card fields create an order through PayPalOrderService and hand back its Id
 *              once the buyer approves it; capture then takes the money. The PayPal secret is kept in an external
 *              credential of this package, and Salesforce signs in to PayPal with it.
 */
public with sharing class PayPalGateway {

    /**
     * @description Captures an approved order and fills in the gateway, transaction and status of the payment.
     * @param gateway Gateway setting with the named credential that signs in to PayPal.
     * @param payment Payment being recorded.
     * @param req Payment data with the Id of the approved order in paymentToken.
     * @return Empty when the order was captured; otherwise the reason it failed.
     */
    public static String capture(CredentialsSCH__c gateway, Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        payment.Payment_Gateway__c = 'Paypal';
        if (String.isBlank(gateway.Named_Credential__c)) {
            return 'PayPal client ID and secret are not configured for this gateway.';
        }
        HttpRequest captureRequest = GatewayCallout.newPost(
            gateway, '/v2/checkout/orders/' + EncodingUtil.urlEncode(req.paymentToken, 'UTF-8') + '/capture', 'application/json'
        );
        captureRequest.setBody('{}');
        HttpResponse captureResponse = new Http().send(captureRequest);
        if (captureResponse.getStatusCode() == 401) {
            return 'Failed to authenticate with PayPal: ' + captureResponse.getStatus();
        }
        if (captureResponse.getStatusCode() != 201 && captureResponse.getStatusCode() != 200) {
            return 'PayPal Error: ' + captureResponse.getStatus();
        }
        Map<String, Object> order = (Map<String, Object>) JSON.deserializeUntyped(captureResponse.getBody());
        payment.Transaction_ID__c = findCaptureId(order);
        if ((String) order.get('status') == 'COMPLETED') {
            payment.Transaction_Status__c = 'Approved';
            payment.Status__c = 'Paid';
            return '';
        }
        payment.Transaction_Status__c = 'Declined';
        return 'PayPal payment was declined.';
    }

    private static String findCaptureId(Map<String, Object> order) {
        List<Object> units = (List<Object>) order.get('purchase_units');
        Map<String, Object> payments = units == null || units.isEmpty() ? null : (Map<String, Object>) ((Map<String, Object>) units[0]).get('payments');
        List<Object> captures = payments == null ? null : (List<Object>) payments.get('captures');
        return captures == null || captures.isEmpty() ? null : (String) ((Map<String, Object>) captures[0]).get('id');
    }
}

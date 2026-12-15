/**
 * @description Captures PayPal orders and signs in to PayPal. PayPal's card fields create an order through
 *              PayPalOrderService and hand back its Id once the buyer approves it; capture then takes the money. The
 *              PayPal client ID and secret are kept in the protected custom setting CredentialsSCH__c.
 */
public with sharing class PayPalGateway {

    /**
     * @description Captures an approved order and fills in the gateway, transaction and status of the payment.
     * @param gateway Gateway setting with the client ID, secret and address of PayPal.
     * @param payment Payment being recorded.
     * @param req Payment data with the Id of the approved order in paymentToken.
     * @return Empty when the order was captured; otherwise the reason it failed.
     */
    public static String capture(CredentialsSCH__c gateway, Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        payment.Payment_Gateway__c = 'Paypal';
        HttpResponse tokenResponse = requestToken(gateway.URL__c, gateway);
        if (tokenResponse.getStatusCode() != 200) {
            return 'Failed to authenticate with PayPal: ' + tokenResponse.getStatus();
        }
        HttpRequest captureRequest = newRequest(
            gateway.URL__c + '/v2/checkout/orders/' + EncodingUtil.urlEncode(req.paymentToken, 'UTF-8') + '/capture',
            tokenResponse
        );
        captureRequest.setBody('{}');
        HttpResponse captureResponse = new Http().send(captureRequest);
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

    /**
     * @description Requests an access token with the client ID and secret of a gateway setting.
     * @param baseUrl Address of the PayPal API.
     * @param gateway Gateway setting with the client ID in Username_Login__c and the secret in Password_Transkey__c.
     * @return Answer of PayPal; status 200 holds the access token.
     */
    public static HttpResponse requestToken(String baseUrl, CredentialsSCH__c gateway) {
        HttpRequest tokenRequest = new HttpRequest();
        tokenRequest.setEndpoint(baseUrl + '/v1/oauth2/token');
        tokenRequest.setMethod('POST');
        tokenRequest.setHeader(
            'Authorization',
            'Basic ' + EncodingUtil.base64Encode(Blob.valueOf(gateway.Username_Login__c + ':' + gateway.Password_Transkey__c))
        );
        tokenRequest.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        tokenRequest.setBody('grant_type=client_credentials');
        return new Http().send(tokenRequest);
    }

    /**
     * @description Builds a JSON request to the PayPal API signed with the access token of a token answer.
     * @param endpoint Address of the request.
     * @param tokenResponse Successful answer of requestToken.
     * @return POST request with its authorization and content type set.
     */
    public static HttpRequest newRequest(String endpoint, HttpResponse tokenResponse) {
        String accessToken = (String) ((Map<String, Object>) JSON.deserializeUntyped(tokenResponse.getBody())).get('access_token');
        HttpRequest request = new HttpRequest();
        request.setEndpoint(endpoint);
        request.setMethod('POST');
        request.setHeader('Authorization', 'Bearer ' + accessToken);
        request.setHeader('Content-Type', 'application/json');
        return request;
    }

    private static String findCaptureId(Map<String, Object> order) {
        List<Object> units = (List<Object>) order.get('purchase_units');
        Map<String, Object> payments = units == null || units.isEmpty() ? null : (Map<String, Object>) ((Map<String, Object>) units[0]).get('payments');
        List<Object> captures = payments == null ? null : (List<Object>) payments.get('captures');
        return captures == null || captures.isEmpty() ? null : (String) ((Map<String, Object>) captures[0]).get('id');
    }
}

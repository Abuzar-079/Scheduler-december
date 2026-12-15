/**
 * @description Builds the requests that the payment gateways sign with an Authorization header. The credentials belong to
 *              the subscriber and are kept in the protected custom setting CredentialsSCH__c; the gateway classes pass
 *              in the header value and this class does not store or log it.
 */
public with sharing class GatewayCallout {

    /**
     * @description Builds a POST request to a payment gateway.
     * @param endpoint Address of the request.
     * @param authorization Value of the Authorization header, such as a bearer token.
     * @param contentType Format of the body.
     * @return Request ready for its body.
     */
    public static HttpRequest newPost(String endpoint, String authorization, String contentType) {
        HttpRequest request = new HttpRequest();
        request.setEndpoint(endpoint);
        request.setMethod('POST');
        request.setHeader('Authorization', authorization);
        request.setHeader('Content-Type', contentType);
        return request;
    }
}

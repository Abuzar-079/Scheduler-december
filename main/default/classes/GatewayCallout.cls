/**
 * @description Builds the requests to the payment gateways. They are sent through the named credentials of this package:
 *              Salesforce signs in to the gateway and adds the authorization, so no key passes through Apex when a
 *              payment is taken.
 */
public with sharing class GatewayCallout {

    /**
     * @description Builds a POST request to a payment gateway.
     * @param gateway Gateway setting with its named credential in Named_Credential__c.
     * @param path Address of the request below the address of the gateway.
     * @param contentType Format of the body.
     * @return Request ready for its body.
     */
    public static HttpRequest newPost(CredentialsSCH__c gateway, String path, String contentType) {
        HttpRequest request = new HttpRequest();
        request.setEndpoint('callout:' + GatewayKeyStore.getFullName(gateway.Named_Credential__c) + path);
        request.setMethod('POST');
        request.setHeader('Content-Type', contentType);
        return request;
    }
}

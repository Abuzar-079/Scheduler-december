/**
 * @description Builds the requests to a payment gateway that is called through a named credential, of this package or of
 *              the administrator: Salesforce signs in to the gateway and adds the authorization, so no key passes
 *              through Apex when a payment is taken.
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
        String name = gateway.Named_Credential__c;
        HttpRequest request = new HttpRequest();
        request.setEndpoint('callout:' + (GatewayConnection.isPackaged(name) ? GatewayKeyStore.getFullName(name) : name) + path);
        request.setMethod('POST');
        request.setHeader('Content-Type', contentType);
        return request;
    }
}

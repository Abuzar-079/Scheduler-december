/**
 * @description Creates the PayPal orders that PayPal's card fields ask for. The gateway named in the request is used;
 *              when it is not found, the most recently changed active PayPal setting is used. The currency is the one
 *              given, else the currency of the account, else the currency of the user.
 */
public with sharing class PayPalOrderService {

    /**
     * @description Raised when a PayPal order cannot be created.
     */
    public class PayPalException extends Exception {}

    /**
     * @description Creates an order.
     * @param request Amount, gateway, currency and the account whose currency applies when none is given.
     * @return Id of the PayPal order.
     */
    public static String createOrder(RegistrationPaymentController.PayPalOrderRequest request) {
        CredentialsSCH__c gateway = getOrderGateway(request);
        HttpRequest orderRequest = GatewayCallout.newPost(gateway, '/v2/checkout/orders', 'application/json');
        orderRequest.setHeader('PayPal-Request-Id', 'SF-ORDER-' + String.valueOf(DateTime.now().getTime()));
        orderRequest.setBody(getOrderBody(request.amount, getCurrency(request.currencyCode, request.orgId)));
        HttpResponse orderResponse = new Http().send(orderRequest);
        if (orderResponse.getStatusCode() == 401) {
            throw new PayPalException('Failed to authenticate with PayPal: ' + orderResponse.getBody());
        }
        if (orderResponse.getStatusCode() < 200 || orderResponse.getStatusCode() >= 300) {
            throw new PayPalException('PayPal order creation failed: ' + orderResponse.getBody());
        }
        return (String) ((Map<String, Object>) JSON.deserializeUntyped(orderResponse.getBody())).get('id');
    }

    private static CredentialsSCH__c getOrderGateway(RegistrationPaymentController.PayPalOrderRequest request) {
        if (request == null || request.amount == null || request.amount <= 0) {
            throw new PayPalException('Amount must be greater than zero.');
        }
        CredentialsSCH__c gateway = findCredentials(request.gatewayId);
        if (gateway == null || String.isBlank(gateway.Named_Credential__c)) {
            throw new PayPalException('PayPal credentials not found or incomplete for gateway ID: ' + request.gatewayId);
        }
        return gateway;
    }

    private static CredentialsSCH__c findCredentials(String gatewayId) {
        List<CredentialsSCH__c> found = new List<CredentialsSCH__c>();
        if (String.isNotBlank(gatewayId)) {
            found = [
                SELECT Id, Named_Credential__c
                FROM CredentialsSCH__c
                WHERE Active__c = true AND (Id = :gatewayId OR Name = :gatewayId)
                WITH USER_MODE
                ORDER BY LastModifiedDate DESC
                LIMIT 1
            ];
        }
        if (found.isEmpty()) {
            found = [
                SELECT Id, Named_Credential__c
                FROM CredentialsSCH__c
                WHERE Active__c = true AND Name LIKE '%paypal%'
                WITH USER_MODE
                ORDER BY LastModifiedDate DESC
                LIMIT 1
            ];
        }
        return found.isEmpty() ? null : found[0];
    }

    private static String getCurrency(String currencyCode, String accountId) {
        if (String.isNotBlank(currencyCode)) {
            return currencyCode;
        }
        String accountCurrency = UserInfo.isMultiCurrencyOrganization() && String.isNotBlank(accountId) ? getAccountCurrency(accountId) : null;
        return String.isNotBlank(accountCurrency) ? accountCurrency : UserInfo.getDefaultCurrency();
    }

    // CurrencyIsoCode exists only in orgs with multiple currencies, so it cannot be named in a static query.
    private static String getAccountCurrency(String accountId) {
        List<SObject> accounts = Database.queryWithBinds(
            'SELECT CurrencyIsoCode FROM Account WHERE Id = :accountId LIMIT 1',
            new Map<String, Object>{ 'accountId' => accountId },
            AccessLevel.USER_MODE
        );
        return accounts.isEmpty() ? null : (String) accounts[0].get('CurrencyIsoCode');
    }

    private static String getOrderBody(Decimal amount, String currencyCode) {
        JSONGenerator order = JSON.createGenerator(false);
        order.writeStartObject();
        order.writeStringField('intent', 'CAPTURE');
        order.writeFieldName('purchase_units');
        order.writeStartArray();
        order.writeStartObject();
        order.writeStringField('reference_id', 'SF-PAYMENT-' + String.valueOf(DateTime.now().getTime()));
        order.writeFieldName('amount');
        order.writeStartObject();
        order.writeStringField('currency_code', currencyCode.toUpperCase());
        order.writeStringField('value', String.valueOf(amount.setScale(2)));
        order.writeEndObject();
        order.writeEndObject();
        order.writeEndArray();
        order.writeEndObject();
        return order.getAsString();
    }
}

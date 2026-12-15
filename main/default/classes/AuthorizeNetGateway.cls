/**
 * @description Charges a card through Authorize.Net with one authorize-and-capture transaction. The API login ID and
 *              transaction key are kept in the protected custom setting CredentialsSCH__c.
 */
public with sharing class AuthorizeNetGateway {

    // Transaction status and payment status by Authorize.Net response code: 1 approved, 4 held for review.
    private static final Map<String, List<String>> OUTCOMES = new Map<String, List<String>>{
        '1' => new List<String>{ 'Approved', 'Paid' },
        '4' => new List<String>{ 'Held for Review', 'In Review' }
    };

    /**
     * @description Charges the card and fills in the gateway, transaction and status of the payment.
     * @param gateway Gateway setting with the login ID, transaction key and address of Authorize.Net.
     * @param payment Payment being recorded, with the name of the card holder.
     * @param req Payment data with the card and the billing address.
     * @return Empty when the payment was approved or held for review; otherwise the reason it failed.
     */
    public static String charge(CredentialsSCH__c gateway, Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        try {
            String body = '{"createTransactionRequest":{"merchantAuthentication":' + getMerchantAuthentication(gateway)
                + ',"transactionRequest":' + getTransaction(payment, req) + '}}';
            HttpRequest transactionRequest = new HttpRequest();
            transactionRequest.setEndpoint(gateway.URL__c);
            transactionRequest.setMethod('POST');
            transactionRequest.setHeader('Content-Type', 'application/json');
            transactionRequest.setBody(body);
            HttpResponse response = new Http().send(transactionRequest);
            payment.Payment_Gateway__c = 'Authorize.Net';
            return applyResult(payment, response.getBody());
        } catch (Exception ex) {
            return ex.getMessage();
        }
    }

    private static String getMerchantAuthentication(CredentialsSCH__c gateway) {
        JSONGenerator merchant = JSON.createGenerator(false);
        merchant.writeStartObject();
        merchant.writeStringField('name', gateway.Username_Login__c);
        merchant.writeStringField('transactionKey', gateway.Password_Transkey__c);
        merchant.writeEndObject();
        return merchant.getAsString();
    }

    private static String getTransaction(Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        JSONGenerator txn = JSON.createGenerator(false);
        txn.writeStartObject();
        txn.writeStringField('transactionType', 'authCaptureTransaction');
        txn.writeStringField('amount', String.valueOf(req.amount));
        txn.writeFieldName('payment');
        txn.writeStartObject();
        txn.writeFieldName('creditCard');
        txn.writeStartObject();
        txn.writeStringField('cardNumber', req.cardNumber);
        txn.writeStringField('expirationDate', req.expiryYear + '-' + req.expiryMonth);
        writeIfNotBlank(txn, 'cardCode', req.cvv);
        txn.writeEndObject();
        txn.writeEndObject();
        txn.writeFieldName('billTo');
        txn.writeStartObject();
        txn.writeStringField('firstName', payment.First_Name__c);
        txn.writeStringField('lastName', payment.Last_Name__c);
        writeIfNotBlank(txn, 'address', req.addressLine1);
        writeIfNotBlank(txn, 'city', req.city);
        writeIfNotBlank(txn, 'state', req.state);
        writeIfNotBlank(txn, 'zip', req.zip);
        writeIfNotBlank(txn, 'country', req.country);
        txn.writeEndObject();
        txn.writeEndObject();
        return txn.getAsString();
    }

    private static void writeIfNotBlank(JSONGenerator generator, String name, String value) {
        if (String.isNotBlank(value)) {
            generator.writeStringField(name, value);
        }
    }

    // Authorize.Net may start its answer with a byte order mark, which the JSON parser does not accept.
    private static String applyResult(Payment_SCH__c payment, String body) {
        String text = body != null && body.startsWith('﻿') ? body.substring(1) : body;
        Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(text);
        Map<String, Object> messages = (Map<String, Object>) result.get('messages');
        Map<String, Object> transactionResponse = (Map<String, Object>) result.get('transactionResponse');
        Boolean accepted = messages != null && (String) messages.get('resultCode') == 'Ok' && transactionResponse != null;
        if (accepted) {
            payment.Transaction_ID__c = (String) transactionResponse.get('transId');
        }
        List<String> outcome = accepted ? OUTCOMES.get(String.valueOf(transactionResponse.get('responseCode'))) : null;
        if (outcome == null) {
            payment.Transaction_Status__c = 'Declined';
            return 'Authorize.Net transaction was declined.';
        }
        payment.Transaction_Status__c = outcome[0];
        payment.Status__c = outcome[1];
        return '';
    }
}

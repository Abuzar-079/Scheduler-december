/**
 * @description Server side of the registration payment screen. Cards are charged by CardPaymentService, which also works
 *              out the amount. Gateway settings are read from the protected custom setting CredentialsSCH__c; no secret
 *              is sent to the browser.
 */
public with sharing class RegistrationPaymentController {

    private static final List<String> CARD_TYPES = new List<String>{ 'Visa', 'MasterCard', 'American Express', 'Discover' };

    /**
     * @description Options of the card form.
     */
    public class CardDetails {
        /**
         * @description Card type options.
         */
        @AuraEnabled public List<SelectOptions> cardTypes = new List<SelectOptions>();
        /**
         * @description Expiry month options.
         */
        @AuraEnabled public List<SelectOptions> expiryMonth = new List<SelectOptions>();
        /**
         * @description Expiry year options.
         */
        @AuraEnabled public List<SelectOptions> expiryYear = new List<SelectOptions>();
        /**
         * @description Available payment gateways.
         */
        @AuraEnabled public List<SelectOptions> paymentGateways = new List<SelectOptions>();
    }

    /**
     * @description One picklist option.
     */
    public class SelectOptions {
        /**
         * @description Option value.
         */
        @AuraEnabled public String value { get; set; }
        /**
         * @description Option label.
         */
        @AuraEnabled public String label { get; set; }

        /**
         * @description Creates an option.
         * @param value Option value.
         * @param label Option label.
         */
        public SelectOptions(String value, String label) {
            this.value = value;
            this.label = label;
        }
    }

    /**
     * @description Registration details shown on the payment screen.
     */
    public class RegistrationPaymentWrapper {
        /**
         * @description Registration with its event and contact.
         */
        @AuraEnabled public Registration_SCH__c registration;
        /**
         * @description ISO code of the currency of the registration.
         */
        @AuraEnabled public String currencyIsCode;
        /**
         * @description Amount still to be paid for the registration.
         */
        @AuraEnabled public Decimal amountDue;
    }

    /**
     * @description Payment data sent by the payment screen.
     */
    public class PaymentRequest {
        /**
         * @description Id of the registration.
         */
        @AuraEnabled public String registrationId { get; set; }
        /**
         * @description Id of the selected gateway.
         */
        @AuraEnabled public String selectedGateway { get; set; }
        /**
         * @description Name on the card.
         */
        @AuraEnabled public String cardHolderName { get; set; }
        /**
         * @description Card number.
         */
        @AuraEnabled public String cardNumber { get; set; }
        /**
         * @description Type of card.
         */
        @AuraEnabled public String cardType { get; set; }
        /**
         * @description Expiry month.
         */
        @AuraEnabled public String expiryMonth { get; set; }
        /**
         * @description Expiry year.
         */
        @AuraEnabled public String expiryYear { get; set; }
        /**
         * @description Security code.
         */
        @AuraEnabled public String cvv { get; set; }
        /**
         * @description Amount shown to the user. The card is only charged when it is the amount due.
         */
        @AuraEnabled public Decimal amount { get; set; }
        /**
         * @description ISO currency code; replaced with the currency of the registration.
         */
        @AuraEnabled public String curr { get; set; }
        /**
         * @description Email address.
         */
        @AuraEnabled public String email { get; set; }
        /**
         * @description Street of the billing address.
         */
        @AuraEnabled public String addressLine1 { get; set; }
        /**
         * @description City.
         */
        @AuraEnabled public String city { get; set; }
        /**
         * @description State or province.
         */
        @AuraEnabled public String state { get; set; }
        /**
         * @description Postal code.
         */
        @AuraEnabled public String zip { get; set; }
        /**
         * @description Country.
         */
        @AuraEnabled public String country { get; set; }
    }

    /**
     * @description Returns the options of the card form.
     * @return Card types, expiry months and years, and the active supported gateways.
     */
    @AuraEnabled
    public static CardDetails fetchInitialCardDetails() {
        CardDetails details = new CardDetails();
        for (String cardType : CARD_TYPES) {
            details.cardTypes.add(new SelectOptions(cardType, cardType));
        }
        for (Integer month = 1; month <= 12; month++) {
            String monthText = String.valueOf(month).leftPad(2, '0');
            details.expiryMonth.add(new SelectOptions(monthText, monthText));
        }
        Integer currentYear = System.today().year();
        for (Integer offset = 0; offset < 10; offset++) {
            String yearText = String.valueOf(currentYear + offset);
            details.expiryYear.add(new SelectOptions(yearText, yearText));
        }
        details.paymentGateways = getPaymentGateways();
        return details;
    }

    /**
     * @description Loads the registration to be paid.
     * @param registrationId Id of the registration.
     * @return Registration details.
     */
    @AuraEnabled
    public static RegistrationPaymentWrapper getRegistrationForPayment(Id registrationId) {
        // CurrencyIsoCode exists only in orgs with multiple currencies, so it cannot be named in a static query.
        Boolean isMultiCurrency = UserInfo.isMultiCurrencyOrganization();
        String query = 'SELECT Id, Name, Customer_Name__c, Customer_Lastname__c, ' + (isMultiCurrency ? 'CurrencyIsoCode, ' : '')
            + 'Customer_Email__c, Customer_Contact__c, Event__c, Event__r.Name, Event__r.Entry_Fee__c, Contact__c, Contact__r.AccountId, '
            + '(SELECT Id FROM Registrations_SCH__r WHERE Status__c != \'Cancelled\') FROM Registration_SCH__c WHERE Id = :registrationId LIMIT 1';
        Registration_SCH__c registration = Database.queryWithBinds(
            query,
            new Map<String, Object>{ 'registrationId' => registrationId },
            AccessLevel.USER_MODE
        );
        RegistrationPaymentWrapper result = new RegistrationPaymentWrapper();
        result.registration = registration;
        result.currencyIsCode = isMultiCurrency ? (String) registration.get('CurrencyIsoCode') : UserInfo.getDefaultCurrency();
        result.amountDue = CardPaymentService.getAmountDue(registration);
        return result;
    }

    /**
     * @description Charges a registration through the selected gateway and records the payment.
     * @param reqJSON JSON of the payment request.
     * @return Result of the payment, or the reason it failed.
     */
    @AuraEnabled
    public static String createCardPayment(String reqJSON) {
        PaymentRequest req = String.isBlank(reqJSON) ? null : (PaymentRequest) JSON.deserialize(reqJSON, PaymentRequest.class);
        return CardPaymentService.pay(req);
    }

    private static List<SelectOptions> getPaymentGateways() {
        List<SelectOptions> gateways = new List<SelectOptions>();
        for (CredentialsSCH__c gateway : [
            SELECT Id, Name
            FROM CredentialsSCH__c
            WHERE Active__c = true AND Type__c = 'Payment'
            WITH USER_MODE
            ORDER BY Priority__c ASC NULLS LAST, CreatedDate ASC
            LIMIT 100
        ]) {
            if (GatewayConnection.getKind(gateway.Name) != null) {
                gateways.add(new SelectOptions(gateway.Id, gateway.Name));
            }
        }
        return gateways;
    }
}

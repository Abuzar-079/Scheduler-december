/**
 * @description Server side of the registration payment screen and of the card fields of the payment gateways. Cards are
 *              charged by CardPaymentService and PayPal orders are created by PayPalOrderService. Gateway settings are read
 *              from the protected custom setting CredentialsSCH__c; their secrets never leave the server.
 */
public with sharing class RegistrationPaymentController {

    private static final Set<String> ALLOWED_GATEWAYS = new Set<String>{ 'authorize', 'chase', 'paypal', 'stripe' };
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
         * @description Card number, for Authorize.Net and Chase only.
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
         * @description Security code, for Authorize.Net and Chase only.
         */
        @AuraEnabled public String cvv { get; set; }
        /**
         * @description Token returned by the gateway's card form, for Stripe and PayPal.
         */
        @AuraEnabled public String paymentToken { get; set; }
        /**
         * @description Amount to charge.
         */
        @AuraEnabled public Decimal amount { get; set; }
        /**
         * @description ISO currency code.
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
     * @description Gateway settings that are safe to send to the browser.
     */
    public class GatewayConfigWrapper {
        /**
         * @description Id of the gateway setting.
         */
        @AuraEnabled public String gatewayId;
        /**
         * @description Name of the gateway setting.
         */
        @AuraEnabled public String gatewayName;
        /**
         * @description Type of gateway; the name of the setting.
         */
        @AuraEnabled public String gatewayType;
        /**
         * @description Publishable key of the gateway's card form.
         */
        @AuraEnabled public String publishableKey;
        /**
         * @description Public login or client ID of the gateway.
         */
        @AuraEnabled public String apiLoginId;
        /**
         * @description Environment of the gateway; not set by this version.
         */
        @AuraEnabled public String environment;
    }

    /**
     * @description Data of a PayPal order.
     */
    public class PayPalOrderRequest {
        /**
         * @description Amount to charge.
         */
        @AuraEnabled public Decimal amount { get; set; }
        /**
         * @description Id or name of the PayPal gateway setting.
         */
        @AuraEnabled public String gatewayId { get; set; }
        /**
         * @description ISO currency code; when blank, the currency of the account or of the user applies.
         */
        @AuraEnabled public String currencyCode { get; set; }
        /**
         * @description Id of the account whose currency applies when no currency is given.
         */
        @AuraEnabled public String orgId { get; set; }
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
            + '(SELECT Id FROM Registrations_SCH__r) FROM Registration_SCH__c WHERE Id = :registrationId LIMIT 1';
        Registration_SCH__c registration = Database.queryWithBinds(
            query,
            new Map<String, Object>{ 'registrationId' => registrationId },
            AccessLevel.USER_MODE
        );
        RegistrationPaymentWrapper result = new RegistrationPaymentWrapper();
        result.registration = registration;
        result.currencyIsCode = isMultiCurrency ? (String) registration.get('CurrencyIsoCode') : UserInfo.getDefaultCurrency();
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

    /**
     * @description Returns the browser settings of a payment gateway, found by Id or else by name.
     * @param gatewayId Id of the payment gateway setting.
     * @param gatewayName Name of the payment gateway setting.
     * @return Gateway settings without secrets; only the given values when no setting matches.
     */
    @AuraEnabled
    public static GatewayConfigWrapper getGatewayConfiguration(String gatewayId, String gatewayName) {
        GatewayConfigWrapper config = new GatewayConfigWrapper();
        config.gatewayId = gatewayId;
        config.gatewayName = gatewayName;
        config.gatewayType = gatewayName;
        String idOrName = String.isNotBlank(gatewayId) ? gatewayId : gatewayName;
        CredentialsSCH__c gateway = String.isBlank(idOrName) ? null : findGatewaySetting(idOrName);
        if (gateway != null) {
            String loginId = gateway.Username_Login__c == null ? '' : gateway.Username_Login__c;
            config.gatewayId = gateway.Id;
            config.gatewayName = gateway.Name;
            config.gatewayType = gateway.Name;
            config.publishableKey = String.isNotBlank(gateway.Parent_Key__c) ? gateway.Parent_Key__c : loginId;
            config.apiLoginId = loginId;
        }
        return config;
    }

    /**
     * @description Creates a PayPal order for the PayPal card fields.
     * @param request Amount, gateway, currency and the account whose currency applies when none is given.
     * @return Id of the PayPal order.
     */
    @AuraEnabled
    public static String createPayPalOrder(PayPalOrderRequest request) {
        try {
            return PayPalOrderService.createOrder(request);
        } catch (Exception e) {
            throw toAuraError(e.getMessage());
        }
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
            if (isSupportedGateway(gateway.Name)) {
                gateways.add(new SelectOptions(gateway.Id, gateway.Name));
            }
        }
        return gateways;
    }

    private static Boolean isSupportedGateway(String name) {
        String lowerName = name.toLowerCase();
        for (String gateway : ALLOWED_GATEWAYS) {
            if (lowerName.contains(gateway)) {
                return true;
            }
        }
        return false;
    }

    // A value of 15 to 18 characters is tried as an Id first; any value is then matched on the name of an active setting.
    private static CredentialsSCH__c findGatewaySetting(String idOrName) {
        List<CredentialsSCH__c> found = new List<CredentialsSCH__c>();
        if (idOrName.length() >= 15 && idOrName.length() <= 18) {
            found = [
                SELECT Id, Name, Username_Login__c, Parent_Key__c
                FROM CredentialsSCH__c
                WHERE Id = :idOrName
                WITH USER_MODE
                LIMIT 1
            ];
        }
        if (found.isEmpty()) {
            String namePattern = '%' + idOrName + '%';
            found = [
                SELECT Id, Name, Username_Login__c, Parent_Key__c
                FROM CredentialsSCH__c
                WHERE Active__c = true AND (Name = :idOrName OR Name LIKE :namePattern)
                WITH USER_MODE
                ORDER BY LastModifiedDate DESC
                LIMIT 1
            ];
        }
        return found.isEmpty() ? null : found[0];
    }

    private static AuraHandledException toAuraError(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }
}

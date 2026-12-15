/**
 * @description Charges a registration by card through the gateway chosen on the payment screen and records the
 *              payment. Stripe and PayPal cards are entered in the gateway's own form, which hands back a token;
 *              Authorize.Net and Chase receive the card details. Nothing is recorded when the gateway declines or
 *              fails, and no gateway is contacted when the user cannot record the payment.
 */
public with sharing class CardPaymentService {

    /**
     * @description Result of a payment that was recorded.
     */
    public static final String PAYMENT_CREATED = 'Payment Created Successfully';

    private static final List<String> GATEWAY_KINDS = new List<String>{ 'paypal', 'authorize', 'stripe', 'chase' };

    private static final List<Schema.SObjectField> PAYMENT_FIELDS = new List<Schema.SObjectField>{
        Payment_SCH__c.Registration__c, Payment_SCH__c.First_Name__c, Payment_SCH__c.Last_Name__c,
        Payment_SCH__c.Email_Address__c, Payment_SCH__c.Address_Line1__c, Payment_SCH__c.City__c,
        Payment_SCH__c.State__c, Payment_SCH__c.Zipcode__c, Payment_SCH__c.Country__c, Payment_SCH__c.Amount__c,
        Payment_SCH__c.Type__c, Payment_SCH__c.Payment_Gateway__c, Payment_SCH__c.Transaction_ID__c,
        Payment_SCH__c.Transaction_Status__c, Payment_SCH__c.Status__c, Payment_SCH__c.Payment_Date__c
    };

    /**
     * @description Charges the card and records the payment.
     * @param req Payment data from the screen.
     * @return PAYMENT_CREATED, PAYMENT_CREATED with a note that the payment is under review, or the reason it failed.
     */
    public static String pay(RegistrationPaymentController.PaymentRequest req) {
        // Checked before the gateway is called, so that nobody is charged for a payment that cannot be recorded.
        if (!canRecordPayments()) {
            return 'You do not have permission to record payments. The card was not charged.';
        }
        if (req == null) {
            return 'Payment details are missing.';
        }
        try {
            Registration_SCH__c registration = RegistrationPaymentController.getRegistrationForPayment(req.registrationId).registration;
            CredentialsSCH__c gateway = findGateway(req.selectedGateway);
            if (gateway == null) {
                return 'Payment credential setup is not completed.';
            }
            Payment_SCH__c payment = newPayment(registration, req);
            String failure = sendToGateway(gateway, payment, req);
            if (String.isNotBlank(failure)) {
                return failure;
            }
            payment.Payment_Date__c = System.today();
            insert as user payment;
            return payment.Status__c == 'In Review' ? PAYMENT_CREATED + ' and is currently under review.' : PAYMENT_CREATED;
        } catch (Exception ex) {
            return ex instanceof DmlException ? ((DmlException) ex).getDmlMessage(0) : ex.getMessage();
        }
    }

    private static Boolean canRecordPayments() {
        Boolean allowed = Schema.SObjectType.Payment_SCH__c.isCreateable();
        for (Schema.SObjectField field : PAYMENT_FIELDS) {
            allowed = allowed && field.getDescribe().isCreateable();
        }
        return allowed;
    }

    private static CredentialsSCH__c findGateway(String gatewayId) {
        List<CredentialsSCH__c> gateways = [
            SELECT Id, Name, Active__c, Username_Login__c, Password_Transkey__c, Encrypted_Key__c, URL__c
            FROM CredentialsSCH__c
            WHERE Active__c = true AND Id = :gatewayId
            WITH USER_MODE
            LIMIT 1
        ];
        return gateways.isEmpty() ? null : gateways[0];
    }

    private static Payment_SCH__c newPayment(Registration_SCH__c registration, RegistrationPaymentController.PaymentRequest req) {
        String holder = req.cardHolderName;
        Integer space = holder != null ? holder.trim().indexOf(' ') : -1;
        return new Payment_SCH__c(
            Registration__c = registration.Id,
            Name = registration.Name,
            First_Name__c = space > -1 ? holder.trim().substring(0, space) : holder,
            Last_Name__c = space > -1 ? holder.trim().substring(space + 1) : '',
            Email_Address__c = req.email,
            Address_Line1__c = req.addressLine1,
            City__c = req.city,
            State__c = req.state,
            Zipcode__c = req.zip,
            Country__c = req.country,
            Amount__c = req.amount,
            Type__c = 'Debit'
        );
    }

    // Stripe and PayPal cards are captured in the gateway's own form (PCI SAQ A), so a token is required for them.
    private static String sendToGateway(CredentialsSCH__c gateway, Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        String gatewayName = gateway.Name.toLowerCase();
        if (!gatewayName.contains('chase') && !gatewayName.contains('authorize') && String.isBlank(req.paymentToken)) {
            return 'Card details were not captured. Please re-enter your card information and try again.';
        }
        switch on getGatewayKind(gatewayName) {
            when 'paypal' {
                return PayPalGateway.capture(gateway, payment, req);
            }
            when 'authorize' {
                return AuthorizeNetGateway.charge(gateway, payment, req);
            }
            when 'stripe' {
                return StripeGateway.charge(gateway, payment, req);
            }
            when 'chase' {
                return ChaseGateway.charge(gateway, payment, req);
            }
            when else {
                return 'Please select a supported payment gateway.';
            }
        }
    }

    // The first gateway kind contained in the name wins, in the order of GATEWAY_KINDS.
    private static String getGatewayKind(String gatewayName) {
        for (String kind : GATEWAY_KINDS) {
            if (gatewayName.contains(kind)) {
                return kind;
            }
        }
        return null;
    }
}

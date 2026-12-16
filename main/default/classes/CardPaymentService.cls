/**
 * @description Charges a registration by card through the gateway chosen on the payment screen and records the payment.
 *              The amount and currency come from the registration and never from the browser. Nothing is recorded when
 *              the gateway declines or fails, and no gateway is contacted when the user cannot record the payment.
 */
public with sharing class CardPaymentService {

    /**
     * @description Result of a payment that was recorded.
     */
    public static final String PAYMENT_CREATED = 'Payment Created Successfully';

    private static final Set<String> TAKEN_STATUSES = new Set<String>{ 'Paid', 'In Review' };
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
            RegistrationPaymentController.RegistrationPaymentWrapper opened = RegistrationPaymentController.getRegistrationForPayment(req.registrationId);
            String refusal = checkAmount(req.amount, opened.amountDue);
            if (String.isNotBlank(refusal)) {
                return refusal;
            }
            req.amount = opened.amountDue;
            req.curr = opened.currencyIsCode;
            CredentialsSCH__c gateway = findGateway(req.selectedGateway);
            if (gateway == null) {
                return 'Payment credential setup is not completed.';
            }
            Payment_SCH__c payment = newPayment(opened.registration, req);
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

    /**
     * @description Returns what is still to be paid for a registration: the entry fee of the event for every attendee who
     *              has not cancelled, less the payments already taken, plus the credits given back.
     * @param registration Registration with its event and the registrations of its guests.
     * @return Amount due; zero when the registration is free or paid.
     */
    public static Decimal getAmountDue(Registration_SCH__c registration) {
        Decimal fee = registration.Event__r?.Entry_Fee__c;
        Decimal due = fee == null ? 0 : fee * (1 + registration.Registrations_SCH__r.size());
        AggregateResult taken = [
            SELECT SUM(Amount__c) total
            FROM Payment_SCH__c
            WHERE Registration__c = :registration.Id AND Status__c IN :TAKEN_STATUSES AND Type__c != 'Credit'
            WITH USER_MODE
        ];
        AggregateResult credited = [
            SELECT SUM(Amount__c) total
            FROM Payment_SCH__c
            WHERE Registration__c = :registration.Id AND Status__c IN :TAKEN_STATUSES AND Type__c = 'Credit'
            WITH USER_MODE
        ];
        due = due - ((Decimal) taken.get('total') ?? 0) + ((Decimal) credited.get('total') ?? 0);
        return due > 0 ? due.setScale(2) : 0;
    }

    // The screen sends the amount it showed, so that nobody is charged an amount they have not seen.
    private static String checkAmount(Decimal shown, Decimal due) {
        if (due <= 0) {
            return 'There is nothing left to pay for this registration. The card was not charged.';
        }
        return shown == due ? '' : 'The amount due is ' + due + '. The card was not charged. Reload the page to see the new amount.';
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
            SELECT Id, Name, Active__c, Username_Login__c, Password_Transkey__c, Encrypted_Key__c, URL__c, Named_Credential__c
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

    private static String sendToGateway(CredentialsSCH__c gateway, Payment_SCH__c payment, RegistrationPaymentController.PaymentRequest req) {
        switch on GatewayConnection.getKind(gateway.Name) {
            when 'authorize' {
                return AuthorizeNetGateway.charge(gateway, payment, req);
            }
            when 'chase' {
                return ChaseGateway.charge(gateway, payment, req);
            }
            when else {
                return 'Please select a supported payment gateway.';
            }
        }
    }
}

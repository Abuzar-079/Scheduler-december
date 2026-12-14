// Code-style metrics are accepted for this class: its @AuraEnabled methods and their data shapes are the contract with the Lightning components. No security rule is suppressed.
/**
 * @description Server side of the registration payment screen.
 */
@SuppressWarnings('PMD.AvoidBooleanMethodParameters,PMD.AvoidDeeplyNestedIfStmts,PMD.CognitiveComplexity,PMD.CyclomaticComplexity,PMD.ExcessiveParameterList,PMD.NcssCount,PMD.PropertyNamingConventions')
public with sharing class RegistrationPaymentController {

    private static final Set<String> ALLOWED_GATEWAYS = new Set<String>{
        'authorize', 'chase', 'paypal', 'stripe'
            };
    private static final List<Schema.SObjectField> PAYMENT_FIELDS = new List<Schema.SObjectField>{
        Payment_SCH__c.Registration__c, Payment_SCH__c.First_Name__c, Payment_SCH__c.Last_Name__c,
        Payment_SCH__c.Email_Address__c, Payment_SCH__c.Address_Line1__c, Payment_SCH__c.City__c,
        Payment_SCH__c.State__c, Payment_SCH__c.Zipcode__c, Payment_SCH__c.Country__c, Payment_SCH__c.Amount__c,
        Payment_SCH__c.Type__c, Payment_SCH__c.Payment_Gateway__c, Payment_SCH__c.Transaction_ID__c,
        Payment_SCH__c.Transaction_Status__c, Payment_SCH__c.Status__c, Payment_SCH__c.Payment_Date__c
    };

                // =====================================================================
                // Initial form data: gateways + card type/expiry picklists
                // =====================================================================
                /**
                 * @description Options of the card form.
                 */
                public class CardDetails {
                    /**
                     * @description Card type options.
                     */
                    @AuraEnabled public List<SelectOptions> CardTypes { get; set; }
                    /**
                     * @description Expiry month options.
                     */
                    @AuraEnabled public List<SelectOptions> ExpiryMonth { get; set; }
                    /**
                     * @description Expiry year options.
                     */
                    @AuraEnabled public List<SelectOptions> ExpiryYear { get; set; }
                    /**
                     * @description Available payment gateways.
                     */
                    @AuraEnabled public List<SelectOptions> paymentGateways { get; set; }

                    /**
                     * @description Sets the default values.
                     */
                    public CardDetails() {
                        CardTypes = new List<SelectOptions>();
                        ExpiryMonth = new List<SelectOptions>();
                        ExpiryYear = new List<SelectOptions>();
                        paymentGateways = new List<SelectOptions>();
                    }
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
     * @description Returns the options of the card form.
     * @return Card types, expiry months and years, and gateways.
     */
    @AuraEnabled
    public static CardDetails fetchInitialCardDetails() {
        CardDetails comW = new CardDetails();

        // Card type picklist stays a static list here — swap for a
        // describe call against your card-type field if you have one.
        for (String ct : new List<String>{ 'Visa', 'MasterCard', 'American Express', 'Discover' }) {
            comW.CardTypes.add(new SelectOptions(ct, ct));
        }

        for (Integer m = 1; m <= 12; m++) {
            String mm = (m < 10 ? '0' + m : '' + m);
            comW.ExpiryMonth.add(new SelectOptions(mm, mm));
        }

        Integer curYear = System.today().year();
        for (Integer i = 0; i < 10; i++) {
            String y = String.valueOf(curYear + i);
            comW.ExpiryYear.add(new SelectOptions(y, y));
        }

        for (CredentialsSCH__c cr : [
            SELECT Id, Name
            FROM CredentialsSCH__c
            WHERE Active__c = true AND Type__c = 'Payment'
            WITH USER_MODE
            ORDER BY Priority__c ASC NULLS LAST, CreatedDate ASC
            LIMIT 100
        ]) {
            String lower = cr.Name.toLowerCase();
            Boolean matches = false;
            for (String g : ALLOWED_GATEWAYS) {
                if (lower.contains(g)) { matches = true; break; }
            }
            if (matches) {
                comW.paymentGateways.add(new SelectOptions(cr.Id, cr.Name));
            }
        }
        return comW;
    }
    //added by Raqeeb
    /**
     * @description Registration details shown on the payment screen.
     */
    public class RegistrationPaymentWrapper {
        @AuraEnabled public Registration_SCH__c registration;
        @AuraEnabled public String currencyIsCode;
    }
    // =====================================================================
    // Registration lookup (replaces the Epos Order fetch)
    // =====================================================================
    @AuraEnabled
    //public static getRegistrationForPayment(Id registrationId) {
    /**
     * @description Loads the registration to be paid.
     * @param registrationId Id of the registration.
     * @return Registration details.
     */
    public static RegistrationPaymentWrapper getRegistrationForPayment(Id registrationId) {
        Boolean isMultiCurrency = Schema.getGlobalDescribe().containsKey('CurrencyType');
        String qry = 'SELECT Id, Name, Customer_Name__c, Customer_Lastname__c, ';
        if (isMultiCurrency) { qry += 'CurrencyIsoCode, '; }
        qry +=
            'Customer_Email__c, Customer_Contact__c, ' +
            'Event__c, Event__r.Name, Event__r.Entry_Fee__c, ' +
            'Contact__c, Contact__r.AccountId, ' +
            '(SELECT Id FROM Registrations_SCH__r) ' +
            'FROM Registration_SCH__c ' +
            'WHERE Id = :registrationId ' +
            'LIMIT 1';
        Registration_SCH__c registration = Database.queryWithBinds(
            qry,
            new Map<String, Object>{ 'registrationId' => registrationId },
            AccessLevel.USER_MODE
        );
        RegistrationPaymentWrapper result = new RegistrationPaymentWrapper();
        result.registration = registration;
        if (isMultiCurrency) {
            result.currencyIsCode = (String)registration.get('CurrencyIsoCode');
        } else {
             result.currencyIsCode = UserInfo.getDefaultCurrency();
        }
        return result;
    }

    // =====================================================================
    // Card payment
    // =====================================================================
    /**
     * @description Payment data sent by the payment screen.
     */
    public class PaymentRequest {

        /**
         * @description Id of the registration.
         */
        @AuraEnabled
        public String registrationId { get; set; }

        /**
         * @description Id of the selected gateway.
         */
        @AuraEnabled
        public String selectedGateway { get; set; }

        /**
         * @description Name on the card.
         */
        @AuraEnabled
        public String cardHolderName { get; set; }

        // Chase / manual-entry only
        /**
         * @description Card number. Empty when a gateway token is used.
         */
        @AuraEnabled
        public String cardNumber { get; set; }

        /**
         * @description Type of card.
         */
        @AuraEnabled
        public String cardType { get; set; }

        /**
         * @description Expiry month.
         */
        @AuraEnabled
        public String expiryMonth { get; set; }

        /**
         * @description Expiry year.
         */
        @AuraEnabled
        public String expiryYear { get; set; }

        /**
         * @description Security code. Empty when a gateway token is used.
         */
        @AuraEnabled
        public String cvv { get; set; }

        // Stripe / PayPal / Authorize.Net only — result of
        // c-pci-card-fields.processPayment() on the LWC side
        /**
         * @description Token returned by the gateway form.
         */
        @AuraEnabled
        public String paymentToken { get; set; }

        /**
         * @description Amount to charge.
         */
        @AuraEnabled
        public Decimal amount { get; set; }

        /**
         * @description ISO currency code.
         */
        @AuraEnabled
        public String curr { get; set; }

        /**
         * @description Email address.
         */
        @AuraEnabled
        public String email { get; set; }

        /**
         * @description Street of the billing address.
         */
        @AuraEnabled
        public String addressLine1 { get; set; }

        /**
         * @description City.
         */
        @AuraEnabled
        public String city { get; set; }

        /**
         * @description State or province.
         */
        @AuraEnabled
        public String state { get; set; }

        /**
         * @description Postal code.
         */
        @AuraEnabled
        public String zip { get; set; }

        /**
         * @description Country.
         */
        @AuraEnabled
        public String country { get; set; }
    }

    /**
     * @description Charges a registration through the selected gateway.
     * @param reqJSON JSON of the payment request.
     * @return JSON with the payment result.
     */
    @AuraEnabled
    public static String createCardPayment(String reqJSON) {
        PaymentRequest req = String.isNotBlank(reqJSON) ? (PaymentRequest) JSON.deserialize(reqJSON, PaymentRequest.class) : null;
        String errorMsg = '';
        try {
            // Checked before the gateway is called, so that nobody is charged for a payment that cannot be recorded.
            if (!canRecordPayments()) {
                return 'You do not have permission to record payments. The card was not charged.';
            }
            RegistrationPaymentWrapper registrationResult = getRegistrationForPayment(req.registrationId);
            Registration_SCH__c reg = registrationResult.registration;
            CredentialsSCH__c credentialSetup;
            for (CredentialsSCH__c c : [
                SELECT Id, Name, Active__c, Username_Login__c, Password_Transkey__c,
                Encrypted_Key__c, URL__c
                FROM CredentialsSCH__c
                WHERE Active__c = true AND Id = :req.selectedGateway
                WITH USER_MODE
                LIMIT 1
            ]) {
                credentialSetup = c;
            }

            if (credentialSetup == null) {
                return 'Payment credential setup is not completed.';
            }

            Payment_SCH__c payment = new Payment_SCH__c();
            payment.Registration__c = reg.Id;
            payment.Name = reg.Name;

            Integer splitIdx = req.cardHolderName != null ? req.cardHolderName.trim().indexOf(' ') : -1;
            String firstName = splitIdx > -1 ? req.cardHolderName.trim().substring(0, splitIdx) : req.cardHolderName;
            String lastName = splitIdx > -1 ? req.cardHolderName.trim().substring(splitIdx + 1) : '';
            payment.First_Name__c = firstName;
            payment.Last_Name__c = lastName;
            payment.Email_Address__c = req.email;
            payment.Address_Line1__c = req.addressLine1;
            payment.City__c = req.city;
            payment.State__c = req.state;
            payment.Zipcode__c = req.zip;
            payment.Country__c = req.country;
            payment.Amount__c = req.amount;
            payment.Type__c = 'Debit';

            String gatewayLower = credentialSetup.Name.toLowerCase();

            // Stripe / PayPal / Authorize.Net capture happens client-side (PCI SAQ A);
            // the LWC hands us a token instead of raw card data, so require one here.
            if (!gatewayLower.contains('chase') && !gatewayLower.contains('authorize') && String.isBlank(req.paymentToken)) {
                return 'Card details were not captured. Please re-enter your card information and try again.';
            }

            if (gatewayLower.contains('paypal')) {
                errorMsg = payViaPayPal(credentialSetup, payment, req);
            } else if (gatewayLower.contains('authorize')) {
                errorMsg = payViaAuthorizeNet(credentialSetup, payment, req);
            } else if (gatewayLower.contains('stripe')) {
                errorMsg = payViaStripe(credentialSetup, payment, req);
            } else if (gatewayLower.contains('chase')) {
                errorMsg = payViaChase(credentialSetup, payment, req, firstName, lastName);
            } else {return 'Please select a supported payment gateway.';
            }

            if (String.isNotBlank(errorMsg)) {return errorMsg; // gateway declined / errored — nothing inserted
            }

            payment.Payment_Date__c = System.today();
            insert as user payment;

            return payment.Id != null && payment.Status__c != 'In Review' ? 'Payment Created Successfully' : 'Payment Created Successfully and is currently under review.';

        } catch (Exception ex) {
            return ex.getMessage() + ' at line ' + ex.getLineNumber();
        }
    }

    private static Boolean canRecordPayments() {
        Boolean allowed = Schema.sObjectType.Payment_SCH__c.isCreateable();
        for (Schema.SObjectField field : PAYMENT_FIELDS) {
            allowed = allowed && field.getDescribe().isCreateable();
        }
        return allowed;
    }

    // ---------------------------------------------------------------
    // Gateway-specific handlers
    // ---------------------------------------------------------------

    private static String payViaStripe(CredentialsSCH__c credentialSetup, Payment_SCH__c payment, PaymentRequest req) {
        payment.Payment_Gateway__c = 'Stripe';

        String stripeKey = credentialSetup.Encrypted_Key__c;
        if (String.isBlank(stripeKey)) {
            return 'Stripe secret key is not configured for this gateway.';
        }

        Integer amountInCents = (req.amount * 100).setScale(0).intValue();

        HttpRequest piReq = new HttpRequest();
        piReq.setEndpoint('https://api.stripe.com/v1/payment_intents');
        piReq.setMethod('POST');
        piReq.setHeader('Authorization', 'Bearer ' + stripeKey);
        piReq.setHeader('Content-Type', 'application/x-www-form-urlencoded');

        List<String> piParts = new List<String>{
            'amount=' + amountInCents,
                'currency=' + EncodingUtil.urlEncode((req.curr != null ? req.curr.toLowerCase() : ''), 'UTF-8'),
                'confirm=true',
                'automatic_payment_methods[enabled]=true',
                'automatic_payment_methods[allow_redirects]=never'
                };

                    if (req.paymentToken.startsWith('pm_')) {
                        piParts.add('payment_method=' + EncodingUtil.urlEncode(req.paymentToken, 'UTF-8'));
                    } else {
                        piParts.add('payment_method_data[type]=card');
                        piParts.add('payment_method_data[card][token]=' + EncodingUtil.urlEncode(req.paymentToken, 'UTF-8'));
                    }

        piReq.setBody(String.join(piParts, '&'));
        HttpResponse piRes = new Http().send(piReq);
        Map<String, Object> piMap = (Map<String, Object>) JSON.deserializeUntyped(piRes.getBody());

        if (piRes.getStatusCode() >= 400) {
            Map<String, Object> err = (Map<String, Object>) piMap.get('error');
            return 'Stripe Error: ' + (err != null ? (String) err.get('message') : 'payment failed');
        }

        String piStatus = (String) piMap.get('status');
        payment.Transaction_ID__c = (String) piMap.get('id');
        payment.Transaction_Status__c = piStatus;

        if (piStatus == 'succeeded') {
            payment.Status__c = 'Paid';
            return '';
        } else if (piStatus == 'requires_action' || piStatus == 'processing') {
            payment.Status__c = 'In Review';
            return '';
        }
        return 'Stripe payment failed with status: ' + piStatus;
    }

    private static String payViaPayPal(CredentialsSCH__c credentialSetup, Payment_SCH__c payment, PaymentRequest req) {
        payment.Payment_Gateway__c = 'Paypal';

        String clientId = credentialSetup.Username_Login__c;
        String clientSecret = credentialSetup.Password_Transkey__c;
        String baseUrl = credentialSetup.URL__c;

        Http h = new Http();
        HttpRequest tokenReq = new HttpRequest();
        tokenReq.setEndpoint(baseUrl + '/v1/oauth2/token');
        tokenReq.setMethod('POST');
        tokenReq.setHeader('Authorization', 'Basic ' + EncodingUtil.base64Encode(Blob.valueOf(clientId + ':' + clientSecret)));
        tokenReq.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        tokenReq.setBody('grant_type=client_credentials');
        HttpResponse tokenRes = h.send(tokenReq);
        if (tokenRes.getStatusCode() != 200) {
            return 'Failed to authenticate with PayPal: ' + tokenRes.getStatus();
        }
        Map<String, Object> tokenMap = (Map<String, Object>) JSON.deserializeUntyped(tokenRes.getBody());
        String accessToken = (String) tokenMap.get('access_token');

        HttpRequest capReq = new HttpRequest();
        capReq.setEndpoint(baseUrl + '/v2/checkout/orders/' + req.paymentToken + '/capture');
        capReq.setMethod('POST');
        capReq.setHeader('Authorization', 'Bearer ' + accessToken);
        capReq.setHeader('Content-Type', 'application/json');
        capReq.setBody('{}');
        HttpResponse capRes = h.send(capReq);

        if (capRes.getStatusCode() != 201 && capRes.getStatusCode() != 200) {
            return 'PayPal Error: ' + capRes.getStatus();
        }

        Map<String, Object> resMap = (Map<String, Object>) JSON.deserializeUntyped(capRes.getBody());
        String paypalStatus = (String) resMap.get('status');
        payment.Transaction_Status__c = paypalStatus;

        List<Object> purchaseUnits = (List<Object>) resMap.get('purchase_units');
        if (purchaseUnits != null && !purchaseUnits.isEmpty()) {
            Map<String, Object> firstUnit = (Map<String, Object>) purchaseUnits[0];
            Map<String, Object> paymentsObj = (Map<String, Object>) firstUnit.get('payments');
            if (paymentsObj != null) {
                List<Object> captures = (List<Object>) paymentsObj.get('captures');
                if (captures != null && !captures.isEmpty()) {
                    Map<String, Object> captureDetails = (Map<String, Object>) captures[0];
                    payment.Transaction_ID__c = (String) captureDetails.get('id');
                }
            }
        }

        if (paypalStatus == 'COMPLETED') {
            payment.Transaction_Status__c = 'Approved';
            payment.Status__c = 'Paid';
            return '';
        }
        payment.Transaction_Status__c = 'Declined';
        return 'PayPal payment was declined.';
    }

    private static String payViaAuthorizeNet(CredentialsSCH__c credentialSetup, Payment_SCH__c payment,PaymentRequest req) {
        try{
        JSONGenerator txnGen = JSON.createGenerator(false);
        txnGen.writeStartObject();
        txnGen.writeStringField('transactionType', 'authCaptureTransaction');
        txnGen.writeStringField('amount', String.valueOf(req.amount));
        txnGen.writeFieldName('payment');
        txnGen.writeStartObject();
        txnGen.writeFieldName('creditCard');
        txnGen.writeStartObject();
        txnGen.writeStringField('cardNumber', req.cardNumber);
        txnGen.writeStringField('expirationDate', req.expiryYear + '-' + req.expiryMonth);
        if (String.isNotBlank(req.cvv)) {
            txnGen.writeStringField('cardCode', req.cvv);
        }
        txnGen.writeEndObject();
        txnGen.writeEndObject();
        txnGen.writeFieldName('billTo');
        txnGen.writeStartObject();
        txnGen.writeStringField('firstName', payment.First_Name__c);
        txnGen.writeStringField('lastName', payment.Last_Name__c);
        if (String.isNotBlank(req.addressLine1)) {
            txnGen.writeStringField('address', req.addressLine1);
        }
        if (String.isNotBlank(req.city)) {
            txnGen.writeStringField('city', req.city);
        }
        if (String.isNotBlank(req.state)) {
            txnGen.writeStringField('state', req.state);
        }
        if (String.isNotBlank(req.zip)) {
            txnGen.writeStringField('zip', req.zip);
        }
        if (String.isNotBlank(req.country)) {
            txnGen.writeStringField('country', req.country);
        }
        txnGen.writeEndObject();
        txnGen.writeEndObject();
        String txnRequestJson = txnGen.getAsString();
        JSONGenerator authGen = JSON.createGenerator(false);
        authGen.writeStartObject();
        authGen.writeStringField('name', credentialSetup.Username_Login__c);
        authGen.writeStringField('transactionKey', credentialSetup.Password_Transkey__c);
        authGen.writeEndObject();
        String merchantAuthJson = authGen.getAsString();
        String jsonBody = '{"createTransactionRequest":{"merchantAuthentication":' + merchantAuthJson
            + ',"transactionRequest":' + txnRequestJson + '}}';
        HttpRequest hreq = new HttpRequest();
        hreq.setEndpoint(credentialSetup.URL__c);
        hreq.setMethod('POST');
        hreq.setHeader('Content-Type', 'application/json');
        hreq.setBody(jsonBody);
        HttpResponse hres = new Http().send(hreq);
        payment.Payment_Gateway__c = 'Authorize.Net';
            String resp = hres.getBody();
            if (resp != null && resp.startsWith('\uFEFF')) {
                resp = resp.substring(1);
            }
        Map<String, Object> jsonRes = (Map<String, Object>) JSON.deserializeUntyped(resp);
        Map<String, Object> messages = (Map<String, Object>) jsonRes.get('messages');
        String resultCode = messages != null ? (String) messages.get('resultCode') : '';
        Map<String, Object> txResponse = (Map<String, Object>) jsonRes.get('transactionResponse');
        String responseCode = txResponse != null ? String.valueOf(txResponse.get('responseCode')) : '';
        if (resultCode == 'Ok' && txResponse != null) {

            payment.Transaction_ID__c = (String) txResponse.get('transId');
            if (responseCode == '1') {
                payment.Transaction_Status__c = 'Approved';
                payment.Status__c = 'Paid';
                return '';
            } else if (responseCode == '4') {
                payment.Transaction_Status__c = 'Held for Review';
                payment.Status__c = 'In Review';
                return '';
            }
        }
        payment.Transaction_Status__c = 'Declined';
        return 'Authorize.Net transaction was declined.';
        }catch (Exception ex) {
            return ex.getMessage() + ' at line ' + ex.getLineNumber();
        }
    }

    private static String payViaChase(CredentialsSCH__c credentialSetup, Payment_SCH__c payment,
                                      PaymentRequest req, String firstName, String lastName) {
                                          try {
                                              String clientId = credentialSetup.Username_Login__c;
                                              String clientSecret = credentialSetup.Password_Transkey__c;

                                              Http h = new Http();
                                              HttpRequest tokenReq = new HttpRequest();

                                              tokenReq.setEndpoint('https://id.payments.jpmorgan.com/am/oauth2/alpha/access_token');
                                              tokenReq.setMethod('POST');
                                              tokenReq.setHeader('Content-Type', 'application/x-www-form-urlencoded');

                                              String authBody = 'grant_type=client_credentials&scope=jpm:payments:sandbox'
                                                  + '&client_id=' + EncodingUtil.urlEncode(clientId, 'UTF-8')
                                                  + '&client_secret=' + EncodingUtil.urlEncode(clientSecret, 'UTF-8');
                                              tokenReq.setBody(authBody);

                                              HttpResponse tokenRes = h.send(tokenReq);

                                              if (tokenRes.getStatusCode() != 200) {
                                                  return 'Failed to authenticate with Chase: ' + tokenRes.getStatus();
                                              }

                                              Map<String, Object> tokenMap = (Map<String, Object>) JSON.deserializeUntyped(tokenRes.getBody());
                                              String accessToken = (String) tokenMap.get('access_token');

                                              Integer amountInCents = (req.amount * 100).setScale(0).intValue();
                                              Map<String, Object> cardDetails = new Map<String, Object>{
                                                  'accountNumber' => req.cardNumber,
                                                      'expiry' => new Map<String, Object>{
                                                          'month' => Integer.valueOf(req.expiryMonth),
                                                              'year' => Integer.valueOf(req.expiryYear)
                                                              },
                                                                  'cvv' => req.cvv,
                                                                  'isBillPayment' => true
                                                                  };
                                                                      Map<String, Object> accountHolder = new Map<String, Object>();
                                              if (String.isNotBlank(firstName)) {
                                                  accountHolder.put('firstName', firstName);
                                              }
                                              if (String.isNotBlank(lastName)) {
                                                  accountHolder.put('lastName', lastName);
                                              }
                                              if (String.isNotBlank(req.cardHolderName)) {
                                                  accountHolder.put('fullName', req.cardHolderName.trim());
                                              }
                                              if (String.isNotBlank(req.email)) {
                                                  accountHolder.put('email', req.email);
                                              }

                                              if (String.isNotBlank(req.country)) {
                                                  Map<String, Object> billingAddress = new Map<String, Object>{
                                                      'countryCode' => req.country
                                                          };
                                                              if (String.isNotBlank(req.addressLine1)) {
                                                                  billingAddress.put('line1', req.addressLine1);
                                                              }
                                                  if (String.isNotBlank(req.city)) {
                                                      billingAddress.put('city', req.city);
                                                  }
                                                  if (String.isNotBlank(req.state)) {
                                                      billingAddress.put('state', req.state);
                                                  }
                                                  if (String.isNotBlank(req.zip)) {
                                                      billingAddress.put('postalCode', req.zip);
                                                  }

                                                  accountHolder.put('billingAddress', billingAddress);
                                              }

                                              Map<String, Object> payload = new Map<String, Object>{
                                                  'merchantOrderNumber' => req.registrationId,
                                                      'captureMethod' => 'NOW',
                                                      'amount' => amountInCents,
                                                      'currency' => (String.isNotBlank(req.curr) ? req.curr : ''),
                                                      'initiatorType' => 'CARDHOLDER',
                                                      'accountOnFile' => 'NOT_STORED',
                                                      'isAmountFinal' => true,
                                                      'accountHolder' => accountHolder,
                                                      'merchant' => new Map<String, Object>{
                                                          'merchantCategoryCode' => '4899',
                                                              'merchantSoftware' => new Map<String, Object>{
                                                                  'companyName' => 'Salesforce Org',
                                                                      'productName' => 'Registration Checkout',
                                                                      'version' => '1.0'
                                                                      }
                                                      },
                                                          'paymentMethodType' => new Map<String, Object>{
                                                              'card' => cardDetails
                                                                  }
                                              };

                                                  HttpRequest payReq = new HttpRequest();
                                              payReq.setEndpoint(credentialSetup.URL__c);
                                              payReq.setMethod('POST');
                                              payReq.setHeader('Authorization', 'Bearer ' + accessToken);
                                              payReq.setHeader('Content-Type', 'application/json');
                                              payReq.setHeader('Accept', 'application/json');

                                              payReq.setHeader('merchant-id', credentialSetup.Encrypted_Key__c);
                                              payReq.setHeader('request-id', UUID.randomUUID().toString());

                                              payReq.setBody(JSON.serialize(payload));
                                              HttpResponse payRes = h.send(payReq);

                                              payment.Payment_Gateway__c = 'Chase';

                                              if (payRes.getStatusCode() != 200 && payRes.getStatusCode() != 201) {
                                                  return 'Chase API Error: ' + payRes.getStatus();
                                              }

                                              Map<String, Object> resMap = (Map<String, Object>) JSON.deserializeUntyped(payRes.getBody());
                                              String responseStatus = (String) resMap.get('responseStatus');
                                              String responseCode = (String) resMap.get('responseCode');
                                              String responseMessage = (String) resMap.get('responseMessage');

                                              payment.Transaction_ID__c = (String) resMap.get('transactionId');

                                              if (responseStatus == 'SUCCESS' || responseCode == 'APPROVED') {
                                                  payment.Transaction_Status__c = 'Approved';
                                                  payment.Status__c = 'Paid';
                                                  return '';
                                              } else {
                                                  payment.Transaction_Status__c = 'Declined';
                                                  return 'Chase payment declined: ' + (String.isNotBlank(responseMessage) ? responseMessage : responseCode);
                                              }
                                          } catch (Exception ex) {
                                              return 'Chase Integration Error: ' + ex.getMessage() + ' at line ' + ex.getLineNumber();
                                          }
                                      }
    /**
     * @description Gateway settings that are safe to send to the browser.
     */
    public class GatewayConfigWrapper {
        @AuraEnabled public String gatewayId;
        @AuraEnabled public String gatewayName;
        @AuraEnabled public String gatewayType;
        @AuraEnabled public String publishableKey;
        @AuraEnabled public String apiLoginId;
        // Server-side only: never expose the gateway secret to the browser.
        public String transactionKey;
        @AuraEnabled public String environment;
    }
    /**
     * @description Returns the browser settings of a payment gateway.
     * @param gatewayId Id of the payment gateway setting.
     * @param gatewayName Name of the payment gateway setting.
     * @return Gateway settings without secrets.
     */
    @AuraEnabled
    public static GatewayConfigWrapper getGatewayConfiguration(String gatewayId, String gatewayName) {
        GatewayConfigWrapper config = new GatewayConfigWrapper();
        config.gatewayId = gatewayId;
        config.gatewayName = gatewayName;
        config.gatewayType = gatewayName;

        String queryIdOrName = String.isNotBlank(gatewayId) ? gatewayId : gatewayName;
        if (String.isBlank(queryIdOrName)) {
            return config;
        }

        List<CredentialsSCH__c> creds = new List<CredentialsSCH__c>();
        if (queryIdOrName instanceof Id || (queryIdOrName.length() >= 15 && queryIdOrName.length() <= 18)) {
            creds = [
                SELECT Id, Name, Active__c, Password_Transkey__c, URL__c, Username_Login__c,
                Encrypted_Key__c, Parent_Key__c, Parent_Password__c
                FROM CredentialsSCH__c
                WHERE Id = :queryIdOrName
                WITH USER_MODE
                LIMIT 1
            ];
        }

        if (creds.isEmpty()) {
            creds = [
                SELECT Id, Name, Active__c, Password_Transkey__c, URL__c, Username_Login__c,
                Encrypted_Key__c, Parent_Key__c, Parent_Password__c
                FROM CredentialsSCH__c
                WHERE Active__c = true
                AND (Name = :queryIdOrName OR Name LIKE :('%' + queryIdOrName + '%'))
                WITH USER_MODE
                ORDER BY LastModifiedDate DESC
                LIMIT 1
            ];
        }

        if (!creds.isEmpty()) {
            CredentialsSCH__c c = creds[0];
            config.gatewayId = c.Id;
            config.gatewayName = c.Name;
            config.gatewayType = c.Name;

            String username = c.Username_Login__c;
            String password = c.Password_Transkey__c;

            password = decryptSecret(password, c.Encrypted_Key__c);

            config.publishableKey = String.isNotBlank(c.Parent_Key__c) ? c.Parent_Key__c : (username != null ? username : '');
                config.apiLoginId = username != null ? username : '';
            config.transactionKey = password != null ? password : '';
        }

        return config;
    }

    /**
     * @description Creates a PayPal order.
     * @param amount Amount to charge.
     * @param gatewayId Id of the payment gateway setting.
     * @param currencyCode ISO currency code.
     * @param orgId Id of the organization.
     * @return Id of the PayPal order.
     */
    @AuraEnabled
    public static String createPayPalOrder(Decimal amount, String gatewayId, String currencyCode, String orgId) {
        String orderId = createPayPalOrder2(amount, false, gatewayId, currencyCode, orgId);
        return orderId;
    }

    /**
     * @description Decrypts a stored gateway secret. Settings saved without encryption hold plain text, so a value
     *              that cannot be decrypted is returned unchanged.
     * @param secret Stored secret.
     * @param keyHex Hexadecimal AES key saved with the secret.
     * @return Secret to send to the gateway.
     */
    private static String decryptSecret(String secret, String keyHex) {
        if (String.isBlank(secret) || String.isBlank(keyHex)) {
            return secret;
        }
        try {
            Blob key = EncodingUtil.convertFromHex(keyHex);
            return Crypto.decryptWithManagedIV('AES256', key, EncodingUtil.convertFromHex(secret)).toString();
        } catch (Exception e) {
            return secret;
        }
    }

    private static CredentialsSCH__c getPayPalCredentials(String payGate) {
        if (String.isNotBlank(payGate)) {
            List<CredentialsSCH__c> creds = [SELECT Id, Name, Username_Login__c, Password_Transkey__c, URL__c, Encrypted_Key__c
                                          FROM CredentialsSCH__c
                                          WHERE Active__c = true
                                          AND (Id = :payGate OR Name = :payGate OR Name LIKE '%PayPal%' OR Name LIKE '%Paypal%')
                                          WITH USER_MODE
                                          ORDER BY LastModifiedDate DESC LIMIT 1];
            if (!creds.isEmpty()) {
                CredentialsSCH__c c = creds[0];
                c.Password_Transkey__c = decryptSecret(c.Password_Transkey__c, c.Encrypted_Key__c);
                return c;
            }
        }
        List<CredentialsSCH__c> fallbackCreds = [SELECT Id, Name, Username_Login__c, Password_Transkey__c, URL__c, Encrypted_Key__c
                                              FROM CredentialsSCH__c
                                              WHERE Active__c = true
                                              AND (Name LIKE '%PayPal%' OR Name LIKE '%Paypal%')
                                              WITH USER_MODE
                                              ORDER BY LastModifiedDate DESC LIMIT 1];
        if (!fallbackCreds.isEmpty()) {
            CredentialsSCH__c c = fallbackCreds[0];
            c.Password_Transkey__c = decryptSecret(c.Password_Transkey__c, c.Encrypted_Key__c);
            return c;
        }
        return null;
    }

    /**
     * @description Creates a PayPal order.
     * @param amount Amount to charge.
     * @param saveForFuture True to keep the payment method for later use.
     * @param payGate Id of the payment gateway setting.
     * @param currencyCode ISO currency code.
     * @param orgId Id of the organization.
     * @return Id of the PayPal order.
     */
    @AuraEnabled
    public static String createPayPalOrder2(Decimal amount, Boolean saveForFuture, String payGate, String currencyCode, String orgId) {
        if (amount == null || amount <= 0) {
            throw new AuraHandledException('Amount must be greater than zero.');
        }

        String myCurrency = currencyCode;
        if (String.isBlank(myCurrency)) {
            Boolean isMultiCurrency = Schema.getGlobalDescribe().containsKey('CurrencyType');
            if (isMultiCurrency && String.isNotBlank(orgId)) {
                List<SObject> accs = Database.queryWithBinds(
                    'SELECT CurrencyIsoCode FROM Account WHERE Id = :orgId LIMIT 1',
                    new Map<String, Object>{ 'orgId' => orgId },
                    AccessLevel.USER_MODE
                );
                if (!accs.isEmpty() && accs[0].get('CurrencyIsoCode') != null) {
                    myCurrency = String.valueOf(accs[0].get('CurrencyIsoCode'));
                }
            }
        }
        if (String.isBlank(myCurrency)) {
            myCurrency = UserInfo.getDefaultCurrency();
        }

        CredentialsSCH__c c = getPayPalCredentials(payGate);
        if (c == null || String.isBlank(c.Username_Login__c) || String.isBlank(c.Password_Transkey__c)) {
            throw new AuraHandledException('PayPal credentials not found or incomplete for gateway ID: ' + payGate);
        }

        String clientId = c.Username_Login__c;
        String clientSecret = c.Password_Transkey__c;
        String baseUrl = String.isNotBlank(c.URL__c) ? c.URL__c : 'https://api-m.sandbox.paypal.com';

        Http h = new Http();
        HttpRequest tokenReq = new HttpRequest();
        tokenReq.setEndpoint(baseUrl + '/v1/oauth2/token');
        tokenReq.setMethod('POST');
        tokenReq.setHeader('Authorization', 'Basic ' + EncodingUtil.base64Encode(Blob.valueOf(clientId + ':' + clientSecret)));
        tokenReq.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        tokenReq.setBody('grant_type=client_credentials');

        HttpResponse tokenRes = h.send(tokenReq);
        if (tokenRes.getStatusCode() != 200) {
            throw new AuraHandledException('Failed to authenticate with PayPal: ' + tokenRes.getBody());
        }

        Map<String, Object> tokenMap = (Map<String, Object>) JSON.deserializeUntyped(tokenRes.getBody());
        String accessToken = (String) tokenMap.get('access_token');

        HttpRequest req = new HttpRequest();
        req.setEndpoint(baseUrl + '/v2/checkout/orders');
        req.setMethod('POST');
        req.setHeader('Authorization', 'Bearer ' + accessToken);
        req.setHeader('Content-Type', 'application/json');
        req.setHeader('PayPal-Request-Id', 'SF-ORDER-' + String.valueOf(DateTime.now().getTime()));

        String refId = 'SF-PAYMENT-' + String.valueOf(DateTime.now().getTime());
        JSONGenerator gen = JSON.createGenerator(false);
        gen.writeStartObject();
        gen.writeStringField('intent', 'CAPTURE');
        gen.writeFieldName('purchase_units');
        gen.writeStartArray();
        gen.writeStartObject();
        gen.writeStringField('reference_id', refId);
        gen.writeFieldName('amount');
        gen.writeStartObject();
        gen.writeStringField('currency_code', myCurrency.toUpperCase());
        gen.writeStringField('value', String.valueOf(amount.setScale(2)));
        gen.writeEndObject();
        gen.writeEndObject();
        gen.writeEndArray();
        gen.writeEndObject();

        req.setBody(gen.getAsString());
        HttpResponse res = h.send(req);
        if (res.getStatusCode() >= 200 && res.getStatusCode() < 300) {
            Map<String, Object> order = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            return (String) order.get('id');
        } else {
            throw new AuraHandledException('PayPal order creation failed: ' + res.getBody());
        }
    }

}

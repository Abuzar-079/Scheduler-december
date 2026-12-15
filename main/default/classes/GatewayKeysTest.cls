/**
 * @description Tests how the keys of the payment gateways are saved from the credential setup screen: which external
 *              credential receives them, that the setting no longer holds them, and when keys are asked for again. The
 *              platform calls that keep the keys are replaced, because Salesforce does not run them in tests.
 */
@IsTest
private class GatewayKeysTest {
    private static final String SANDBOX_URL = 'https://api-m.sandbox.paypal.com';

    private class FakeStorage extends GatewayKeyStore.Storage {
        /**
         * @description Saved keys by external credential.
         */
        public final Map<String, ConnectApi.CredentialInput> saved = new Map<String, ConnectApi.CredentialInput>();
        /**
         * @description Calls received, in order.
         */
        public final List<String> calls = new List<String>();

        /**
         * @description Tells whether keys are saved.
         * @param externalCredential Full name of the external credential.
         * @return True when keys are saved.
         */
        public override Boolean hasKeys(String externalCredential) {
            return saved.containsKey(externalCredential);
        }

        /**
         * @description Saves the first keys.
         * @param keys Keys to save.
         */
        public override void create(ConnectApi.CredentialInput keys) {
            calls.add('create ' + keys.externalCredential);
            saved.put(keys.externalCredential, keys);
        }

        /**
         * @description Replaces the keys.
         * @param keys Keys to save.
         */
        public override void replace(ConnectApi.CredentialInput keys) {
            calls.add('replace ' + keys.externalCredential);
            saved.put(keys.externalCredential, keys);
        }

        /**
         * @description Deletes the keys.
         * @param externalCredential Full name of the external credential.
         */
        public override void remove(String externalCredential) {
            calls.add('remove ' + externalCredential);
            saved.remove(externalCredential);
        }

        /**
         * @description Returns one saved value.
         * @param name External credential without a namespace.
         * @param parameter Name of the value.
         * @return Saved value.
         */
        public ConnectApi.CredentialValueInput get(String name, String parameter) {
            return saved.get(GatewayKeyStore.getFullName(name)).credentials.get(parameter);
        }
    }

    @IsTest
    static void shouldMoveStripeKeyOutOfTheSetting() {
        FakeStorage storage = useFakeStorage();
        System.runAs(currentUser()) {
            Test.startTest();
            save(new CredentialsSCH__c(Name = 'Stripe', Encrypted_Key__c = 'sk_live_1', URL__c = 'https://api.stripe.com'));
            save(new CredentialsSCH__c(Name = 'Stripe Trial', Encrypted_Key__c = 'sk_test_1', URL__c = 'https://api.stripe.com'));
            Test.stopTest();
        }
        CredentialsSCH__c live = getSetting('Stripe');
        ConnectApi.CredentialInput keys = storage.saved.get(GatewayKeyStore.getFullName('Axolt_Stripe'));
        Assert.areEqual('Axolt_Stripe', live.Named_Credential__c, 'A live key should use the live connection');
        Assert.isNull(live.Encrypted_Key__c, 'The key must not stay in the setting');
        Assert.areEqual('Axolt_Stripe_Test', getSetting('Stripe Trial').Named_Credential__c, 'A test key should use the test connection');
        Assert.areEqual('sk_live_1', storage.get('Axolt_Stripe', 'SecretKey').value, 'The key should be saved');
        Assert.isTrue(storage.get('Axolt_Stripe', 'SecretKey').encrypted, 'The key should be encrypted');
        Assert.areEqual(ConnectApi.CredentialAuthenticationProtocol.Custom, keys.authenticationProtocol, 'Stripe expects the key itself');
        Assert.areEqual('Gateway', keys.principalName, 'The packaged principal should hold the key');
    }

    @IsTest
    static void shouldMoveClientSecrets() {
        FakeStorage storage = useFakeStorage();
        System.runAs(currentUser()) {
            Test.startTest();
            save(new CredentialsSCH__c(Name = 'PayPal', Username_Login__c = 'pp-id', Password_Transkey__c = 'pp-secret', URL__c = 'https://api-m.paypal.com/'));
            save(new CredentialsSCH__c(
                Name = 'Chase', Username_Login__c = 'jp-id', Password_Transkey__c = 'jp-secret', Encrypted_Key__c = 'merchant-1',
                URL__c = 'api-mock.payments.jpmorgan.com/api/v2/payments'
            ));
            Test.stopTest();
        }
        CredentialsSCH__c paypal = getSetting('PayPal');
        CredentialsSCH__c chase = getSetting('Chase');
        Assert.areEqual('Axolt_PayPal', paypal.Named_Credential__c, 'The live address should use the live connection');
        Assert.isNull(paypal.Password_Transkey__c, 'The PayPal secret must not stay in the setting');
        Assert.areEqual('pp-id', paypal.Username_Login__c, 'The public client ID stays for the card form');
        Assert.areEqual('pp-id', storage.get('Axolt_PayPal', 'clientId').value, 'The PayPal client ID should be saved');
        Assert.areEqual('pp-secret', storage.get('Axolt_PayPal', 'clientSecret').value, 'The PayPal secret should be saved');
        Assert.areEqual(
            ConnectApi.CredentialAuthenticationProtocolVariant.ClientCredentialsClientSecretBasic,
            storage.saved.get(GatewayKeyStore.getFullName('Axolt_PayPal')).authenticationProtocolVariant,
            'PayPal expects the client ID and secret in the header'
        );
        Assert.isNull(chase.Password_Transkey__c, 'The Chase secret must not stay in the setting');
        Assert.areEqual('merchant-1', chase.Encrypted_Key__c, 'The merchant ID is no secret and stays');
        Assert.areEqual(
            ConnectApi.CredentialAuthenticationProtocolVariant.ClientCredentialsClientSecret,
            storage.saved.get(GatewayKeyStore.getFullName('Axolt_Chase')).authenticationProtocolVariant,
            'Chase expects the client ID and secret in the body'
        );
        Assert.areEqual('/api/v2/payments', GatewayConnection.getPath(chase.URL__c), 'The path should be kept');
    }

    @IsTest
    static void shouldKeepSavedKeysWhenSecretIsLeftBlank() {
        FakeStorage storage = useFakeStorage();
        List<String> savedSecrets;
        System.runAs(currentUser()) {
            Test.startTest();
            save(newPayPal());
            CredentialsSetupController_Sch.Wrapper opened = CredentialsSetupController_Sch.editCredEncrp(getSetting('PayPal').Id);
            savedSecrets = opened.savedSecrets;
            opened.editCredentials.Active__c = false;
            save(opened.editCredentials);
            Test.stopTest();
        }
        Assert.areEqual(new List<String>{ 'Password_Transkey__c' }, savedSecrets, 'The screen should say that the secret is saved');
        Assert.areEqual(1, storage.calls.size(), 'The saved keys should not be touched: ' + storage.calls);
        Assert.isFalse(getSetting('PayPal').Active__c, 'The other change should be saved');
        Assert.areEqual('Axolt_PayPal_Sandbox', getSetting('PayPal').Named_Credential__c, 'The connection should stay');
    }

    @IsTest
    static void shouldAskForSecretAgainWhenGatewayChanges() {
        useFakeStorage();
        List<String> messages = new List<String>();
        System.runAs(currentUser()) {
            Test.startTest();
            save(newPayPal());
            Id gatewayId = getSetting('PayPal').Id;
            messages.add(trySave(new CredentialsSCH__c(Id = gatewayId, Name = 'PayPal', Username_Login__c = 'other', URL__c = SANDBOX_URL)));
            messages.add(trySave(new CredentialsSCH__c(Id = gatewayId, Name = 'PayPal', Username_Login__c = 'pp-id', URL__c = 'https://api-m.paypal.com')));
            messages.add(trySave(new CredentialsSCH__c(Id = gatewayId, Name = 'Stripe', Username_Login__c = 'pp-id', URL__c = SANDBOX_URL)));
            Test.stopTest();
        }
        for (String message : messages) {
            Assert.isTrue(message.startsWith('Enter the secret again'), 'The secret should be asked for: ' + message);
        }
        Assert.areEqual('pp-id', getSetting('PayPal').Username_Login__c, 'Nothing should be saved');
    }

    @IsTest
    static void shouldReplaceAndReleaseKeys() {
        FakeStorage storage = useFakeStorage();
        System.runAs(currentUser()) {
            Test.startTest();
            save(newPayPal());
            CredentialsSCH__c changed = newPayPal();
            changed.Id = getSetting('PayPal').Id;
            changed.Password_Transkey__c = 'new-secret';
            save(changed);
            changed.Password_Transkey__c = 'live-secret';
            changed.URL__c = 'https://api-m.paypal.com';
            save(changed);
            CredentialsSetupController_Sch.deleteCred(changed.Id);
            Test.stopTest();
        }
        String sandbox = GatewayKeyStore.getFullName('Axolt_PayPal_Sandbox');
        String live = GatewayKeyStore.getFullName('Axolt_PayPal');
        Assert.areEqual(
            new List<String>{ 'create ' + sandbox, 'replace ' + sandbox, 'create ' + live, 'remove ' + sandbox, 'remove ' + live },
            storage.calls, 'Keys should be replaced, and deleted when they are no longer used'
        );
        Assert.areEqual(0, [SELECT COUNT() FROM CredentialsSCH__c WHERE Name = 'PayPal'], 'The setting should be deleted');
    }

    @IsTest
    static void shouldRefuseKeysThatCannotBeUsed() {
        FakeStorage storage = useFakeStorage();
        String taken;
        String badAddress;
        String noClient;
        System.runAs(currentUser()) {
            Test.startTest();
            save(newPayPal());
            CredentialsSCH__c second = newPayPal();
            second.Name = 'PayPal Two';
            taken = trySave(second);
            second.URL__c = 'https://paypal.example.com';
            badAddress = trySave(second);
            second.URL__c = 'https://api-m.paypal.com';
            second.Username_Login__c = '';
            noClient = trySave(second);
            Test.stopTest();
        }
        Assert.areEqual('The gateway "PayPal" already uses this connection. Edit or delete it first.', taken, 'Keys must not be overwritten');
        Assert.isTrue(badAddress.contains('https://api-m.paypal.com'), 'The allowed addresses should be listed: ' + badAddress);
        Assert.areEqual('Enter the client ID in Username / Login.', noClient, 'A missing client ID should be reported');
        Assert.areEqual(1, storage.calls.size(), 'Only the first gateway should be saved');
    }

    @IsTest
    static void shouldMoveKeysSavedByOlderVersions() {
        FakeStorage storage = useFakeStorage();
        Blob aesKey = Crypto.generateAesKey(256);
        insert new CredentialsSCH__c(
            Name = 'PayPal', Type__c = 'Payment', Username_Login__c = 'pp-id', URL__c = SANDBOX_URL,
            Encrypted_Key__c = EncodingUtil.convertToHex(aesKey),
            Password_Transkey__c = EncodingUtil.convertToHex(Crypto.encryptWithManagedIV('AES256', aesKey, Blob.valueOf('real-secret')))
        );
        System.runAs(currentUser()) {
            CredentialsSCH__c opened = CredentialsSetupController_Sch.editCredEncrp(getSetting('PayPal').Id).editCredentials;
            // The platform call that saves keys is not allowed after a change to the data, so the save has its own limits here.
            Test.startTest();
            save(opened);
            Test.stopTest();
        }
        CredentialsSCH__c moved = getSetting('PayPal');
        Assert.areEqual('real-secret', storage.get('Axolt_PayPal_Sandbox', 'clientSecret').value, 'The decrypted secret should be moved');
        Assert.isNull(moved.Password_Transkey__c, 'The old secret should be removed');
        Assert.isNull(moved.Encrypted_Key__c, 'The old AES key should be removed');
    }

    @IsTest
    static void shouldLeaveOtherGatewaysInTheSetting() {
        FakeStorage storage = useFakeStorage();
        System.runAs(currentUser()) {
            Test.startTest();
            save(new CredentialsSCH__c(Name = 'Authorize.Net', Username_Login__c = 'login', Password_Transkey__c = 'key', URL__c = 'https://api.authorize.net/xml/v1/request.api'));
            Test.stopTest();
        }
        Assert.areEqual(0, storage.calls.size(), 'Authorize.Net expects its key in the request itself');
        Assert.areEqual('key', getSetting('Authorize.Net').Password_Transkey__c, 'The key should stay in the protected setting');
        Assert.isNull(getSetting('Authorize.Net').Named_Credential__c, 'No connection is used');
    }

    @IsTest
    static void shouldCallThePlatform() {
        GatewayKeyStore.Storage platform = new GatewayKeyStore.Storage();
        Integer refused = 0;
        System.runAs(currentUser()) {
            Test.startTest();
            for (Integer call = 0; call < 4; call++) {
                try {
                    switch on call {
                        when 0 { platform.hasKeys('Axolt_Stripe'); }
                        when 1 { platform.create(new ConnectApi.CredentialInput()); }
                        when 2 { platform.replace(new ConnectApi.CredentialInput()); }
                        when else { platform.remove('Axolt_Stripe'); }
                    }
                } catch (Exception e) {
                    refused++;
                }
            }
            Test.stopTest();
        }
        Assert.areEqual(4, refused, 'Salesforce should refuse the calls in a test, which shows that they reach it');
    }

    private static FakeStorage useFakeStorage() {
        FakeStorage storage = new FakeStorage();
        GatewayKeyStore.storage = storage;
        return storage;
    }

    private static CredentialsSCH__c newPayPal() {
        return new CredentialsSCH__c(Name = 'PayPal', Active__c = true, Username_Login__c = 'pp-id', Password_Transkey__c = 'pp-secret', URL__c = SANDBOX_URL);
    }

    private static void save(CredentialsSCH__c setting) {
        Assert.areEqual('', trySave(setting), 'The gateway should be saved');
    }

    private static String trySave(CredentialsSCH__c setting) {
        setting.Type__c = 'Payment';
        return CredentialsSetupController_Sch.saveCredential(JSON.serialize(setting)).errorMsg;
    }

    private static CredentialsSCH__c getSetting(String name) {
        return [
            SELECT Id, Active__c, Username_Login__c, Password_Transkey__c, Encrypted_Key__c, URL__c, Named_Credential__c
            FROM CredentialsSCH__c
            WHERE Name = :name
        ];
    }

    private static User currentUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

/**
 * @description Tests how the keys of the payment gateways are saved from the credential setup screen: which external
 *              credential receives them, that the setting no longer holds them, and when keys are asked for again. The
 *              platform calls that keep the keys are replaced, because Salesforce does not run them in tests.
 */
@IsTest
private class GatewayKeysTest {
    private static final String CHASE_URL = 'https://api-mock.payments.jpmorgan.com/api/v2/payments';
    private static final String LIVE_URL = 'https://api.payments.jpmorgan.com/api/v2/payments';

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
    static void shouldMoveClientSecrets() {
        FakeStorage storage = useFakeStorage();
        System.runAs(currentUser()) {
            Test.startTest();
            CredentialsSCH__c setting = newChase();
            setting.URL__c = 'api-mock.payments.jpmorgan.com/api/v2/payments';
            save(setting);
            Test.stopTest();
        }
        CredentialsSCH__c chase = getSetting('Chase');
        Assert.areEqual('Axolt_Chase', chase.Named_Credential__c, 'The address should select the connection');
        Assert.isNull(chase.Password_Transkey__c, 'The secret must not stay in the setting');
        Assert.areEqual('merchant-1', chase.Encrypted_Key__c, 'The merchant ID is no secret and stays');
        Assert.areEqual('jp-id', storage.get('Axolt_Chase', 'clientId').value, 'The client ID should be saved');
        Assert.areEqual('jp-secret', storage.get('Axolt_Chase', 'clientSecret').value, 'The secret should be saved');
        Assert.areEqual(
            ConnectApi.CredentialAuthenticationProtocolVariant.ClientCredentialsClientSecret,
            storage.saved.get(GatewayKeyStore.getFullName('Axolt_Chase')).authenticationProtocolVariant,
            'Chase expects the client ID and secret in the body'
        );
        Assert.isTrue(storage.get('Axolt_Chase', 'clientSecret').encrypted, 'The secret should be encrypted');
        Assert.areEqual('Gateway', storage.saved.get(GatewayKeyStore.getFullName('Axolt_Chase')).principalName, 'The packaged principal should hold the keys');
        Assert.areEqual('/api/v2/payments', GatewayConnection.getPath(chase.URL__c), 'The path should be kept');
    }

    @IsTest
    static void shouldKeepSavedKeysWhenSecretIsLeftBlank() {
        FakeStorage storage = useFakeStorage();
        List<String> savedSecrets;
        System.runAs(currentUser()) {
            Test.startTest();
            save(newChase());
            CredentialsSetupController_Sch.Wrapper opened = CredentialsSetupController_Sch.editCredEncrp(getSetting('Chase').Id);
            savedSecrets = opened.savedSecrets;
            opened.editCredentials.Active__c = false;
            save(opened.editCredentials);
            Test.stopTest();
        }
        Assert.isTrue(savedSecrets.contains('Password_Transkey__c'), 'The screen should say that the secret is saved: ' + savedSecrets);
        Assert.areEqual(1, storage.calls.size(), 'The saved keys should not be touched: ' + storage.calls);
        Assert.isFalse(getSetting('Chase').Active__c, 'The other change should be saved');
        Assert.areEqual('Axolt_Chase', getSetting('Chase').Named_Credential__c, 'The connection should stay');
    }

    @IsTest
    static void shouldAskForSecretAgainWhenClientChanges() {
        useFakeStorage();
        String otherClient;
        System.runAs(currentUser()) {
            Test.startTest();
            save(newChase());
            otherClient = trySave(new CredentialsSCH__c(
                Id = getSetting('Chase').Id, Name = 'Chase', Username_Login__c = 'other', URL__c = CHASE_URL
            ));
            Test.stopTest();
        }
        Assert.isTrue(otherClient.startsWith('Enter the secret again'), 'The secret should be asked for: ' + otherClient);
        Assert.areEqual('jp-id', getSetting('Chase').Username_Login__c, 'Nothing should be saved');
    }

    @IsTest
    static void shouldReplaceAndReleaseKeys() {
        FakeStorage storage = useFakeStorage();
        System.runAs(currentUser()) {
            Test.startTest();
            CredentialsSCH__c setting = newChase();
            save(setting);
            setting.Id = getSetting('Chase').Id;
            save(setting);
            setting.Password_Transkey__c = null;
            setting.Name = 'Authorize.Net';
            save(setting);
            CredentialsSCH__c second = newChase();
            save(second);
            CredentialsSetupController_Sch.deleteCred(getSetting('Chase').Id);
            Test.stopTest();
        }
        String name = GatewayKeyStore.getFullName('Axolt_Chase');
        Assert.areEqual(
            new List<String>{ 'create ' + name, 'replace ' + name, 'remove ' + name, 'create ' + name, 'remove ' + name },
            storage.calls, 'Keys should be replaced, and deleted when they are no longer used'
        );
        Assert.isNull(getSetting('Authorize.Net').Named_Credential__c, 'Another kind of gateway should not keep the connection');
        Assert.areEqual(0, [SELECT COUNT() FROM CredentialsSCH__c WHERE Name = 'Chase'], 'The setting should be deleted');
    }

    @IsTest
    static void shouldRefuseKeysThatCannotBeUsed() {
        FakeStorage storage = useFakeStorage();
        String taken;
        String noClient;
        System.runAs(currentUser()) {
            Test.startTest();
            save(newChase());
            CredentialsSCH__c second = newChase();
            second.Name = 'Chase Two';
            taken = trySave(second);
            second.Username_Login__c = '';
            noClient = trySave(second);
            Test.stopTest();
        }
        Assert.areEqual('The gateway "Chase" already uses this connection. Edit or delete it first.', taken, 'Keys must not be overwritten');
        Assert.areEqual('Enter the client ID in Username / Login.', noClient, 'A missing client ID should be reported');
        Assert.areEqual(1, storage.calls.size(), 'Only the first gateway should be saved');
    }

    @IsTest
    static void shouldUseOwnConnectionForLiveChase() {
        FakeStorage storage = useFakeStorage();
        CredentialsSCH__c opened;
        List<String> savedSecrets;
        System.runAs(currentUser()) {
            Test.startTest();
            CredentialsSCH__c live = newLiveChase();
            live.Named_Credential__c = ' JPM_Live ';
            save(live);
            CredentialsSetupController_Sch.Wrapper screen = CredentialsSetupController_Sch.editCredEncrp(getSetting('Chase').Id);
            opened = screen.editCredentials;
            savedSecrets = screen.savedSecrets;
            CredentialsSetupController_Sch.deleteCred(opened.Id);
            Test.stopTest();
        }
        Assert.areEqual('JPM_Live', opened.Named_Credential__c, 'The connection of the administrator should be used and shown');
        Assert.isFalse(savedSecrets.contains('Password_Transkey__c'), 'The package should hold no client secret: ' + savedSecrets);
        Assert.areEqual(0, storage.calls.size(), 'The keys of the administrator must not be touched: ' + storage.calls);
    }

    @IsTest
    static void shouldReleaseTestKeysWhenChaseGoesLive() {
        FakeStorage storage = useFakeStorage();
        String backToTest;
        System.runAs(currentUser()) {
            Test.startTest();
            save(newChase());
            CredentialsSCH__c setting = CredentialsSetupController_Sch.editCredEncrp(getSetting('Chase').Id).editCredentials;
            Assert.isNull(setting.Named_Credential__c, 'The connection of the package is not for the administrator to change');
            setting.URL__c = LIVE_URL;
            setting.Named_Credential__c = 'JPM_Live';
            save(setting);
            setting.URL__c = CHASE_URL;
            backToTest = trySave(setting);
            Test.stopTest();
        }
        Assert.areEqual('JPM_Live', getSetting('Chase').Named_Credential__c, 'The live connection should be used');
        Assert.areEqual(0, storage.saved.size(), 'The keys of the test address should be deleted');
        Assert.isTrue(backToTest.startsWith('Enter the secret again'), 'The test address needs its secret again: ' + backToTest);
    }

    @IsTest
    static void shouldRefuseLiveChaseWithoutOwnConnection() {
        useFakeStorage();
        List<String> refusals = new List<String>();
        String withSecret;
        System.runAs(currentUser()) {
            Test.startTest();
            CredentialsSCH__c live = newLiveChase();
            refusals.add(trySave(live));
            live.Named_Credential__c = 'x/../y';
            refusals.add(trySave(live));
            live.Named_Credential__c = 'axolt_chase';
            refusals.add(trySave(live));
            live.Named_Credential__c = 'JPM_Live';
            live.Password_Transkey__c = 'secret';
            withSecret = trySave(live);
            Test.stopTest();
        }
        for (String refusal : refusals) {
            Assert.isTrue(refusal.startsWith('Enter in Named Credential'), 'A connection of the administrator is needed: ' + refusal);
        }
        Assert.isTrue(withSecret.startsWith('Leave the password blank'), 'The package should not take the secret: ' + withSecret);
        Assert.areEqual(0, [SELECT COUNT() FROM CredentialsSCH__c WHERE Name = 'Chase'], 'Nothing should be saved');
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
                        when 0 { platform.hasKeys('Axolt_Chase'); }
                        when 1 { platform.create(new ConnectApi.CredentialInput()); }
                        when 2 { platform.replace(new ConnectApi.CredentialInput()); }
                        when else { platform.remove('Axolt_Chase'); }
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

    private static CredentialsSCH__c newChase() {
        return new CredentialsSCH__c(
            Name = 'Chase', Active__c = true, Username_Login__c = 'jp-id', Password_Transkey__c = 'jp-secret',
            Encrypted_Key__c = 'merchant-1', URL__c = CHASE_URL
        );
    }

    private static CredentialsSCH__c newLiveChase() {
        return new CredentialsSCH__c(Name = 'Chase', Active__c = true, Encrypted_Key__c = 'merchant-1', URL__c = LIVE_URL);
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

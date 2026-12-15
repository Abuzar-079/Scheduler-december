/**
 * @description Saves the keys of the payment gateways in the external credentials of this package. Salesforce encrypts
 *              them there; Apex can replace or delete a key but cannot read it back.
 */
public with sharing class GatewayKeyStore {

    private static final String PRINCIPAL = 'Gateway';

    @TestVisible
    private static Storage storage = new Storage();

    /**
     * @description Calls of the platform that keep the keys.
     */
    public virtual class Storage {
        /**
         * @description Tells whether keys are saved.
         * @param externalCredential Full name of the external credential.
         * @return True when the external credential holds keys.
         */
        public virtual Boolean hasKeys(String externalCredential) {
            ConnectApi.Credential saved = ConnectApi.NamedCredentials.getCredential(
                externalCredential, PRINCIPAL, ConnectApi.CredentialPrincipalType.NamedPrincipal
            );
            return saved != null && saved.credentials != null && !saved.credentials.isEmpty();
        }

        /**
         * @description Saves the first keys of an external credential.
         * @param keys Keys with the external credential they belong to.
         */
        public virtual void create(ConnectApi.CredentialInput keys) {
            ConnectApi.NamedCredentials.createCredential(keys);
        }

        /**
         * @description Replaces the keys of an external credential.
         * @param keys Keys with the external credential they belong to.
         */
        public virtual void replace(ConnectApi.CredentialInput keys) {
            ConnectApi.NamedCredentials.updateCredential(keys);
        }

        /**
         * @description Deletes the keys of an external credential.
         * @param externalCredential Full name of the external credential.
         */
        public virtual void remove(String externalCredential) {
            ConnectApi.NamedCredentials.deleteCredential(
                externalCredential, PRINCIPAL, ConnectApi.CredentialPrincipalType.NamedPrincipal
            );
        }
    }

    /**
     * @description Returns the full name of a named or external credential of this package.
     * @param name Name without a namespace.
     * @return Name with the namespace of this package, when it has one.
     */
    public static String getFullName(String name) {
        Schema.DescribeSObjectResult setting = Schema.SObjectType.CredentialsSCH__c;
        return setting.getName().removeEnd(setting.getLocalName()) + name;
    }

    /**
     * @description Returns the keys of a gateway that expects its secret key with every request.
     * @param secretKey Secret key.
     * @return Keys to save.
     */
    public static ConnectApi.CredentialInput newSecretKey(String secretKey) {
        ConnectApi.CredentialInput keys = newKeys(ConnectApi.CredentialAuthenticationProtocol.Custom);
        keys.credentials.put('SecretKey', newValue(secretKey, true));
        return keys;
    }

    /**
     * @description Returns the keys of a gateway that hands out access tokens.
     * @param variant How Salesforce sends the client ID and secret when it requests a token.
     * @param clientId Client ID.
     * @param clientSecret Client secret.
     * @return Keys to save.
     */
    public static ConnectApi.CredentialInput newClient(
        ConnectApi.CredentialAuthenticationProtocolVariant variant, String clientId, String clientSecret
    ) {
        ConnectApi.CredentialInput keys = newKeys(ConnectApi.CredentialAuthenticationProtocol.OAuth);
        keys.authenticationProtocolVariant = variant;
        keys.credentials.put('clientId', newValue(clientId, false));
        keys.credentials.put('clientSecret', newValue(clientSecret, true));
        return keys;
    }

    /**
     * @description Saves the keys of a gateway, in place of any keys saved before.
     * @param name External credential, without a namespace.
     * @param keys Keys from newSecretKey or newClient.
     */
    public static void save(String name, ConnectApi.CredentialInput keys) {
        keys.externalCredential = getFullName(name);
        keys.principalName = PRINCIPAL;
        keys.principalType = ConnectApi.CredentialPrincipalType.NamedPrincipal;
        if (storage.hasKeys(keys.externalCredential)) {
            storage.replace(keys);
        } else {
            storage.create(keys);
        }
    }

    /**
     * @description Deletes the keys of a gateway.
     * @param name External credential, without a namespace.
     */
    public static void remove(String name) {
        String fullName = getFullName(name);
        if (storage.hasKeys(fullName)) {
            storage.remove(fullName);
        }
    }

    private static ConnectApi.CredentialInput newKeys(ConnectApi.CredentialAuthenticationProtocol protocol) {
        ConnectApi.CredentialInput keys = new ConnectApi.CredentialInput();
        keys.authenticationProtocol = protocol;
        keys.credentials = new Map<String, ConnectApi.CredentialValueInput>();
        return keys;
    }

    private static ConnectApi.CredentialValueInput newValue(String value, Boolean isSecret) {
        ConnectApi.CredentialValueInput input = new ConnectApi.CredentialValueInput();
        input.value = value;
        input.encrypted = isSecret;
        return input;
    }
}

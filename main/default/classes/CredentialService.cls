/**
 * @description Stores the payment credentials. They are kept in a protected custom setting, which only Apex of this
 *              package can read and write.
 */
public with sharing class CredentialService {

    /**
     * @description API names of the fields that are never sent to the browser.
     */
    public static final List<String> MASKED_FIELDS = new List<String>{
        'Password_Transkey__c', 'Encrypted_Key__c', 'Parent_Password__c', 'Signature__c'
    };

    private static final String PAYMENT_TYPE = 'Payment';

    /**
     * @description Finds a stored payment credential.
     * @param credentialId Id of the credential.
     * @return The credential with its secrets, or null when there is none.
     */
    public static CredentialsSCH__c findPaymentCredential(String credentialId) {
        if (String.isBlank(credentialId)) {
            return null;
        }
        for (CredentialsSCH__c stored : CredentialsSCH__c.getAll().values()) {
            if (stored.Id == credentialId && stored.Type__c == PAYMENT_TYPE) {
                return stored;
            }
        }
        return null;
    }

    /**
     * @description Saves one payment credential. A secret left blank keeps the stored value.
     * @param credential Credential to save.
     */
    public static void saveCredential(CredentialsSCH__c credential) {
        if (credential == null || credential.Type__c != PAYMENT_TYPE) {
            return;
        }
        keepSavedSecrets(credential);
        if (Schema.sObjectType.CredentialsSCH__c.isCreateable() && Schema.sObjectType.CredentialsSCH__c.isUpdateable()) {
            upsert credential;
        }
    }

    /**
     * @description Deletes one credential.
     * @param credentialId Id of the credential.
     */
    public static void deleteCredential(Id credentialId) {
        if (Schema.sObjectType.CredentialsSCH__c.isDeletable()) {
            delete as user new CredentialsSCH__c(Id = credentialId);
        }
    }

    /**
     * @description Returns a stored secret ready to send to a gateway. Settings saved by older versions hold the secret
     *              encrypted with the AES key in Encrypted_Key__c; settings saved without encryption hold plain text, so
     *              a value that cannot be decrypted is returned unchanged.
     * @param secret Stored secret.
     * @param keyHex Hexadecimal AES key saved with the secret.
     * @return Secret to send to the gateway.
     */
    public static String readSecret(String secret, String keyHex) {
        if (String.isBlank(secret) || String.isBlank(keyHex)) {
            return secret;
        }
        try {
            return Crypto.decryptWithManagedIV('AES256', EncodingUtil.convertFromHex(keyHex), EncodingUtil.convertFromHex(secret)).toString();
        } catch (Exception e) {
            return secret;
        }
    }

    private static void keepSavedSecrets(CredentialsSCH__c incoming) {
        CredentialsSCH__c stored = findPaymentCredential(incoming.Id);
        if (stored == null) {
            return;
        }
        for (String field : MASKED_FIELDS) {
            if (String.isBlank((String) incoming.get(field))) {
                incoming.put(field, stored.get(field));
            }
        }
    }
}

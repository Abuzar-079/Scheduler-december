/**
 * @description Stores the payment credentials. The settings are kept in a protected custom setting, which only Apex of
 *              this package can read and write. The client secret of Chase is moved to the external credential of
 *              this package (see GatewayKeyMover).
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
        List<CredentialsSCH__c> found = [
            SELECT Id, Name, Active__c, Type__c, Priority__c, URL__c, Username_Login__c, Password_Transkey__c, Encrypted_Key__c,
                Parent_Key__c, Parent_Password__c, Signature__c, Named_Credential__c
            FROM CredentialsSCH__c
            WHERE Id = :credentialId AND Type__c = :PAYMENT_TYPE
            WITH USER_MODE
            LIMIT 1
        ];
        return found.isEmpty() ? null : found[0];
    }

    /**
     * @description Returns the payment credentials without their secrets.
     * @return Credentials in the order of their names.
     */
    public static List<CredentialsSCH__c> getPaymentCredentials() {
        return [
            SELECT Id, Name, Active__c, Type__c, Priority__c, URL__c, Username_Login__c, Parent_Key__c
            FROM CredentialsSCH__c
            WHERE Type__c = :PAYMENT_TYPE
            WITH USER_MODE
            ORDER BY Name
            LIMIT 1000
        ];
    }

    /**
     * @description Tells which secrets of a credential are saved.
     * @param stored Stored credential.
     * @return API names of the fields whose secret is saved, in the setting or in an external credential.
     */
    public static List<String> getSavedSecrets(CredentialsSCH__c stored) {
        List<String> saved = new List<String>();
        String movedField = GatewayKeyMover.getMovedField(stored);
        for (String field : MASKED_FIELDS) {
            if (field == movedField || String.isNotBlank((String) stored.get(field))) {
                saved.add(field);
            }
        }
        return saved;
    }

    /**
     * @description Saves one payment credential. A secret left blank keeps the stored value.
     * @param credential Credential to save.
     */
    public static void saveCredential(CredentialsSCH__c credential) {
        if (credential == null || credential.Type__c != PAYMENT_TYPE) {
            return;
        }
        if (Schema.sObjectType.CredentialsSCH__c.isCreateable() && Schema.sObjectType.CredentialsSCH__c.isUpdateable()) {
            CredentialsSCH__c stored = findPaymentCredential(credential.Id);
            keepSavedSecrets(credential, stored);
            // Keys are saved before the setting, because Salesforce does not allow it after a change to the data.
            GatewayKeyMover.moveKeys(credential, stored);
            upsert credential;
        }
    }

    /**
     * @description Deletes one payment credential and its keys.
     * @param credentialId Id of the credential.
     */
    public static void deleteCredential(Id credentialId) {
        CredentialsSCH__c stored = findPaymentCredential(credentialId);
        if (stored != null && Schema.sObjectType.CredentialsSCH__c.isDeletable()) {
            GatewayKeyMover.removeKeys(stored);
            delete as user stored;
        }
    }

    // A secret belongs to one kind of gateway, so none is kept when a setting is changed to another kind.
    private static void keepSavedSecrets(CredentialsSCH__c incoming, CredentialsSCH__c stored) {
        if (stored == null || GatewayConnection.getKind(incoming.Name) != GatewayConnection.getKind(stored.Name)) {
            return;
        }
        for (String field : MASKED_FIELDS) {
            if (String.isBlank((String) incoming.get(field))) {
                incoming.put(field, stored.get(field));
            }
        }
    }
}

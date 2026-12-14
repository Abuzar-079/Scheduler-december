/**
 * @description Server side of the credentials setup screen.
 *              Gateway secrets never leave the server: the screen receives the credentials without them and
 *              a secret left blank when saving keeps the stored value.
 */
public with sharing class CredentialsSetupController_Sch {

    /**
     * @description API names of the fields that are never sent to the browser.
     */
    private static final List<String> MASKED_FIELDS = new List<String>{
        'Password_Transkey__c', 'Encrypted_Key__c', 'Parent_Password__c', 'Signature__c'
    };

    /**
     * @description Returns all stored payment credentials, without their secrets.
     * @return Wrapper with the credentials.
     */
    @AuraEnabled
    public static Wrapper fetchCredential(){
        Wrapper wr = new Wrapper();
        try{
            for (CredentialsSCH__c stored : CredentialsSCH__c.getAll().values()){
                if (stored.Type__c == 'Payment'){
                    wr.allCredentials.add(withoutSecrets(stored));
                }
            }
        } catch (Exception e){
            wr.errorMsg = e.getMessage() + '    Line' + e.getLineNumber();
        }
        return wr;
    }

    /**
     * @description Saves one credential. A secret left blank keeps the stored value.
     * @param credential2Insert JSON of the credential.
     * @return Wrapper with an error message when saving failed.
     */
    @AuraEnabled
    public static Wrapper saveCredential(String credential2Insert){
        Wrapper wr = new Wrapper();
        try{
            CredentialsSCH__c cred2Upsert = (CredentialsSCH__c) JSON.deserialize(credential2Insert, CredentialsSCH__c.class);

            if (cred2Upsert != null && cred2Upsert.Type__c == 'Payment'){
                keepSavedSecrets(cred2Upsert);
                if (Schema.sObjectType.CredentialsSCH__c.iscreateable() && Schema.sObjectType.CredentialsSCH__c.isUpdateable()){
                    upsert cred2Upsert;
                }
            }
        } catch (Exception e){
            wr.errorMsg = e.getMessage() + '    Line' + e.getLineNumber();
        }
        return wr;
    }

    /**
     * @description Opens one payment credential for editing, without its secrets.
     * @param credentialId Id of the credential.
     * @return Wrapper with the credential, the names of its saved secrets, or an error message.
     */
    @AuraEnabled
    public static Wrapper editCredEncrp(String credentialId){
        Wrapper wr = new Wrapper();
        try{
            CredentialsSCH__c stored = findPaymentCredential(credentialId);
            if (stored != null) {
                wr.editCredentials = withoutSecrets(stored);
                for (String field : MASKED_FIELDS) {
                    if (String.isNotBlank((String) stored.get(field))) {
                        wr.savedSecrets.add(field);
                    }
                }
            }
        } catch (Exception e){
            wr.errorMsg = e.getMessage() + '    Line' + e.getLineNumber();
        }
        return wr;
    }

    /**
     * @description Deletes one credential.
     * @param credId2Del Id of the credential.
     * @return Wrapper with an error message when deleting failed.
     */
    @AuraEnabled
    public static Wrapper deleteCred(String credId2Del){
        Wrapper wr = new Wrapper();
        try{
            if (Schema.sObjectType.CredentialsSCH__c.isDeletable()){
                delete as user new CredentialsSCH__c(Id = credId2Del);
            }
        } catch (Exception e){
            wr.errorMsg = e.getMessage() + '    Line' + e.getLineNumber();
        }
        return wr;
    }

    private static CredentialsSCH__c findPaymentCredential(String credentialId) {
        if (String.isBlank(credentialId)) {
            return null;
        }
        for (CredentialsSCH__c stored : CredentialsSCH__c.getAll().values()) {
            if (stored.Id == credentialId && stored.Type__c == 'Payment') {
                return stored;
            }
        }
        return null;
    }

    private static CredentialsSCH__c withoutSecrets(CredentialsSCH__c stored) {
        return new CredentialsSCH__c(
            Id = stored.Id,
            Name = stored.Name,
            Active__c = stored.Active__c,
            Type__c = stored.Type__c,
            Priority__c = stored.Priority__c,
            URL__c = stored.URL__c,
            Username_Login__c = stored.Username_Login__c,
            Parent_Key__c = stored.Parent_Key__c,
            Stripe_Location_ID__c = stored.Stripe_Location_ID__c
        );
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

    /**
     * @description Data returned to the credentials setup screen.
     */
    public class Wrapper {
        /**
         * @description Error message for the user.
         */
        @AuraEnabled
        public String errorMsg { get; set; }

        /**
         * @description Stored credentials, without their secrets.
         */
        @AuraEnabled
        public List<CredentialsSCH__c> allCredentials { get; set; }

        /**
         * @description Credential that is being edited, without its secrets.
         */
        @AuraEnabled
        public CredentialsSCH__c editCredentials { get; set; }

        /**
         * @description API names of the secrets saved for the credential being edited.
         */
        @AuraEnabled
        public List<String> savedSecrets { get; set; }

        /**
         * @description Sets the default values.
         */
        public Wrapper(){
            errorMsg = '';
            allCredentials = new List<CredentialsSCH__c>();
            editCredentials = new CredentialsSCH__c();
            savedSecrets = new List<String>();
        }
    }
}

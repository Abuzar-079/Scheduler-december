/**
 * @description Server side of the credentials setup screen.
 */
global with sharing class CredentialsSetupController_Sch {

    /**
     * @description Returns all stored credentials.
     * @return Wrapper with the credentials.
     */
    @AuraEnabled
    global static Wrapper fetchCredential(){
        Wrapper wr = new Wrapper();
        try{
            Map<String, CredentialsSCH__c> customList = CredentialsSCH__c.getAll();
            for (String fc : customList.keySet()){
                if (customList.get(fc).Type__c == 'Payment'){
                    wr.allCredentials.add(customList.get(fc));
                }
            }
        } catch (Exception e){
            wr.errorMsg = e.getMessage() + '    Line' + e.getLineNumber();
        }
        return wr;
    }

    /**
     * @description Saves one credential.
     * @param credential2Insert JSON of the credential.
     * @return Wrapper with the stored credentials or an error message.
     */
    @AuraEnabled
    global static Wrapper saveCredential(String credential2Insert){
        Wrapper wr = new Wrapper();
        try{
            CredentialsSCH__c cred2Upsert = (CredentialsSCH__c) JSON.deserialize(credential2Insert, CredentialsSCH__c.class);

            if (cred2Upsert != null && cred2Upsert.Type__c == 'Payment'){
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
     * @description Opens one payment credential for editing.
     * @param credentialId Id of the credential.
     * @return Wrapper with the credential or an error message.
     */
    @AuraEnabled
global static Wrapper editCredEncrp(String credentialId){
    Wrapper wr = new Wrapper();
    try{
        if (String.isNotEmpty(credentialId)) {
            Map<String, CredentialsSCH__c> customList = CredentialsSCH__c.getAll();
            for (CredentialsSCH__c c : customList.values()) {
                if (c.Id == credentialId && c.Type__c == 'Payment') {
                    wr.editCredentials = c;
                    break;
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
     * @return Wrapper with the remaining credentials or an error message.
     */
    @AuraEnabled
    global static Wrapper deleteCred(String credId2Del){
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

    /**
     * @description Data returned to the credentials setup screen.
     */
    global class Wrapper {
        /**
         * @description Error message for the user.
         */
        @AuraEnabled
        global String errorMsg { get; set; }

        /**
         * @description Stored credentials.
         */
        @AuraEnabled
        global List<CredentialsSCH__c> allCredentials { get; set; }

        /**
         * @description Credential that is being edited.
         */
        @AuraEnabled
        global CredentialsSCH__c editCredentials { get; set; }

        /**
         * @description Sets the default values.
         */
        global Wrapper(){
            errorMsg = '';
            allCredentials = new List<CredentialsSCH__c>();
            editCredentials = new CredentialsSCH__c();
        }
    }
}

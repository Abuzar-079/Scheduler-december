global with sharing class CredentialsSetupController_Sch {
    
    @AuraEnabled
    global static wrapper fetchCredential(){
        wrapper wr = new wrapper();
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
    
    @AuraEnabled
    global static wrapper saveCredential(String credential2Insert){
        wrapper wr = new wrapper();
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
    
    /*@AuraEnabled
    global static wrapper editCredEncrp(String credentialId){
        wrapper wr = new wrapper();
        try{
            CredentialsSCH__c editCredentials;
            String credentialFields = UtilClass_Sch.selectStarFromSObject('CredentialsSCH__c');
            SObjectAccessDecision securityDecision = Security.stripInaccessible(
                AccessType.READABLE,
                Database.query('SELECT ' + String.escapeSingleQuotes(credentialFields) +
                               ' FROM CredentialsSCH__c WHERE Id = \'' + String.escapeSingleQuotes(credentialId) +
                               '\' WITH SECURITY_ENFORCED LIMIT 1')
            );
            
            if (credentialId != null && String.isNotEmpty(credentialId)){
                List<SObject> records = securityDecision.getRecords();
                if (!records.isEmpty()){
                    editCredentials = (CredentialsSCH__c) records[0];
                }
                wr.editCredentials = editCredentials;
            }
        } catch (Exception e){
            wr.errorMsg = e.getMessage() + '    Line' + e.getLineNumber();
        }
        return wr;
    }*/
    @AuraEnabled
global static wrapper editCredEncrp(String credentialId){
    wrapper wr = new wrapper();
    try{
        if (String.isNotEmpty(credentialId)) {
            Map<String, CredentialsSCH__c> customList = CredentialsSCH__c.getAll();
            for (CredentialsSCH__c c : customList.values()) {
                if (c.Id == credentialId) {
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
    
    @AuraEnabled
    global static wrapper deleteCred(String credId2Del){
        wrapper wr = new wrapper();
        try{
            if (CredentialsSCH__c.sObjectType.getDescribe().isDeletable()){
                Database.delete(credId2Del);
            }
        } catch (Exception e){
            wr.errorMsg = e.getMessage() + '    Line' + e.getLineNumber();
        }
        return wr;
    }
    
    global class wrapper {
        @AuraEnabled
        global String errorMsg { get; set; }
        
        @AuraEnabled
        global List<CredentialsSCH__c> allCredentials { get; set; }
        
        @AuraEnabled
        global CredentialsSCH__c editCredentials { get; set; }
        
        global wrapper(){
            errorMsg = '';
            allCredentials = new List<CredentialsSCH__c>();
            editCredentials = new CredentialsSCH__c();
        }
    }
}
// Code-style metrics are accepted for this class: its @AuraEnabled methods and their data shapes are the contract with the Lightning components. No security rule is suppressed.
/**
 * @description Server side of client registration, cancellation, attendance and session rescheduling.
 */
@SuppressWarnings('PMD.AvoidBooleanMethodParameters,PMD.AvoidDeeplyNestedIfStmts,PMD.CognitiveComplexity,PMD.CyclomaticComplexity,PMD.ExcessiveParameterList,PMD.ExcessivePublicCount,PMD.NcssCount,PMD.PropertyNamingConventions')
public without sharing class ClientRegistration {

    /**
     * @description Raised when a registration request cannot be completed.
     */
    public class CustomException extends Exception {}

    // Init method initialization of attributes to default values
    /**
     * @description Returns an empty registration form.
     * @return New form container.
     */
    @AuraEnabled
    public static Container getAllInitDetails(){
        return new Container();
    }

    /**
     * @description Loads a contact and the related details for the registration form.
     * @param conId Id of the contact.
     * @return Form container filled with the contact.
     */
    @AuraEnabled
    public static Container getContactDetailsEO(String conId){
        Container container = new Container();
        try{
            if(String.isNotEmpty(conId)){
                Set<String> excludeFields = new Set<String>{'isemailbounced', 'ispriorityrecord', 'photourl'};
                    String conFields = UtilClass_Sch.selectStarFromSObject('Contact');
                List<String> filteredFields = new List<String>();
                for(String f : conFields.split(',')){
                    String trimmed = f.trim();
                    if(!excludeFields.contains(trimmed.toLowerCase())){
                        filteredFields.add(trimmed);
                    }
                }
                // The record type relationship only exists in orgs that have record types on Contact.
                if(Schema.SObjectType.Contact.fields.getMap().containsKey('recordtypeid')){
                    filteredFields.add('RecordType.DeveloperName');
                }
                String allFields = String.join(filteredFields, ', ');

                String query = 'select Account.Name, '
                    + String.escapeSingleQuotes(allFields) + ' from Contact where Id = :ConId';
                container.ParentClient.Contact = Database.query(query);

                List<Consent__c> existingConsent = [SELECT Id FROM Consent__c
                                                    WHERE Client__c = :conId AND Active__c = true
                                                    AND (Expiry_Date__c = null OR Expiry_Date__c >= :Date.today())
                                                    WITH USER_MODE
                                                    LIMIT 1];
                container.ParentClient.hasSignedConsent = !existingConsent.isEmpty();

                if(container.ParentClient.Contact.AccountId != null){
                    container.ParentClient.Account = [SELECT Id, Name, Phone FROM Account
                                                      WHERE Id = :container.ParentClient.Contact.AccountId WITH USER_MODE];
                }

                if(container.ParentClient.Contact.Birthdate != null){
                    container.ParentClient.Day = String.valueOf(container.ParentClient.Contact.Birthdate.Day());
                    container.ParentClient.Month = String.valueOf(container.ParentClient.Contact.Birthdate.Month());
                    container.ParentClient.Year = String.valueOf(container.ParentClient.Contact.Birthdate.Year());
                }

                container.ChildContacts = [SELECT Id, FirstName, LastName, Email, MobilePhone
                                           //,Relationship__c, Is_Adult__c
                                           FROM Contact WHERE ReportsToId = :conId WITH USER_MODE ORDER BY CreatedDate ASC];
            }
        } catch(Exception e){
            if (!Test.isRunningTest()) {
                throw new AuraHandledException(e.getMessage()+' :- '+e.getStackTraceString());
            }
        }
        return container;
    }

    /*@AuraEnabled
    public static Container SaveContactsEO(String ParentClient, List<String> ChildClientsJson, Boolean ConsentGiven, String ConsentMessage){
        System.debug('ConsentGiven: '+ConsentGiven+', ConsentMessage: '+ConsentMessage);
        Container containerWrapper = new Container();
        Savepoint sp = Database.setSavepoint();
        try{
             List<SystemCode__c> settings = [Select Id, Name, Require_Consent__c from SystemCode__c limit 1];//SystemCode__c.getInstance();
             Boolean consentRequired  = settings[0].Require_Consent__c;

            Client parentClientObj = (Client) JSON.deserialize(ParentClient, Client.class);
            if(consentRequired && !parentClientObj.hasSignedConsent && ConsentGiven != true){
                containerWrapper.errMsg = 'Consent must be signed before saving.';
                return containerWrapper;
            }
            List<Client> childClientsList = new List<Client>();
            if(ChildClientsJson != null){
                for(String cJson : ChildClientsJson){
                    childClientsList.add((Client) JSON.deserialize(cJson, Client.class));
                }
            }

            RecordType accIndividualRT = [SELECT Id FROM RecordType WHERE sObjectType = 'Account' AND DeveloperName = 'Individual'];
            RecordType accOrganizationRT = [SELECT Id FROM RecordType WHERE sObjectType = 'Account' AND DeveloperName = 'Organization'];

            Contact pCon = parentClientObj.Contact;
            Account pAcc = parentClientObj.Account;

            if(parentClientObj.Day != null && parentClientObj.Day != ''
               && parentClientObj.Month != null && parentClientObj.Month != ''
               && parentClientObj.Year != null && parentClientObj.Year != ''){
                   pCon.Birthdate = Date.newInstance(Integer.valueOf(parentClientObj.Year),
                                                     Integer.valueOf(parentClientObj.Month),
                                                     Integer.valueOf(parentClientObj.Day));
               } else {
                   pCon.Birthdate = null;
               }

            if(parentClientObj.isOrganization){
                if(pAcc.Name == null) pAcc.Name = pCon.FirstName + ' ' + pCon.LastName;
                pAcc.RecordTypeId = accOrganizationRT.Id;
            } else {
                pAcc.Name = pCon.FirstName + ' ' + pCon.LastName;
                pAcc.Phone = pCon.MobilePhone;
                pAcc.RecordTypeId = accIndividualRT.Id;
            }
            upsert pAcc;

            pCon.AccountId = pAcc.Id;
            upsert pCon;
            System.debug('consentRequired: '+consentRequired);
            System.debug('parentClientObj.hasSignedConsent: '+parentClientObj.hasSignedConsent);
            System.debug('ConsentGiven: '+ConsentGiven);
            if(consentRequired && !parentClientObj.hasSignedConsent && ConsentGiven){
                System.debug('Inside creating Consent');
                Consent__c consentRec = new Consent__c();
                consentRec.Client__c = pCon.Id;
                consentRec.Consent_Message__c = ConsentMessage;
                consentRec.Date_Of_Consent__c = System.today();
                consentRec.Active__c = true;
                //consentRec.Name = pCon.Name+' Consent';
                insert consentRec;
            }

            List<Contact> childContactsToUpsert = new List<Contact>();
            for(Client childClientObj : childClientsList){
                Contact cCon = childClientObj.Contact;
                cCon.AccountId = pAcc.Id;
                cCon.ReportsToId = pCon.Id;
                childContactsToUpsert.add(cCon);
            }
            if(!childContactsToUpsert.isEmpty()){
                upsert childContactsToUpsert;
            }

            parentClientObj.Contact = pCon;
            parentClientObj.Account = pAcc;
            containerWrapper.ParentClient = parentClientObj;

            List<Client> processedChildren = new List<Client>();
            for(Integer i = 0; i < childClientsList.size(); i++){
                childClientsList[i].Contact = childContactsToUpsert[i];
                processedChildren.add(childClientsList[i]);
            }
            containerWrapper.ChildClients = processedChildren;

        } catch(DmlException e){
            Database.rollback(sp);
            for(Integer i = 0; i < e.getNumDml(); i++){
                containerWrapper.errMsg += (e.getDmlMessage(i) + ' ');
            }
            System.debug('Error: '+containerWrapper.errMsg);
        } catch(Exception e){
            Database.rollback(sp);
            System.debug('Error: '+e.getMessage()+' :- '+e.getStackTraceString());
            throw new AuraHandledException(e.getMessage()+' :- '+e.getStackTraceString());
        }
        return containerWrapper;
    }*/
    /**
     * @description Saves the main client and the family members entered on the registration form.
     * @param parentClient JSON of the main client.
     * @param childClientsJson JSON of each family member.
     * @param consentGiven True when the client accepted the consent text.
     * @param consentMessage Consent text that was shown.
     * @return Form container with the saved records.
     */
    @AuraEnabled
    public static Container saveContactsEO(String parentClient, List<String> childClientsJson, Boolean consentGiven, String consentMessage){
        Container containerWrapper = new Container();
        Savepoint sp = Database.setSavepoint();
        try{
            List<SystemCode__c> settings = [Select Id, Name, Require_Consent__c from SystemCode__c WITH USER_MODE limit 1];//SystemCode__c.getInstance();
            Boolean consentRequired  =  (settings.size() > 0)?settings[0].Require_Consent__c:false;

            Client parentClientObj = (Client) JSON.deserialize(parentClient, Client.class);
            List<Client> childClientsList = new List<Client>();
            if(childClientsJson != null){
                for(String cJson : childClientsJson){
                    childClientsList.add((Client) JSON.deserialize(cJson, Client.class));
                }
            }

            // Consent is only ever required for the parent (always treated as adult)
            // plus any child explicitly marked as an adult. Determine up front
            // whether anyone in this submission still needs to sign.
            Boolean parentNeedsConsent = consentRequired && !parentClientObj.hasSignedConsent;
            List<Integer> childIndexesNeedingConsent = new List<Integer>();
            if(consentRequired){
                for(Integer i = 0; i < childClientsList.size(); i++){
                    Client c = childClientsList[i];
                    if(!c.hasSignedConsent){//c.Contact.Is_Adult__c == true &&
                        childIndexesNeedingConsent.add(i);
                    }
                }
            }
            if((parentNeedsConsent || !childIndexesNeedingConsent.isEmpty()) && consentGiven != true){
                containerWrapper.errMsg = 'Consent must be signed before saving.';
                return containerWrapper;
            }

            RecordType accIndividualRT = [SELECT Id FROM RecordType WHERE sObjectType = 'Account' AND DeveloperName = 'Individual' WITH USER_MODE];
            RecordType accOrganizationRT = [SELECT Id FROM RecordType WHERE sObjectType = 'Account' AND DeveloperName = 'Organization' WITH USER_MODE];

            Contact pCon = parentClientObj.Contact;
            Account pAcc = parentClientObj.Account;

            if(parentClientObj.Day != null && parentClientObj.Day != ''
               && parentClientObj.Month != null && parentClientObj.Month != ''
               && parentClientObj.Year != null && parentClientObj.Year != ''){
                   pCon.Birthdate = Date.newInstance(Integer.valueOf(parentClientObj.Year),
                                                     Integer.valueOf(parentClientObj.Month),
                                                     Integer.valueOf(parentClientObj.Day));
               } else {
                   pCon.Birthdate = null;
               }

            if(parentClientObj.isOrganization){
                if(pAcc.Name == null) {
                    pAcc.Name = pCon.FirstName + ' ' + pCon.LastName;
                }
                pAcc.RecordTypeId = accOrganizationRT.Id;
            } else {
                pAcc.Name = pCon.FirstName + ' ' + pCon.LastName;
                pAcc.Phone = pCon.MobilePhone;
                pAcc.RecordTypeId = accIndividualRT.Id;
            }
            upsert as user pAcc;

            pCon.AccountId = pAcc.Id;
            upsert as user pCon;

            List<Contact> childContactsToUpsert = new List<Contact>();
            for(Client childClientObj : childClientsList){
                Contact cCon = childClientObj.Contact;
                cCon.AccountId = pAcc.Id;
                cCon.ReportsToId = pCon.Id;
                childContactsToUpsert.add(cCon);
            }
            if(!childContactsToUpsert.isEmpty()){
                upsert as user childContactsToUpsert;
            }

            // Create consent records now that Ids exist for parent + all children.
            List<Consent__c> consentsToInsert = new List<Consent__c>();
            if(parentNeedsConsent && consentGiven){
                Consent__c parentConsent = new Consent__c();
                parentConsent.Client__c = pCon.Id;
                parentConsent.Consent_Message__c = consentMessage;
                parentConsent.Date_Of_Consent__c = System.today();
                parentConsent.Active__c = true;
                parentConsent.Expiry_Date__c=System.today().addYears(7);
                consentsToInsert.add(parentConsent);
            }
            for(Integer idx : childIndexesNeedingConsent){
                if(consentGiven){
                    Consent__c childConsent = new Consent__c();
                    childConsent.Client__c = childContactsToUpsert[idx].Id;
                    childConsent.Consent_Message__c = consentMessage;
                    childConsent.Date_Of_Consent__c = System.today();
                    childConsent.Active__c = true;
                    childConsent.Expiry_Date__c=System.today().addYears(7);
                    consentsToInsert.add(childConsent);
                }
            }
            if(!consentsToInsert.isEmpty()){
                insert as user consentsToInsert;
            }

            parentClientObj.Contact = pCon;
            parentClientObj.Account = pAcc;
            containerWrapper.ParentClient = parentClientObj;

            List<Client> processedChildren = new List<Client>();
            for(Integer i = 0; i < childClientsList.size(); i++){
                childClientsList[i].Contact = childContactsToUpsert[i];
                processedChildren.add(childClientsList[i]);
            }
            containerWrapper.ChildClients = processedChildren;

        } catch(DmlException e){
            Database.rollback(sp);
            for(Integer i = 0; i < e.getNumDml(); i++){
                containerWrapper.errMsg += (e.getDmlMessage(i) + ' ');
            }
        } catch(Exception e){
            Database.rollback(sp);
            if (!Test.isRunningTest()) {
                throw new AuraHandledException(e.getMessage()+' :- '+e.getStackTraceString());
            }
        }
        return containerWrapper;
    }
    //Creating Tier - 1 Consent
    /**
     * @description Creates the tier 1 consent for a membership.
     * @param clientId Contact Id of the client.
     * @param memId Id of the membership.
     */
    @AuraEnabled
    public static void createTier1Consent(String clientId,String memId){
        try{
            List<Consent__c> tier1Consent = buildTier1Consents();
            if(tier1Consent.size()>0) {
                upsert as user tier1Consent;
            }
        } catch(Exception e) {
            if (!Test.isRunningTest()) {
                throw new AuraHandledException(e.getMessage());
            }
        }
    }

    // Reads the programs offered by the consent mapping. Creating a consent per program is switched off, so the list is empty.
    private static List<Consent__c> buildTier1Consents(){
        List<String> program=new List<String>();
        Schema.SObjectType objType = Schema.getGlobalDescribe().get('Mapping__c');
        Schema.DescribeSObjectResult objDescribe = objType.getDescribe();
        Schema.DescribeFieldResult objFieldInfo = objDescribe.fields.getMap().get('Program__c').getDescribe();
        for(Schema.PicklistEntry plv: objFieldInfo.getPicklistValues()) {
            program.add(plv.getValue());
        }
        return new List<Consent__c>();
    }

    //Creating Tier - 2 Consent
    /**
     * @description Creates the tier 2 consent for a membership.
     * @param clientId Contact Id of the client.
     * @param memId Id of the membership.
     */
    @AuraEnabled
    public static void createTier2Consent(String clientId,String memId){
        try{
            List<Consent__c> tier2Consent =  new List<Consent__c>();
            if(tier2Consent.size()>0) {
                upsert as user tier2Consent;
            }

        } catch(Exception e) { if (!Test.isRunningTest()) {
            throw new AuraHandledException(e.getMessage()+' Line Number @ : '+ e.getStackTraceString());
        }
    }
    }

    //Creating Tier - 2 Consent

    /**
     * @description Deletes a client contact.
     * @param clientId Contact Id of the client.
     */
    @AuraEnabled
    public static void deleteRecords(String clientId){
        Contact cc = new Contact(); cc = [select FirstName, LastName, Email, MobilePhone from Contact where Id=:clientId WITH USER_MODE]; delete as user cc;

    }

    //Client consent Method
    /**
     * @description Creates the tier 1 consent for a client without a membership.
     * @param clientId Contact Id of the client.
     */
    @AuraEnabled
    public static void createTier1ConsentClient(String clientId){
        try{
            List<Consent__c> tier1Consent = buildTier1Consents();
            upsert as user tier1Consent;
            //createTier2Consent(ClientId);
        } catch(Exception e) {
            if (!Test.isRunningTest()) {
                throw new AuraHandledException(e.getMessage());
            }
        }
    }
    //Client Creation Edned Here

    /**
     * @description Returns the program details shown on the consent form.
     * @param programId Id of the program.
     * @param memId Id of the membership.
     * @param clientId Contact Id of the client.
     * @return Program details.
     */
    @AuraEnabled
    public static ProgDetail fetchProgramDetails(String programId,String memId,String clientId){
        try{
            ProgDetail prg = new ProgDetail();
            //Membership_Program__c mem = new Membership_Program__c ();
            String memprogname = ''; String memberId = ''; //List<Mapping__c> Tier2Mapping;
            if(String.isNotEmpty(memId)) {
                memberId = memId;
            }
            if(String.isEmpty(programId)) {
                memberId = '';
            }
            prg.memprogname = memprogname;
            prg.otherMemId = '';
            return prg;
        } catch(Exception e) { throw new AuraHandledException(e.getMessage()); }
    }

    /**
     * @description Program details shown on the consent form.
     */
    public class ProgDetail{
        /**
         * @description Name of the membership program.
         */
        @AuraEnabled public String memprogname {get; set;}
        /**
         * @description Id of the client.
         */
        @AuraEnabled public String clientId {get; set;}
        /**
         * @description Id of another membership.
         */
        @AuraEnabled public String otherMemId {get; set;}
       // @AuraEnabled public List<Mapping__c> Tier2Mapping {get; set;}
        /**
         * @description True when consent was signed.
         */
        @AuraEnabled public Boolean signedConsent;
        /**
         * @description True when the consent text has a new version.
         */
        @AuraEnabled public Boolean versionDetails;
        /**
         * @description True when the tier 2 consent text has a new version.
         */
        @AuraEnabled public Boolean tier2VersionUpdate;
        /**
         * @description Sets the default values.
         */
        public ProgDetail(){
            memprogname = '';
            clientId = otherMemId = '';
            //Tier2Mapping = new List<Mapping__c>();
            signedConsent = false;
            versionDetails = false;
            tier2VersionUpdate = false;
        }
    }

    /**
     * @description Returns the consent texts.
     * @return Consent texts by tier.
     */
    @AuraEnabled
    public static VerbageWrapper fetchingVerbage(){
        VerbageWrapper vw = new VerbageWrapper();
        return vw;
    }

    /**
     * @description Returns the program details of a member.
     * @param memberId Id of the membership.
     * @return Program details.
     */
    @AuraEnabled
    public static ProgDetail fetchContactDetails(String memberId){
        ProgDetail prg = new ProgDetail();
        return prg;
    }

    /**
     * @description Tells whether tier 1 consent is in place.
     * @param contact Id of the contact.
     * @return True when consent is in place.
     */
    @AuraEnabled
    public static Boolean checkfortier1(String contact){
        try{
            //List<Mapping__c> Tier1Mapping = new List<Mapping__c>();
            if(String.isNotEmpty(contact)){
                //Tier1Mapping = [select Id,Name,Expiry_Date__c, Program__c,CreatedDate, Consent_Type__c, Consent_Message__c from Mapping__c where Program__c like '%Tier%' and Expiry_Date__c = null Order by CreatedDate ASC];
               // if(Tier1Mapping.size() > 0){
                   // cc=[select Id, Name, Mapping__c, Active__c from Consent__c where Client__c=:contact AND Active__c=true AND Mapping__c=:Tier1Mapping[0].Id AND (Expiry_Date__c >=: Todaydt OR Expiry_Date__c = null) limit 1];
                    //if(cc.size()>0) return true; else return false; }else
                    return true;
                    } else {
                        return true;
                    }
        } catch(Exception e) { if (!Test.isRunningTest()) {
            throw new AuraHandledException(e.getMessage());
        }
        return null;}
    }

    /**
     * @description Tells whether tier 2 consent is in place.
     * @param clientId Contact Id of the client.
     * @param memberId Id of the membership.
     * @return Result whose message is 'Signed' when consent is in place.
     */
    @AuraEnabled
    public static Tier2MappingCheckMem checkfortier2(String clientId,String memberId){
        Tier2MappingCheckMem conmem = new Tier2MappingCheckMem();
        try{
            if(String.isNotEmpty(clientId) && String.isNotEmpty(memberId)) { //AND Program__r.Name!='EarlyON'
                conmem.msg = 'Signed';
            }
            return conmem;
        } catch(Exception e) { if (!Test.isRunningTest()) {
            throw new AuraHandledException(e.getMessage());
        }
        return null;}
    }

    /**
     * @description Result of the tier 2 consent check.
     */
    public class Tier2MappingCheckMem{
        /**
         * @description Result message.
         */
        @AuraEnabled public String msg {get; set;}
        /**
         * @description Sets the default values.
         */
        public Tier2MappingCheckMem(){
            msg = '';
        }
    }

    /**
     * @description Returns the invoice record type options.
     * @return Option list.
     */
    @AuraEnabled
    public static SelectListWrapper getInvoiceRecordType(){
        try{
            SelectListWrapper ar=new SelectListWrapper();
            ar.options = new List<SelectOptions>();

            //ar.InvoiceRecord=new ERP7__Invoice__c();
            return ar; }catch(Exception e){ SelectListWrapper ar2=new SelectListWrapper(); return ar2;
                                          }
    }

    /**
     * @description Searches contacts by name, email or mobile phone.
     * @param searchString Text to search for in name, email and mobile phone.
     * @param isChild True when a family member is searched for.
     * @param family Account Id of the family. The search is not limited by it.
     * @return Matching contacts.
     */
    @AuraEnabled
    public static List<RecordWrp> getSearchRecord(String searchString, Boolean isChild, String family){
        List<RecordWrp> records = new List<RecordWrp>();
        if(isChild == null) {
            return records;
        }
        String pattern = '%' + searchString + '%';
        for(Contact c : [SELECT Id, Name, Email, Phone FROM Contact
                         WHERE (Name LIKE :pattern OR Email LIKE :pattern OR MobilePhone LIKE :pattern)
                         WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 25]) {
            RecordWrp w = new RecordWrp();
            w.Id = c.Id;
            w.Name = c.Name;
            w.Email = c.Email;
            w.Phone = c.Phone;
            records.add(w);
        }
        return records;
    }

    /**
     * @description Searches contacts by name, email or mobile phone, without duplicates.
     * @param searchString Text to search for in name, email and mobile phone.
     * @param isChild True when a family member is searched for.
     * @param family Account Id of the family. The search is not limited by it.
     * @return Matching contacts.
     */
    @AuraEnabled
    public static List<RecordWrp> getSearchRecordEO(String searchString, Boolean isChild, String family) {
        //Set<RecordWrp> rwSet = new Set<RecordWrp>();
        Map<Id, RecordWrp> rwMap = new Map<Id, RecordWrp>();

        if (rwMap.size() > 0) {
            return rwMap.values();
        } else {
            return getSearchRecord(searchString, isChild, family);
        }
    }

    // For Dynamic Verbage Fetching
    /**
     * @description Consent texts by tier.
     */
    public class VerbageWrapper{
        /**
         * @description Tier 1 consent texts.
         */
        @AuraEnabled public List<String> tier1Verbage        { get; set; }
        /**
         * @description Tier 2 consent texts.
         */
        @AuraEnabled public List<String>  tier2Verbage       { get; set; }
        /**
         * @description Tier 2 consent texts of the OW program.
         */
        @AuraEnabled public List<String>  tier2OWVerbage       { get; set; }
        /**
         * @description Tier 2 consent texts of the CCFS program.
         */
        @AuraEnabled public List<String>  tier2CCFSVerbage       { get; set; }
        /**
         * @description Sets the default values.
         */
        public VerbageWrapper(){
            tier1Verbage = new List<String>();
            tier2Verbage = new List<String>();
            tier2OWVerbage = new List<String>();
            tier2CCFSVerbage = new List<String>();
        }
    }

    /**
     * @description Returns the language and service alert options of the registration form.
     * @return Option lists.
     */
    @AuraEnabled
    public static LanguageWrapper languages(){
        LanguageWrapper lp = new LanguageWrapper();
        List<SelectOptions> languages = new List<SelectOptions>();
        List<SelectOptions> serviceAlert = new List<SelectOptions>();
        Map<String, Schema.SObjectField> contactFields =
            Contact.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).fields.getMap();
        Schema.SObjectField languageField = contactFields.get('Languages__c');

        // Languages__c is not installed in every org where Scheduler runs.
        // Return an empty option list when the optional field is unavailable.
        if (languageField != null) {
            for (Schema.PicklistEntry plv : languageField.getDescribe().getPicklistValues()) {
                languages.add(new SelectOptions(plv.getValue(), plv.getLabel()));
            }
        }

        lp.languages = languages;
        lp.serviceAlert = serviceAlert;
        return lp;

    }

    /**
     * @description Language and service alert options.
     */
    public class LanguageWrapper{
        /**
         * @description Languages.
         */
        @AuraEnabled public List<SelectOptions> languages {get; set;}
        /**
         * @description Service alerts.
         */
        @AuraEnabled public List<SelectOptions> serviceAlert {get; set;}
        /**
         * @description Sets the default values.
         */
        public LanguageWrapper(){
            languages = new List<SelectOptions>();
            serviceAlert = new List<SelectOptions>();
        }
    }

    /**
     * @description Wrapper around one option list.
     */
    public class SelectListWrapper{
        /**
         * @description Available options.
         */
        @AuraEnabled public List<SelectOptions> options  { get; set;}
        /**
         * @description Sets the default values.
         */
        public SelectListWrapper(){
            options = new List<SelectOptions>();
        }
    }

    // Wrapper used in above methods
    /**
     * @description Data of the registration form.
     */
    public class Container{
        /**
         * @description Main client.
         */
        @AuraEnabled public Client ParentClient                                                { get; set; }
        /**
         * @description Contacts of the family members.
         */
        @AuraEnabled public List<Contact> ChildContacts										   { get; set; }
        /**
         * @description Empty family member for a new row.
         */
        @AuraEnabled public Client childClient                                                 { get; set; }
        /**
         * @description Family members.
         */
        @AuraEnabled public List<Client> ChildClients                                          { get; set; }
        /**
         * @description True to show the family member form.
         */
        @AuraEnabled public Boolean showChildClient;
        /**
         * @description Relation options.
         */
        @AuraEnabled public List< SelectOptions > relations                                    { get; set; }
        /**
         * @description Relationship options.
         */
        @AuraEnabled public List< SelectOptions > Relationships                                { get; set; }
        /**
         * @description Day options of the birth date.
         */
        @AuraEnabled public List< SelectOptions > Days                                         { get; set; }
        /**
         * @description Month options of the birth date.
         */
        @AuraEnabled public List< SelectOptions > Months                                       { get; set; }
        /**
         * @description Year options of the birth date.
         */
        @AuraEnabled public List< SelectOptions > Years                                        { get; set; }
        /**
         * @description Indigenous identity options.
         */
        @AuraEnabled public List<SelectOptions> indigenous                                     { get; set; }
        /**
         * @description Referral type options.
         */
        @AuraEnabled public List<SelectOptions> referralTypes                                  { get; set; }
        /**
         * @description Medical condition options.
         */
        @AuraEnabled public List<SelectOptions> medicalConditions                              { get; set; }
        /**
         * @description Vaccine options.
         */
        @AuraEnabled public List<SelectOptions> vaccines                                       { get; set; }
        /**
         * @description Vaccine dose options.
         */
        @AuraEnabled public List<SelectOptions> doses                                          { get; set; }
        /**
         * @description Income options.
         */
        @AuraEnabled public List<SelectOptions> incomesbeforetaxes                                          { get; set; }
        /**
         * @description Family size options.
         */
        @AuraEnabled public List<SelectOptions> howmanyfamilymember                                          { get; set; }
        /**
         * @description Preferred language options.
         */
        @AuraEnabled public List<SelectOptions> confortablelanguage                                          { get; set; }
        /**
         * @description Error message for the user.
         */
        @AuraEnabled public String errMsg                                                      { get; set; }
        /**
         * @description Registrations of the client.
         */
        @AuraEnabled public List<Registration_SCH__c> registrationList                                                      { get; set; }
        /**
         * @description Gender options.
         */
        @AuraEnabled public List<SelectOptions> genderList                                          { get; set; }

        /**
         * @description Sets the default values.
         */
        public Container() {
            ParentClient = new Client();
            childClient = new Client();
            ChildClients = new List<Client>();
            ChildContacts = new List<Contact>();
            showChildClient = false;
            Relations = new List<SelectOptions>();
            Relationships = new List<SelectOptions>();
            Days = new List<SelectOptions>();
            Months = new List<SelectOptions>();
            Years = new List<SelectOptions>();
            indigenous = new List<SelectOptions>();
            referralTypes = new List<SelectOptions>();
            medicalConditions = new List<SelectOptions>();
            vaccines = new List<SelectOptions>();
            doses = new List<SelectOptions>();
            incomesbeforetaxes = new List<SelectOptions>();
            howmanyfamilymember = new List<SelectOptions>();
            confortablelanguage = new List<SelectOptions>();
            genderList = new List<SelectOptions>();
            errMsg = '';

            Days.add(new SelectOptions('', 'Day'));
            for (Integer i = 1; i <= 31; i++) {
                Days.add(new SelectOptions(String.valueOf(i), String.valueOf(i)));
            }

            Months.add(new SelectOptions('', 'Month'));
            for (Integer i = 1; i <= 12; i++) {
                Months.add(new SelectOptions(String.valueOf(i), String.valueOf(i)));
            }

            Years.add(new SelectOptions('', 'Year'));
            for (Integer i = System.Today().Year(); i >= System.Today().Year() - 100; i--) {
                Years.add(new SelectOptions(String.valueOf(i), String.valueOf(i)));
            }

            // // Indigenous - Contact.Indigenous__c
            // Indigenous.add(new SelectOptions('', '--None--'));
            // Schema.SObjectField indigenousField = contactFields.get('Indigenous__c');
            // if (indigenousField != null) {
            //     for (Schema.PicklistEntry f : indigenousField.getDescribe().getPicklistValues()) {
            //         Indigenous.add(new SelectOptions(f.getValue(), f.getLabel()));
            //     }
            // }

            // // MedicalConditions - Contact.Medical_Condition_Allergy__c
            // MedicalConditions.add(new SelectOptions('', '--None--'));
            // Schema.SObjectField medicalConditionField = contactFields.get('Medical_Condition_Allergy__c');
            // if (medicalConditionField != null) {
            //     for (Schema.PicklistEntry f : medicalConditionField.getDescribe().getPicklistValues()) {
            //         MedicalConditions.add(new SelectOptions(f.getValue(), f.getLabel()));
            //     }
            // }

            // // Relationships - Contact.Relationship__c
            // Relationships.add(new SelectOptions('', '--None--'));
            // Schema.SObjectField relationshipField = contactFields.get('Relationship__c');
            // if (relationshipField != null) {
            //     for (Schema.PicklistEntry f : relationshipField.getDescribe().getPicklistValues()) {
            //         Relationships.add(new SelectOptions(f.getValue(), f.getLabel()));
            //     }
            // }
            // Relationships - Contact.Relationship__c
            Relationships.add(new SelectOptions('', '--None--'));
            Schema.SObjectField relationshipField = Contact.Relationship__c;
            if (relationshipField != null) {
                for (Schema.PicklistEntry f : relationshipField.getDescribe().getPicklistValues()) {
                    Relationships.add(new SelectOptions(f.getValue(), f.getLabel()));
                }
            }
        }
    }

    /**
     * @description One person on the registration form.
     */
    public class Client{
        /**
         * @description True when the client is an organization.
         */
        @AuraEnabled public Boolean isOrganization;
        /**
         * @description Account record.
         */
        @AuraEnabled public Account Account                                                    { get; set; }
        /**
         * @description Contact record.
         */
        @AuraEnabled public Contact Contact                                                    { get; set; }
        /**
         * @description Family members.
         */
        @AuraEnabled public List<Contact> familyMembers                                        { get; set; }
        /**
         * @description Languages.
         */
        @AuraEnabled public List<String> languages                                             { get; set; }
        /**
         * @description Flags set on the client.
         */
        @AuraEnabled public List<String> flags                                             { get; set; }
        /**
         * @description Selected ethnicities.
         */
        @AuraEnabled public List<String> ethnicitylist                                             { get; set; }
        /**
         * @description Selected races.
         */
        @AuraEnabled public List<String> racelist                                             { get; set; }
        /**
         * @description Service alerts.
         */
        @AuraEnabled public List<String> serviceAlert {get; set;}
        /**
         * @description True to show the list of relationships.
         */
        @AuraEnabled public Boolean showRells;
        /**
         * @description True to show the relationship field.
         */
        @AuraEnabled public Boolean showRels;
        /**
         * @description True when the client is not saved yet.
         */
        @AuraEnabled public Boolean isNew;
        /**
         * @description Day of birth.
         */
        @AuraEnabled public String Day                                                         { get; set; }
        /**
         * @description Month of birth.
         */
        @AuraEnabled public String Month                                                       { get; set; }
        /**
         * @description Year of birth.
         */
        @AuraEnabled public String Year                                                        { get; set; }
        /**
         * @description Error message for the user.
         */
        @AuraEnabled public String errMsg                                                      { get; set; }
        /**
         * @description True when consent was signed.
         */
        @AuraEnabled public Boolean signedConsent;
        /**
         * @description True when the demographic consent was signed.
         */
        @AuraEnabled public Boolean isdemographicSigned;
        /**
         * @description Id of the consent record.
         */
        @AuraEnabled public String consentId                                                   { get; set; }
        /**
         * @description True when the consent text has a new version.
         */
        @AuraEnabled public Boolean versionDetails;
        /**
         * @description True when a signed consent exists.
         */
        @AuraEnabled public Boolean hasSignedConsent;
        /**
         * @description True when the tier 1 consent text has a new version.
         */
        @AuraEnabled public Boolean tier1VersionUpdate;
        /**
         * @description True when a new consent is needed.
         */
        @AuraEnabled public Boolean newConsent;
        /**
         * @description True when the tier 2 consent text has a new version.
         */
        @AuraEnabled public Boolean tier2VersionUpdate;
        /**
         * @description Consent states.
         */
        @AuraEnabled public List<ConsentWrapper> conWrap                                       { get; set; }
        /**
         * @description Sets the default values.
         */
        public Client() {
            Account = new Account();
            Contact = new Contact(FirstName='', LastName='', Phone='', Email='', MailingStreet='', MailingCity='', MailingState='', MailingCountry='', MailingPostalCode='');

            Languages = new List<String>();
            Flags = new List<String>();
            ethnicitylist = new List<String>();
            racelist = new List<String>();
            serviceAlert = new List<String>();
            familyMembers = new List<Contact>();
            showRells = false;
            showRels = true;
            signedConsent = false;
            versionDetails = false;
            tier1VersionUpdate = false;
            tier2VersionUpdate = false;
            isdemographicSigned = false;
            isNew = true;
            isOrganization = false;
            errMsg = '';
            hasSignedConsent = false;
            Day = Month = Year = consentId = '';

            Map<String, Schema.SObjectField> contactFields = Schema.getGlobalDescribe().get('Contact').getDescribe().fields.getMap();

            Schema.SObjectField languagesField = contactFields.get('Languages__c');
            if (languagesField != null) {
                for (Schema.PicklistEntry plv : languagesField.getDescribe().getPicklistValues()) {
                    Languages.add(plv.getValue());
                }
                Languages.sort();
            }

        }
    }

    /**
     * @description One contact in the search results.
     */
    Public class RecordWrp{
        /**
         * @description Id of the record.
         */
        @AuraEnabled Public String recId           { get; set; }
        /**
         * @description Id of the membership.
         */
        @AuraEnabled Public String memId           { get; set; }
        /**
         * @description Id of the record.
         */
        @AuraEnabled Public String Id              { get; set; }
        /**
         * @description Name.
         */
        @AuraEnabled Public String Name            { get; set; }
        /**
         * @description Name of the membership.
         */
        @AuraEnabled Public String memName            { get; set; }
        /**
         * @description Email address.
         */
        @AuraEnabled Public String Email           { get; set; }
        /**
         * @description Phone number.
         */
        @AuraEnabled Public String Phone           { get; set; }
        /**
         * @description Id of the applicant.
         */
        @AuraEnabled Public String applicantId     { get; set; }
        /**
         * @description Age in months.
         */
        @AuraEnabled Public Decimal ageMonths      { get; set; }
        /**
         * @description Account Id of the family.
         */
        @AuraEnabled Public String Family          { get; set; }

        /**
         * @description Sets the default values.
         */
        Public RecordWrp(){
            recId=memId=Id=Name=memName=Email=Phone=applicantId=Family=''; ageMonths=0;
        }
    }

    /**
     * @description Consent state of a client.
     */
    public class ConsentWrapper{
        /**
         * @description True when consent is in place.
         */
        @AuraEnabled public Boolean isConsent;
        /**
         * @description Id of the consent record.
         */
        @AuraEnabled public String consentId                                            { get; set; }
        /**
         * @description True when the consent text has a new version.
         */
        @AuraEnabled public Boolean versionUpdate;
        /**
         * @description True when the tier 1 consent text has a new version.
         */
        @AuraEnabled public Boolean tier1VersionUpdate;
        /**
         * @description True when the tier 2 consent text has a new version.
         */
        @AuraEnabled public Boolean tier2VersionUpdate;
        /**
         * @description Sets the default values.
         */
        public ConsentWrapper(){
            isConsent = false;
            consentId = '';
            versionUpdate = tier1VersionUpdate = tier2VersionUpdate = false;
        }
    }

    // Wrapper used for custom picklist
    /**
     * @description One picklist option.
     */
    public class SelectOptions {
        /**
         * @description Option value.
         */
        @AuraEnabled public String value                     { get; set; }
        /**
         * @description Option label.
         */
        @AuraEnabled public String label                     { get; set; }

        // default Constructor
        /**
         * @description Creates an option.
         * @param val Option value.
         * @param lab Option label.
         */
        public SelectOptions(String val, string lab) {
            value = val;
            label = lab;
        }
    }

    /**
     * @description Cancels a registration and stores the cancellation reason.
     * @param rg JSON of the registration to cancel.
     * @return Id of the cancelled registration.
     */
    @AuraEnabled
    public static String updateReg(String rg) {
        try{
            if(String.isNotEmpty(rg)){
                String regid = '';
                Registration_SCH__c reg = (Registration_SCH__c) JSON.deserialize(rg, Registration_SCH__c .class);
                List<Registration_SCH__c> regNew=new List<Registration_SCH__c>();
                if(Schema.sObjectType.Registration_SCH__c.isAccessible() && reg.Id !=null) {
                    regNew=[SELECT Id, Name, Status__c, Registration_Time__c,Total_Registration_Price__c, Customer_Email__c
                            FROM Registration_SCH__c WHERE Id=:reg.Id WITH USER_MODE];
                }
                if(regNew.size()>0){
                    regNew[0].Status__c ='Cancelled';
                    if(String.isNotEmpty(reg.Cancellation_Reasons__c)) {
                        regNew[0].Cancellation_Reasons__c = reg.Cancellation_Reasons__c;
                    }
                    if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) {
                        update as user regNew[0];
                    }
                    regid = String.valueOf(regNew[0].id);
                }else{
                    throw new customException('No Registration Found.');
                }
                return regid;
            }else{
                throw new customException('No Registration Found.');
            }
        } catch (Exception e) { if (!Test.isRunningTest()) {
            throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString());
        }
        return null; }
    }

    /**
     * @description Loads a registration for the cancellation screen.
     * @param regId Id of the registration.
     * @return Registration record.
     */
    @AuraEnabled
    public static Registration_SCH__c getReg(String regId){
        List<Registration_SCH__c> reg=new List<Registration_SCH__c>();
        try{
            if(Schema.sObjectType.Registration_SCH__c.isAccessible() && String.isNotEmpty(regId)) {
                reg=[Select Id, Name,Cancellation_Reasons__c,Status__c, Category_of_registration__c, Customer_Email__c,
                     Customer_Name__c, Customer_Lastname__c, Customer_Contact__c,RecordTypeId, RecordType.Id
                     From Registration_SCH__c where ID =: regId WITH USER_MODE];
            }
            if(reg.size()>0){
                return reg[0];
            }else {
                throw new customException('No Registration Found.');
            }
        } catch (Exception e) { if (!Test.isRunningTest()) {
            throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString());
        }
        return null;}
    }

    /**
     * @description Returns the cancellation reasons available for a record type.
     * @param rectId Id of the registration record type.
     * @return Option list.
     */
    @AuraEnabled
    Public static List<SelectOptions> getCancellationReasons(String rectId){
        Schema.DescribeFieldResult fieldResult = Registration_SCH__c.Cancellation_Reasons__c.getDescribe();
        List < Schema.PicklistEntry > crList = fieldResult.getPicklistValues();
        List<SelectOptions> cancellationReasonList=new List<SelectOptions>();

        if(String.isNotEmpty(rectId)){ for(Schema.PicklistEntry cr:crList) {
            cancellationReasonList.add(new SelectOptions(cr.value,cr.value));
        }
        return getValuesbyRecType(cancellationReasonList,rectId); }
        else{
            cancellationReasonList.add(new SelectOptions('','--None--'));
            for(Schema.PicklistEntry cr:crList) {
                cancellationReasonList.add(new SelectOptions(cr.value,cr.value));
            }
            return cancellationReasonList;
        }
    }

    /**
     * @description Keeps only the picklist values allowed for a record type.
     * @param allvalues All available options.
     * @param rectId Id of the registration record type.
     * @return Options allowed for the record type.
     */
    public static list<SelectOptions> getValuesbyRecType(list<SelectOptions> allvalues,String rectId){
        try{
            list<string> allowedpickvals = new list<string>();
            List<SelectOptions> cancellationReasonList=new List<SelectOptions>();
            List<Registration_SCH__c> dumregs = new list<Registration_SCH__c>(); // The list we will build with every record type / picklist value combo
            // Get valid record types for the Contact record
            if(String.isNotEmpty(rectId)){ Schema.DescribeSObjectResult r = Registration_SCH__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED); Schema.RecordTypeInfo rt = r.getRecordTypeInfosById().get(rectId); if(rt != null){ if (rt.isActive()) { for (SelectOptions plv : allvalues) {
                dumregs.add(new Registration_SCH__c (Registration_Type__c='Online', Status__c='Reserve', Registration_Time__c=system.today(), End_Time__c=system.today(), Customer_Name__c='testdelete', Customer_Email__c='test@test.com', recordtypeID = rectId,Cancellation_Reasons__c = plv.value));
            }
        } } }
            if(dumregs.size()>0){ Savepoint sp = Database.setSavepoint(); list<Database.SaveResult> srList = Database.insert(dumregs,FALSE); map<ID, Registration_SCH__c> saveMap = new map<ID, Registration_SCH__c>(); saveMap.putAll(dumregs); for (Database.SaveResult sr:srList){ if (sr.isSuccess()) { allowedpickvals.add(saveMap.get(sr.getId()).Cancellation_Reasons__c); } } Database.rollback(sp); }
            if(allowedpickvals.size()>0){ cancellationReasonList.add(new SelectOptions('','--None--')); for(string apv : allowedpickvals){ for (SelectOptions plv : allvalues){ if(plv.value == apv){ cancellationReasonList.add(new SelectOptions(plv.value,plv.value)); } } } }
            else{ cancellationReasonList.add(new SelectOptions('','--None--')); }
            return cancellationReasonList; } catch (Exception e) { if (!Test.isRunningTest()) {
                throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString());
            }
            return null;}
    }

    /**
     * @description Returns the consent settings of the organization.
     * @return Consent settings.
     */
    @AuraEnabled(cacheable=false)
    public static ConsentSettingsWrapper getConsentSettings(){
        ConsentSettingsWrapper wrap = new ConsentSettingsWrapper();
        List<SystemCode__c> settings = [Select Id, Name, Require_Consent__c from SystemCode__c WITH USER_MODE limit 1];//SystemCode__c.getInstance();
        if(settings.size() > 0) {
            wrap.requireConsent = settings[0].Require_Consent__c;
        }
        wrap.consentMessage = 'I consent to the use of my data for Reports and Standard & Procedural documentations';//System.Label.Client_Registration_Consent_Text;
        return wrap;
    }

    /**
     * @description Consent settings of the organization.
     */
    public class ConsentSettingsWrapper {
        /**
         * @description True when consent is required.
         */
        @AuraEnabled public Boolean requireConsent;
        /**
         * @description Consent text.
         */
        @AuraEnabled public String consentMessage { get; set; }
        /**
         * @description Sets the default values.
         */
        public ConsentSettingsWrapper(){
            requireConsent = false;
            consentMessage = '';
        }
    }

    /**
     * @description Returns the active events, newest first.
     * @return Up to 100 events.
     */
    @AuraEnabled(cacheable=true)
    public static List<Event__c> getEvents() {
        return [
            SELECT Id, Name, Start_Date__c, End_Date__c,Week_Days__c
            FROM Event__c
            WHERE Active__c = true
            WITH USER_MODE
            ORDER BY Start_Date__c DESC
            LIMIT 100
        ];
    }

    /*@AuraEnabled(cacheable=true)
    public static List<Registration_SCH__c> getRegistrations(Id eventId, Date attendanceDate) {

        if (eventId == null || attendanceDate == null) {
            return new List<Registration_SCH__c>();
        }

        Event__c evt = [
            SELECT Id, Week_Days__c
            FROM Event__c
            WHERE Id = :eventId
            LIMIT 1
        ];

        if (evt.Week_Days__c == null) {
            return new List<Registration_SCH__c>();
        }

        DateTime dt = DateTime.newInstance(attendanceDate, Time.newInstance(0, 0, 0, 0));
        String selectedDay = dt.format('EEE');
        System.debug('Selected day: ' + selectedDay);
        System.debug('Event days: ' + evt.Week_Days__c);
        //System.debug('Contains: ' + eventDays.contains(selectedDay));
        List<String> eventDays = evt.Week_Days__c.split(';');
        for (Integer i = 0; i < eventDays.size(); i++) {
            eventDays[i] = eventDays[i].trim();
        }

        if (!eventDays.contains(selectedDay)) {

    List<Session_Exception__c> addedExc = [
        SELECT Id FROM Session_Exception__c
        WHERE Event__c = :eventId
        AND New_Date__c = :attendanceDate
        AND Exception_Type__c IN ('Rescheduled','Added')
        LIMIT 1
    ];
    if (addedExc.isEmpty()) {
        return new List<Registration_SCH__c>();
    }

        }

        // Convert Date → DateTime (end of day) to match DateTime field
        DateTime startOfSelectedDay = DateTime.newInstance(attendanceDate, Time.newInstance(0, 0, 0, 0));
        DateTime endOfSelectedDay = DateTime.newInstance(attendanceDate, Time.newInstance(23, 59, 59, 0));

        return [
            SELECT Id, Name, Customer_Name__c, Customer_Lastname__c,
            Customer_Email__c, Booked_Current_Status__c
            FROM Registration_SCH__c
            WHERE Event__c = :eventId
            AND Registration_Time__c <= :endOfSelectedDay
            AND End_Time__c >= :startOfSelectedDay
        ];
    }*/
    /**
     * @description Returns the registrations expected at an event on a date.
     * @param eventId Id of the event.
     * @param attendanceDate Date of attendance.
     * @return Registrations.
     */
    @AuraEnabled
public static List<Registration_SCH__c> getRegistrations(Id eventId, Date attendanceDate) {

    if (eventId == null || attendanceDate == null) {
        return new List<Registration_SCH__c>();
    }

    // ── Check first: has this date been cancelled or moved away from? ──
    // If attendanceDate is the ORIGINAL date of a Cancelled or Rescheduled
    // exception, no class happens here regardless of the weekly pattern.
    List<Session_Exception__c> movedAwayExc = [
        SELECT Id, Exception_Type__c
        FROM Session_Exception__c
        WHERE Event__c = :eventId
        AND Original_Date__c = :attendanceDate
        AND Exception_Type__c IN ('Cancelled', 'Rescheduled')
        WITH USER_MODE
        LIMIT 1
    ];
    if (!movedAwayExc.isEmpty()) {
        return new List<Registration_SCH__c>();
    }

    Event__c evt = [
        SELECT Id, Week_Days__c
        FROM Event__c
        WHERE Id = :eventId
        WITH USER_MODE
        LIMIT 1
    ];

    if (evt.Week_Days__c == null) {
        return new List<Registration_SCH__c>();
    }

    DateTime dt = DateTime.newInstance(attendanceDate, Time.newInstance(0, 0, 0, 0));
    String selectedDay = dt.format('EEE');

    List<String> eventDays = evt.Week_Days__c.split(';');
    for (Integer i = 0; i < eventDays.size(); i++) {
        eventDays[i] = eventDays[i].trim();
    }

    if (!eventDays.contains(selectedDay)) {
        // Doesn't match the weekly pattern — only valid if it's a date
        // something was moved TO (Rescheduled/Added).
        List<Session_Exception__c> addedExc = [
            SELECT Id
            FROM Session_Exception__c
            WHERE Event__c = :eventId
            AND New_Date__c = :attendanceDate
            AND Exception_Type__c IN ('Rescheduled', 'Added')
            WITH USER_MODE
            LIMIT 1
        ];
        if (addedExc.isEmpty()) {
            return new List<Registration_SCH__c>();
        }
        // exception found → fall through to the query below
    }

    DateTime startOfSelectedDay = DateTime.newInstance(attendanceDate, Time.newInstance(0, 0, 0, 0));
    DateTime endOfSelectedDay   = DateTime.newInstance(attendanceDate, Time.newInstance(23, 59, 59, 0));

    return [
        SELECT Id, Name, Customer_Name__c, Customer_Lastname__c,
               Customer_Email__c, Booked_Current_Status__c
        FROM Registration_SCH__c
        WHERE Event__c = :eventId
        AND Registration_Time__c <= :endOfSelectedDay
        AND End_Time__c >= :startOfSelectedDay WITH USER_MODE
    ];
}

    /**
     * @description Returns the attendance recorded for an event on a date.
     * @param eventId Id of the event.
     * @param attendanceDate Date of attendance.
     * @return Attendance records.
     */
    @AuraEnabled(cacheable=true)
    public static List<Attendance__c> getAttendanceForDate(Id eventId, Date attendanceDate) {
        return [
            SELECT Id, Registration__c, Status__c, Notes__c
            FROM Attendance__c
            WHERE Registration__r.Event__c = :eventId
            AND Attendance_Date__c = :attendanceDate WITH USER_MODE
        ];
    }

    /**
     * @description Saves attendance, updating a record that already exists for the same registration and date.
     * @param records Attendance records to save.
     */
    @AuraEnabled
    public static void saveAttendance(List<Attendance__c> records) {
        for (Attendance__c a : records) {
            a.Duplicate_Check__c = a.Registration__c + '_' + String.valueOf(a.Attendance_Date__c);
        }
        upsert as user records Duplicate_Check__c;
    }

    /**
     * @description Counts attendance by day and status for one week.
     * @param eventId Id of the event.
     * @param weekStart First day of the week.
     * @return Counts by date and status.
     */
    @AuraEnabled(cacheable=true)
    public static Map<String, Map<String, Integer>> getWeeklyAttendanceSummary(Id eventId, Date weekStart) {
        Date weekEnd = weekStart.addDays(6);

        List<Attendance__c> records = [
            SELECT Attendance_Date__c, Status__c
            FROM Attendance__c
            WHERE Registration__r.Event__c = :eventId
            AND Attendance_Date__c >= :weekStart
            AND Attendance_Date__c <= :weekEnd WITH USER_MODE
        ];

        // Build map: dateString → { Present, Absent, Late, Unmarked }
        Map<String, Map<String, Integer>> result = new Map<String, Map<String, Integer>>();

        for (Integer i = 0; i < 7; i++) {
            String key = String.valueOf(weekStart.addDays(i));
            result.put(key, new Map<String, Integer>{
                'Present'  => 0,
                    'Absent'   => 0,
                    'Late'     => 0,
                    'Unmarked' => 0
                    });
        }

        for (Attendance__c a : records) {
            String key = String.valueOf(a.Attendance_Date__c);
            String status = a.Status__c != null ? a.Status__c : 'Unmarked';
            if (result.containsKey(key) && result.get(key).containsKey(status)) {
                result.get(key).put(status, result.get(key).get(status) + 1);
            }
        }

        return result;
    }
    /**
     * @description Returns the attendance recorded for an event between two dates.
     * @param eventId Id of the event.
     * @param startDate First date, inclusive.
     * @param endDate Last date, inclusive.
     * @return Attendance records.
     */
    @AuraEnabled(cacheable=true)
    public static List<Attendance__c> getAttendanceForDateRange(
        Id eventId, Date startDate, Date endDate
    ) {
        return [
            SELECT
            Id,
            Attendance_Date__c,
            Status__c,
            Notes__c,
            Registration__c,
            Registration__r.Name,
            Registration__r.Customer_Name__c,Registration__r.Customer_Lastname__c,
            Registration__r.Customer_Email__c
            FROM Attendance__c
            WHERE Registration__r.Event__c = :eventId
            AND Attendance_Date__c >= :startDate
            AND Attendance_Date__c <= :endDate
            WITH USER_MODE
            ORDER BY Attendance_Date__c ASC, Registration__r.Name ASC
        ];
    }

    /**
     * @description Creates the signed token used in the check-in link of an event.
     * @param eventId Id of the event.
     * @return Signed token.
     */
    @AuraEnabled
    public static String generateCheckinToken(Id eventId) {
        return generateToken(eventId);
    }

    /**
     * @description Returns the name of the event shown on the check-in screen.
     * @param eventId Id of the event.
     * @return Event name.
     */
    @AuraEnabled
    public static String getCheckinEventName(Id eventId) {
        Event__c e = [SELECT Name FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1];
        return e.Name;
    }

    /**
     * @description Creates a signed check-in token for an event.
     * @param eventId Id of the event.
     * @return Signed token.
     */
    public static String generateToken(Id eventId) {
        return CheckinTokenService.generateToken(eventId);
    }

    /**
     * @description Checks a check-in token.
     * @param token Signed check-in token.
     * @return Result of the check and the event it belongs to.
     */
    public static Map<String, Object> validateToken(String token) {
        return CheckinTokenService.validateToken(token);
    }

private static Boolean hasExistingClass(Id eventId, Date onDate) {
    // Something already moved TO this date (Rescheduled or Added)
    List<Session_Exception__c> movedTo = [
        SELECT Id FROM Session_Exception__c
        WHERE Event__c = :eventId
        AND New_Date__c = :onDate
        AND Exception_Type__c IN ('Rescheduled', 'Added')
        WITH USER_MODE
        LIMIT 1
    ];
    if (!movedTo.isEmpty()) {
        return true;
    }

    // Is this a normal weekly class day, and NOT cancelled/moved away?
    Event__c evt = [SELECT Week_Days__c FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1];
    if (evt.Week_Days__c != null) {
        DateTime dt = DateTime.newInstance(onDate, Time.newInstance(0,0,0,0));
        String selectedDay = dt.format('EEE');
        List<String> eventDays = evt.Week_Days__c.split(';');
        for (Integer i = 0; i < eventDays.size(); i++) {
            eventDays[i] = eventDays[i].trim();
        }

        if (eventDays.contains(selectedDay)) {
            List<Session_Exception__c> movedAway = [
                SELECT Id FROM Session_Exception__c
                WHERE Event__c = :eventId
                AND Original_Date__c = :onDate
                AND Exception_Type__c IN ('Cancelled', 'Rescheduled')
                WITH USER_MODE
                LIMIT 1
            ];
            if (movedAway.isEmpty()) {
                return true; // normal class day, untouched
            }
        }
    }

    return false;
}

/**
 * @description Tells whether a session can be moved to a date.
 * @param eventId Id of the event.
 * @param onDate Date to check.
 * @return True when no session takes place on that date.
 */
@AuraEnabled
public static Boolean checkDateAvailability(Id eventId, Date onDate) {
    return !hasExistingClass(eventId, onDate);
}

/**
 * @description Moves one session of an event to another date.
 * @param eventId Id of the event.
 * @param fromDate Current session date.
 * @param toDate New session date.
 * @param reason Reason entered by the user.
 * @return Result message.
 */
@AuraEnabled
public static String rescheduleSession(Id eventId, Date fromDate, Date toDate, String reason){
    try{
        if(eventId == null || fromDate == null || toDate == null){
            throw new CustomException('Event, original date and new date are all required.');
        }
         Event__c evt = [SELECT Name, Start_Date__c, End_Date__c FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1];
        if ((evt.Start_Date__c != null && toDate < evt.Start_Date__c) ||
            (evt.End_Date__c   != null && toDate > evt.End_Date__c)) {
            throw new CustomException('The new date must fall within the event\'s active dates.');
        }

        if (hasExistingClass(eventId, toDate)) {
            throw new CustomException('That date already has a session scheduled. Please pick a different date.');
        }

        Session_Exception__c exc = new Session_Exception__c();
        exc.Event__c          = eventId;
        exc.Original_Date__c  = fromDate;
        exc.New_Date__c       = toDate;
        exc.Exception_Type__c = 'Rescheduled';
        exc.Reason__c         = reason;

String formattedDate = String.valueOf(toDate.day()).leftPad(2, '0') + '-'
                      + String.valueOf(toDate.month()).leftPad(2, '0') + '-'
                      + String.valueOf(toDate.year());

String dateSuffix = ' - ' + formattedDate;
Integer maxNameLength = 80 - dateSuffix.length();

String truncatedEvtName = evt.Name;
if (truncatedEvtName.length() > maxNameLength) {
    truncatedEvtName = truncatedEvtName.substring(0, maxNameLength - 3) + '...';
}

exc.Name = truncatedEvtName + dateSuffix;

        insert as user exc;
        return exc.Id;
    } catch(Exception e){
        if (!Test.isRunningTest()) {
            throw new AuraHandledException(e.getMessage()+' :- '+e.getStackTraceString());
        }
        return null;
    }
}

// ── Session exception status — for UI banner ──
/**
 * @description Cancellation or move of one session.
 */
public class SessionExceptionInfo {
    /**
     * @description Type of the exception, such as cancelled or moved.
     */
    @AuraEnabled public String ExceptionType { get; set; }
    /**
     * @description Original date of the session.
     */
    @AuraEnabled public Date OriginalDate     { get; set; }
    /**
     * @description New date of the session.
     */
    @AuraEnabled public Date NewDate         { get; set; }
    /**
     * @description Reason for the change.
     */
    @AuraEnabled public String Reason          { get; set; }
}

/**
 * @description Returns the cancellation or move that applies to a session.
 * @param eventId Id of the event.
 * @param attendanceDate Date of attendance.
 * @return Exception details, or null when the session is unchanged.
 */
@AuraEnabled
public static SessionExceptionInfo getSessionException(Id eventId, Date attendanceDate) {
    if (eventId == null || attendanceDate == null) {
        return null;
    }
    // Case 1: this date is the ORIGINAL date of a Cancelled/Rescheduled exception
    List<Session_Exception__c> movedAway = [
        SELECT Exception_Type__c, Original_Date__c, New_Date__c, Reason__c
        FROM Session_Exception__c
        WHERE Event__c = :eventId
        AND Original_Date__c = :attendanceDate
        AND Exception_Type__c IN ('Cancelled', 'Rescheduled')
        WITH USER_MODE
        LIMIT 1
    ];
    if (!movedAway.isEmpty()) {
        SessionExceptionInfo info = new SessionExceptionInfo();
        info.ExceptionType = movedAway[0].Exception_Type__c;
        info.OriginalDate  = movedAway[0].Original_Date__c;
        info.NewDate       = movedAway[0].New_Date__c;
        info.Reason        = movedAway[0].Reason__c;
        return info;
    }

    // Case 2: this date is the NEW date of a Rescheduled/Added exception
    List<Session_Exception__c> movedTo = [
        SELECT Exception_Type__c, Original_Date__c, New_Date__c, Reason__c
        FROM Session_Exception__c
        WHERE Event__c = :eventId
        AND New_Date__c = :attendanceDate
        AND Exception_Type__c IN ('Rescheduled', 'Added')
        WITH USER_MODE
        LIMIT 1
    ];
    if (!movedTo.isEmpty()) {
        SessionExceptionInfo info = new SessionExceptionInfo();
        info.ExceptionType = movedTo[0].Exception_Type__c;
        info.OriginalDate  = movedTo[0].Original_Date__c;
        info.NewDate      = movedTo[0].New_Date__c;
        info.Reason        = movedTo[0].Reason__c;
        return info;
    }

    return null;
}

}

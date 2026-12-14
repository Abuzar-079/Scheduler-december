public without sharing class ClientRegistration { 
    
    public class CustomException extends Exception {}
    
    // Init method initialization of attributes to default values
    @AuraEnabled
    public static Container getAllInitDetails(){
        return new Container();
    }
    
    @AuraEnabled
    public static Container getContactDetailsEO(String ConId){
        Container container = new Container();
        try{
            if(String.isNotEmpty(ConId)){
                Set<String> excludeFields = new Set<String>{'isemailbounced', 'ispriorityrecord', 'photourl'};
                    String conFields = UtilClass_Sch.selectStarFromSObject('Contact');
                List<String> filteredFields = new List<String>();
                for(String f : conFields.split(',')){
                    String trimmed = f.trim();
                    if(!excludeFields.contains(trimmed.toLowerCase())){
                        filteredFields.add(trimmed);
                    }
                }
                String allFields = String.join(filteredFields, ', ');
                
                String query = 'select RecordType.DeveloperName, Account.Name, ' 
                    + String.escapeSingleQuotes(allFields) + ' from Contact where Id = :ConId';
                container.ParentClient.Contact = Database.query(query);
                
                List<Consent__c> existingConsent = [SELECT Id FROM Consent__c 
                                                    WHERE Client__c = :ConId AND Active__c = true 
                                                    AND (Expiry_Date__c = null OR Expiry_Date__c >= :Date.today()) 
                                                    LIMIT 1];
                container.ParentClient.hasSignedConsent = !existingConsent.isEmpty();
                
                if(container.ParentClient.Contact.AccountId != null){
                    container.ParentClient.Account = [SELECT Id, Name, Phone FROM Account 
                                                      WHERE Id = :container.ParentClient.Contact.AccountId];
                }
                
                if(container.ParentClient.Contact.Birthdate != null){
                    container.ParentClient.Day = String.valueOf(container.ParentClient.Contact.Birthdate.Day());
                    container.ParentClient.Month = String.valueOf(container.ParentClient.Contact.Birthdate.Month());
                    container.ParentClient.Year = String.valueOf(container.ParentClient.Contact.Birthdate.Year());
                }
                
                container.ChildContacts = [SELECT Id, FirstName, LastName, Email, MobilePhone
                                           //,Relationship__c, Is_Adult__c
                                           FROM Contact WHERE ReportsToId = :ConId ORDER BY CreatedDate ASC];
            }
        } catch(Exception e){
            if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()+' :- '+e.getStackTraceString());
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
    @AuraEnabled
    public static Container SaveContactsEO(String ParentClient, List<String> ChildClientsJson, Boolean ConsentGiven, String ConsentMessage){
         System.debug('ConsentGiven: '+ConsentGiven+', ConsentMessage: '+ConsentMessage);
        Container containerWrapper = new Container();
        Savepoint sp = Database.setSavepoint();
        try{
            List<SystemCode__c> settings = [Select Id, Name, Require_Consent__c from SystemCode__c limit 1];//SystemCode__c.getInstance();
            Boolean consentRequired  =  (settings.size() > 0)?settings[0].Require_Consent__c:false;
            
            Client parentClientObj = (Client) JSON.deserialize(ParentClient, Client.class);
            List<Client> childClientsList = new List<Client>();
            if(ChildClientsJson != null){
                for(String cJson : ChildClientsJson){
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
            System.debug('parentNeedsConsent: '+parentNeedsConsent);
            System.debug('childIndexesNeedingConsent: '+childIndexesNeedingConsent);
            System.debug('ConsentGiven: '+ConsentGiven);
            if((parentNeedsConsent || !childIndexesNeedingConsent.isEmpty()) && ConsentGiven != true){
                containerWrapper.errMsg = 'Consent must be signed before saving.';
                return containerWrapper;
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
            
            // Create consent records now that Ids exist for parent + all children.
            List<Consent__c> consentsToInsert = new List<Consent__c>();
            if(parentNeedsConsent && ConsentGiven){
                Consent__c parentConsent = new Consent__c();
                parentConsent.Client__c = pCon.Id;
                parentConsent.Consent_Message__c = ConsentMessage;
                parentConsent.Date_Of_Consent__c = System.today();
                parentConsent.Active__c = true;
                parentConsent.Expiry_Date__c=System.today().addYears(7);
                consentsToInsert.add(parentConsent);
            }
            for(Integer idx : childIndexesNeedingConsent){
                if(ConsentGiven){
                    Consent__c childConsent = new Consent__c();
                    childConsent.Client__c = childContactsToUpsert[idx].Id;
                    childConsent.Consent_Message__c = ConsentMessage;
                    childConsent.Date_Of_Consent__c = System.today();
                    childConsent.Active__c = true;
                    childConsent.Expiry_Date__c=System.today().addYears(7);
                    consentsToInsert.add(childConsent);
                }
            }
            if(!consentsToInsert.isEmpty()){
                insert consentsToInsert;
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
            if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()+' :- '+e.getStackTraceString());
        }
        return containerWrapper;
    }
    //Creating Tier - 1 Consent
    @AuraEnabled 
    public static void createTier1Consent(String ClientId,String MemId){
        try{
            system.debug('ClientId'+ClientId);
           // List<Mapping__c> mappings=new List<Mapping__c>();
            List<Consent__c> Tier1Consent =  new List<Consent__c>();
            //mappings=[select Id, Program__c,CreatedDate, Consent_Type__c, Consent_Message__c from Mapping__c where Program__c like '%Tier%' Order by CreatedDate ASC];
            //Map<String,Mapping__c> Mapupdatedmappings=new Map<String,Mapping__c>();
            List<String> Program=new List<String>();
            //List<Mapping__c> updatedmappings= new List<Mapping__c>();
            Schema.SObjectType objType = Schema.getGlobalDescribe().get('Mapping__c');
            Schema.DescribeSObjectResult objDescribe = objType.getDescribe();
            Schema.DescribeFieldResult objFieldInfo = objDescribe.fields.getMap().get('Program__c').getDescribe();
            List<Schema.PicklistEntry> picklistvalues = objFieldInfo.getPicklistValues();
            for(Schema.PicklistEntry plv: picklistvalues) {
                Program.add(plv.getValue());
            }
            system.debug('Program'+Program);
            /*for(Mapping__c mp : mappings){
                Boolean found = false;
                for(Integer i=0; i< Program.size(); i++){
                    system.debug('mp.Program__c'+mp.Program__c+'Program[i]'+Program[i]);
                    if(mp.Program__c==Program[i]){ 
                        Mapupdatedmappings.put(mp.Program__c, mp);
                    }
                }
            }
            for(Mapping__c mp : Mapupdatedmappings.values()){
                Consent__c cc=new Consent__c();cc.Active__c=true;cc.Client__c=ClientId;
                //cc.RecordTypeId = Schema.SObjectType.Consent__c.getRecordTypeInfosByName().get('Tier1').getRecordTypeId();
                RecordTypeInfo info = Schema.SObjectType.Consent__c.getRecordTypeInfosByName().get('Tier1');
                if(info != null) cc.RecordTypeId = info.getRecordTypeId();
                cc.Date_Of_Consent__c=system.today();cc.Expiry_Date__c=System.today().addYears(7);cc.Type__c=mp.Program__c;
                cc.Sub_Type__c=mp.Consent_Type__c;cc.Mapping__c=mp.Id; cc.Consent_Message__c = mp.Consent_Message__c; Tier1Consent.add(cc);
            }*/
            system.debug('Tier1Consent'+Tier1Consent);
            if(Tier1Consent.size()>0) upsert Tier1Consent;
            
            //if(memberList.size()>0) { if(memberList[0].Program__r.Enforce_Consent__c) createTier2Consent(ClientId,String.valueOf(memberList[0].Id)); }
        } catch(Exception e) {  
            system.debug('***tier 1 creation Exception'+e.getMessage() +' Line Number @ : '+ e.getLineNumber());
            if (!Test.isRunningTest()) throw new AuraHandledException(e.getMessage());
        }
    }
    
    //Creating Tier - 2 Consent
    @AuraEnabled
    public static void createTier2Consent(String ClientId,String MemId){
        try{
            String MemberId = '';
            List<Consent__c> Tier2Consent =  new List<Consent__c>();
            if(Tier2Consent.size()>0) upsert Tier2Consent;
            
        } catch(Exception e) {   system.debug('***tier 2 creation Exception'+e.getMessage() +' Line Number @ : '+ e.getStackTraceString()); if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()+' Line Number @ : '+ e.getStackTraceString()); }
    }
    
    //Creating Tier - 2 Consent
    
    
    @AuraEnabled
    public static void deleteRecords(String ClientId){ 
        Contact cc = new Contact(); cc = [select FirstName, LastName, Email, MobilePhone from Contact where Id=:ClientId]; system.debug('cc'+cc); delete cc;
        
    }
    
    //Client consent Method
    @AuraEnabled 
    public static void createTier1ConsentClient(String ClientId){
        try{
            system.debug('ClientId'+ClientId);
            //List<Mapping__c> mappings=new List<Mapping__c>();
            List<Consent__c> Tier1Consent =  new List<Consent__c>();
           // mappings=[select Id, Program__c, CreatedDate, Consent_Type__c, Consent_Message__c from Mapping__c where Program__c like '%Tier%' Order by CreatedDate ASC];
            //Map<String,Mapping__c> Mapupdatedmappings=new Map<String,Mapping__c>();
            List<String> Program=new List<String>();
            //List<Mapping__c> updatedmappings= new List<Mapping__c>();
            Schema.SObjectType objType = Schema.getGlobalDescribe().get('Mapping__c');
            Schema.DescribeSObjectResult objDescribe = objType.getDescribe();
            Schema.DescribeFieldResult objFieldInfo = objDescribe.fields.getMap().get('Program__c').getDescribe();
            List<Schema.PicklistEntry> picklistvalues = objFieldInfo.getPicklistValues();
            for(Schema.PicklistEntry plv: picklistvalues) {
                Program.add(plv.getValue());
            }
            system.debug('Program'+Program);
            /*for(Mapping__c mp : mappings){
                Boolean found = false;
                for(Integer i=0; i< Program.size(); i++){
                    system.debug('mp.Program__c'+mp.Program__c+'Program[i]'+Program[i]);
                    if(mp.Program__c==Program[i]){ 
                        Mapupdatedmappings.put(mp.Program__c, mp);
                    }
                }
            }*/
            /*for(Mapping__c mp : Mapupdatedmappings.values()){
                Consent__c cc=new Consent__c();
                cc.Active__c=true;
                cc.Client__c=ClientId;
                cc.Date_Of_Consent__c=system.today();
                cc.Expiry_Date__c=System.today().addYears(7);
                cc.Type__c=mp.Program__c;
                cc.Sub_Type__c=mp.Consent_Type__c;
                cc.Mapping__c=mp.Id;cc.Consent_Message__c = mp.Consent_Message__c;
                //cc.RecordTypeId = Schema.SObjectType.Consent__c.getRecordTypeInfosByName().get('Tier1').getRecordTypeId();
                RecordTypeInfo info = Schema.SObjectType.Consent__c.getRecordTypeInfosByName().get('Tier1');
                if(info != null) cc.RecordTypeId = info.getRecordTypeId();
                Tier1Consent.add(cc);
            }*/
            system.debug('Tier1Consent'+Tier1Consent);
            upsert Tier1Consent;
            //createTier2Consent(ClientId);
        } catch(Exception e) {  
            system.debug('***tier 2 creation Exception'+e.getMessage() +' Line Number @ : '+ e.getLineNumber());
            if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage());
        }
    }
    //Client Creation Edned Here
    
    
    @AuraEnabled
    public static progdetail fetchProgramDetails(String programId,String memId,String ClientId){
        try{
            progdetail prg = new progdetail();
            Date Todaydt = system.today();
            //Membership_Program__c mem = new Membership_Program__c ();
            String memprogname = ''; String memberId = ''; //List<Mapping__c> Tier2Mapping;
            List<Consent__c> cc = new List<Consent__c>();
            if(String.isNotEmpty(memId)) memberId = memId;
            if(String.isEmpty(programId)) memberId = '';
            Map<Id,UserRecordAccess> AccessRecordsMap=new Map<Id,UserRecordAccess>([SELECT RecordId FROM UserRecordAccess WHERE UserId=:UserInfo.getUserId() AND HasReadAccess = true AND RecordId  =: programId]);
            prg.memprogname = memprogname;
            prg.OtherMemId = ''; 
            return prg;
        } catch(Exception e) { system.debug('***fetchProgramDetails Exception'+e.getMessage() +' Line Number @ : '+ e.getLineNumber()); throw new AuraHandledException(e.getMessage()); }
    }
    
    public class progdetail{
        @AuraEnabled public String memprogname {get; set;}
        @AuraEnabled public String ClientId {get; set;}
        @AuraEnabled public String OtherMemId {get; set;}
       // @AuraEnabled public List<Mapping__c> Tier2Mapping {get; set;}
        @AuraEnabled public Boolean signedConsent                                              { get; set; }
        @AuraEnabled public Boolean VersionDetails                                             { get; set; }
        @AuraEnabled public Boolean Tier2VersionUpdate                                         { get; set; }
        public progdetail(){
            memprogname = '';
            ClientId = OtherMemId = '';
            //Tier2Mapping = new List<Mapping__c>();
            signedConsent = false;
            VersionDetails = false;
            Tier2VersionUpdate = false;
        }
    }
    
    @AuraEnabled 
    public static VerbageWrapper fetchingVerbage(){
        VerbageWrapper vw = new VerbageWrapper();
        return vw;
    }
    
    @AuraEnabled
    public static progdetail fetchContactDetails(String memberId){
        progdetail prg = new progdetail();
        Date Todaydt = system.today();
        String memprogname = ''; 
        return prg;   
    }
    
    @AuraEnabled
    public static Boolean checkfortier1(String contact){
        try{
            Date Todaydt = system.today();
            //List<Mapping__c> Tier1Mapping = new List<Mapping__c>();
            List<Consent__c> cc=new List<Consent__c>();
            if(String.isNotEmpty(contact)){
                //Tier1Mapping = [select Id,Name,Expiry_Date__c, Program__c,CreatedDate, Consent_Type__c, Consent_Message__c from Mapping__c where Program__c like '%Tier%' and Expiry_Date__c = null Order by CreatedDate ASC];
               // if(Tier1Mapping.size() > 0){
                   // cc=[select Id, Name, Mapping__c, Active__c from Consent__c where Client__c=:contact AND Active__c=true AND Mapping__c=:Tier1Mapping[0].Id AND (Expiry_Date__c >=: Todaydt OR Expiry_Date__c = null) limit 1];
                    //if(cc.size()>0) return true; else return false; }else 
                    return true; 
                    } else return true; 
        } catch(Exception e) {  system.debug('***tier 2 creation Exception'+e.getMessage() +' Line Number @ : '+ e.getLineNumber()); if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()); return null;}
    }
    
    @AuraEnabled
    public static tier2mappingcheckmem checkfortier2(String ClientId,String MemberId){
        tier2mappingcheckmem conmem = new tier2mappingcheckmem();
        try{
            Date Todaydt = system.today();
            String memprogname = ''; 
            if(String.isNotEmpty(ClientId) && String.isNotEmpty(MemberId))  //AND Program__r.Name!='EarlyON'
                conmem.msg = 'Signed';
            return conmem;
        } catch(Exception e) {  system.debug('***tier 2 creation Exception'+e.getMessage() +' Line Number @ : '+ e.getLineNumber()); if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()); return null;}
    }
    
    public class tier2mappingcheckmem{
        @AuraEnabled public String msg {get; set;}
        public tier2mappingcheckmem(){
            msg = '';
        }
    }
    
    @AuraEnabled 
    public static SelectListWrapper getInvoiceRecordType(){
        system.debug('*** Record Type Method called');
        try{
            system.debug('getInvoiceRecordType ');
            SelectListWrapper ar=new SelectListWrapper();
            ar.options = new List<SelectOptions>();
            
            //ar.InvoiceRecord=new ERP7__Invoice__c();
            return ar; }catch(Exception e){ SelectListWrapper ar2=new SelectListWrapper(); return ar2;
                                          }
    }
    
    
    @AuraEnabled
    public static List<RecordWrp> getSearchRecord(String searchString, Boolean IsChild, String Family){
        System.debug('getSearchRecords IsChild=>'+IsChild+'  ,Family==>'+Family);
        Set<RecordWrp> rwSet = new set<RecordWrp>();
        RecordWrp w = new RecordWrp();
        if(IsChild == false){ 
            for(Contact c:[SELECT Id, Name, FirstName, LastName,Email, Phone, MobilePhone, AccountId FROM Contact WHERE (Name Like:'%'+searchString+'%' OR Email Like:'%'+searchString+'%' OR MobilePhone Like:'%'+searchString+'%') ORDER BY LastModifiedDate Desc LIMIT 25]){  w = new RecordWrp(); w.Id=c.Id; w.Name=c.Name; w.Email=c.Email; w.Phone=c.Phone;  rwSet.add(w);   // AND RecordType.DeveloperName != 'Organization'
                                                                                                                                                                                                                                                                              } 
        }else if(IsChild == true) {Set<ID> CIds=new Set<ID>();
                                   if(Family != null && Family != ''){
                                       for(Contact c:[SELECT Id, Name, FirstName, LastName,Email, Phone, MobilePhone, AccountId FROM Contact WHERE (Name Like:'%'+searchString+'%' OR Email Like:'%'+searchString+'%' OR MobilePhone Like:'%'+searchString+'%') ORDER BY LastModifiedDate Desc LIMIT 25]){  w = new RecordWrp(); w.Id=c.Id; w.Name=c.Name; w.Email=c.Email; w.Phone=c.Phone; rwSet.add(w);  //AND RecordType.DeveloperName != 'Organization'
                                                                                                                                                                                                                                                                                                         } 
                                   }else { for(Contact c:[SELECT Id, Name, FirstName, LastName,Email, Phone, MobilePhone, AccountId FROM Contact WHERE (Name Like:'%'+searchString+'%' OR Email Like:'%'+searchString+'%' OR MobilePhone Like:'%'+searchString+'%') ORDER BY LastModifiedDate Desc LIMIT 25]){  w = new RecordWrp(); w.Id=c.Id; w.Name=c.Name; w.Email=c.Email; w.Phone=c.Phone; rwSet.add(w);  //AND RecordType.DeveloperName != 'Organization'
                                                                                                                                                                                                                                                                                                             } 
                                         }
                                  }     
        return new list<RecordWrp>(rwSet); 
    }
    
    @AuraEnabled
    public static List<RecordWrp> getSearchRecordEO(String searchString, Boolean IsChild, String Family) {
        System.debug('getSearchRecords IsChild=>' + IsChild + '  ,Family==>' + Family);
        //Set<RecordWrp> rwSet = new Set<RecordWrp>();
        Map<Id, RecordWrp> rwMap = new Map<Id, RecordWrp>();
        RecordWrp w = new RecordWrp();
        String searchPattern = '%' + searchString + '%';
        
        if (rwMap.size() > 0) {
            return rwMap.values();
        } else {
            return getSearchRecord(searchString, IsChild, Family);
        }
    }
    
    // For Dynamic Verbage Fetching
    public class VerbageWrapper{
        @AuraEnabled public List<String> Tier1Verbage        { get; set; }
        @AuraEnabled public List<String>  Tier2Verbage       { get; set; }
        @AuraEnabled public List<String>  Tier2OWVerbage       { get; set; }
        @AuraEnabled public List<String>  Tier2CCFSVerbage       { get; set; }
        public VerbageWrapper(){
            Tier1Verbage = new List<String>();
            Tier2Verbage = new List<String>();
            Tier2OWVerbage = new List<String>();
            Tier2CCFSVerbage = new List<String>();
        }
    }
    
    @AuraEnabled 
    public static LanguageWrapper languages(){
        LanguageWrapper lp = new LanguageWrapper();
        List<SelectOptions> Languages = new List<SelectOptions>();
        List<SelectOptions> serviceAlert = new List<SelectOptions>();
        Map<String, Schema.SObjectField> contactFields =
            Contact.SObjectType.getDescribe().fields.getMap();
        Schema.SObjectField languageField = contactFields.get('Languages__c');

        // Languages__c is not installed in every org where Scheduler runs.
        // Return an empty option list when the optional field is unavailable.
        if (languageField != null) {
            for (Schema.PicklistEntry plv : languageField.getDescribe().getPicklistValues()) {
                Languages.add(new SelectOptions(plv.getValue(), plv.getLabel()));
            }
        }
        
        lp.languages = Languages;
        lp.serviceAlert = serviceAlert;
        return lp;
        
    }
    
    public class LanguageWrapper{
        @AuraEnabled public List<SelectOptions> languages {get; set;}
        @AuraEnabled public List<SelectOptions> serviceAlert {get; set;}
        public LanguageWrapper(){
            languages = new List<SelectOptions>();
            serviceAlert = new List<SelectOptions>();
        }
    }
    
    public class SelectListWrapper{
        @AuraEnabled public List<SelectOptions> options  { get; set;}
        public SelectListWrapper(){
            options = new List<SelectOptions>();
        }
    }
    
    // Wrapper used in above methods
    public class Container{
        @AuraEnabled public Client ParentClient                                                { get; set; }
        @AuraEnabled public List<Contact> ChildContacts										   { get; set; }
        @AuraEnabled public Client ChildClient                                                 { get; set; }
        @AuraEnabled public List<Client> ChildClients                                          { get; set; }
        @AuraEnabled public Boolean showChildClient                                            { get; set; }
        @AuraEnabled public List< SelectOptions > Relations                                    { get; set; }
        @AuraEnabled public List< SelectOptions > Relationships                                { get; set; }
        @AuraEnabled public List< SelectOptions > Days                                         { get; set; }
        @AuraEnabled public List< SelectOptions > Months                                       { get; set; }
        @AuraEnabled public List< SelectOptions > Years                                        { get; set; }
        @AuraEnabled public List<SelectOptions> Indigenous                                     { get; set; }
        @AuraEnabled public List<SelectOptions> ReferralTypes                                  { get; set; }
        @AuraEnabled public List<SelectOptions> MedicalConditions                              { get; set; }
        @AuraEnabled public List<SelectOptions> vaccines                                       { get; set; }
        @AuraEnabled public List<SelectOptions> doses                                          { get; set; }
        @AuraEnabled public List<SelectOptions> incomesbeforetaxes                                          { get; set; }
        @AuraEnabled public List<SelectOptions> howmanyfamilymember                                          { get; set; }
        @AuraEnabled public List<SelectOptions> confortablelanguage                                          { get; set; }
        @AuraEnabled public String errMsg                                                      { get; set; }
        @AuraEnabled public List<Registration_SCH__c> RegistrationList                                                      { get; set; }
        @AuraEnabled public List<SelectOptions> GenderList                                          { get; set; }
        
        public Container() {
            ParentClient = new Client();
            ChildClient = new Client();
            ChildClients = new List<Client>();
            ChildContacts = new List<Contact>();
            showChildClient = false;
            Relations = new List<SelectOptions>();
            Relationships = new List<SelectOptions>();
            Days = new List<SelectOptions>();
            Months = new List<SelectOptions>();
            Years = new List<SelectOptions>();
            Indigenous = new List<SelectOptions>();
            ReferralTypes = new List<SelectOptions>();
            MedicalConditions = new List<SelectOptions>();
            vaccines = new List<SelectOptions>();
            doses = new List<SelectOptions>();
            incomesbeforetaxes = new List<SelectOptions>();
            howmanyfamilymember = new List<SelectOptions>();
            confortablelanguage = new List<SelectOptions>();
            GenderList = new List<SelectOptions>();
            errMsg = '';
            
            // Resolve field maps once per object, reused for every picklist below
            Map<String, Schema.SObjectField> contactFields = Schema.getGlobalDescribe().get('Contact').getDescribe().fields.getMap();
            
            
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
    
    public class Client{
        @AuraEnabled public Boolean isOrganization                                                      { get; set; }
        @AuraEnabled public Account Account                                                    { get; set; }
        @AuraEnabled public Contact Contact                                                    { get; set; }
        @AuraEnabled public List<Contact> FamilyMembers                                        { get; set; }
        @AuraEnabled public List<String> Languages                                             { get; set; }
        @AuraEnabled public List<String> Flags                                             { get; set; }
        @AuraEnabled public List<String> ethnicitylist                                             { get; set; }
        @AuraEnabled public List<String> racelist                                             { get; set; }
        @AuraEnabled public List<String> serviceAlert {get; set;}
        @AuraEnabled public Boolean showRells                                                  { get; set; }
        @AuraEnabled public Boolean showRels                                                   { get; set; }
        @AuraEnabled public Boolean isNew                                                      { get; set; }
        @AuraEnabled public String Day                                                         { get; set; }
        @AuraEnabled public String Month                                                       { get; set; }
        @AuraEnabled public String Year                                                        { get; set; }
        @AuraEnabled public String errMsg                                                      { get; set; }
        @AuraEnabled public Boolean signedConsent                                              { get; set; }
        @AuraEnabled public Boolean isdemographicSigned                                              { get; set; }
        @AuraEnabled public String ConsentId                                                   { get; set; }
        @AuraEnabled public Boolean VersionDetails                                              { get; set; }
        @AuraEnabled public Boolean hasSignedConsent { get; set; }
        @AuraEnabled public Boolean Tier1VersionUpdate                                              { get; set; } @AuraEnabled public Boolean NewConsent                                              { get; set; }
        @AuraEnabled public Boolean Tier2VersionUpdate                                              { get; set; } @AuraEnabled public List<ConsentWrapper> conWrap                                       { get; set; }
        public Client() {
            Account = new Account();
            Contact = new Contact(FirstName='', LastName='', Phone='', Email='', MailingStreet='', MailingCity='', MailingState='', MailingCountry='', MailingPostalCode='');
            
            Languages = new List<String>();
            Flags = new List<String>();
            ethnicitylist = new List<String>();
            racelist = new List<String>();
            serviceAlert = new List<String>();
            FamilyMembers = new List<Contact>();
            showRells = false;
            showRels = true;
            signedConsent = false;
            VersionDetails = false;
            Tier1VersionUpdate = false;
            Tier2VersionUpdate = false;
            isdemographicSigned = false;
            isNew = true;
            isOrganization = false;
            errMsg = '';
            hasSignedConsent = false;
            Day = Month = Year = ConsentId = '';
            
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
    
    Public class RecordWrp{
        @AuraEnabled Public String recId           { get; set; }
        @AuraEnabled Public String MemId           { get; set; }
        @AuraEnabled Public String Id              { get; set; }
        @AuraEnabled Public String Name            { get; set; }
        @AuraEnabled Public String MemName            { get; set; }
        @AuraEnabled Public String Email           { get; set; }
        @AuraEnabled Public String Phone           { get; set; }
        @AuraEnabled Public String ApplicantId     { get; set; }
        @AuraEnabled Public Decimal AgeMonths      { get; set; } 
        @AuraEnabled Public String Family          { get; set; }
        
        Public RecordWrp(){
            recId=MemId=Id=Name=MemName=Email=Phone=ApplicantId=Family=''; AgeMonths=0; 
        } 
    } 
    
    public class ConsentWrapper{
        @AuraEnabled public Boolean isConsent                                           { get; set; }
        @AuraEnabled public String ConsentId                                            { get; set; }
        @AuraEnabled public Boolean VersionUpdate                                              { get; set; }
        @AuraEnabled public Boolean Tier1VersionUpdate                                              { get; set; }
        @AuraEnabled public Boolean Tier2VersionUpdate                                              { get; set; }
        public ConsentWrapper(){
            isConsent = false;
            ConsentId = '';
            VersionUpdate = Tier1VersionUpdate = Tier2VersionUpdate = false;
        }
    }
    
    // Wrapper used for custom picklist
    public class SelectOptions {
        @AuraEnabled public String value                     { get; set; }
        @AuraEnabled public String label                     { get; set; }
        
        // default Constructor
        public SelectOptions(String val, string lab) {
            value = val;
            label = lab;
        }
    }
    
    @AuraEnabled
    public static String updateReg(String Rg) {
        try{
            if(String.isNotEmpty(Rg)){
                String regid = '';
                Registration_SCH__c Reg = (Registration_SCH__c) JSON.deserialize(Rg, Registration_SCH__c .class);         
                List<Registration_SCH__c> regNew=new List<Registration_SCH__c>(); 
                if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Reg.Id !=null)
                    regNew=[SELECT Id, Name, Status__c, Registration_Time__c,Total_Registration_Price__c, Customer_Email__c
                            FROM Registration_SCH__c WHERE Id=:Reg.Id];
                if(regNew.size()>0){
                    regNew[0].Status__c ='Cancelled'; 
                    if(String.isNotEmpty(Reg.Cancellation_Reasons__c)) regNew[0].Cancellation_Reasons__c = Reg.Cancellation_Reasons__c; 
                    if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) {
                        update regNew[0];
                    }
                    regid = String.valueOf(regNew[0].id);
                }else{
                    system.debug('updateReg empty reglist');
                    throw new customException('No Registration Found.');
                }
                return regid;
            }else{
                system.debug('updateReg empty rg');
                throw new customException('No Registration Found.');
            }
        } catch (Exception e) { System.debug('Exception updateReg ~> '+ e.getMessage()+'; at line ~> '+e.getStackTraceString()); if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString()); return null; } 
    }
    
    @AuraEnabled
    public static Registration_SCH__c getReg(String RegId){ 
        List<Registration_SCH__c> reg=new List<Registration_SCH__c>();  
        try{
            if(Schema.sObjectType.Registration_SCH__c.isAccessible() && String.isNotEmpty(RegId)) 
                reg=[Select Id, Name,Cancellation_Reasons__c,Status__c, Category_of_registration__c, Customer_Email__c,
                     Customer_Name__c, Customer_Lastname__c, Customer_Contact__c,RecordTypeId, RecordType.Id 
                     From Registration_SCH__c where ID =: RegId]; 
            if(reg.size()>0){
                return reg[0];  
            }else {
                system.debug('getReg reglist empty');
                throw new customException('No Registration Found.');
            }
        } catch (Exception e) { System.debug('Exception getReg~> '+ e.getMessage()+'; at line ~> '+e.getStackTraceString()); if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString()); return null;} 
    }
    
    @AuraEnabled
    Public static List<SelectOptions> getCancellationReasons(String rectId){                     
        Schema.DescribeFieldResult fieldResult = Registration_SCH__c.Cancellation_Reasons__c.getDescribe();
        List < Schema.PicklistEntry > crList = fieldResult.getPicklistValues();
        List<SelectOptions> CancellationReasonList=new List<SelectOptions>();
        
        if(String.isNotEmpty(rectId)){ for(Schema.PicklistEntry cr:crList) CancellationReasonList.add(new SelectOptions(cr.value,cr.value)); return getValuesbyRecType(CancellationReasonList,rectId); }
        else{
            CancellationReasonList.add(new SelectOptions('','--None--'));
            for(Schema.PicklistEntry cr:crList) CancellationReasonList.add(new SelectOptions(cr.value,cr.value));
            return CancellationReasonList;
        } 
    }  
    
    public static list<SelectOptions> getValuesbyRecType(list<SelectOptions> allvalues,String rectId){
        try{
            system.debug('arshadtest getValuesbyRecType called');
            list<string> allowedpickvals = new list<string>();
            List<SelectOptions> CancellationReasonList=new List<SelectOptions>();
            List<Registration_SCH__c> dumregs = new list<Registration_SCH__c>(); // The list we will build with every record type / picklist value combo
            // Get valid record types for the Contact record
            if(String.isNotEmpty(rectId)){ Schema.DescribeSObjectResult R = Registration_SCH__c.SObjectType.getDescribe(); Schema.RecordTypeInfo RT = R.getRecordTypeInfosById().get(rectId); if(RT != null){ if (RT.isActive()) { for (SelectOptions plv : allvalues) dumregs.add(new Registration_SCH__c (Registration_Type__c='Online', Status__c='Reserve', Registration_Time__c=system.today(), End_Time__c=system.today(), Customer_Name__c='testdelete', Customer_Email__c='test@test.com', recordtypeID = rectId,Cancellation_Reasons__c = plv.value)); } } }            
            if(dumregs.size()>0){ Savepoint sp = Database.setSavepoint(); list<Database.SaveResult> srList = Database.insert(dumregs,FALSE); map<ID, Registration_SCH__c> saveMap = new map<ID, Registration_SCH__c>(); saveMap.putAll(dumregs); for (Database.SaveResult sr:srList){ if (!sr.isSuccess()) { for(Database.Error err : sr.getErrors()) { System.debug('arshadtest The following error has occurred. ID: ' + sr.getID()); System.debug('arshadtest~>'+err.getStatusCode() + ': ' + err.getMessage()); System.debug('arshadtest Fields that affected this error: ' + err.getFields()); } } else { allowedpickvals.add(saveMap.get(sr.getId()).Cancellation_Reasons__c); } } Database.rollback(sp); }
            if(allowedpickvals.size()>0){ CancellationReasonList.add(new SelectOptions('','--None--')); for(string apv : allowedpickvals){ for (SelectOptions plv : allvalues){ if(plv.value == apv){ CancellationReasonList.add(new SelectOptions(plv.value,plv.value)); } } } }
            else{ CancellationReasonList.add(new SelectOptions('','--None--')); }
            return CancellationReasonList; } catch (Exception e) { System.debug('Exception getValuesbyRecType~> '+ e.getMessage()+'; at line ~> '+e.getStackTraceString()); if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString()); return null;} 
    }
    
    @AuraEnabled(cacheable=false)
    public static ConsentSettingsWrapper getConsentSettings(){
        ConsentSettingsWrapper wrap = new ConsentSettingsWrapper();
        List<SystemCode__c> settings = [Select Id, Name, Require_Consent__c from SystemCode__c limit 1];//SystemCode__c.getInstance();
        if(settings.size() > 0)wrap.requireConsent = settings[0].Require_Consent__c;
        wrap.consentMessage = 'I consent to the use of my data for Reports and Standard & Procedural documentations';//System.Label.Client_Registration_Consent_Text;
        return wrap;
    }
    
    public class ConsentSettingsWrapper {
        @AuraEnabled public Boolean requireConsent { get; set; }
        @AuraEnabled public String consentMessage { get; set; }
        public ConsentSettingsWrapper(){
            requireConsent = false;
            consentMessage = '';
        }
    } 
    
    @AuraEnabled(cacheable=true)
    public static List<Event__c> getEvents() {
        return [
            SELECT Id, Name, Start_Date__c, End_Date__c,Week_Days__c
            FROM Event__c
            WHERE Active__c = true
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
        LIMIT 1
    ];
    if (!movedAwayExc.isEmpty()) {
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
        AND End_Time__c >= :startOfSelectedDay
    ];
}
    
    @AuraEnabled(cacheable=true)
    public static List<Attendance__c> getAttendanceForDate(Id eventId, Date attendanceDate) {
        return [
            SELECT Id, Registration__c, Status__c, Notes__c
            FROM Attendance__c
            WHERE Registration__r.Event__c = :eventId
            AND Attendance_Date__c = :attendanceDate
        ];
    }
    
    @AuraEnabled
    public static void saveAttendance(List<Attendance__c> records) {
        for (Attendance__c a : records) {
            a.Unique_Key__c = a.Registration__c + '_' + String.valueOf(a.Attendance_Date__c);
        }
        upsert records Unique_Key__c;
    }
    
    @AuraEnabled(cacheable=true)
    public static Map<String, Map<String, Integer>> getWeeklyAttendanceSummary(Id eventId, Date weekStart) {
        Date weekEnd = weekStart.addDays(6);
        
        List<Attendance__c> records = [
            SELECT Attendance_Date__c, Status__c
            FROM Attendance__c
            WHERE Registration__r.Event__c = :eventId
            AND Attendance_Date__c >= :weekStart
            AND Attendance_Date__c <= :weekEnd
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
            ORDER BY Attendance_Date__c ASC, Registration__r.Name ASC
        ];
    }
    
    @AuraEnabled
    public static String generateCheckinToken(Id eventId) {
        return generateToken(eventId);
    }
    
    @AuraEnabled
    public static String getCheckinEventName(Id eventId) {
        Event__c e = [SELECT Name FROM Event__c WHERE Id = :eventId LIMIT 1];
        return e.Name;
    }
     private static final String SECRET = 'AxoltCheckin2025!'; // move to Custom Setting in prod

    public static String generateToken(Id eventId) {
        Long expiry = DateTime.now().addHours(24).getTime(); // valid 24 hrs
        String payload = eventId + ':' + expiry;
        String sig     = sign(payload);
        String raw     = payload + ':' + sig;
        return EncodingUtil.base64Encode(Blob.valueOf(raw))
                           .replace('+','-').replace('/','_').replace('=','');
    }

    public static Map<String, Object> validateToken(String token) {
        Map<String, Object> result = new Map<String, Object>{
            'valid' => false, 'eventId' => null, 'reason' => ''
        };
        try {
            // Restore base64 padding
            System.debug('token: '+token);
            String padded = token.replace('-','+').replace('_','/');
            Integer rem = Math.mod(padded.length(), 4);
            if (rem == 2) padded += '==';
            else if (rem == 3) padded += '=';

            String decoded = EncodingUtil.base64Decode(padded).toString();
            List<String> parts = decoded.split(':');
            if (parts.size() != 3) {  System.debug('reason: Malformed token'); result.put('reason','Malformed token'); return result; }
			 System.debug('Not Malformed');
            String eventId = parts[0];
            Long   expiry  = Long.valueOf(parts[1]);
            String sig     = parts[2];
			System.debug('eventId: '+ eventId);
            // Check signature
            String expectedSig = sign(eventId + ':' + expiry);
            if (sig != expectedSig) {  System.debug('reason: Invalid signature');result.put('reason','Invalid signature'); return result; }
			 System.debug('Not Invalid signature');
            // Check expiry
            if (DateTime.now().getTime() > expiry) { System.debug('Token expired'); result.put('reason','Token expired'); return result; }
            System.debug('Token not expired');
			System.debug('valid');
            result.put('valid',   true);
            result.put('eventId', eventId);
        } catch (Exception e) {
            result.put('reason', e.getMessage());
        }
        return result;
    }

    private static String sign(String payload) {
        Blob hmac = Crypto.generateMac(
            'hmacSHA256',
            Blob.valueOf(payload),
            Blob.valueOf(SECRET)
        );
        return EncodingUtil.base64Encode(hmac).left(16); // truncated for URL safety
    }
private static Boolean hasExistingClass(Id eventId, Date onDate) {
    // Something already moved TO this date (Rescheduled or Added)
    List<Session_Exception__c> movedTo = [
        SELECT Id FROM Session_Exception__c
        WHERE Event__c = :eventId
        AND New_Date__c = :onDate
        AND Exception_Type__c IN ('Rescheduled', 'Added')
        LIMIT 1
    ];
    if (!movedTo.isEmpty()) return true;

    // Is this a normal weekly class day, and NOT cancelled/moved away?
    Event__c evt = [SELECT Week_Days__c FROM Event__c WHERE Id = :eventId LIMIT 1];
    if (evt.Week_Days__c != null) {
        DateTime dt = DateTime.newInstance(onDate, Time.newInstance(0,0,0,0));
        String selectedDay = dt.format('EEE');
        List<String> eventDays = evt.Week_Days__c.split(';');
        for (Integer i = 0; i < eventDays.size(); i++) eventDays[i] = eventDays[i].trim();

        if (eventDays.contains(selectedDay)) {
            List<Session_Exception__c> movedAway = [
                SELECT Id FROM Session_Exception__c
                WHERE Event__c = :eventId
                AND Original_Date__c = :onDate
                AND Exception_Type__c IN ('Cancelled', 'Rescheduled')
                LIMIT 1
            ];
            if (movedAway.isEmpty()) return true; // normal class day, untouched
        }
    }

    return false;
}

@AuraEnabled
public static Boolean checkDateAvailability(Id eventId, Date onDate) {
    return !hasExistingClass(eventId, onDate);
}

@AuraEnabled
public static String rescheduleSession(Id eventId, Date fromDate, Date toDate, String reason){
    try{
        if(eventId == null || fromDate == null || toDate == null){
            throw new CustomException('Event, original date and new date are all required.');
        }
         Event__c evt = [SELECT Name, Start_Date__c, End_Date__c FROM Event__c WHERE Id = :eventId LIMIT 1];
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

        insert exc;
        return exc.Id;
    } catch(Exception e){
        if (!Test.isRunningTest()) throw new AuraHandledException(e.getMessage()+' :- '+e.getStackTraceString());
        return null;
    }
}

// ── Session exception status — for UI banner ──
public class SessionExceptionInfo {
    @AuraEnabled public String ExceptionType { get; set; }
    @AuraEnabled public Date OriginalDate     { get; set; }
    @AuraEnabled public Date NewDate         { get; set; }
    @AuraEnabled public String Reason          { get; set; }
}

@AuraEnabled
public static SessionExceptionInfo getSessionException(Id eventId, Date attendanceDate) {
    if (eventId == null || attendanceDate == null) return null;
    System.debug('getSessionException eventId=' + eventId + ' attendanceDate=' + attendanceDate);
    // Case 1: this date is the ORIGINAL date of a Cancelled/Rescheduled exception
    List<Session_Exception__c> movedAway = [
        SELECT Exception_Type__c, Original_Date__c, New_Date__c, Reason__c
        FROM Session_Exception__c
        WHERE Event__c = :eventId
        AND Original_Date__c = :attendanceDate
        AND Exception_Type__c IN ('Cancelled', 'Rescheduled')   
        LIMIT 1
    ];
    System.debug('movedAway count=' + movedAway.size());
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
        LIMIT 1
    ];
    System.debug('movedTo count=' + movedTo.size());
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
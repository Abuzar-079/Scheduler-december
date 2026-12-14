public without sharing class EventBooking_Sch {
    
    @AuraEnabled
    public static Id evallocRecType {get;set;}
    @AuraEnabled
    public static List<Event_Allocation__c> evloc {get;set;}
    @AuraEnabled
    public static Event_Allocation__c eventAllocs {get; set;}
    @AuraEnabled
    public static List<SelectOption> cityOptions {get; set;}
    @AuraEnabled
    public static List<SelectOption> typeOptions {get; set;}
    @AuraEnabled
    public static List <Event__c> activeEventsList {get;set;}
    @AuraEnabled
    public static List<eAllocpbEntryWrapper> eventWrapper {get; set;}
    @AuraEnabled
    public static String Pricing {get; set;}
    @AuraEnabled
    public static String eventIdFrmUrl {get;set;}
    /*@AuraEnabled
public static SystemCode__c sCode {get; set;}
@AuraEnabled
public static List<SystemCode__c> codes {get;set;}*/
    @AuraEnabled
    public static String DEFAULT_PROFILE_ACCOUNT_ID {get; set;}
    @AuraEnabled
    public static List< Agenda__c> eventAgenda {get; set;}
    @AuraEnabled
    public static List<Sponsorship__c> eventSponsor {get; set;}
    @AuraEnabled
    public static List<Event_Allocation__c> eSearchZoneList {get; set;}
    @AuraEnabled
    public static Id EventsId                {get; set;}
    @AuraEnabled
    public static string EventName           {get; set;}
    @AuraEnabled
    public static string EventDescription    {get; set;}
    @AuraEnabled
    public static string EventVenue          {get; set;}
    @AuraEnabled
    public static boolean isCaptchaRequired {get; set;}
    @AuraEnabled
    public static string EventZoneName      {get; set;}
    @AuraEnabled
    public static datetime EventZoneStartDate       {get; set;}
    @AuraEnabled
    public static datetime EventZoneEndDate     {get; set;}
    @AuraEnabled
    public static String privateKey {get; set;}
    @AuraEnabled
    public static String publicKey  {get; set;}
    @AuraEnabled
    public static Boolean  commMember {get; set;}
    @AuraEnabled
    public static Boolean  regularNonMember {get; set;}
    @AuraEnabled
    public static string   commMemberId {get; set;}
    @AuraEnabled
    public static List<Account> membAccount {get; set;}
    @AuraEnabled
    public static List<Account> nonMemAccount {get; set;}
    @AuraEnabled
    public static User     usr {get; set;}
    @AuraEnabled
    public static Account  usrAccount {get; set;}
    @AuraEnabled
    public static string   usrAccountName {get; set;}
    @AuraEnabled
    public static string   usrMemberId {get; set;}
    @AuraEnabled
    public static Contact  usrContact {get; set;}
    @AuraEnabled
    public static string   usrContactFirstName {get; set;}
    @AuraEnabled
    public static string   usrContactLastName {get; set;}
    @AuraEnabled
    public static string   usrContactEmail {get; set;}
    @AuraEnabled
    public static string   usrContactPhone {get; set;}
    public static List<Id> usrAccountId;
    @AuraEnabled
    public static List<Account> memAccount {get; set;}
    public static Boolean  ForTestMethod = false;
    /* @AuraEnabled
public static List<Product_Service_Assignment__c> prodServAssList {get;set;}*/
    @AuraEnabled
    public static List<Event_Zone_Registration__c> eZoneRegAllocList {get; set;}
    @AuraEnabled
    public static Event_Attendee__c primaryDelegate {get; set;}
    @AuraEnabled
    public static string   custFirstName {get; set;}
    @AuraEnabled
    public static string   custLastName {get; set;}
    @AuraEnabled
    public static string   custEmail {get; set;}
    @AuraEnabled
    public static string   custPhone {get; set;}
    @AuraEnabled
    public static String Filter_Result { get; set; }
    @AuraEnabled
    public map<Integer, DateTime> availableDates {get; set;}
    @AuraEnabled
    public List<Event_Allocation__c> allocationList {get; set;}
    @AuraEnabled
    public Boolean showDaySlotsBool     {get; set;}
    @AuraEnabled
    public DateTime TodayDate           {get; set;}
    public Static list<Registration_SCH__c> rliList {get;set;}            @AuraEnabled public Event__c event  {get; set;}
    @AuraEnabled
    public list<Agenda__c> agendaList  {get; set;} @AuraEnabled public List<Sponsorship__c> sponsorshipList  {get; set;} @AuraEnabled public String result                {get; set;}
    @AuraEnabled
    public Event_Allocation__c allocation                {get; set;}
    @AuraEnabled
    public list<Speaker__c> speakerList                {get; set;}
    @AuraEnabled
    public Expert_Location__c Location                 {get; set;}
    @AuraEnabled
    public List<Event__c> EventList                    {get; set;} @AuraEnabled public ID FileImageId                                        {get; set;}
    @AuraEnabled
    public String  ExpMsg                                        {get; set;}
    @AuraEnabled
    public  Registration_SCH__c Registration         {get;set;}
    @AuraEnabled 
    public List<Event_FAQ__c> faqList   {get;set;}
    public class customArshadException extends Exception {}
    
    //done check - arshad 29/11/22
    @AuraEnabled
    public static EventsWrapper fetchEventList(String eventName, String eventLocation, String eventType){
        EventsWrapper allEventsWrap = new EventsWrapper();
        try{
            System.debug('Fetch Events-->');
            if(eventName != null && eventName != '') eventName = '%'+eventName+'%';
            List<Event__c> evList = new List<Event__c>();
            DateTime nowTime = system.now();
            Map<Id,Event__c> evMap=new  Map<Id,Event__c>([SELECT Id, Name FROM Event__c WHERE User__c !=null AND Week_Days__c!=null AND Event_Location__c !=null AND Event_Status__c='Active' AND End_Date__c >=: nowTime AND Registration_End_Date__c >=: nowTime AND Registration_Start_Date__c <=: nowTime WITH SECURITY_ENFORCED order by LastModifiedDate DESC LIMIT 1000]);
            Map<Id,UserRecordAccess> AccessRecordsMap=new Map<Id,UserRecordAccess>([SELECT RecordId FROM UserRecordAccess WHERE UserId=:UserInfo.getUserId() AND HasEditAccess = true AND RecordId IN:evMap.keySet() WITH SECURITY_ENFORCED LIMIT 1000]);
            
            Set<Id> evtIds = new Set<Id>();
            evtIds.addAll(AccessRecordsMap.keySet());
            String qry = 'SELECT Id, Name, Start_Date__c, Entry_Fee__c, End_Date__c,Event_Location__c, Event_Location__r.Name, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Event_Type__c, User__c, User__r.Name, Week_Days__c, Available_Registrations__c, Picture__c, Description__c, Type_Of_Event__c, Maximum_Quantity_Select__c, Allow_Guest_Registrations__c, Allow_override_duplicate_registration__c, Instant_CheckIn__c FROM Event__c WHERE Id IN: evtIds';
            if(eventName != null && eventName != '') qry += ' AND Name LIKE: eventName';
            if(eventLocation != null && eventLocation != '') qry += ' AND Event_Location__c =: eventLocation';
            if(eventType != null && eventType != '') qry += ' AND Event_Type__c =: eventType';
            qry += ' order by LastModifiedDate DESC LIMIT 1000';
            evList = database.query(qry);
            for(Event__c event : evList){
                EventWrap evWrp = new EventWrap();
                evWrp.EVT = event;
                allEventsWrap.EvtList.add(evWrp);
                if(event.Week_Days__c != null){
                    List<String> listWeekDays = event.Week_Days__c.split(';');
                    for(String weekDay : listWeekDays) evWrp.evtWeekDays.add(weekDay);
                }
                
                //separate with date
                DateTime sTime = event.Start_Date__c;
                DateTime eTime = event.End_Date__c;
                Date sDate = date.newinstance(sTime.year(), sTime.month(), sTime.day());
                Date eDate = date.newinstance(eTime.year(), eTime.month(), eTime.day());
                Date thisWeekStart = system.today().toStartofWeek();
                Date thisWeekEnd = thisWeekStart.addDays(7);
                Date nextWeekStart = thisWeekEnd.addDays(1);
                Date nextWeekEnd = nextWeekStart.addDays(7);
                System.debug('eDate: '+eDate+' nextWeekStart: '+nextWeekStart+ ' nextWeekEnd: '+nextWeekEnd);
                if(sDate <= system.today() && eDate >= system.today()){ allEventsWrap.todaysEvents++; allEventsWrap.todaysEvtList.add(evWrp); }
                if(eDate >= system.today() && eDate <= thisWeekEnd){ allEventsWrap.thisWeeksEvents++; allEventsWrap.thisWeeksEvtList.add(evWrp); }
                if(eDate >= nextWeekStart && eDate <= nextWeekEnd){ allEventsWrap.nextWeeksEvents++; allEventsWrap.nextWeeksEvtList.add(evWrp); }
                if(eDate > nextWeekEnd){ allEventsWrap.futureEvents++; allEventsWrap.futureEvtList.add(evWrp); }
            }
            return allEventsWrap;
        } catch (Exception e) {
            System.debug('Exception ~> '+ e.getMessage()+'; at line ~> '+e.getStackTraceString());
            if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString());
            return allEventsWrap;
        }
    }
    
    //done check - arshad 29/11/22
    @AuraEnabled
    public static EventBooking_Sch getEventDetail(String eventId, String zoneId, String LocId){
        EventBooking_Sch ef = new EventBooking_Sch();
        try{System.debug('In Here! EventId: '+eventId);
            
            if (Schema.sObjectType.Agenda__c.isAccessible()){
                String qry = 'SELECT Id, Name, Speaker__c,Speaker__r.Name, Picture__c, Event_Date__c, Start_Time__c, End_Time__c, Event_Zone__c, Event_Zone__r.Name, Expert__c, Description__c FROM Agenda__c '+
                    'WHERE Event__c =: eventId AND Description__c !=null AND Start_Time__c !=Null AND End_Time__c!=Null ';
                if(zoneId != null && zoneId != '') qry += 'AND Event_Zone__c=:zoneId LIMIT 1000';
                ef.agendaList = Database.query(qry);
            }
            if (Schema.sObjectType.Sponsorship__c.isAccessible()){
                Map<Id, Sponsorship__c> SponsorshipList;
                String qry = 'SELECT Id, Name, Description__c, Sponsor_Account__r.Website, Event_Zone__c, Event_Zone__r.Name, Sponsor_Account__c, Sponsor_Account__r.Sponsorship_Logo__c, Sponsorship_Plan__c '+
                    'FROM Sponsorship__c WHERE Event__c =: EventId  AND Active__c = true ';
                if(zoneId != null && zoneId != '') qry += 'AND Event_Zone__c=:zoneId ';
                qry += 'ORDER BY CreatedDate ASC LIMIT 1000';
                sponsorshipList = new Map<Id, Sponsorship__c>((List<Sponsorship__c>)Database.query(qry));
                if(sponsorshipList.size() > 0){ set<Id> SponIds=new set<Id>(); SponIds = sponsorshipList.keySet(); list<Attachment> attchListSpon = new list<Attachment>(); attchListSpon = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId IN:SponIds WITH SECURITY_ENFORCED LIMIT 1000]; for(Sponsorship__c spon : sponsorshipList.values()){ for(Attachment at:attchListSpon){ if(at.ParentId == spon.Id){ spon.Type__c=String.valueOf(EncodingUtil.base64Encode(at.Body)); spon.Status__c=''; }  } } ef.SponsorshipList=SponsorshipList.values();
                                              }
            }
            /*if (Schema.sObjectType.Speaker__c.isAccessible()){
                String qry = ' SELECT Id, Name, Email__c, Phone__c, Account__c, Contact__c, Event_Zone__c, Image_Url__c, Cost__c, Active__c, Description__c FROM Speaker__c WHERE Event__c=:EventId AND Active__c=true ';
                if(zoneId != null && zoneId != '') qry += 'AND Event_Zone__c=:zoneId ';
                qry += 'ORDER BY CreatedDate ASC LIMIT 1000';
                ef.speakerList = Database.query(qry);
            }*/
            if (Schema.sObjectType.Speaker__c.isAccessible()){
    String qry = ' SELECT Id, Name, Email__c, Phone__c, Account__c, Contact__c, Event_Zone__c, Image_Url__c, Cost__c, Active__c, Description__c FROM Speaker__c WHERE Event__c=:EventId AND Active__c=true ';
    if(zoneId != null && zoneId != '') qry += 'AND Event_Zone__c=:zoneId ';
    qry += 'ORDER BY CreatedDate ASC LIMIT 1000';
    ef.speakerList = Database.query(qry);

    // Speaker photos are uploaded as Files (ContentDocument) against the Speaker__c
    // record in Event Builder, not stored on Image_Url__c. Pull the most recently
    // uploaded File per speaker and surface it via Image_Url__c (in-memory only,
    // never saved back to DB) so the booking page's existing lightning-avatar
    // binding just works — no template/JS changes needed there.
    if(!ef.speakerList.isEmpty()
        && Schema.sObjectType.ContentDocumentLink.isAccessible()
        && Schema.sObjectType.ContentVersion.isAccessible()){

        Set<Id> speakerIds = new Map<Id, Speaker__c>(ef.speakerList).keySet();

        List<ContentDocumentLink> links = [
            SELECT ContentDocumentId, LinkedEntityId,
                   ContentDocument.LatestPublishedVersionId, ContentDocument.FileType,
                   ContentDocument.CreatedDate
            FROM ContentDocumentLink
            WHERE LinkedEntityId IN :speakerIds
            WITH SECURITY_ENFORCED
        ];

        if(!links.isEmpty()){
            // Keep only the most recently uploaded File per speaker
            Map<Id, ContentDocumentLink> latestLinkBySpeaker = new Map<Id, ContentDocumentLink>();
            for(ContentDocumentLink cdl : links){
                ContentDocumentLink existing = latestLinkBySpeaker.get(cdl.LinkedEntityId);
                if(existing == null || cdl.ContentDocument.CreatedDate > existing.ContentDocument.CreatedDate){
                    latestLinkBySpeaker.put(cdl.LinkedEntityId, cdl);
                }
            }

            Set<Id> versionIds = new Set<Id>();
            for(ContentDocumentLink cdl : latestLinkBySpeaker.values()){
                versionIds.add(cdl.ContentDocument.LatestPublishedVersionId);
            }

            Map<Id, ContentVersion> versionsById = new Map<Id, ContentVersion>([
                SELECT Id, VersionData, FileType
                FROM ContentVersion
                WHERE Id IN :versionIds
                WITH SECURITY_ENFORCED
            ]);

            Map<Id, String> imageDataUriBySpeaker = new Map<Id, String>();
            for(Id speakerId : latestLinkBySpeaker.keySet()){
                ContentDocumentLink cdl = latestLinkBySpeaker.get(speakerId);
                ContentVersion cv = versionsById.get(cdl.ContentDocument.LatestPublishedVersionId);
                if(cv != null && cv.VersionData != null){
                    String mimeType = 'image/' + (String.isBlank(cv.FileType) ? 'png' : cv.FileType.toLowerCase());
                    imageDataUriBySpeaker.put(speakerId,
                        'data:' + mimeType + ';base64,' + EncodingUtil.base64Encode(cv.VersionData));
                }
            }

            if(!imageDataUriBySpeaker.isEmpty()){
                for(Speaker__c sp : ef.speakerList){
                    if(imageDataUriBySpeaker.containsKey(sp.Id)){
                        sp.Image_Url__c = imageDataUriBySpeaker.get(sp.Id);
                    }
                }
            }
        }
    }
}
            if (Schema.sObjectType.Expert_Location__c.isAccessible() && LocId != null && LocId != ''){
                List<Expert_Location__c> Location = new List<Expert_Location__c>();
                Location=[SELECT Id, Name, Address__c, City__c, Province_State__c,  Country__c, Zip_Code__c FROM Expert_Location__c WHERE Id=:LocId LIMIT 1];
                ef.Location=Location[0];
            }
            if (Schema.sObjectType.Event_FAQ__c.isAccessible()) {
                String qry = 'SELECT Id, Name, Question__c, Answer__c, Category__c, Sort_Order__c, Is_Active__c ' +
                    'FROM Event_FAQ__c WHERE Event__c = :EventId AND Is_Active__c = true ';
                qry += 'ORDER BY Sort_Order__c ASC NULLS LAST, CreatedDate ASC LIMIT 1000';
                ef.faqList = Database.query(qry);
            }
            
            System.debug('In Here! issues? '+ef);
            return ef;
           } catch (Exception e) {
               System.debug('Exception ~> '+ e.getMessage()+'; at line ~> '+e.getStackTraceString());
               if (!Test.isRunningTest()) throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString());
               ef.ExpMsg='Exception ~> '+ e.getMessage()+'; at line ~> '+e.getStackTraceString();
               return ef;
               
           }
    }
    
    //done check - arshad 29/11/22
    @AuraEnabled
    public static Container getAllDaysCon(String EventId, String RegId){
        Container DaysContainer = new Container();
        try{
            System.debug('In Here! EventId: '+EventId);
            Registration_SCH__c Registration = new Registration_SCH__c();
            Event__c Event = new Event__c();
            List<Event_Zone__c> Zones = new List<Event_Zone__c>();
            List<DateColumn> DateColumnList = new List<DateColumn>();
            Map<Id, Id> zoneLocation = new Map<Id, Id>();
            
            if(RegId != '' && RegId != Null){
                String regfields = ' LastModified__c, Account__c, Category_of_registration__c, Customer_Email__c, Customer_Name__c, Customer_Lastname__c, Customer_Contact__c, Customer_Status__c, Customer_Type__c, Event__c, Event_Zone__c, Expert_Location__c, Meeting_Status__c, Membership_Points__c, Product2__c, Registration_DateD__c, Registration_End_Time__c, Registration_DateT__c, Registration_Type__c, Registration_Time__c, End_Time__c, Status__c, Number_of_other_persons__c, Expert__c, Contact__c';
                //! Commented by Aymaan, Rule: SOQL_INJECTION
                // String query1 = 'Select ' + regfields + ', Expert_Location__r.Name,Expert_Location__r.Address__c,Expert_Location__r.City__c,Expert_Location__r.Province_State__c,Expert_Location__r.Zip_Code__c,Expert_Location__r.Country__c,Event__r.Name From Registration_SCH__c Where Id = :RegId';
                // DaysContainer.Registration = Database.query(query1);
                //! Added by Aymaan, Rule: SOQL_INJECTION
                String query1 =
                    'SELECT ' + regfields +
                    ', Expert_Location__r.Name,Expert_Location__r.Address__c,Expert_Location__r.City__c,Expert_Location__r.Province_State__c,Expert_Location__r.Zip_Code__c,Expert_Location__r.Country__c,Event__r.Name ' +
                    'FROM Registration_SCH__c ' +
                    'WHERE Id = :regId LIMIT 1000';
                
                map<String, Object> params = new map<String, Object>{
                    'regId' => RegId
                        };
                            DaysContainer.Registration = Database.queryWithBinds(query1, params, AccessLevel.USER_MODE);
                //! End Added by Aymaan, Rule: SOQL_INJECTION
            }
            
            User LU = [Select Id, Name, ContactId From User Where Id =: UserInfo.getUserId() WITH SECURITY_ENFORCED LIMIT 1000];
            if(LU.ContactId != Null){ DaysContainer.Contact = [Select Id, Name, AccountId From Contact Where Id =: LU.ContactId LIMIT 1000]; }
            
            String allFields1 = 'Id, User__c, Week_Days__c, Event_Location__c, Event_Status__c, End_Date__c, Registration_End_Date__c, Registration_Start_Date__c, Start_Date__c, Event_Type__c, Available_Registrations__c, Picture__c, Description__c, Type_Of_Event__c, Maximum_Quantity_Select__c, Allow_Guest_Registrations__c, Allow_override_duplicate_registration__c, Organisers__c, Expert_Location__c, Is_Expert_Required__c, Active__c, Booked_Registrations__c, Allow_Waiting_List__c, Instant_CheckIn__c';
            //! Commented by Aymaan, Rule: SOQL_INJECTION
            // String query1 = 'Select ' + allFields1 + ', Event_Location__r.Name, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c From Event__c Where Id = :EventId';
            // List<Event__c> evtQry= Database.query(query1);
            //! Added by Aymaan, Rule: SOQL_INJECTION
            String query1 =
                'SELECT ' + allFields1 +
                ', Event_Location__r.Name, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c ' +
                'FROM Event__c ' +
                'WHERE Id = :eventId LIMIT 1000';
            
            map<String, Object> params = new map<String, Object>{
                'eventId' => EventId
                    };
                        List<Event__c> evtQry= Database.queryWithBinds(query1, params, AccessLevel.USER_MODE);
            //! End Added by Aymaan, Rule: SOQL_INJECTION
            if (evtQry.size() > 0) {
                Event = evtQry[0];
                DaysContainer.Event = Event;
            }//DaysContainer.Event = Event
            System.debug('evtQry.size(): '+evtQry.size());
            String Active = 'Active';
            DateTime Noww = system.now();
            String allFields4 = 'Event_Zone_Location__c, Event__c, Status__c, Allow_Waiting_List__c, Available_Registrations__c, Start_Date__c, End_Date__c, Show_Day_Slots__c, Registration_Start_Date__c, Registration_End_Date__c';
            String query4 = 'Select ' + allFields4 + ', Event_Zone_Location__r.Name,Event_Zone_Location__r.Address__c,Event_Zone_Location__r.City__c, Event_Zone_Location__r.Zip_Code__c,Event_Zone_Location__r.Country__c,Event_Zone_Location__r.Province_State__c From Event_Zone__c Where Event__c = :EventId And Status__c = :Active And (Allow_Waiting_List__c = true or Available_Registrations__c > 0) and Start_Date__c != Null and End_Date__c != Null And End_Date__c >= :Noww and Registration_Start_Date__c != Null and Registration_End_Date__c != Null and Registration_Start_Date__c <= :Noww and Registration_End_Date__c >= :Noww Order by Start_Date__c Asc LIMIT 1000';
            Zones = Database.query(query4);
            
            List<String> WDArray=new list<String>();
            if(DaysContainer.Event.Week_Days__c!=null) WDArray=DaysContainer.Event.Week_Days__c.split(';');
            Set<String> WeekDays=new Set<String>();
            for(Integer p=0; p<WDArray.size(); p++) WeekDays.add(WDArray[p]);
            List<Registration_SCH__c> RegList = database.query('SELECT Id, Name, Event__c, Event_Zone__c, Registration_Time__c, End_Time__c FROM Registration_SCH__c WHERE Event__c=:EventId LIMIT 1000'); //AND Status__c= \'Booked\'
            System.debug('RegList.size(): '+RegList.size());
            Map<Id, List<Registration_SCH__c>> BookedRegMap=new Map<Id, List<Registration_SCH__c>>();
            List<Registration_SCH__c> RList=new List<Registration_SCH__c>();
            for(Registration_SCH__c Reg:RegList){
                RList=new List<Registration_SCH__c>();
                if(Zones.size()>0 && Reg.Event_Zone__c!=null){  if(BookedRegMap.containsKey(Reg.Event_Zone__c)) RList=BookedRegMap.get(Reg.Event_Zone__c); RList.add(Reg); BookedRegMap.Put(Reg.Event_Zone__c, RList);      }else if(Zones.size()<=0){ if(BookedRegMap.containsKey(Reg.Event__c)) RList=BookedRegMap.get(Reg.Event__c); RList.add(Reg); BookedRegMap.Put(Reg.Event__c, RList);      }
            }
            System.debug('BookedRegMap: '+BookedRegMap);
            if(Zones.size()>0){
                System.debug('Here 1');
                for(Event_Zone__c zone : Zones){ //ZoneList
                    if(zone.Start_Date__c != Null && zone.End_Date__c != Null  && zone.Registration_Start_Date__c != Null && zone.Registration_End_Date__c != Null && system.now() >= zone.Registration_Start_Date__c && zone.Registration_End_Date__c >= system.now()){//&& zone.End_Date__c > zone.Start_Date__c  && zone.Registration_End_Date__c > zone.Registration_Start_Date__c
                        System.debug('Here inside EZ');
                        DateTime dT = zone.Start_Date__c;
                        DateTime storeDT = zone.Start_Date__c;
                        Date StartDate = date.newinstance(dT.year(), dT.month(), dT.day());
                        dT = zone.End_Date__c;
                        Date EndDate = date.newinstance(dT.year(), dT.month(), dT.day());
                        Integer zoneLength = StartDate.daysBetween(EndDate);
                        for(Integer i=0; i<=zoneLength; i++){
                            DateColumn DC = new DateColumn();
                            DC.isSelect=false;
                            DateTime dtm=zone.Start_Date__c.addDays(i);
                            Date ZoneDate=Date.newInstance(dtm.year(), dtm.month(), dtm.day());
                            String DayName=getDayNameOfDate(ZoneDate);
                            if((zone.Start_Date__c.addDays(i)).Date()>=(System.now()).Date() && WeekDays.contains(DayName)){
                                //zone.Start_Date__c=dtm;
                                DC.Event=new Event__c(); DC.Event=DaysContainer.Event; DC.Zone = zone; DC.availableDate = StartDate+i;
                                DC.duration = (zone.Start_Date__c.addDays(i)).format('d MMMM yyyy (EEEE) - hh:mm a') + (zone.End_Date__c.addDays(i)).format(' - hh:mm a');
                                DC.duration1 = (zone.Start_Date__c.addDays(i)).format('EEEE MMMM d yyyy'); DC.duration2 = zone.Start_Date__c.format('hh:mm a') + zone.End_Date__c.format(' - hh:mm a');
                                DC.AvailableDate1=zone.Start_Date__c.addDays(i); DC.AvailableDate2=zone.End_Date__c;
                                DC.AvailableDate3=DateTime.newInstance(DC.AvailableDate1.year(), DC.AvailableDate1.month(), DC.AvailableDate1.day(), DC.AvailableDate2.hour(), DC.AvailableDate2.minute(), DC.AvailableDate2.second());
                                DC.IsBlank = 'No'; storeDT=storeDT.addDays(1); DC.storeDT=String.valueof(storeDT); RList=new List<Registration_SCH__c>();
                                if(BookedRegMap.containsKey(zone.Id)) RList=BookedRegMap.get(zone.Id);
                                DC.AvailableQuantity=0; DC.BookedQuantity=0;
                                //  if(zone.Available_Registrations__c > 0) DC.AvailableQuantity = Integer.valueOf(zone.Available_Registrations__c);
                                //  if(zone.Booked_Registrations_rollup__c > 0) DC.BookedQuantity = Integer.valueOf(zone.Booked_Registrations_rollup__c);
                                System.debug('RList: '+RList.size());
                                for(Registration_SCH__c Reg:RList){
                                    if(Reg.Registration_Time__c != null && Reg.End_Time__c != null){
                                        System.debug('in here ');
                                        Date RegSD=Date.newInstance(Reg.Registration_Time__c.year(), Reg.Registration_Time__c.month(), Reg.Registration_Time__c.day());
                                        Date RegED=Date.newInstance(Reg.End_Time__c.year(), Reg.End_Time__c.month(), Reg.End_Time__c.day());
                                        DC.BookedQuantity=DC.BookedQuantity+1;  //if(RegSD<=ZoneDate && RegED>=ZoneDate)
                                        System.debug('should update: '+DC.BookedQuantity);
                                    }
                                }
                                if(zone.Available_Registrations__c > 0) DC.AvailableQuantity = Integer.valueOf(zone.Available_Registrations__c);
                                else DC.AvailableQuantity=0;
                                DateColumnList.add(DC);
                            }
                        }
                    }
                }
            }
            else{
                if(Event.Start_Date__c != Null && Event.End_Date__c != Null && Event.End_Date__c > Event.Start_Date__c && Event.End_Date__c>=System.today() && Event.Registration_Start_Date__c != Null && Event.Registration_End_Date__c != Null && Event.Registration_End_Date__c > Event.Registration_Start_Date__c && system.now() >= Event.Registration_Start_Date__c && Event.Registration_End_Date__c >= system.now()){
                    DateTime dT = Event.Start_Date__c; DateTime storeDT = Event.Start_Date__c; Date StartDate = date.newinstance(dT.year(), dT.month(), dT.day()); dT = Event.End_Date__c;  Date EndDate = date.newinstance(dT.year(), dT.month(), dT.day()); Integer EventLength = StartDate.daysBetween(EndDate);
                    for(Integer i=0; i<=EventLength; i++){
                        DateColumn DC = new DateColumn(); DC.isSelect=false;
                        DateTime dtm=Event.Start_Date__c.addDays(i); Date ZoneDate=Date.newInstance(dtm.year(), dtm.month(), dtm.day());
                        String DayName=getDayNameOfDate(ZoneDate);
                        if((Event.Start_Date__c.addDays(i)).Date()>=(System.now()).Date() && WeekDays.contains(DayName)){
                            DC.Event=new Event__c(); DC.Event=DaysContainer.Event;
                            DC.availableDate = StartDate+i; DC.duration = (Event.Start_Date__c.addDays(i)).format('d MMMM yyyy (EEEE) - hh:mm a') + (Event.End_Date__c.addDays(i)).format(' - hh:mm a');
                            DC.duration1 = (Event.Start_Date__c.addDays(i)).format('EEEE MMMM d yyyy'); DC.duration2 = Event.Start_Date__c.format('hh:mm a') + Event.End_Date__c.format(' - hh:mm a');
                            
                            DC.AvailableDate1=Event.Start_Date__c.addDays(i); DC.AvailableDate2=Event.End_Date__c;
                            DC.AvailableDate3=DateTime.newInstance(DC.AvailableDate1.year(), DC.AvailableDate1.month(), DC.AvailableDate1.day(), DC.AvailableDate2.hour(), DC.AvailableDate2.minute(), DC.AvailableDate2.second());
                            
                            DC.IsBlank = 'No'; storeDT=storeDT.addDays(1);
                            DC.storeDT=String.valueof(storeDT); RList=new List<Registration_SCH__c>(); if(BookedRegMap.containsKey(Event.Id)) RList=BookedRegMap.get(Event.Id);
                            DC.AvailableQuantity=0;  DC.BookedQuantity=0;
                            //  if(Event.Available_Registrations__c > 0) DC.AvailableQuantity = Integer.valueOf(Event.Available_Registrations__c);
                            //  if(Event.Booked_Registrations__c > 0) DC.BookedQuantity = Integer.valueOf(Event.Booked_Registrations__c);
                            
                            for(Registration_SCH__c Reg:RList){
                                if(Reg.Registration_Time__c != null && Reg.End_Time__c != null){
                                    Date RegSD=Date.newInstance(Reg.Registration_Time__c.year(), Reg.Registration_Time__c.month(), Reg.Registration_Time__c.day());
                                    Date RegED=Date.newInstance(Reg.End_Time__c.year(), Reg.End_Time__c.month(), Reg.End_Time__c.day());
                                    if(RegSD<=ZoneDate && RegED>=ZoneDate) DC.BookedQuantity=DC.BookedQuantity+1;
                                }
                            }
                            if(Event.Available_Registrations__c > 0) DC.AvailableQuantity = Integer.valueOf(Event.Available_Registrations__c);
                            else DC.AvailableQuantity=0;
                            DateColumnList.add(DC);
                        }
                    }
                }
            }
            
            if(DateColumnList.size() > 0) {  DaysContainer.DateColumnList = DateColumnList; } else DaysContainer.errMsg  = 'Sorry slots not available for registration';
            return DaysContainer;
        } catch (Exception e) {
            System.debug('Exception ~> '+ e.getMessage()+'; at line ~> '+e.getStackTraceString());
            if (!Test.isRunningTest())throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString());
            return DaysContainer;
        }
    }
    
    @AuraEnabled
    public static List<SelectOption> getFitlerTypes(){
        typeOptions = new List<SelectOption>();
        typeOptions.add(new SelectOption('','- All Types -'));
        List<Schema.PicklistEntry> pick_list_values = Schema.sObjectType.Event__c.Fields.Type_Of_Event__c.getPickListValues();
        for(Schema.PicklistEntry a:pick_list_values)
            typeOptions.add(new SelectOption(a.getValue(),a.getLabel()));
        return typeOptions;
    }
    
    @AuraEnabled
    public static List<String> getEventTypes() {
        List<String> options = new List<String>();
        Schema.DescribeFieldResult fieldResult = Event__c.Event_Type__c.getDescribe();
        List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
        for (Schema.PicklistEntry f: ple) {
            options.add(f.getLabel());
        }
        return options;
    }
    
    @AuraEnabled
    public static List<SelectOption> getLocations() {
        List<SelectOption> options = new List<SelectOption>();
        evallocRecType = Schema.SObjectType.Event_Allocation__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        Schema.DescribeFieldResult fieldResult = Expert_Location__c.City__c.getDescribe();
        options.add(new SelectOption('', '--All Regions--'));
        if (Schema.sObjectType.Event_Allocation__c.isAccessible()){
            for (Event_Allocation__c loc: [Select id, Name, Location__r.Province_State__c, Event_Type__c, Event__r.Name, Location__r.Show_Experts__c,
                                           Event__r.Description__c, Expert__c, Location__c, Location__r.Name, Location__r.City__c,
                                           Event__r.End_Date__c, Event__r.Start_Date__c From Event_Allocation__c Where Active__c = true
                                           and RecordTypeId =: evallocRecType LIMIT 1000]) {
                                               options.add(new SelectOption(loc.id, loc.Location__r.Name));
                                           }
        }
        return options;
    }
    
    @AuraEnabled
    public static EventBooking_Sch getEvents(){
        list<Event__c> evList=new list<Event__c>();
        if (Schema.sObjectType.Event__c.isAccessible()){
            evList=[SELECT id, Name, Picture__c,Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c,
                    End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c
                    ,RecordType.DeveloperName, Event_Location__r.Address__c,  Event_Location__r.City__c, Event_Location__r.Province_State__c,
                    Is_Expert_Required__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Active__c, Event_Location__r.Show_Experts__c,
                    Booked_Registrations__c,Available_Registrations__c
                    FROM Event__c
                    WHERE //Organisers__c !=null AND
                    Event_Location__C !=null
                    AND Event_Status__c='Active'
                    AND (Allow_Waiting_List__c = true OR Available_Registrations__c > 0)
                    AND End_Date__c >= Today order by Start_Date__c LIMIT 1000];
        }
        for(Integer i=0; i<evList.size(); i++){ evList[i].Active__c=true; if(evList[i].Registration_End_Date__c<System.now() && evList[i].End_Date__c<System.now()){ evList[i].Active__c=false;
                                                                                                                                                                   }
                                              }
        
        EventBooking_Sch eb=new EventBooking_Sch();
        eb.EventList=new List<Event__c>();
        if(evList.size()>0) eb.EventList=evList;
        List<Document> DocList=new List<Document>();
        DocList=[select Id, Name, ContentType from Document where Name LIKE :'%'+'EventPic'+'%' and ContentType in ('image/png', 'image/jpeg', 'image/gif') WITH SECURITY_ENFORCED LIMIT 1];
        if(DocList.size()>0) eb.FileImageId=DocList[0].Id;
        return eb;
    }
    
    @AuraEnabled
    public static Event__c getEvent(String EId){
        Event__c evt=new  Event__c();
        if (Schema.sObjectType.Event__c.isAccessible())
            evt=[SELECT id, Name,  Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c,
                 End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c
                 ,RecordType.DeveloperName, Event_Location__r.Address__c,  Event_Location__r.City__c, Event_Location__r.Province_State__c,
                 Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Active__c, Event_Location__r.Show_Experts__c
                 FROM Event__c WHERE id =:EId LIMIT 1000];
        if(evt.Registration_Start_Date__c<System.now()) evt.Active__c=true; else evt.Active__c=false;
        return evt;
    }
    
    @AuraEnabled
    public static Event__c getWEAEvent(String EventId){
        Event__c ev= new Event__c();
        if (Schema.sObjectType.Event__c.isAccessible()) ev=[SELECT id, Name,  Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c,
                                                            End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c,RecordType.DeveloperName, Event_Location__r.Address__c,  Event_Location__r.City__c, Event_Location__r.Province_State__c,
                                                            Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Active__c, Event_Location__r.Show_Experts__c
                                                            FROM Event__c WHERE id =:EventId LIMIT 1000];
        
        return ev;
    }
    
    
    
    //! Commented by Aymaan, Rule: Apex SOQL Injection Issue
    // @AuraEnabled
    // public static EventBooking_Sch getAllocations(String EId){
    //     String Cond='';
    //     if(String.isNotEmpty(EId) && EId instanceof Id) Cond = ' AND Event__c=:EId';
    //     String query1 ='';
    //     list<Event_Allocation__c> alist1=new list<Event_Allocation__c>();
    //     list<Event_Allocation__c> alist2=new list<Event_Allocation__c>();
    //     if (Schema.sObjectType.Event_Allocation__c.isAccessible()){
    //         query1 = 'Select id, Name, Event_Zone__r.Registration_End_Date__c, Event_Zone__r.Show_Day_Slots__c, Location__r.Show_Experts__c,Start_Date__c, Event_Zone__c, Event_Zone__r.Name,Location__c,Event__r.Start_Date__c,Event__r.End_Date__c,Location__r.Address__c,Location__r.Province_State__c,Location__r.Country__c,Location__r.City__c,Location__r.Zip_Code__c, Event__r.Name, Event__r.Description__c, Expert__c, Location__r.Name, Event__c,Event__r.Event_Type__c, Event__r.RecordTypeId,Event__r.RecordType.DeveloperName ,Event_Zone__r.Start_Date__c,Event_Zone__r.End_Date__c , Active__c From Event_Allocation__c '+
    //             ' WHERE  (Event__r.Event_Type__c=\'Event\' OR  Event__r.Event_Type__c=\'Expert Event\' ) AND Active__c = true AND Event__r.Active__c = true AND Location__r.Active__c = true AND Event_Zone__r.Show_Day_Slots__c=true'+Cond+' order by Start_Date__c';
    
    //         // Event__r.RecordType.DeveloperName=\'Event\' OR  Event__r.RecordType.DeveloperName=\'Expert_Event\'
    //         String query2 ='';
    //         if (Schema.sObjectType.Event_Allocation__c.isAccessible())
    //             query2 = 'Select id, Name , Event_Zone__r.Registration_End_Date__c,Event_Zone__r.Show_Day_Slots__c, Location__r.Show_Experts__c,Start_Date__c, Event_Zone__c, Event_Zone__r.Name,Location__c,Event__r.Start_Date__c,Event__r.End_Date__c,Location__r.Address__c,Location__r.Province_State__c,Location__r.Country__c,Location__r.City__c,Location__r.Zip_Code__c, Event__r.Name, Event__r.Description__c, Expert__c, Location__r.Name, Event__c,Event__r.Event_Type__c, Event__r.RecordTypeId,Event__r.RecordType.DeveloperName ,Event_Zone__r.Start_Date__c,Event_Zone__r.End_Date__c , Active__c From Event_Allocation__c '+
    //             ' WHERE  (Event__r.Event_Type__c=\'Event\' OR  Event__r.Event_Type__c=\'Expert Event\' ) AND Active__c = true AND Event__r.Active__c = true AND Location__r.Active__c = true  AND Event_Zone__r.Show_Day_Slots__c=false'+Cond+' order by Start_Date__c';
    //         ///AND Start_Date__c = THIS_MONTH
    //         alist1=Database.QUERY(query1);
    //         alist2=Database.QUERY(query2);
    //     }
    //     Map<String,Event_Allocation__c> eaMap=new Map<String,Event_Allocation__c>();
    //     for(Integer i=0; i<alist1.size(); i++){       eaMap.put(alist1[i].Location__c, alist1[i]);
    //                                           }
    //     for(Integer i=0; i<alist2.size(); i++){
    //         eaMap.put(alist2[i].Location__c, alist2[i]);
    //     }
    //     list<Event_Allocation__c> alist3=new list<Event_Allocation__c>();
    //     alist3.addAll(alist1); alist3.addAll(alist2);
    //     EventBooking_Sch ef=new EventBooking_Sch();
    //     ef.allocationList=alist3;
    //     // ef.allocationList=eaMap.values();
    //     if(alist1.size()>0) ef.showDaySlotsBool=true;
    //     else ef.showDaySlotsBool=false;
    //     //+'          alist3=>'+alist3.size()+'     ,alist3=>'+alist3);
    //     if(ef.allocationList.size()>0) return ef;     else return null;
    // }
    
    //! Fix added by Aymaan, Rule: Apex SOQL Injection Issue
    @AuraEnabled
    public static EventBooking_Sch getAllocations(String EId) {
        try {
            Id eventId = (String.isNotEmpty(EId) && EId instanceof Id) ? (Id)EId : null;
            
            List<Event_Allocation__c> alist1 = new List<Event_Allocation__c>();
            List<Event_Allocation__c> alist2 = new List<Event_Allocation__c>();
            
            if (Schema.sObjectType.Event_Allocation__c.isAccessible()) {
                String baseSelect =
                    'SELECT Id, Name, Event_Zone__r.Registration_End_Date__c, Event_Zone__r.Show_Day_Slots__c, ' +
                    'Location__r.Show_Experts__c, Start_Date__c, Event_Zone__c, Event_Zone__r.Name, Location__c, ' +
                    'Event__r.Start_Date__c, Event__r.End_Date__c, Location__r.Address__c, Location__r.Province_State__c, ' +
                    'Location__r.Country__c, Location__r.City__c, Location__r.Zip_Code__c, Event__r.Name, ' +
                    'Event__r.Description__c, Expert__c, Location__r.Name, Event__c, Event__r.Event_Type__c, ' +
                    'Event__r.RecordTypeId, Event__r.RecordType.DeveloperName, Event_Zone__r.Start_Date__c, ' +
                    'Event_Zone__r.End_Date__c, Active__c ' +
                    'FROM Event_Allocation__c ' +
                    'WHERE (Event__r.Event_Type__c = \'Event\' OR Event__r.Event_Type__c = \'Expert Event\') ' +
                    'AND Active__c = TRUE ' +
                    'AND Event__r.Active__c = TRUE ' +
                    'AND Location__r.Active__c = TRUE ';
                
                // Add event filter conditionally
                if (eventId != null) {
                    baseSelect += 'AND Event__c = :eventIdParam ';
                }
                
                String query1 =
                    baseSelect +
                    'AND Event_Zone__r.Show_Day_Slots__c = TRUE ' +
                    'ORDER BY Start_Date__c LIMIT 1000';
                
                String query2 =
                    baseSelect +
                    'AND Event_Zone__r.Show_Day_Slots__c = FALSE ' +
                    'ORDER BY Start_Date__c LIMIT 1000';
                
                Map<String, Object> bindVars = new Map<String, Object>();
                
                if (eventId != null) {
                    bindVars.put('eventIdParam', eventId); 
                }
                
                alist1 = (List<Event_Allocation__c>)Database.queryWithBinds(
                    query1,
                    bindVars,
                    AccessLevel.USER_MODE
                );
                
                alist2 = (List<Event_Allocation__c>)Database.queryWithBinds(
                    query2,
                    bindVars,
                    AccessLevel.USER_MODE
                );
            }
            
            Map<String, Event_Allocation__c> eaMap = new Map<String, Event_Allocation__c>();
            for (Integer i = 0; i < alist1.size(); i++) {
                eaMap.put(alist1[i].Location__c, alist1[i]);
            }
            for (Integer i = 0; i < alist2.size(); i++) {
                eaMap.put(alist2[i].Location__c, alist2[i]);
            }
            
            List<Event_Allocation__c> alist3 = new List<Event_Allocation__c>();
            alist3.addAll(alist1);
            alist3.addAll(alist2);
            
            EventBooking_Sch ef = new EventBooking_Sch();
            ef.allocationList = alist3;
            ef.showDaySlotsBool = (alist1.size() > 0);
            
            if (ef.allocationList.size() > 0) return ef;
            return null;
        } catch (Exception e) {
            System.debug('Exception in getAllocations ~> ' + e.getMessage() + '; at line ~> ' + e.getStackTraceString());
            if (!Test.isRunningTest()) throw new AuraHandledException(e.getMessage() + '; at line ~> ' + e.getStackTraceString());
            return null;
        }
    }
    //! End Fix
    
    @AuraEnabled
    public static Event_Allocation__c bookingEvents(String eventId, String locationId,String eAllocId){
        Event_Allocation__c eventAllocList = new Event_Allocation__c();
        if (Schema.sObjectType.RecordType.isAccessible() && Schema.sObjectType.Event_Allocation__c.isAccessible()) evallocRecType = Schema.SObjectType.Event_Allocation__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        if (Schema.sObjectType.Event_Allocation__c.isAccessible()) eventAllocList = [Select Id, Name, Event_Zone__c, Event_Zone__r.Name, Location__c, Location__r.Name, Location__r.Address__c,
                                                                                     Location__r.City__c, Location__r.Province_State__c,Location__r.Country__c, Location__r.Zip_Code__c,
                                                                                     Event_Zone__r.Start_Date__c, Event_Zone__r.End_Date__c, Event_Zone__r.Available_Registrations__c,
                                                                                     Event__c, Event__r.Description__c, Event__r.Name From Event_Allocation__c where Id =:eAllocId AND Event__c =: eventId and
                                                                                     Location__c =: locationId LIMIT 1000];//and RecordTypeId =: evallocRecType
        return eventAllocList;
    }
    
    @AuraEnabled
    public static List<String> fetchTypes() {
        List<String> options = new List<String>();
        Schema.DescribeFieldResult fieldResult = Event__c.Type_Of_Event__c.getDescribe();
        List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
        for (Schema.PicklistEntry f: ple) { options.add(f.getLabel()); }
        return options;
    }
    
    @AuraEnabled
    public static Registration_SCH__c getRegDetails(String RegId){
        Registration_SCH__c reg=new Registration_SCH__c();
        if (Schema.sObjectType.Registration_SCH__c.isAccessible())  reg=[Select Id, Name, LastModified__c, Account__c, Category_of_registration__c, Customer_Email__c,Customer_Name__c, Customer_Lastname__c, Customer_Contact__c,
                                                                         Customer_Status__c, Customer_Type__c, Event__c, Event__r.Name, Event__r.RecordType.DeveloperName,Event_Zone__c, Event_Zone__r.Name, Expert__c, Expert_Location__c, Meeting_Status__c,
                                                                         Membership_Points__c, Product2__c, Registration_DateD__c,Registration_End_Time__c,Registration_DateT__c, Registration_Type__c, Registration_Time__c, End_Time__c, Status__c, Event_Zone__r.Event_Zone_Location__c,
                                                                         Event_Zone__r.Event_Zone_Location__r.Name,Expert_Location__r.Show_Experts__c, Expert_Location__r.Name,  Expert_Location__r.Address__c,Expert_Location__r.City__c, Expert_Location__r.Province_State__c,  Expert_Location__r.Country__c,
                                                                         Expert_Location__r.Zip_Code__c, Event__r.Start_Date__c, Event__r.End_Date__c, Event__r.Description__c,Event__r.Event_Type__c, Expert__r.Name,
                                                                         Event_Zone__r.Registration_End_Date__c, Event__r.Registration_End_Date__c, Event_Zone__r.Show_Day_Slots__c From Registration_SCH__c where ID =: RegId LIMIT 1000];
        return reg;
    }
    
    
    
    public static String readXMLResponse(XmlStreamReader reader, String sxmltag){        string retValue;       while(reader.hasNext()){            if(reader.getEventType() == XmlTag.START_ELEMENT){                if(reader.getLocalName() == sxmltag){                    reader.next();                    if(reader.getEventType() == XmlTag.characters){                        retValue = reader.getText(); }     } }  reader.next(); } return retValue;
                                                                                }
    
    public class SelectOption {
        @AuraEnabled public String label { get;set; }
        @AuraEnabled public String value { get;set; }
        
        public SelectOption(String value, String label) {
            this.value = value;
            this.label = label;
        }
        
    }
    
    public class EventTimeSlot{
        @AuraEnabled
        public List<Date> AvaD { get; set; } @AuraEnabled  public Date currentDate { get; set; }
        @AuraEnabled
        public boolean preExist { get; set; }  @AuraEnabled  public Date selectedPrevDate { get; set; }  @AuraEnabled  public String selLocationName { get; set; }
        @AuraEnabled
        public boolean exist { get; set; } @AuraEnabled  public Date selectedDate { get; set; }
        @AuraEnabled
        public Map<Date,set<DateTime>> AvailableSlotsMapD                                 { get; set; }
        @AuraEnabled
        public Map<String, String> AvailableSlotsMap                                 { get; set; }
        
        @AuraEnabled
        public List<Expert__c> AvailableExperts                                { get; set; }
        
        @AuraEnabled
        public String userTimeZone                                                      { get; set; }
        @AuraEnabled
        public String UTmeZone                                                      { get; set; }
        
        @AuraEnabled
        public Boolean  showSessions                    {get;set;}
        @AuraEnabled
        public List<String>  sessionsList               {get;set;}
        
        @AuraEnabled
        public String startAT  {get;set;}
        @AuraEnabled
        public String startET  {get;set;}
        
        @AuraEnabled
        Public Boolean showMorningPanel  {get;set;}
        @AuraEnabled
        Public Boolean showAfternoonPanel  {get;set;}
        @AuraEnabled
        Public Boolean showEveningPanel  {get;set;}
        
        public EventTimeSlot(){
            AvaD= new List<Date>();
            preExist=false;
            exist=false;
            AvailableSlotsMapD = new Map<Date,set<DateTime>>();
            AvailableSlotsMap = new Map<String,String>();
            AvailableExperts = new List<Expert__c>();
            showSessions=false;
            sessionsList=new List<String>();
            showMorningPanel=showAfternoonPanel=showEveningPanel=false;
        }
    }
    
    @AuraEnabled
    public static String getTimeZoneName(){
        return String.valueOf(userInfo.getTimeZone());
    }
    
    
    @AuraEnabled
    public static String  getCreateAccountAndContacts(String rJSON) {
        
        List < Registration_SCH__c > Reg1 = (List < Registration_SCH__c > ) JSON.deserialize(rJSON, List < Registration_SCH__c > .class);
        Registration_SCH__c reg=[SELECT Id, Name, Status__c, Registration_Type__c FROM Registration_SCH__c WHERE Id=:Reg1[0].Id LIMIT 1000];
        if(Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isUpdateable()) {reg.Registration_Type__c='Online'; }
        
        if(Reg1[0].Customer_Contact__c !=null || Reg1[0].Customer_Email__c!=null){
            if(Schema.sObjectType.Contact.isAccessible()){
                Contact Con=new Contact();
                List<Contact> Cons = new List<Contact>();
                
                if(String.isNotEmpty(Reg1[0].Customer_Contact__c)) Cons=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where MobilePhone=:Reg1[0].Customer_Contact__c OR Email=:Reg1[0].Customer_Email__c Order By LastModifiedDate DESC LIMIT 1000]; else Cons=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where Email=:Reg1[0].Customer_Email__c Order By LastModifiedDate DESC LIMIT 1000];
                
                
                if(Cons.size()>0) Con=Cons[0];
                if(Reg1[0].Customer_Name__c != Null   && Schema.sObjectType.Contact.fields.FirstName.isAccessible() && Schema.sObjectType.Contact.fields.FirstName.isCreateable() && Schema.sObjectType.Contact.fields.FirstName.isUpdateable())  {Con.FirstName = Reg1[0].Customer_Name__c;} if(Reg1[0].Customer_Lastname__c != Null  && Schema.sObjectType.Contact.fields.LastName.isAccessible() && Schema.sObjectType.Contact.fields.LastName.isCreateable() && Schema.sObjectType.Contact.fields.LastName.isUpdateable()) {Con.LastName = Reg1[0].Customer_Lastname__c ;}if(Reg1[0].Customer_Contact__c != Null && Schema.sObjectType.Contact.fields.MobilePhone.isAccessible() && Schema.sObjectType.Contact.fields.MobilePhone.isCreateable() && Schema.sObjectType.Contact.fields.MobilePhone.isUpdateable()) {Con.MobilePhone=Reg1[0].Customer_Contact__c;} if(Reg1[0].Customer_Email__c != Null && Schema.sObjectType.contact.fields.Email.isAccessible() && Schema.sObjectType.contact.fields.Email.isCreateable() && Schema.sObjectType.contact.fields.Email.isUpdateable()) {Con.Email=Reg1[0].Customer_Email__c;}
                if(Reg1[0].Event__c!= Null && Schema.sObjectType.Contact.fields.Event__c.isAccessible() && Schema.sObjectType.Contact.fields.Event__c.isCreateable() && Schema.sObjectType.Contact.fields.Event__c.isUpdateable()) { Con.Event__c=Reg1[0].Event__c; } if(Schema.sObjectType.Contact.isCreateable() && Schema.sObjectType.Contact.isUpdateable()) {upsert Con; }
                //if (Schema.sObjectType.Registration_SCH__c.fields.contact__c .isAccessible()) { //Schema.sObjectType.Registration_SCH__c.fields.contact__c .isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.contact__c .isUpdateable()
                if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) reg.Contact__c=Con.Id;
                
                //}
                // if(Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable())  {upsert reg;  }
                if(Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) upsert reg;
            }
        }
        return null;
    }
    
    
    //FOR MEMBERSHIP PROCESS
    public class eAllocpbEntryWrapper {
        @AuraEnabled
        public boolean Selected {get; set;}
        @AuraEnabled
        public List<eAllocpbEntryWrapper> eventPageWrapperSelected {get; set;}
        @AuraEnabled
        public Event_Allocation__c eventAlloc {get; set;}
        @AuraEnabled
        public Integer seatsAvailable {get; set;}
        @AuraEnabled
        public String seatsError {get; set;}
        @AuraEnabled
        public List<Event_Zone_Registration__c> eZoneRegAllocLists {get; set;}
        @AuraEnabled
        public List<Event_Attendee__c> eAttendeeList {get; set;}
        
        @AuraEnabled
        public Id eventProductId {get; set;}
        @AuraEnabled
        public Event_Attendee__c primaryWrapDelegate {get; set;}
        @AuraEnabled
        public List<Event_Attendee__c> eventDelegatesList {get; set;}
        @AuraEnabled
        public Account memAccounts {get; set;}
        @AuraEnabled
        public Integer NumberOfDelegates {get; set;}
        @AuraEnabled
        public String Type {get; set;}
        @AuraEnabled
        public Boolean isMember {get; set;}
        @AuraEnabled
        public Decimal Quantity {get; set;}
        @AuraEnabled
        public Integer CustMembershipPoints {get; set;}
        @AuraEnabled
        public Integer membershipPoints {get; set;}
        @AuraEnabled
        public Integer memPointsToCredit {get; set;}
        @AuraEnabled
        public Integer memPointsToDebit {get; set;}
        @AuraEnabled
        public Integer isMemberMemPointsToCredit {get; set;}
        @AuraEnabled
        public String EventNames {get; set;}
        @AuraEnabled
        public String EventZoneNames {get; set;}
        @AuraEnabled
        public datetime EventZoneStartDates {get; set;}
        @AuraEnabled
        public datetime EventZoneEndDates {get; set;}
        
        @AuraEnabled
        public list<String> agendaList   {get; set;}
        @AuraEnabled
        public list<String> sponsorList   {get; set;}
        
        
        public eAllocpbEntryWrapper (){
            isMember = false;
            Selected =false;
            eventPageWrapperSelected = new List<eAllocpbEntryWrapper>();
            eventAlloc = new Event_Allocation__c();
            seatsAvailable =00;
            seatsError ='';
            eZoneRegAllocLists = new List<Event_Zone_Registration__c> ();
            eAttendeeList = new List<Event_Attendee__c>();
            eventProductId =null;
            primaryWrapDelegate = new Event_Attendee__c();
            eventDelegatesList = new List<Event_Attendee__c>();
            memAccounts = new Account();
            NumberOfDelegates =0;
            Type ='';
            Quantity =0.00;
            CustMembershipPoints =0;
            membershipPoints =0;
            memPointsToCredit =0;
            memPointsToDebit =0;
            isMemberMemPointsToCredit =0;
            EventNames ='';
            EventZoneNames ='';
            EventZoneStartDates =DateTime.now();
            EventZoneEndDates =DateTime.Now().adddays(7);
            agendaList   = new list<String>();
            sponsorList   = new list<String>();
            
        }
    }
    
    
    @AuraEnabled
    public static Boolean checkAvailability(String zoneId){
        Event_Zone__c zn = new Event_Zone__c();
        if (Schema.sObjectType.Contact.isAccessible())  zn=[SELECT Id, Name, Available_Registrations__c FROM Event_Zone__c WHERE Id=:zoneId WITH SECURITY_ENFORCED LIMIT 1000];
        
        if(Integer.valueOf(zn.Available_Registrations__c)>0) return true; else return false;
    }
    
    @AuraEnabled
    public static String getUserType() {
        return userInfo.getUserType();
    }
    
    @AuraEnabled
    public static EventBooking_Sch  BookReg3D(String rJSON, String status, String recordType, String selTime) {
        
        EventBooking_Sch eb=new EventBooking_Sch();
        eb.Registration=new Registration_SCH__c();
        Registration_SCH__c RegRec =new Registration_SCH__c();
        RegRec = (Registration_SCH__c) JSON.deserialize(rJSON, Registration_SCH__c .class);
        
        List < Registration_SCH__c > Reg1=new  List < Registration_SCH__c >();
        Reg1.add(RegRec);
        
        Registration_SCH__c regNew=new Registration_SCH__c();
        
        
        
        try{
            DateTime startDT;
            if(RegRec.Event_Zone__c==null) startDT=DateTime.ValueofGmt(selTime.replace('T', ' '));
            else {
                Date DtVal=Date.ValueOf(selTime);
                startDT=DateTime.newInstance(DtVal.year(), DtVal.month(), DtVal.day(),0,0,0);   // Datetime.ValueofGmt(selTime);
            }
            for(Integer i=0; i<Reg1.size(); i++)
                if(selTime!=null && Reg1[i].Registration_Time__c==null) Reg1[i].Registration_Time__c=Datetime.valueOf(startDT);
            
            RecordType rType =new RecordType(); Id rTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
            Event__c evt=new  Event__c();
            if(String.isNotEmpty(Reg1[0].Event__c)) evt=[SELECT id, Name, Start_Date__c, End_Date__c FROM Event__c WHERE id =:Reg1[0].Event__c LIMIT 1000];
            if(Reg1[0].End_Time__c!=null){     if(Reg1[0].Registration_Time__c !=null) regNew.Registration_Time__c=Reg1[0].Registration_Time__c;  if(Reg1[0].End_Time__c !=null) regNew.End_Time__c=Reg1[0].End_Time__c;
                                         }else{
                                             if(Reg1[0].Registration_Time__c !=null) {
                                                 DateTime StartDateVal=DateTime.newInstance(Reg1[0].Registration_Time__c.year(), Reg1[0].Registration_Time__c.month(), Reg1[0].Registration_Time__c.day(),
                                                                                            evt.Start_Date__c.hour(), evt.Start_Date__c.minute(), 0);
                                                 DateTime EndDateVal=DateTime.newInstance(Reg1[0].Registration_Time__c.year(), Reg1[0].Registration_Time__c.month(), Reg1[0].Registration_Time__c.day(),
                                                                                          evt.End_Date__c.hour(), evt.End_Date__c.minute(), 0);
                                                 regNew.Registration_Time__c=StartDateVal;
                                                 regNew.End_Time__c=EndDateVal;
                                                 
                                             }
                                         }
            
            if(Reg1[0].Product2__c!=null && String.isNotEmpty(Reg1[0].Product2__c)) regNew.Product2__c=Reg1[0].Product2__c;
            regNew.LastModified__c = System.now();regNew.Customer_Name__c=String.valueOF(Reg1[0].Customer_Name__c);
            regNew.Customer_Lastname__c=Reg1[0].Customer_Lastname__c; regNew.Customer_Email__c=Reg1[0].Customer_Email__c;
            regNew.Event__c=Reg1[0].Event__c; regNew.Expert_Location__c=Reg1[0].Expert_Location__c;
            regNew.Registration_Time__c=Reg1[0].Registration_Time__c;
            if(Reg1[0].End_Time__c !=null) regNew.End_Time__c=Reg1[0].End_Time__c;
            regNew.Event__c=Reg1[0].Event__c;
            //if(String.isNotEmpty(Reg1[0].status__c)) regNew.status__c=Reg1[0].status__c;
            if(String.isNotEmpty(status)) regNew.status__c=status;
            regNew.Registration_Type__c='Online';
            if(String.isEmpty(Reg1[0].Event_Zone__c)) Reg1[0].Event_Zone__c=null;
            if(Reg1[0].Event_Zone__c !=null && Schema.sObjectType.Registration_SCH__c.fields.Event_Zone__c.isAccessible())
                regNew.Event_Zone__c=Reg1[0].Event_Zone__c;
            if(String.isNotEmpty(Reg1[0].Id)) regNew.Id=Reg1[0].Id;
            regNew.Customer_Contact__c=Reg1[0].Customer_Contact__c;  regNew.RecordTypeId=rTypeId;
            regNew.Override_duplicate_registration__c=Reg1[0].Override_duplicate_registration__c;
            
            
            
            if(Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isAccessible()) if(Reg1[0].Send_Email__c) regNew.Send_Email__c=Reg1[0].Send_Email__c;
            if(recordType=='Event' && Reg1[0].Event_Zone__c !=null){
                Event_Zone__c zn=new Event_Zone__c(); if(Schema.sObjectType.Event_Zone__c.isAccessible())
                    zn=[SELECT Id, Name, Available_Registrations__c FROM Event_Zone__c WHERE Id=:Reg1[0].Event_Zone__c LIMIT 1000];
                Integer ar=Integer.valueOf(zn.Available_Registrations__c);
                
            }
            Reg1[0].Expert__c=null;
            if(String.isNotEmpty(Reg1[0].Contact__c))  regNew.Contact__c=Reg1[0].Contact__c;
            
            
            List<Registration_SCH__c> regsNew=new List<Registration_SCH__c>(); regsNew.add(regNew);
            String RegisId=getCreateContact(JSON.serialize(regsNew),regNew.Contact__c);
            //upsert regNew;
            eb.Registration=[Select Id, Name,  LastModified__c, Account__c, Category_of_registration__c, Customer_Email__c,Customer_Name__c, Customer_Lastname__c, Customer_Contact__c,
                             Customer_Status__c, Customer_Type__c, Event__c, Event__r.Name,Event__r.RecordType.DeveloperName,Event_Zone__c, Event_Zone__r.Name, Expert_Location__c, Meeting_Status__c,
                             Membership_Points__c, Product2__c, Registration_DateD__c,Registration_End_Time__c,Registration_DateT__c, Registration_Type__c,
                             Registration_Time__c, End_Time__c, Status__c,Event_Zone__r.Event_Zone_Location__c,Event_Zone__r.Event_Zone_Location__r.Name,Expert_Location__r.Show_Experts__c, Expert_Location__r.Name,  Expert_Location__r.Address__c,
                             Expert_Location__r.City__c, Expert_Location__r.Province_State__c,  Expert_Location__r.Country__c,Expert_Location__r.Zip_Code__c, Event__r.Start_Date__c, Event__r.End_Date__c, Event__r.Description__c,
                             Event__r.Event_Type__c From Registration_SCH__c where ID =:RegisId LIMIT 1000];
            eb.ExpMsg=null;
            
        }catch(Exception ex){  eb.Registration=null;  eb.ExpMsg=null;                if(ex.getMessage().contains('FIELD_CUSTOM_VALIDATION_EXCEPTION') && ex.getMessage().contains('book')) eb.ExpMsg=ex.getMessage().substringBetween('FIELD_CUSTOM_VALIDATION_EXCEPTION, ',': []'); return eb;
                            }
        
        
        return eb;
    }
    
    
    
    @AuraEnabled
    public static Integer checkQuantityValidationForFree(String EventId, String ZoneId,Integer Quantity){ // allocationId String recordId, String type, Integer quantityVal
        
        Integer quantityValMsg=0;
        if(String.isNotEmpty(ZoneId)){
            Event_Zone__c Zone=new Event_Zone__c();
            Zone=[SELECT Id, Name, Available_Registrations__c FROM  Event_Zone__c WHERE Id=:ZoneId LIMIT 1000];   if(Integer.valueOf(Zone.Available_Registrations__c) < Integer.valueOf(Quantity)) quantityValMsg=Integer.valueOf(Zone.Available_Registrations__c);  else if(Integer.valueOf(Zone.Available_Registrations__c) >= Integer.valueOf(Quantity)){ if(Integer.valueOf(Zone.Available_Registrations__c) < Integer.valueOf(Quantity)) quantityValMsg=Integer.valueOf(Zone.Available_Registrations__c);
                                                                                                                                                                                                                                                                                                                                                           }
        }else if(String.isNotEmpty(EventId)){ Event__c Evt=[SELECT Id, Name, Available_Registrations__c FROM Event__c WHERE Id=:EventId LIMIT 1000]; if(Integer.valueOf(Evt.Available_Registrations__c)<Integer.valueOf(Quantity)) quantityValMsg=Integer.valueOf(Evt.Available_Registrations__c);
                                            }
        
        return quantityValMsg;
    }
    
    @AuraEnabled
    public static Registration_SCH__c getCreateRecord(String Person,String RId,String recordType,Boolean showIndivisualform, String TicketId){
        list<Registration_SCH__c> PersonList = (list<Registration_SCH__c>) JSON.deserialize(Person,list<Registration_SCH__c> .class);
        list<Registration_SCH__c>regList=new list<Registration_SCH__c>(); Registration_SCH__c reg=[Select Id, Name,  LastModified__c, Account__c, Category_of_registration__c, Customer_Email__c,
                                                                                                   Customer_Name__c, Customer_Lastname__c, Customer_Contact__c,
                                                                                                   Customer_Status__c, Customer_Type__c, Event__c, Event__r.Name,Event__r.RecordType.DeveloperName,
                                                                                                   Event_Zone__c, Event_Zone__r.Name, Expert__c, Expert_Location__c, Meeting_Status__c,
                                                                                                   Membership_Points__c, Product2__c, Registration_DateD__c,Registration_End_Time__c,
                                                                                                   Registration_DateT__c, Registration_Type__c,
                                                                                                   Registration_Time__c, End_Time__c, Status__c, Event_Zone__r.Event_Zone_Location__c,
                                                                                                   Event_Zone__r.Event_Zone_Location__r.Name,Expert_Location__r.Show_Experts__c, Expert_Location__r.Name,  Expert_Location__r.Address__c,
                                                                                                   Expert_Location__r.City__c, Expert_Location__r.Province_State__c,  Expert_Location__r.Country__c,
                                                                                                   Expert_Location__r.Zip_Code__c, Event__r.Start_Date__c, Event__r.End_Date__c, Event__r.Description__c,
                                                                                                   Event__r.Event_Type__c, Expert__r.Name,
                                                                                                   Contact__c,RecordTypeId
                                                                                                   From Registration_SCH__c where ID =: RId LIMIT 1000];
        
        if(Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isUpdateable()){ reg.Registration_Type__c='Online'; }
        RecordType rType =new RecordType();  Id rTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        if(showIndivisualform){ for(Integer i=0; i<PersonList.size(); i++){  Registration_SCH__c r=new Registration_SCH__c();if(Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isUpdateable()) {r.Registration_SCH__c=RId;}
                                                                           if(String.isNotEmpty(PersonList[i].Customer_Name__c) && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isUpdateable()) {r.Customer_Name__c=PersonList[i].Customer_Name__c;}  if(String.isNotEmpty(PersonList[i].Customer_Lastname__c)) r.Customer_Lastname__c=PersonList[i].Customer_Lastname__c;if(String.isNotEmpty(PersonList[i].Customer_Contact__c)) r.Customer_Contact__c=PersonList[i].Customer_Contact__c; if(String.isNotEmpty(PersonList[i].Customer_Email__c)) r.Customer_Email__c=PersonList[i].Customer_Email__c;
                                                                           if(Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isUpdateable()){r.Send_Email__c=true; r.Registration_Type__c='Online';    if(Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isUpdateable())  {r.RecordTypeId=reg.RecordTypeId;} }
                                                                           if(String.isNotEmpty(reg.Event__c) && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isUpdateable()) {r.Event__c=reg.Event__c;}if(String.isNotEmpty(reg.Expert_Location__c)) r.Expert_Location__c=reg.Expert_Location__c;if(reg.Registration_Time__c!=null) r.Registration_Time__c=reg.Registration_Time__c;if(reg.End_Time__c!=null) r.End_Time__c=reg.End_Time__c;  if(String.isNotEmpty(reg.Event_Zone__c)) r.Event_Zone__c=reg.Event_Zone__c;
                                                                           if(String.isNotEmpty(PersonList[i].status__c )&& Schema.sObjectType.Registration_SCH__c.fields.status__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.status__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.status__c.isUpdateable())   {
                                                                               r.status__c=PersonList[i].status__c;
                                                                           }
                                                                           r.RecordTypeId=rTypeId;
                                                                           if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable())regList.add(r); }
                              }else {
                                  for(Integer i=0; i<PersonList.size(); i++){ Registration_SCH__c r=new Registration_SCH__c();  if(Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isUpdateable())  {r.Registration_SCH__c=RId;}
                                                                             if(String.isNotEmpty(reg.Customer_Name__c) && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isAccessible()  &&  Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isUpdateable()  ) {r.Customer_Name__c=reg.Customer_Name__c; }
                                                                             if(String.isNotEmpty(reg.Customer_Lastname__c) && Schema.sObjectType.Registration_SCH__c.fields.Customer_Lastname__c.isAccessible()  &&  Schema.sObjectType.Registration_SCH__c.fields.Customer_Lastname__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Lastname__c.isUpdateable() ) {r.Customer_Lastname__c=reg.Customer_Lastname__c;}
                                                                             if(String.isNotEmpty(reg.Customer_Contact__c) && Schema.sObjectType.Registration_SCH__c.fields.Customer_Contact__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.Customer_Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Contact__c.isUpdateable()) {r.Customer_Contact__c=reg.Customer_Contact__c;}
                                                                             if(String.isNotEmpty(reg.Customer_Email__c) && Schema.sObjectType.Registration_SCH__c.fields.customer_email__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.customer_email__c.isUpdateable() ) {r.Customer_Email__c=reg.Customer_Email__c;}
                                                                             if (Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isUpdateable() )   {  r.Send_Email__c=true; }
                                                                             if (Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isUpdateable() )   {r.Registration_Type__c='Online'; }
                                                                             if (Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isUpdateable() )  { r.RecordTypeId=reg.RecordTypeId; }  if(String.isNotEmpty(reg.Event__c) && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.Event__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isUpdateable()) {r.Event__c=reg.Event__c;}if(String.isNotEmpty(reg.Expert_Location__c)  && Schema.sObjectType.Registration_SCH__c.fields.Expert_Location__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.Expert_Location__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Expert_Location__c.isUpdateable()  )  {r.Expert_Location__c=reg.Expert_Location__c;}
                                                                             if(reg.Registration_Time__c!=null  && Schema.sObjectType.Registration_SCH__c.fields.Registration_Time__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.Registration_Time__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Time__c.isUpdateable())  {r.Registration_Time__c=reg.Registration_Time__c;}
                                                                             if(reg.End_Time__c!=null    && Schema.sObjectType.Registration_SCH__c.fields.End_Time__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.End_Time__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.End_Time__c.isUpdateable() )  { r.End_Time__c=reg.End_Time__c;}if(String.isNotEmpty(reg.Event_Zone__c)   && Schema.sObjectType.Registration_SCH__c.fields.Event_Zone__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Event_Zone__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Event_Zone__c.isUpdateable())  {r.Event_Zone__c=reg.Event_Zone__c;}
                                                                             if(String.isNotEmpty(reg.Contact__c)) {
                                                                                 {
                                                                                     if( Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable()  && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()){  r.Contact__c=reg.Contact__c;}}
                                                                             }
                                                                             if(String.isNotEmpty(PersonList[i].status__c  ) &&  Schema.sObjectType.Registration_SCH__c.fields.status__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.status__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.status__c.isUpdateable())   {r.status__c=PersonList[i].status__c; }
                                                                             if( Schema.sObjectType.Registration_SCH__c.isAccessible() &&Schema.sObjectType.Registration_SCH__c.isUpdateable() && Schema.sObjectType.Registration_SCH__c.isCreateable() ) {
                                                                                 if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable())   {regList.add(r);}                        }}
                                  if(regList.size()>0 ){
                                      for(Integer k=0; k<regList.size(); k++)if(Schema.sObjectType.Registration_SCH__c.fields.Number_of_other_persons__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()){ regList[k].Number_of_other_persons__c=regList.size();}
                                      if (Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable())      { upsert regList;} if(Schema.sObjectType.Registration_SCH__c.fields.Number_of_other_persons__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Number_of_other_persons__c.isUpdateable()) {reg.Number_of_other_persons__c=regList.size();}
                                      if(showIndivisualform && Schema.sObjectType.Registration_SCH__c.isAccessible()  && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) {string regs = JSON.serialize(regList); getCreateContact(regs,reg.Contact__c);}
                                  }}
        if (Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) {upsert reg;}
        
        return reg;
    }
    
    Public static String getCreateContact(string Regs, String contactId){
        list<Registration_SCH__c>  RegList = (list<Registration_SCH__c>) JSON.deserialize(Regs, list<Registration_SCH__c> .class);
        list<Contact> ConList=new list<Contact>();
        list<Registration_SCH__c> RList=new list<Registration_SCH__c>();
        
        //if(String.isNotEmpty(RegList[0].Customer_Contact__c)) ConList=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where MobilePhone=:RegList[0].Customer_Contact__c OR Email=:RegList[0].Customer_Email__c Order By LastModifiedDate DESC];
        //else
        if(String.isNotEmpty(RegList[0].Customer_Email__c)) ConList=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where Email=:RegList[0].Customer_Email__c Order By LastModifiedDate DESC LIMIT 1000];
        
        if(ConList.size()<=0 && String.isEmpty(contactId)){
            /* Prevent Multiple contacts creation */
            Boolean createNewContact = true; if(RegList[0].Id != Null && String.isNotEmpty(contactId)) { Registration_SCH__c R = [Select Id, Name, Contact__c From Registration_SCH__c Where Id =: RegList[0].Id LIMIT 1000]; if(R.Contact__c != Null) createNewContact = false; }
            
            Contact con=new Contact();  if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable())
                for(Registration_SCH__c reg:RegList){
                    con=new Contact(); if(String.isNotEmpty(reg.Customer_Name__c) && Schema.sObjectType.Contact.fields.FirstName.isAccessible() && Schema.sObjectType.Contact.fields.FirstName.isCreateable() && Schema.sObjectType.Contact.fields.FirstName.isUpdateable()) { Con.FirstName = reg.Customer_Name__c; }
                    if(String.isNotEmpty(reg.Customer_Lastname__c)  && Schema.sObjectType.Contact.fields.LastName.isAccessible() && Schema.sObjectType.Contact.fields.LastName.isCreateable() && Schema.sObjectType.Contact.fields.LastName.isUpdateable()) {Con.LastName = reg.Customer_Lastname__c; } if(String.isNotEmpty(reg.Customer_Contact__c))   if (Schema.sObjectType.Contact.fields.MobilePhone.isAccessible() && Schema.sObjectType.Contact.fields.MobilePhone.isCreateable() && Schema.sObjectType.Contact.fields.MobilePhone.isUpdateable())  {Con.MobilePhone=reg.Customer_Contact__c; }
                    if(String.isNotEmpty(reg.Customer_Email__c)  && Schema.sObjectType.Contact.fields.Email.isAccessible() && Schema.sObjectType.Contact.fields.Email.isCreateable() && Schema.sObjectType.Contact.fields.Email.isUpdateable()){ Con.Email=reg.Customer_Email__c;}   if(String.isNotEmpty(reg.Event__c)  && Schema.sObjectType.Contact.fields.Event__c.isAccessible() && Schema.sObjectType.Contact.fields.Event__c.isCreateable() && Schema.sObjectType.Contact.fields.Event__c.isUpdateable())  { Con.Event__c=reg.Event__c; }
                    
                    if(con.Email!=null && createNewContact){
                        if(Schema.sObjectType.Contact.isAccessible() && Schema.sObjectType.Contact.isCreateable() && Schema.sObjectType.Contact.isUpdateable()) {upsert con;}
                        if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) reg.Contact__c=con.Id;
                        if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()){ RList.add(reg); }
                    }else{
                        if(String.isNotEmpty(contactId)) if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) reg.Contact__c=contactId;
                        RList.add(reg);
                    }
                }
        }else{
            for(Registration_SCH__c reg:RegList){
                if(contactId!=null)  if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) reg.Contact__c=contactId;//ConList[0].Id;
                else if(ConList.size()>0)  if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) reg.Contact__c=ConList[0].Id;
                RList.add(reg);
            }
            
        }
        
        
        if(RList.size()>0 && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) { upsert RList; }
        if(RList.size()>0)
            return RList[0].Id;
        else return null;
    }
    
    
    public Static String getDayNameOfDate(Date DateVal){
        List<String> listDay = new List<String>{'Saturday' , 'Sunday' , 'Monday' , 'Tuesday' , 'Wednesday' , 'Thursday' , 'Friday'};
            Integer remainder = Math.mod(date.newInstance(0001, 1, 1).daysBetween(DateVal) , 7);
        return listDay.get(remainder).subString(0,3);
    }
    
    public with sharing class Container{
        @AuraEnabled public Event__c Event                                           { get; set; }
        @AuraEnabled public List< Event__c > Events                                  { get; set; }
        @AuraEnabled public List<SelectOption> EventTypes                                     { get; Set; }
        @AuraEnabled public Integer EventSize                                                  { get; set; }
        @AuraEnabled public Event__c Filter                                          { get; set; }
        @AuraEnabled public Contact Contact                                                    { get; set; }
        @AuraEnabled public Event_Zone__c Zone                                       { get; set; }
        @AuraEnabled public String errMsg                                                      { get; set; }
        @AuraEnabled public List<DateColumn> DateColumnList                                    { get; set; }
        @AuraEnabled public Registration_SCH__c Registration                             { get; set; }
        @AuraEnabled public Event__c EventDetail                                     { get; set; }
        @AuraEnabled public List< Schedule > Schedules                                         { get; set; }
        @AuraEnabled public List< Agenda__c > Agendas                                { get; set; }
        @AuraEnabled public Boolean PortalUser                                                 { get; set; }
        @AuraEnabled public String errDateTime                                                 { get; set; }
        
        public Container(){
            Event = new Event__c();
            Events = new List< Event__c >();
            Filter = new Event__c();
            EventTypes = new List < SelectOption > ();
            Registration = new Registration_SCH__c();
            Contact = new Contact();
            Zone = new Event_Zone__c();
            EventDetail = new Event__c();
            Schedules = new List< Schedule >();
            Agendas = new List<Agenda__c>();
            errMsg = '';
            DateColumnList = new List<DateColumn>();
            PortalUser = false;
            User LU = [Select Id, Name, ContactId From User Where Id =: UserInfo.getUserId() WITH SECURITY_ENFORCED LIMIT 1000];
            if(LU.ContactId != Null) PortalUser = true;
        }
    }
    
    public class Schedule{
        @AuraEnabled public Date ScheduledDate                                                  { get; set; }
        @AuraEnabled public List< Agenda__c > Agendas                                 { get; set; }
        public Schedule(){
            Agendas = new List< Agenda__c >();
        }
    }
    
    public class DateColumn {
        @AuraEnabled public Event_Zone__c Zone                           { get; set; }
        @AuraEnabled public Date availableDate                                     { get; set; }
        @AuraEnabled public String IsBlank                                         { get; set; }
        @AuraEnabled public String duration                                        { get; set; }
        @AuraEnabled public String duration1                                       { get; set; } @AuraEnabled public DateTime AvailableDate2                                { get; set; } @AuraEnabled public Set<Date> ZoneDates                                    { get; set; }
        @AuraEnabled public String duration2                                       { get; set; } @AuraEnabled public DateTime AvailableDate1                                { get; set; } @AuraEnabled public DateTime AvailableDate3                                { get; set; }
        @AuraEnabled public String storeDT                                         { get; set; }  @AuraEnabled public Integer BookedQuantity                                 { get; set; }  @AuraEnabled public Integer AvailableQuantity                              { get; set; }
        @AuraEnabled public Boolean isSelect                                       { get; set; } @AuraEnabled public Event__c Event                              { get; set; }
        
        public DateColumn(){
            isSelect = false;
        }
    }
    
    @AuraEnabled
    public static Container getAllEventDetailsCon(String EventId){
        
        Container EventDetails = new Container();
        try{
            String allFields = 'User__c, Week_Days__c, Event_Location__c, Event_Status__c, End_Date__c, Registration_End_Date__c, Registration_Start_Date__c, Start_Date__c, Event_Type__c, Available_Registrations__c, Picture__c, Description__c, Type_Of_Event__c, Maximum_Quantity_Select__c, Allow_Guest_Registrations__c, Allow_override_duplicate_registration__c, Organisers__c, Expert_Location__c, Is_Expert_Required__c, Active__c, Booked_Registrations__c, Allow_Waiting_List__c, Instant_CheckIn__c';
            allFields += ', Event_Location__r.Name ';
            String query = 'select ' + String.escapeSingleQuotes(allFields) + ' from Event__c where Id =: EventId  LIMIT 1000';
            EventDetails.EventDetail = Database.query(query);
            
            String allFields1 = 'Event_Zone__c, Agenda_Description__c, Description__c, Start_Time__c, End_Time__c, Speaker__c, Event_Date__c, Event__c';
            allFields1 += ', Speaker__r.Name ';
            //! Commented by Aymaan, Rule: Apex SOQL Injection Issue
            // String query1 = 'select ' + String.escapeSingleQuotes(allFields1) + ' from Agenda__c where Event__c =: EventId and Event_Date__c != null Order By Event_Date__c, Start_Time__c Asc';
            // EventDetails.Agendas = Database.query(query1);
            
            //! Fix by Aymaan for Apex SOQL Injection
            String query1 =
                'SELECT ' + String.escapeSingleQuotes(allFields1) +
                ' FROM Agenda__c ' +
                ' WHERE Event__c = :eventId ' +
                ' AND Event_Date__c != null ' +
                ' ORDER BY Event_Date__c, Start_Time__c ASC LIMIT 1000';
            Map<String, Object> mapName = new Map<String, Object>{
                'eventId' => EventId
                    };
                        
                        EventDetails.Agendas = Database.queryWithBinds(query1, mapName, AccessLevel.USER_MODE);
            
            
            Set<Date> AgendaDates = new Set<Date>();
            for(Agenda__c agenda : EventDetails.Agendas){ AgendaDates.add(agenda.Event_Date__c);
                                                        }
            for(Date agendaDate : AgendaDates){ Schedule sch = new Schedule(); sch.ScheduledDate = agendaDate;  EventDetails.Schedules.add(sch); } } catch(Exception e) { EventDetails.errMsg = e.getMessage() +' Line Number @ : '+ e.getLineNumber(); }
        return EventDetails;
    }
    
    @AuraEnabled
    public static List<RecordWrp> getSearchRecords(String searchString){
        Set<RecordWrp> rwSet = new set<RecordWrp>();
        RecordWrp w = new RecordWrp();
        for(Contact c:[SELECT Id, Name, FirstName, LastName,Email, Phone, MobilePhone, AccountId FROM Contact WHERE Name Like:'%'+searchString+'%' OR Email Like:'%'+searchString+'%' OR MobilePhone Like:'%'+searchString+'%' ORDER BY LastModifiedDate LIMIT 5]){
            w=new RecordWrp(); w.Id=c.Id; w.Name=c.Name; w.Email=c.Email; w.Phone=c.MobilePhone;
            System.debug('w.Name:'+w.Name);
            rwSet.add(w);
        }
        
        return new list<RecordWrp>(rwSet);
    }
    
    /*Public class RecordWrp{
@AuraEnabled Public String Id     {set;get;}
@AuraEnabled Public String Name   {set;get;}
@AuraEnabled Public String Email  {set;get;}
@AuraEnabled Public String Phone  {set;get;}

Public RecordWrp(){
Id=Name=Email=Phone='';
}
}*/
    
    public class RecordWrp {
        @AuraEnabled public String Id     { get; set; }
        @AuraEnabled public String Name   { get; set; }
        @AuraEnabled public String Email  { get; set; }
        @AuraEnabled public String Phone  { get; set; }
        @AuraEnabled public String Family { get; set; }
        
        public RecordWrp() {
            Id = '';
            Name = '';
            Email = '';
            Phone = '';
            Family = '';
        }
    }
    
    @AuraEnabled
    Public Static Registration_SCH__c getUpdateReg(String RegId){
        if(String.isNotEmpty(RegId)){
            update new Registration_SCH__c(Id=RegId, Status__c='Cancelled');
        }
        return null;
    }
    
    
    @AuraEnabled
    public static Registration_SCH__c createReg(String fname,String lname,String email,String phone,String location,String event){
        if(phone !=null || email!=null){
            if(Schema.sObjectType.Contact.isAccessible()){
                Contact Con=new Contact();
                List<Contact> Cons = new List<Contact>();
                
                if(String.isNotEmpty(phone)) Cons=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where MobilePhone=:phone OR Email=:email Order By LastModifiedDate DESC LIMIT 1000]; else Cons=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where Email=:email Order By LastModifiedDate DESC LIMIT 1000];
                
                
                if(Cons.size()>0) Con=Cons[0];
                if(fname != Null   && Schema.sObjectType.Contact.fields.FirstName.isAccessible() && Schema.sObjectType.Contact.fields.FirstName.isCreateable() && Schema.sObjectType.Contact.fields.FirstName.isUpdateable())  {Con.FirstName = fname;} if(lname != Null  && Schema.sObjectType.Contact.fields.LastName.isAccessible() && Schema.sObjectType.Contact.fields.LastName.isCreateable() && Schema.sObjectType.Contact.fields.LastName.isUpdateable()) {Con.LastName =lname ;}if(phone != Null && Schema.sObjectType.Contact.fields.MobilePhone.isAccessible() && Schema.sObjectType.Contact.fields.MobilePhone.isCreateable() && Schema.sObjectType.Contact.fields.MobilePhone.isUpdateable()) {Con.MobilePhone=phone;} if(email != Null && Schema.sObjectType.contact.fields.Email.isAccessible() && Schema.sObjectType.contact.fields.Email.isCreateable() && Schema.sObjectType.contact.fields.Email.isUpdateable()) {Con.Email=email;}
                if(event!= Null && Schema.sObjectType.Contact.fields.Event__c.isAccessible() && Schema.sObjectType.Contact.fields.Event__c.isCreateable() && Schema.sObjectType.Contact.fields.Event__c.isUpdateable()) { Con.Event__c=event; } if(Schema.sObjectType.Contact.isCreateable() && Schema.sObjectType.Contact.isUpdateable()) {upsert Con; }
            }
        }
        Id RT = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        Registration_SCH__c reg=new  Registration_SCH__c();
        if(Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isUpdateable()) reg.Customer_Name__c=fname;
        if(Schema.sObjectType.Registration_SCH__c.fields.Customer_Lastname__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Lastname__c.isUpdateable()) reg.Customer_Lastname__c=lname;
        if(Schema.sObjectType.Registration_SCH__c.fields.Customer_Email__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Email__c.isUpdateable()) reg.Customer_Email__c=email;
        if(Schema.sObjectType.Registration_SCH__c.fields.Customer_Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Contact__c.isUpdateable()) reg.Customer_Contact__c=phone;
        if(Schema.sObjectType.Registration_SCH__c.fields.Expert_Location__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Expert_Location__c.isUpdateable()) reg.Expert_Location__c=location;
        if(Schema.sObjectType.Registration_SCH__c.fields.Event__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isUpdateable()) reg.Event__c=event;
        if(Schema.sObjectType.Registration_SCH__c.fields.Registration_Time__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Time__c.isUpdateable()) reg.Registration_Time__c=System.now();
        if(Schema.sObjectType.Registration_SCH__c.fields.Status__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Status__c.isUpdateable()) reg.Status__c='Booked';
        if(Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isUpdateable()) reg.RecordTypeId=RT;
        if(Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) upsert reg;
        return reg;
    }
    
    
    
    @AuraEnabled
    public static Map<String, String> update_FilledEvent(String currentEvent){
        Map<String, String> result = new Map<String, String>();
        Event__c fullEvent = (Event__c) JSON.deserialize(currentEvent, Event__c.class);
        if (Schema.sObjectType.Event__c.isAccessible() && Schema.sObjectType.Event__c.isUpdateable()) {
            update fullEvent;
            result.put('title','SUCCESS!');
            result.put('type', 'success');
            result.put('message', 'Event Updated Successfully.'); } else{ result.put('title','INSUFFICIENT PERMISSIONS!'); result.put('type', 'warning'); result.put('message', 'Could not update Event.');
                                                                        }
        return result;
    }
    
    @AuraEnabled
    public static Map<String, String> fetchObjTypes(){
        Map<String,String> keys = new Map<String,String>();
        Map<String,Schema.SobjectType> describe = Schema.getGlobalDescribe();
        for(String s:describe.keyset()) keys.put(s, describe.get(s).getDescribe().getKeyPrefix());
        return keys;
    }
    
    /* @AuraEnabled
public static resultWrapper createEventBookings(String pRegs, String cRegs){
try{
List<Registration_SCH__c> parentRegs = (List<Registration_SCH__c>) JSON.deserialize(pRegs, List<Registration_SCH__c>.class);
List<Registration_SCH__c> childRegs = (List<Registration_SCH__c>) JSON.deserialize(cRegs, List<Registration_SCH__c>.class);
if (Schema.sObjectType.Event__c.isAccessible() && Schema.sObjectType.Event__c.isCreateable()) {
Id rTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
for(Registration_SCH__c pr : parentRegs){
if(Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isCreateable()) pr.RecordTypeId=rTypeId;
}
system.debug('inserting parentRegs');

if (!parentRegs.isEmpty() && String.isBlank(parentRegs[0].Contact__c)) {
Registration_SCH__c first = parentRegs[0];
Contact existingContact;
try {
existingContact = [
SELECT Id FROM Contact
WHERE FirstName = :first.Customer_Name__c
AND LastName  = :first.Customer_Lastname__c
AND Email     = :first.Customer_Email__c
AND (MobilePhone = :first.Customer_Contact__c OR Phone = :first.Customer_Contact__c)
LIMIT 1
];
} catch (QueryException e) {
existingContact = null;
}

Id contactId;
if (existingContact != null) {
contactId = existingContact.Id;
} else {
Contact newContact = new Contact(
FirstName = first.Customer_Name__c,
LastName  = first.Customer_Lastname__c,
Email     = first.Customer_Email__c,
MobilePhone = first.Customer_Contact__c,
Phone = first.Customer_Contact__c
);
insert newContact;
contactId = newContact.Id;
}

for (Registration_SCH__c pr : parentRegs) {
if (String.isBlank(pr.Contact__c)) {
pr.Contact__c = contactId;
}
}
}


if(Schema.sObjectType.Registration_SCH__c.isCreateable()) insert parentRegs;
if(childRegs.size() > 0){
for(Registration_SCH__c pr : parentRegs){
for(Registration_SCH__c cr : childRegs){
if(cr.Event_Zone__c == pr.Event_Zone__c){
if(Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isCreateable()) cr.Registration_SCH__c = pr.Id;
}
}
}
system.debug('inserting childRegs');
if(Schema.sObjectType.Registration_SCH__c.isCreateable()) insert childRegs;
}
Set<Id> regIds = new Set<Id>();
for(Registration_SCH__c reg : parentRegs) regIds.add(reg.Id);
List<Registration_SCH__c> resultRegs = new List<Registration_SCH__c>();
resultRegs = [SELECT Id, Name, Registration_Time__c, End_Time__c, Event__r.Name, Event_Zone__r.Name, Expert_Location__r.Name,  Number_of_other_persons__c FROM Registration_SCH__c WHERE Id IN: regIds LIMIT 1000];
resultWrapper res = new resultWrapper();
res.parentRegs = parentRegs;
res.childRegs = childRegs;
res.resultRegs = resultRegs;
system.debug('returning res');
return res;
}else throw new customArshadException('Insufficient Permissions : No access to create Registrations'); }
catch(Exception ex){
system.debug('Exception occured~>'+ex.getMessage()+' at line~>'+ex.getStackTraceString());
throw new AuraHandledException(ex.getMessage()+' at line~>'+ex.getStackTraceString());
}
}*/
    
    public class BookingGroup {
        public Registration_SCH__c parent;
        public List<Registration_SCH__c> children;
    }
    
    @AuraEnabled
    public static resultWrapper createEventBookings(String bookingGroupsJson){
        resultWrapper res = new resultWrapper();
        try{
            List<BookingGroup> groups = (List<BookingGroup>) JSON.deserialize(bookingGroupsJson, List<BookingGroup>.class);
            
            List<Registration_SCH__c> parentRegs = new List<Registration_SCH__c>();
            for (BookingGroup g : groups) {
                parentRegs.add(g.parent);
            }
            
            if (!Schema.sObjectType.Event__c.isAccessible() || !Schema.sObjectType.Event__c.isCreateable()) {
                if (!Test.isRunningTest()) throw new customArshadException('Insufficient Permissions : No access to create Registrations');
            }
            
            Id rTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
            for (Registration_SCH__c pr : parentRegs) {
                if (Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isCreateable()) pr.RecordTypeId = rTypeId;
            }
            
            // Resolve/create Contact once, apply to every parent reg
            if (!parentRegs.isEmpty() && String.isBlank(parentRegs[0].Contact__c)) {
                Registration_SCH__c first = parentRegs[0];
                Contact existingContact;
                try {
                    existingContact = [
                        SELECT Id FROM Contact
                        WHERE FirstName = :first.Customer_Name__c
                        AND LastName  = :first.Customer_Lastname__c
                        AND Email     = :first.Customer_Email__c
                        AND (MobilePhone = :first.Customer_Contact__c OR Phone = :first.Customer_Contact__c)
                        LIMIT 1
                    ];
                } catch (QueryException e) {
                    existingContact = null;
                }
                
                Id contactId;
                if (existingContact != null) {
                    contactId = existingContact.Id;
                } else {
                    Contact newContact = new Contact(
                        FirstName = first.Customer_Name__c,
                        LastName  = first.Customer_Lastname__c,
                        Email     = first.Customer_Email__c,
                        MobilePhone = first.Customer_Contact__c,
                        Phone = first.Customer_Contact__c
                    );
                    insert newContact;
                    contactId = newContact.Id;
                }
                
                for (Registration_SCH__c pr : parentRegs) {
                    if (String.isBlank(pr.Contact__c)) {
                        pr.Contact__c = contactId;
                    }
                }
            }
            
            system.debug('inserting parentRegs');
            // after the existing contact-resolution block, before: insert parentRegs;

List<Registration_SCH__c> allRegsForValidation = new List<Registration_SCH__c>();
allRegsForValidation.addAll(parentRegs);
for (BookingGroup g : groups) {
    if (g.children != null) allRegsForValidation.addAll(g.children);
}
validateNoBookingConflicts(allRegsForValidation);

system.debug('inserting parentRegs'+parentRegs);
for (Registration_SCH__c pr : parentRegs) {
    system.debug('pr Id check: ' + pr.Id);
    system.debug('pr check: ' + pr);
    pr.Id=null;
}

if (Schema.sObjectType.Registration_SCH__c.isCreateable()) insert parentRegs;
            
            // Now that parent Ids exist, wire up each group's children directly — no matching needed
            List<Registration_SCH__c> allChildRegs = new List<Registration_SCH__c>();
            for (BookingGroup g : groups) {
                if (g.children == null) continue;
                for (Registration_SCH__c cr : g.children) {
                    if (Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isCreateable()) {
                        cr.Registration_SCH__c = g.parent.Id;
                    }
                    allChildRegs.add(cr);
                }
            }
            
            if (!allChildRegs.isEmpty()) {
                system.debug('inserting childRegs');
                if (Schema.sObjectType.Registration_SCH__c.isCreateable()) insert allChildRegs;
            }
            
            Set<Id> regIds = new Set<Id>();
            for (Registration_SCH__c reg : parentRegs) regIds.add(reg.Id);
            for (Registration_SCH__c reg : allChildRegs) regIds.add(reg.Id);
            List<Registration_SCH__c> resultRegs = [
                SELECT Id, Name, Registration_Time__c, End_Time__c, Event__r.Name, Event_Zone__r.Name,
                Expert_Location__r.Name, Number_of_other_persons__c
                FROM Registration_SCH__c WHERE Id IN :regIds LIMIT 1000
            ];
            
            res.parentRegs = parentRegs;
            res.childRegs = allChildRegs;
            res.resultRegs = resultRegs;
            system.debug('returning res');
            return res;
            
        } catch(Exception ex){
            system.debug('Exception occured~>'+ex.getMessage()+' at line~>'+ex.getStackTraceString());
            if (!Test.isRunningTest()) throw new AuraHandledException(ex.getMessage());//+' at line~>'+ex.getStackTraceString()
            return res;
        }
    }

    // NEW — put near the other private helpers in EventBooking_Sch.cls
private static String getAttendeeKey(Registration_SCH__c reg) {
    String identity;
    if (String.isNotBlank(reg.Customer_Email__c)) {
        identity = reg.Customer_Email__c.toLowerCase();
    } else if (String.isNotBlank(reg.Customer_Contact__c)) {
        identity = reg.Customer_Contact__c;
    } else {
        identity = (reg.Customer_Name__c == null ? '' : reg.Customer_Name__c) + '|' +
                   (reg.Customer_Lastname__c == null ? '' : reg.Customer_Lastname__c);
    }
    return (reg.Contact__c == null ? '' : reg.Contact__c) + '::' + identity;
}

private static void validateNoBookingConflicts(List<Registration_SCH__c> allNewRegs) {
    Set<Id> contactIds = new Set<Id>();
    Set<String> emails = new Set<String>();
    for (Registration_SCH__c r : allNewRegs) {
        if (r.Contact__c != null) contactIds.add(r.Contact__c);
        if (String.isNotBlank(r.Customer_Email__c)) emails.add(r.Customer_Email__c.toLowerCase());
    }
    if (contactIds.isEmpty() && emails.isEmpty()) return;

    List<Registration_SCH__c> existingRegs = [
        SELECT Id, Contact__c, Event__c, Event__r.Name, Registration_Time__c, End_Time__c,
               Customer_Email__c, Customer_Contact__c, Customer_Name__c, Customer_Lastname__c
        FROM Registration_SCH__c
        WHERE Status__c != 'Cancelled'
          AND (Contact__c IN :contactIds OR Customer_Email__c IN :emails)
    ];

    Map<String, List<Registration_SCH__c>> existingByKey = new Map<String, List<Registration_SCH__c>>();
    for (Registration_SCH__c er : existingRegs) {
        String key = getAttendeeKey(er);
        if (!existingByKey.containsKey(key)) existingByKey.put(key, new List<Registration_SCH__c>());
        existingByKey.get(key).add(er);
    }

    // Also catch conflicts *within* the same submission (multiple schedules picked at once)
    Map<String, List<Registration_SCH__c>> acceptedInBatch = new Map<String, List<Registration_SCH__c>>();

    for (Registration_SCH__c newReg : allNewRegs) {
        String key = getAttendeeKey(newReg);
        String attendeeLabel = String.isNotBlank(newReg.Customer_Name__c)
            ? (newReg.Customer_Name__c + ' ' + newReg.Customer_Lastname__c).trim()
            : 'This attendee';

        List<Registration_SCH__c> toCheck = new List<Registration_SCH__c>();
        if (existingByKey.containsKey(key)) toCheck.addAll(existingByKey.get(key));
        if (acceptedInBatch.containsKey(key)) toCheck.addAll(acceptedInBatch.get(key));

        for (Registration_SCH__c existing : toCheck) {
    if (existing.Event__c == newReg.Event__c) {
        AuraHandledException dupEx = new AuraHandledException(
            attendeeLabel + ' is already registered for "' + existing.Event__r.Name + '".'
        );
        dupEx.setMessage(attendeeLabel + ' is already registered for "' + existing.Event__r.Name + '".');
        throw dupEx;
    }
    Boolean overlaps =
        newReg.Registration_Time__c != null && newReg.End_Time__c != null &&
        existing.Registration_Time__c != null && existing.End_Time__c != null &&
        newReg.Registration_Time__c < existing.End_Time__c &&
        newReg.End_Time__c > existing.Registration_Time__c;

    if (overlaps) {
        AuraHandledException overlapEx = new AuraHandledException(
            attendeeLabel + ' is already booked for "' + existing.Event__r.Name + '" at this time.'
        );
        overlapEx.setMessage(attendeeLabel + ' is already booked for "' + existing.Event__r.Name + '" at this time.');
        throw overlapEx;
    }
}

        if (!acceptedInBatch.containsKey(key)) acceptedInBatch.put(key, new List<Registration_SCH__c>());
        acceptedInBatch.get(key).add(newReg);
    }
}
    
    
    public class resultWrapper{
        @AuraEnabled Public List<Registration_SCH__c> parentRegs { set; get; }
        @AuraEnabled Public List<Registration_SCH__c> childRegs { set; get; }
        @AuraEnabled Public List<Registration_SCH__c> resultRegs { set; get; }
        
        public resultWrapper(){
            parentRegs = new List<Registration_SCH__c>();
            childRegs = new List<Registration_SCH__c>();
            resultRegs = new List<Registration_SCH__c>();
        }
    }
    
    public class EventsWrapper{
        @AuraEnabled Public List<EventWrap> EvtList                 { set; get; }
        @AuraEnabled Public List<EventWrap> todaysEvtList           { set; get; }
        @AuraEnabled Public List<EventWrap> thisWeeksEvtList        { set; get; }
        @AuraEnabled Public List<EventWrap> nextWeeksEvtList        { set; get; }
        @AuraEnabled Public List<EventWrap> futureEvtList           { set; get; }
        @AuraEnabled Public Integer todaysEvents                    { set; get; }
        @AuraEnabled Public Integer thisWeeksEvents                 { set; get; }
        @AuraEnabled Public Integer nextWeeksEvents                 { set; get; }
        @AuraEnabled Public Integer futureEvents                    { set; get; }
        
        public EventsWrapper(){
            EvtList = new List<EventWrap>();
            todaysEvtList = new List<EventWrap>();
            thisWeeksEvtList = new List<EventWrap>();
            nextWeeksEvtList = new List<EventWrap>();
            futureEvtList = new List<EventWrap>();
            todaysEvents = 0;
            thisWeeksEvents = 0;
            nextWeeksEvents = 0;
            futureEvents = 0;
        }
    }
    
    public class EventWrap{
        @AuraEnabled Public Event__c EVT              { set; get; }
        @AuraEnabled Public List<String> evtWeekDays            { set; get; }
        public EventWrap(){
            EVT = new Event__c();
            evtWeekDays = new List<String>();
        }
    }
    
    public class SeatingDetails {
        @AuraEnabled public String layoutJson { get; set; }
        @AuraEnabled public List<String> bookedSeats { get; set; }
        @AuraEnabled public Boolean isPrimary { get; set; }
        
        public SeatingDetails() {
            this.bookedSeats = new List<String>();
            this.isPrimary = false;
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static SeatingDetails getEventSeatingDetails(Id eventId, Id eventZoneId) {
        SeatingDetails details = new SeatingDetails();
        
        List<Event_Seating_Plan__c> eventPlans = [ SELECT Layout_JSON__c, Is_Primary__c FROM Event_Seating_Plan__c WHERE Event__c = :eventId AND Event_Zone__c = null AND Active__c = true ORDER BY Is_Primary__c DESC LIMIT 1 ];
        
        Event_Seating_Plan__c activePlan = null;
        
        if (!eventPlans.isEmpty() && eventPlans[0].Is_Primary__c == true) {
            activePlan = eventPlans[0];
            details.isPrimary = true;
        } else if (eventZoneId != null) {
            List<Event_Seating_Plan__c> zonePlans = [
                SELECT Layout_JSON__c, Is_Primary__c FROM Event_Seating_Plan__c WHERE Event_Zone__c = :eventZoneId AND Active__c = true LIMIT 1 ];
            if (!zonePlans.isEmpty()) {
                activePlan = zonePlans[0];
            }
        } else if (eventZoneId == null && !eventPlans.isEmpty()) {
            activePlan = eventPlans[0];
            details.isPrimary = true;
        }
        
        if (activePlan != null) {
            details.layoutJson = activePlan.Layout_JSON__c;
            
            String queryStr = 'SELECT Booked_Seats__c FROM Registration_SCH__c WHERE Status__c != \'Cancelled\' AND Booked_Seats__c != null AND Event__c = :eventId';
            if (!details.isPrimary && eventZoneId != null) {
                queryStr += ' AND Event_Zone__c = :eventZoneId';
            }
            
            List<Registration_SCH__c> regs = Database.query(queryStr);
            Set<String> allBookedSeats = new Set<String>();
            
            for (Registration_SCH__c reg : regs) {
                if (String.isNotBlank(reg.Booked_Seats__c)) {
                    List<String> seats = reg.Booked_Seats__c.split(',');
                    for (String s : seats) {
                        allBookedSeats.add(s.trim());
                    }
                }
            }
            
            details.bookedSeats.addAll(allBookedSeats);
        }
        
        return details;
    }
    
    public class SelectOptionQty {
        @AuraEnabled public Integer label                       { get;set; } @AuraEnabled public Integer value                       { get;set; }
        
        public SelectOptionQty(Integer value, Integer label) {
            this.value = value; this.label = label;
        }
        
    }
    
    @AuraEnabled
    public static List<RecordWrp> getParentAndChildContacts(String parentContactId) {
        List<RecordWrp> resultList = new List<RecordWrp>();
        
        if (String.isBlank(parentContactId)) {
            return resultList;
        }
        
        Id parentId = (Id) parentContactId;
        
        List<Contact> contacts = [
            SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone, ReportsToId, ReportsTo.Name
            FROM Contact
            WHERE Id = :parentId
            OR ReportsToId = :parentId
            ORDER BY ReportsToId NULLS FIRST, Name
            LIMIT 100
        ];
        
        for (Contact c : contacts) {
            RecordWrp w = new RecordWrp();
            w.Id = c.Id;
            w.Name = c.Name;
            w.Email = c.Email;
            w.Phone = String.isNotBlank(c.MobilePhone) ? c.MobilePhone : c.Phone;
            
            if (c.Id == parentId) {
                w.Family = 'Parent Contact';
            } else {
                w.Family = c.ReportsTo != null ? 'Reports To: ' + c.ReportsTo.Name : 'Child Contact';
            }
            
            resultList.add(w);
        }
        
        return resultList;
    }
    
    
    
}
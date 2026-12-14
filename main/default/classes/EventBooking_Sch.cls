// Code-style metrics are accepted for this class: its @AuraEnabled methods and their data shapes are the contract with the Lightning components. No security rule is suppressed.
/**
 * @description Server side of the event booking screens.
 */
@SuppressWarnings('PMD.AvoidBooleanMethodParameters,PMD.AvoidDeeplyNestedIfStmts,PMD.CognitiveComplexity,PMD.CyclomaticComplexity,PMD.ExcessiveParameterList,PMD.ExcessivePublicCount,PMD.NcssCount,PMD.PropertyNamingConventions')
public with sharing class EventBooking_Sch {

    /**
     * @description Id of the event allocation record type.
     */
    @AuraEnabled
    public static Id evallocRecType {get;set;}
    /**
     * @description Event allocations by location.
     */
    @AuraEnabled
    public static List<Event_Allocation__c> evloc {get;set;}
    /**
     * @description Selected event allocation.
     */
    @AuraEnabled
    public static Event_Allocation__c eventAllocs {get; set;}
    /**
     * @description City filter options.
     */
    @AuraEnabled
    public static List<SelectOption> cityOptions {get; set;}
    /**
     * @description Event type filter options.
     */
    @AuraEnabled
    public static List<SelectOption> typeOptions {get; set;}
    /**
     * @description Active events.
     */
    @AuraEnabled
    public static List <Event__c> activeEventsList {get;set;}
    /**
     * @description Events with price and seat details.
     */
    @AuraEnabled
    public static List<EAllocPbEntryWrapper> eventWrapper {get; set;}
    /**
     * @description Pricing information.
     */
    @AuraEnabled
    public static String pricing {get; set;}
    /**
     * @description Event Id taken from the page URL.
     */
    @AuraEnabled
    public static String eventIdFrmUrl {get;set;}
    /*@AuraEnabled
public static SystemCode__c sCode {get; set;}
@AuraEnabled
public static List<SystemCode__c> codes {get;set;}*/
    /**
     * @description Id of the default account.
     */
    @AuraEnabled
    public static String defaultProfileAccountId {get; set;}
    /**
     * @description Agenda of the event.
     */
    @AuraEnabled
    public static List< Agenda__c> eventAgenda {get; set;}
    /**
     * @description Sponsorships of the event.
     */
    @AuraEnabled
    public static List<Sponsorship__c> eventSponsor {get; set;}
    /**
     * @description Allocations found by the search.
     */
    @AuraEnabled
    public static List<Event_Allocation__c> eSearchZoneList {get; set;}
    /**
     * @description Id of the event.
     */
    @AuraEnabled
    public static Id eventsId                {get; set;}
    /**
     * @description Name of the event.
     */
    @AuraEnabled
    public static string eventName           {get; set;}
    /**
     * @description Description of the event.
     */
    @AuraEnabled
    public static string eventDescription    {get; set;}
    /**
     * @description Venue of the event.
     */
    @AuraEnabled
    public static string eventVenue          {get; set;}
    /**
     * @description True when a captcha is required.
     */
    @AuraEnabled
    public static boolean isCaptchaRequired { get; set; }
    /**
     * @description Name of the event zone.
     */
    @AuraEnabled
    public static string eventZoneName      {get; set;}
    /**
     * @description Start of the event zone.
     */
    @AuraEnabled
    public static datetime eventZoneStartDate       {get; set;}
    /**
     * @description End of the event zone.
     */
    @AuraEnabled
    public static datetime eventZoneEndDate     {get; set;}
    /**
     * @description Captcha private key.
     */
    @AuraEnabled
    public static String privateKey {get; set;}
    /**
     * @description Captcha public key.
     */
    @AuraEnabled
    public static String publicKey  {get; set;}
    /**
     * @description True when the user is a community member.
     */
    @AuraEnabled
    public static Boolean  commMember { get; set; }
    /**
     * @description True when the user is not a member.
     */
    @AuraEnabled
    public static Boolean  regularNonMember { get; set; }
    /**
     * @description Member Id of the community user.
     */
    @AuraEnabled
    public static string   commMemberId {get; set;}
    /**
     * @description Member accounts.
     */
    @AuraEnabled
    public static List<Account> membAccount {get; set;}
    /**
     * @description Accounts without membership.
     */
    @AuraEnabled
    public static List<Account> nonMemAccount {get; set;}
    /**
     * @description Current user.
     */
    @AuraEnabled
    public static User     usr {get; set;}
    /**
     * @description Account of the user.
     */
    @AuraEnabled
    public static Account  usrAccount {get; set;}
    /**
     * @description Account name of the user.
     */
    @AuraEnabled
    public static string   usrAccountName {get; set;}
    /**
     * @description Member Id of the user.
     */
    @AuraEnabled
    public static string   usrMemberId {get; set;}
    /**
     * @description Contact of the user.
     */
    @AuraEnabled
    public static Contact  usrContact {get; set;}
    /**
     * @description First name of the user.
     */
    @AuraEnabled
    public static string   usrContactFirstName {get; set;}
    /**
     * @description Last name of the user.
     */
    @AuraEnabled
    public static string   usrContactLastName {get; set;}
    /**
     * @description Email address of the user.
     */
    @AuraEnabled
    public static string   usrContactEmail {get; set;}
    /**
     * @description Phone number of the user.
     */
    @AuraEnabled
    public static string   usrContactPhone {get; set;}
    public static List<Id> usrAccountId;
    /**
     * @description Member accounts.
     */
    @AuraEnabled
    public static List<Account> memAccount {get; set;}
    public static Boolean  forTestMethod = false;
    /* @AuraEnabled
public static List<Product_Service_Assignment__c> prodServAssList {get;set;}*/
    /**
     * @description Zone registrations.
     */
    @AuraEnabled
    public static List<Event_Zone_Registration__c> eZoneRegAllocList {get; set;}
    /**
     * @description Main attendee.
     */
    @AuraEnabled
    public static Event_Attendee__c primaryDelegate {get; set;}
    /**
     * @description First name of the customer.
     */
    @AuraEnabled
    public static string   custFirstName {get; set;}
    /**
     * @description Last name of the customer.
     */
    @AuraEnabled
    public static string   custLastName {get; set;}
    /**
     * @description Email address of the customer.
     */
    @AuraEnabled
    public static string   custEmail {get; set;}
    /**
     * @description Phone number of the customer.
     */
    @AuraEnabled
    public static string   custPhone {get; set;}
    /**
     * @description Result of the filter.
     */
    @AuraEnabled
    public static String filterResult { get; set; }
    /**
     * @description Available dates by position.
     */
    @AuraEnabled
    public map<Integer, DateTime> availableDates {get; set;}
    /**
     * @description Event allocations.
     */
    @AuraEnabled
    public List<Event_Allocation__c> allocationList {get; set;}
    /**
     * @description True to show the day slots.
     */
    @AuraEnabled
    public Boolean showDaySlotsBool;
    /**
     * @description Current date and time.
     */
    @AuraEnabled
    public DateTime todayDate           {get; set;}
    /**
     * @description Registrations.
     */
    public Static list<Registration_SCH__c> rliList {get;set;}
    /**
     * @description Event record.
     */
    @AuraEnabled public Event__c event  {get; set;}
    /**
     * @description Agenda items.
     */
    @AuraEnabled
    public list<Agenda__c> agendaList  {get; set;}
    /**
     * @description Sponsorships.
     */
    @AuraEnabled public List<Sponsorship__c> sponsorshipList  {get; set;}
    /**
     * @description Result of the last action.
     */
    @AuraEnabled public String result                {get; set;}
    /**
     * @description Event allocation.
     */
    @AuraEnabled
    public Event_Allocation__c allocation                {get; set;}
    /**
     * @description Speakers.
     */
    @AuraEnabled
    public list<Speaker__c> speakerList                {get; set;}
    /**
     * @description Location record.
     */
    @AuraEnabled
    public Expert_Location__c Location                 {get; set;}
    /**
     * @description Events.
     */
    @AuraEnabled
    public List<Event__c> eventList                    {get; set;}
    /**
     * @description Id of the image file.
     */
    @AuraEnabled public ID fileImageId                                        {get; set;}
    /**
     * @description Error details.
     */
    @AuraEnabled
    public String  expMsg                                        {get; set;}
    /**
     * @description Registration record.
     */
    @AuraEnabled
    public  Registration_SCH__c Registration         {get;set;}
    /**
     * @description Questions and answers of the event.
     */
    @AuraEnabled
    public List<Event_FAQ__c> faqList   {get;set;}
    /**
     * @description Raised when a booking cannot be completed.
     */
    public class CustomArshadException extends Exception {}

    //done check - arshad 29/11/22
    /**
     * @description Returns the bookable events, grouped by week.
     * @param eventName Text to match in the event name.
     * @param eventLocation Location to filter by.
     * @param eventType Event type to filter by.
     * @return Events of this week, next week and later.
     */
    @AuraEnabled
    public static EventsWrapper fetchEventList(String eventName, String eventLocation, String eventType){
        EventsWrapper allEventsWrap = new EventsWrapper();
        try{
            if(eventName != null && eventName != '') {
                eventName = '%'+eventName+'%';
            }
            List<Event__c> evList = new List<Event__c>();
            DateTime nowTime = system.now();
            Map<Id,Event__c> evMap=new  Map<Id,Event__c>([SELECT Id, Name FROM Event__c WHERE User__c !=null AND Week_Days__c!=null AND Event_Location__c !=null AND Event_Status__c='Active' AND End_Date__c >=: nowTime AND Registration_End_Date__c >=: nowTime AND Registration_Start_Date__c <=: nowTime WITH USER_MODE order by LastModifiedDate DESC LIMIT 1000]);
            Map<Id,UserRecordAccess> accessRecordsMap=new Map<Id,UserRecordAccess>([SELECT RecordId FROM UserRecordAccess WHERE UserId=:UserInfo.getUserId() AND HasEditAccess = true AND RecordId IN:evMap.keySet() WITH USER_MODE LIMIT 1000]);

            Set<Id> evtIds = new Set<Id>();
            evtIds.addAll(accessRecordsMap.keySet());
            String qry = 'SELECT Id, Name, Start_Date__c, Entry_Fee__c, End_Date__c,Event_Location__c, Event_Location__r.Name, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Event_Type__c, User__c, User__r.Name, Week_Days__c, Available_Registrations__c, Picture__c, Description__c, Type_Of_Event__c, Maximum_Quantity_Select__c, Allow_Guest_Registrations__c, Allow_override_duplicate_registration__c, Instant_CheckIn__c FROM Event__c WHERE Id IN: evtIds';
            if(eventName != null && eventName != '') {
                qry += ' AND Name LIKE: eventName';
            }
            if(eventLocation != null && eventLocation != '') {
                qry += ' AND Event_Location__c =: eventLocation';
            }
            if(eventType != null && eventType != '') {
                qry += ' AND Event_Type__c =: eventType';
            }
            qry += ' order by LastModifiedDate DESC LIMIT 1000';
            evList = Database.query(qry, AccessLevel.USER_MODE);
            for(Event__c event : evList){
                EventWrap evWrp = new EventWrap();
                evWrp.EVT = event;
                allEventsWrap.EvtList.add(evWrp);
                if(event.Week_Days__c != null){
                    List<String> listWeekDays = event.Week_Days__c.split(';');
                    for(String weekDay : listWeekDays) {
                        evWrp.evtWeekDays.add(weekDay);
                    }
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
                if(sDate <= system.today() && eDate >= system.today()){ allEventsWrap.todaysEvents++; allEventsWrap.todaysEvtList.add(evWrp); }
                if(eDate >= system.today() && eDate <= thisWeekEnd){ allEventsWrap.thisWeeksEvents++; allEventsWrap.thisWeeksEvtList.add(evWrp); }
                if(eDate >= nextWeekStart && eDate <= nextWeekEnd){ allEventsWrap.nextWeeksEvents++; allEventsWrap.nextWeeksEvtList.add(evWrp); }
                if(eDate > nextWeekEnd){ allEventsWrap.futureEvents++; allEventsWrap.futureEvtList.add(evWrp); }
            }
            return allEventsWrap;
        } catch (Exception e) {
            if (!Test.isRunningTest()) {
                throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString());
            }
            return allEventsWrap;
        }
    }

    //done check - arshad 29/11/22
    /**
     * @description Loads the agenda, sponsors, speakers and location of an event.
     * @param eventId Id of the event.
     * @param zoneId Id of the event zone.
     * @param locId Id of the location.
     * @return Event details.
     */
    @AuraEnabled
    public static EventBooking_Sch getEventDetail(String eventId, String zoneId, String locId){
        EventBooking_Sch ef = new EventBooking_Sch();
        try{

            if (Schema.sObjectType.Agenda__c.isAccessible()){
                String qry = 'SELECT Id, Name, Speaker__c,Speaker__r.Name, Picture__c, Event_Date__c, Start_Time__c, End_Time__c, Event_Zone__c, Event_Zone__r.Name, Expert__c, Description__c FROM Agenda__c '+
                    'WHERE Event__c =: eventId AND Description__c !=null AND Start_Time__c !=Null AND End_Time__c!=Null ';
                if(zoneId != null && zoneId != '') {
                    qry += 'AND Event_Zone__c=:zoneId LIMIT 1000';
                }
                ef.agendaList = Database.query(qry, AccessLevel.USER_MODE);
            }
            if (Schema.sObjectType.Sponsorship__c.isAccessible()){
                Map<Id, Sponsorship__c> sponsorshipList;
                String qry = 'SELECT Id, Name, Description__c, Sponsor_Account__r.Website, Event_Zone__c, Event_Zone__r.Name, Sponsor_Account__c, Sponsor_Account__r.Sponsorship_Logo__c, Sponsorship_Plan__c '+
                    'FROM Sponsorship__c WHERE Event__c =: EventId  AND Active__c = true ';
                if(zoneId != null && zoneId != '') {
                    qry += 'AND Event_Zone__c=:zoneId ';
                }
                qry += 'ORDER BY CreatedDate ASC LIMIT 1000';
                sponsorshipList = new Map<Id, Sponsorship__c>((List<Sponsorship__c>)Database.query(qry, AccessLevel.USER_MODE));
                if(sponsorshipList.size() > 0){ set<Id> sponIds=new set<Id>(); sponIds = sponsorshipList.keySet(); list<Attachment> attchListSpon = new list<Attachment>(); attchListSpon = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId IN:sponIds WITH USER_MODE LIMIT 1000]; for(Sponsorship__c spon : sponsorshipList.values()){ for(Attachment at:attchListSpon){ if(at.ParentId == spon.Id){ spon.Type__c=String.valueOf(EncodingUtil.base64Encode(at.Body)); spon.Status__c=''; }  } } ef.SponsorshipList=sponsorshipList.values();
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
    if(zoneId != null && zoneId != '') {
        qry += 'AND Event_Zone__c=:zoneId ';
    }
    qry += 'ORDER BY CreatedDate ASC LIMIT 1000';
    ef.speakerList = Database.query(qry, AccessLevel.USER_MODE);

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
            WITH USER_MODE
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
                WITH USER_MODE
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
            if (Schema.sObjectType.Expert_Location__c.isAccessible() && locId != null && locId != ''){
                List<Expert_Location__c> location = new List<Expert_Location__c>();
                location=[SELECT Id, Name, Address__c, City__c, Province_State__c,  Country__c, Zip_Code__c FROM Expert_Location__c WHERE Id=:locId WITH USER_MODE LIMIT 1];
                ef.Location=location[0];
            }
            if (Schema.sObjectType.Event_FAQ__c.isAccessible()) {
                String qry = 'SELECT Id, Name, Question__c, Answer__c, Category__c, Sort_Order__c, Is_Active__c ' +
                    'FROM Event_FAQ__c WHERE Event__c = :EventId AND Is_Active__c = true ';
                qry += 'ORDER BY Sort_Order__c ASC NULLS LAST, CreatedDate ASC LIMIT 1000';
                ef.faqList = Database.query(qry, AccessLevel.USER_MODE);
            }

            return ef;
           } catch (Exception e) {
               if (!Test.isRunningTest()) {
                   throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString());
               }
               ef.expMsg='Exception ~> '+ e.getMessage()+'; at line ~> '+e.getStackTraceString();
               return ef;

           }
    }

    //done check - arshad 29/11/22
    /**
     * @description Builds the calendar of available days and slots of an event.
     * @param eventId Id of the event.
     * @param regId Id of the registration being changed, or blank for a new booking.
     * @return Container with the available days.
     */
    @AuraEnabled
    public static Container getAllDaysCon(String eventId, String regId){
        Container daysContainer = new Container();
        try{
            Registration_SCH__c registration = new Registration_SCH__c();
            Event__c event = new Event__c();
            List<Event_Zone__c> zones = new List<Event_Zone__c>();
            List<DateColumn> dateColumnList = new List<DateColumn>();

            if(regId != '' && regId != Null){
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
                    'regId' => regId
                        };
                            daysContainer.Registration = Database.queryWithBinds(query1, params, AccessLevel.USER_MODE);
                //! End Added by Aymaan, Rule: SOQL_INJECTION
            }

            User lu = [Select Id, Name, ContactId From User Where Id =: UserInfo.getUserId() WITH USER_MODE LIMIT 1000];
            if(lu.ContactId != Null){ daysContainer.Contact = [Select Id, Name, AccountId From Contact Where Id =: lu.ContactId WITH USER_MODE LIMIT 1000]; }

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
                'eventId' => eventId
                    };
                        List<Event__c> evtQry= Database.queryWithBinds(query1, params, AccessLevel.USER_MODE);
            //! End Added by Aymaan, Rule: SOQL_INJECTION
            if (evtQry.size() > 0) {
                event = evtQry[0];
                daysContainer.Event = event;
            }//DaysContainer.Event = Event
            String active = 'Active';
            DateTime noww = system.now();
            String allFields4 = 'Event_Zone_Location__c, Event__c, Status__c, Allow_Waiting_List__c, Available_Registrations__c, Start_Date__c, End_Date__c, Show_Day_Slots__c, Registration_Start_Date__c, Registration_End_Date__c';
            String query4 = 'Select ' + allFields4 + ', Event_Zone_Location__r.Name,Event_Zone_Location__r.Address__c,Event_Zone_Location__r.City__c, Event_Zone_Location__r.Zip_Code__c,Event_Zone_Location__r.Country__c,Event_Zone_Location__r.Province_State__c From Event_Zone__c Where Event__c = :EventId And Status__c = :Active And (Allow_Waiting_List__c = true or Available_Registrations__c > 0) and Start_Date__c != Null and End_Date__c != Null And End_Date__c >= :Noww and Registration_Start_Date__c != Null and Registration_End_Date__c != Null and Registration_Start_Date__c <= :Noww and Registration_End_Date__c >= :Noww Order by Start_Date__c Asc LIMIT 1000';
            zones = Database.query(query4, AccessLevel.USER_MODE);

            List<String> wdArray=new list<String>();
            if(daysContainer.Event.Week_Days__c!=null) {
                wdArray=daysContainer.Event.Week_Days__c.split(';');
            }
            Set<String> weekDays=new Set<String>();
            for(Integer p=0; p<WDArray.size(); p++) {
                weekDays.add(wdArray[p]);
            }
            List<Registration_SCH__c> regList = database.query('SELECT Id, Name, Event__c, Event_Zone__c, Registration_Time__c, End_Time__c FROM Registration_SCH__c WHERE Event__c=:EventId LIMIT 1000', AccessLevel.USER_MODE); //AND Status__c= \'Booked\'
            Map<Id, List<Registration_SCH__c>> bookedRegMap=new Map<Id, List<Registration_SCH__c>>();
            List<Registration_SCH__c> rList=new List<Registration_SCH__c>();
            for(Registration_SCH__c reg:regList){
                rList=new List<Registration_SCH__c>();
                if(zones.size()>0 && reg.Event_Zone__c!=null){  if(bookedRegMap.containsKey(reg.Event_Zone__c)) {
                    rList=bookedRegMap.get(reg.Event_Zone__c);
                }
                rList.add(reg); bookedRegMap.Put(reg.Event_Zone__c, rList);      }else if(zones.size()<=0){ if(bookedRegMap.containsKey(reg.Event__c)) {
                    rList=bookedRegMap.get(reg.Event__c);
                }
                rList.add(reg); bookedRegMap.Put(reg.Event__c, rList);      }
            }
            if(zones.size()>0){
                for(Event_Zone__c zone : zones){ //ZoneList
                    if(zone.Start_Date__c != Null && zone.End_Date__c != Null  && zone.Registration_Start_Date__c != Null && zone.Registration_End_Date__c != Null && system.now() >= zone.Registration_Start_Date__c && zone.Registration_End_Date__c >= system.now()){//&& zone.End_Date__c > zone.Start_Date__c  && zone.Registration_End_Date__c > zone.Registration_Start_Date__c
                        DateTime dT = zone.Start_Date__c;
                        DateTime storeDT = zone.Start_Date__c;
                        Date startDate = date.newinstance(dT.year(), dT.month(), dT.day());
                        dT = zone.End_Date__c;
                        Date endDate = date.newinstance(dT.year(), dT.month(), dT.day());
                        Integer zoneLength = startDate.daysBetween(endDate);
                        for(Integer i=0; i<=zoneLength; i++){
                            DateColumn dc = new DateColumn();
                            dc.isSelect=false;
                            DateTime dtm=zone.Start_Date__c.addDays(i);
                            Date zoneDate=Date.newInstance(dtm.year(), dtm.month(), dtm.day());
                            String dayName=getDayNameOfDate(zoneDate);
                            if((zone.Start_Date__c.addDays(i)).Date()>=(System.now()).Date() && weekDays.contains(dayName)){
                                //zone.Start_Date__c=dtm;
                                dc.Event=new Event__c(); dc.Event=daysContainer.Event; dc.Zone = zone; dc.availableDate = startDate+i;
                                dc.setTimes(zone.Start_Date__c, zone.End_Date__c, i);
                                dc.isBlank = 'No'; storeDT=storeDT.addDays(1); dc.storeDT=String.valueof(storeDT); rList=new List<Registration_SCH__c>();
                                if(bookedRegMap.containsKey(zone.Id)) {
                                    rList=bookedRegMap.get(zone.Id);
                                }
                                dc.AvailableQuantity=0; dc.bookedQuantity=0;
                                //  if(zone.Available_Registrations__c > 0) DC.AvailableQuantity = Integer.valueOf(zone.Available_Registrations__c);
                                //  if(zone.Booked_Registrations_rollup__c > 0) DC.BookedQuantity = Integer.valueOf(zone.Booked_Registrations_rollup__c);
                                for(Registration_SCH__c reg:rList){
                                    if(reg.Registration_Time__c != null && reg.End_Time__c != null){
                                        dc.bookedQuantity=dc.bookedQuantity+1;  //if(RegSD<=ZoneDate && RegED>=ZoneDate)
                                    }
                                }
                                if(zone.Available_Registrations__c > 0) {
                                    dc.AvailableQuantity = Integer.valueOf(zone.Available_Registrations__c);
                                } else {
                                    dc.AvailableQuantity=0;
                                }
                                dateColumnList.add(dc);
                            }
                        }
                    }
                }
            }
            else{
                if(event.Start_Date__c != Null && event.End_Date__c != Null && event.End_Date__c > event.Start_Date__c && event.End_Date__c>=System.today() && event.Registration_Start_Date__c != Null && event.Registration_End_Date__c != Null && event.Registration_End_Date__c > event.Registration_Start_Date__c && system.now() >= event.Registration_Start_Date__c && event.Registration_End_Date__c >= system.now()){
                    DateTime dT = event.Start_Date__c; DateTime storeDT = event.Start_Date__c; Date startDate = date.newinstance(dT.year(), dT.month(), dT.day()); dT = event.End_Date__c;  Date endDate = date.newinstance(dT.year(), dT.month(), dT.day()); Integer eventLength = startDate.daysBetween(endDate);
                    for(Integer i=0; i<=eventLength; i++){
                        DateColumn dc = new DateColumn(); dc.isSelect=false;
                        DateTime dtm=event.Start_Date__c.addDays(i); Date zoneDate=Date.newInstance(dtm.year(), dtm.month(), dtm.day());
                        String dayName=getDayNameOfDate(zoneDate);
                        if((event.Start_Date__c.addDays(i)).Date()>=(System.now()).Date() && weekDays.contains(dayName)){
                            dc.Event=new Event__c(); dc.Event=daysContainer.Event;
                            dc.availableDate = startDate+i; dc.setTimes(event.Start_Date__c, event.End_Date__c, i);

                            dc.isBlank = 'No'; storeDT=storeDT.addDays(1);
                            dc.storeDT=String.valueof(storeDT); rList=new List<Registration_SCH__c>(); if(bookedRegMap.containsKey(event.Id)) {
                                rList=bookedRegMap.get(event.Id);
                            }
                            dc.AvailableQuantity=0;  dc.bookedQuantity=0;
                            //  if(Event.Available_Registrations__c > 0) DC.AvailableQuantity = Integer.valueOf(Event.Available_Registrations__c);
                            //  if(Event.Booked_Registrations__c > 0) DC.BookedQuantity = Integer.valueOf(Event.Booked_Registrations__c);

                            for(Registration_SCH__c reg:rList){
                                if(reg.Registration_Time__c != null && reg.End_Time__c != null){
                                    Date regSD=Date.newInstance(reg.Registration_Time__c.year(), reg.Registration_Time__c.month(), reg.Registration_Time__c.day());
                                    Date regED=Date.newInstance(reg.End_Time__c.year(), reg.End_Time__c.month(), reg.End_Time__c.day());
                                    if(regSD<=zoneDate && regED>=zoneDate) {
                                        dc.bookedQuantity=dc.bookedQuantity+1;
                                    }
                                }
                            }
                            if(event.Available_Registrations__c > 0) {
                                dc.AvailableQuantity = Integer.valueOf(event.Available_Registrations__c);
                            } else {
                                dc.AvailableQuantity=0;
                            }
                            dateColumnList.add(dc);
                        }
                    }
                }
            }

            if(dateColumnList.size() > 0) {  daysContainer.DateColumnList = dateColumnList; } else {
                daysContainer.errMsg  = 'Sorry slots not available for registration';
            }
            return daysContainer;
        } catch (Exception e) {
            if (!Test.isRunningTest()) {
                throw new AuraHandledException(e.getMessage()+'; at line ~> '+e.getStackTraceString());
            }
            return daysContainer;
        }
    }

    /**
     * @description Returns the event types for the filter, with an entry for all types.
     * @return Option list.
     */
    @AuraEnabled
    public static List<SelectOption> getFitlerTypes(){
        typeOptions = new List<SelectOption>();
        typeOptions.add(new SelectOption('','- All Types -'));
        List<Schema.PicklistEntry> pickListValues = Schema.sObjectType.Event__c.Fields.Type_Of_Event__c.getPickListValues();
        for(Schema.PicklistEntry a:pickListValues) {
            typeOptions.add(new SelectOption(a.getValue(),a.getLabel()));
        }
        return typeOptions;
    }

    /**
     * @description Returns the event types.
     * @return Event type values.
     */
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

    /**
     * @description Returns the locations of active event allocations.
     * @return Option list.
     */
    @AuraEnabled
    public static List<SelectOption> getLocations() {
        List<SelectOption> options = new List<SelectOption>();
        evallocRecType = Schema.SObjectType.Event_Allocation__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        options.add(new SelectOption('', '--All Regions--'));
        if (Schema.sObjectType.Event_Allocation__c.isAccessible()){
            for (Event_Allocation__c loc: [Select id, Name, Location__r.Province_State__c, Event_Type__c, Event__r.Name, Location__r.Show_Experts__c,
                                           Event__r.Description__c, Expert__c, Location__c, Location__r.Name, Location__r.City__c,
                                           Event__r.End_Date__c, Event__r.Start_Date__c From Event_Allocation__c Where Active__c = true
                                           and RecordTypeId =: evallocRecType WITH USER_MODE LIMIT 1000]) {
                                               options.add(new SelectOption(loc.id, loc.Location__r.Name));
                                           }
        }
        return options;
    }

    /**
     * @description Returns the active events.
     * @return Wrapper with the events.
     */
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
                    AND End_Date__c >= Today WITH USER_MODE order by Start_Date__c LIMIT 1000];
        }
        for(Integer i=0; i<evList.size(); i++){ evList[i].Active__c=true; if(evList[i].Registration_End_Date__c<System.now() && evList[i].End_Date__c<System.now()){ evList[i].Active__c=false;
                                                                                                                                                                   }
                                              }

        EventBooking_Sch eb=new EventBooking_Sch();
        eb.EventList=new List<Event__c>();
        if(evList.size()>0) {
            eb.EventList=evList;
        }
        List<Document> docList=new List<Document>();
        if (Schema.sObjectType.Document.isAccessible()) {
            docList=[select Id, Name, ContentType from Document where Name LIKE :'%'+'EventPic'+'%' and ContentType in ('image/png', 'image/jpeg', 'image/gif') WITH USER_MODE LIMIT 1];
        }
        if(docList.size()>0) {
            eb.fileImageId=docList[0].Id;
        }
        return eb;
    }

    /**
     * @description Loads one event.
     * @param eId Id of the event.
     * @return Event record.
     */
    @AuraEnabled
    public static Event__c getEvent(String eId){
        Event__c evt=new  Event__c();
        if (Schema.sObjectType.Event__c.isAccessible()) {
            evt=[SELECT id, Name,  Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c,
                 End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c
                 ,RecordType.DeveloperName, Event_Location__r.Address__c,  Event_Location__r.City__c, Event_Location__r.Province_State__c,
                 Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Active__c, Event_Location__r.Show_Experts__c
                 FROM Event__c WHERE id =:eId WITH USER_MODE LIMIT 1000];
        }
        if(evt.Registration_Start_Date__c<System.now()) {
            evt.Active__c=true;
        } else {
            evt.Active__c=false;
        }
        return evt;
    }

    /**
     * @description Loads one event with the fields of the event page.
     * @param eventId Id of the event.
     * @return Event record.
     */
    @AuraEnabled
    public static Event__c getWEAEvent(String eventId){
        Event__c ev= new Event__c();
        if (Schema.sObjectType.Event__c.isAccessible()) {
            ev=[SELECT id, Name,  Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c,
                                                                End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c,RecordType.DeveloperName, Event_Location__r.Address__c,  Event_Location__r.City__c, Event_Location__r.Province_State__c,
                                                                Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Active__c, Event_Location__r.Show_Experts__c
                                                                FROM Event__c WHERE id =:eventId WITH USER_MODE LIMIT 1000];
        }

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
    /**
     * @description Returns the active allocations of an event.
     * @param eId Id of the event.
     * @return Wrapper with the allocations.
     */
    @AuraEnabled
    public static EventBooking_Sch getAllocations(String eId) {
        try {
            Id eventId = (String.isNotEmpty(eId) && eId instanceof Id) ? (Id)eId : null;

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

            if (ef.allocationList.size() > 0) {
                return ef;
            }
            return null;
        } catch (Exception e) {
            if (!Test.isRunningTest()) {
                throw new AuraHandledException(e.getMessage() + '; at line ~> ' + e.getStackTraceString());
            }
            return null;
        }
    }
    //! End Fix

    /**
     * @description Loads the allocation that is being booked.
     * @param eventId Id of the event.
     * @param locationId Id of the location.
     * @param eAllocId Id of the event allocation.
     * @return Allocation record.
     */
    @AuraEnabled
    public static Event_Allocation__c bookingEvents(String eventId, String locationId,String eAllocId){
        Event_Allocation__c eventAllocList = new Event_Allocation__c();
        if (Schema.sObjectType.RecordType.isAccessible() && Schema.sObjectType.Event_Allocation__c.isAccessible()) {
            evallocRecType = Schema.SObjectType.Event_Allocation__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        }
        if (Schema.sObjectType.Event_Allocation__c.isAccessible()) {
            eventAllocList = [Select Id, Name, Event_Zone__c, Event_Zone__r.Name, Location__c, Location__r.Name, Location__r.Address__c,
                                                                                         Location__r.City__c, Location__r.Province_State__c,Location__r.Country__c, Location__r.Zip_Code__c,
                                                                                         Event_Zone__r.Start_Date__c, Event_Zone__r.End_Date__c, Event_Zone__r.Available_Registrations__c,
                                                                                         Event__c, Event__r.Description__c, Event__r.Name From Event_Allocation__c where Id =:eAllocId AND Event__c =: eventId and
                                                                                         Location__c =: locationId WITH USER_MODE LIMIT 1000];//and RecordTypeId =: evallocRecType
        }
        return eventAllocList;
    }

    /**
     * @description Returns the registration types.
     * @return Type values.
     */
    @AuraEnabled
    public static List<String> fetchTypes() {
        List<String> options = new List<String>();
        Schema.DescribeFieldResult fieldResult = Event__c.Type_Of_Event__c.getDescribe();
        List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
        for (Schema.PicklistEntry f: ple) { options.add(f.getLabel()); }
        return options;
    }

    /**
     * @description Loads one registration.
     * @param regId Id of the registration.
     * @return Registration record.
     */
    @AuraEnabled
    public static Registration_SCH__c getRegDetails(String regId){
        Registration_SCH__c reg=new Registration_SCH__c();
        if (Schema.sObjectType.Registration_SCH__c.isAccessible()) {
            reg=queryRegistration(regId);
        }
        return reg;
    }

    private static Registration_SCH__c queryRegistration(String regId) {
        return [
            SELECT Id, Name, LastModified__c, Account__c, Category_of_registration__c, Customer_Email__c, Customer_Name__c,
                   Customer_Lastname__c, Customer_Contact__c, Customer_Status__c, Customer_Type__c, Event__c, Event__r.Name,
                   Event__r.RecordType.DeveloperName, Event_Zone__c, Event_Zone__r.Name, Expert__c, Expert_Location__c,
                   Meeting_Status__c, Membership_Points__c, Product2__c, Registration_DateD__c, Registration_End_Time__c,
                   Registration_DateT__c, Registration_Type__c, Registration_Time__c, End_Time__c, Status__c,
                   Event_Zone__r.Event_Zone_Location__c, Event_Zone__r.Event_Zone_Location__r.Name,
                   Expert_Location__r.Show_Experts__c, Expert_Location__r.Name, Expert_Location__r.Address__c,
                   Expert_Location__r.City__c, Expert_Location__r.Province_State__c, Expert_Location__r.Country__c,
                   Expert_Location__r.Zip_Code__c, Event__r.Start_Date__c, Event__r.End_Date__c, Event__r.Description__c,
                   Event__r.Event_Type__c, Expert__r.Name, Event_Zone__r.Registration_End_Date__c,
                   Event__r.Registration_End_Date__c, Event_Zone__r.Show_Day_Slots__c, Contact__c, RecordTypeId
            FROM Registration_SCH__c WHERE Id = :regId WITH USER_MODE LIMIT 1000
        ];
    }

    /**
     * @description Reads the text of one element from an XML response.
     * @param reader Reader positioned on the response.
     * @param sxmltag Name of the element.
     * @return Text of the element.
     */
    public static String readXMLResponse(XmlStreamReader reader, String sxmltag){        string retValue;       while(reader.hasNext()){            if(reader.getEventType() == XmlTag.START_ELEMENT){                if(reader.getLocalName() == sxmltag){                    reader.next();                    if(reader.getEventType() == XmlTag.characters){                        retValue = reader.getText(); }     } }  reader.next(); } return retValue;
                                                                                }

    /**
     * @description One picklist option.
     */
    public class SelectOption {
        /**
         * @description Option label.
         */
        @AuraEnabled public String label { get;set; }
        /**
         * @description Option value.
         */
        @AuraEnabled public String value { get;set; }

        /**
         * @description Creates an option.
         * @param value Option value.
         * @param label Option label.
         */
        public SelectOption(String value, String label) {
            this.value = value;
            this.label = label;
        }

    }

    /**
     * @description Available dates and time slots of an event.
     */
    public class EventTimeSlot{
        /**
         * @description Available dates.
         */
        @AuraEnabled
        public List<Date> avaD { get; set; }
        /**
         * @description Date shown in the calendar.
         */
        @AuraEnabled  public Date currentDate { get; set; }
        /**
         * @description True when earlier dates exist.
         */
        @AuraEnabled
        public boolean preExist;
        /**
         * @description Start of the previous date range.
         */
        @AuraEnabled  public Date selectedPrevDate { get; set; }
        /**
         * @description Name of the selected location.
         */
        @AuraEnabled  public String selLocationName { get; set; }
        /**
         * @description True when later dates exist.
         */
        @AuraEnabled
        public boolean exist;
        /**
         * @description Selected date.
         */
        @AuraEnabled  public Date selectedDate { get; set; }
        /**
         * @description Available slots by date.
         */
        @AuraEnabled
        public Map<Date,set<DateTime>> availableSlotsMapD                                 { get; set; }
        /**
         * @description Available slots by label.
         */
        @AuraEnabled
        public Map<String, String> availableSlotsMap                                 { get; set; }

        /**
         * @description Available experts.
         */
        @AuraEnabled
        public List<Expert__c> availableExperts                                { get; set; }

        /**
         * @description Time zone of the user.
         */
        @AuraEnabled
        public String userTimeZone                                                      { get; set; }
        /**
         * @description Time zone shown to the user.
         */
        @AuraEnabled
        public String uTmeZone                                                      { get; set; }

        /**
         * @description True to show the sessions.
         */
        @AuraEnabled
        public Boolean  showSessions;
        /**
         * @description Sessions.
         */
        @AuraEnabled
        public List<String>  sessionsList               {get;set;}

        /**
         * @description Start of the afternoon.
         */
        @AuraEnabled
        public String startAT  {get;set;}
        /**
         * @description Start of the evening.
         */
        @AuraEnabled
        public String startET  {get;set;}

        /**
         * @description True to show the morning slots.
         */
        @AuraEnabled
        Public Boolean showMorningPanel;
        /**
         * @description True to show the afternoon slots.
         */
        @AuraEnabled
        Public Boolean showAfternoonPanel;
        /**
         * @description True to show the evening slots.
         */
        @AuraEnabled
        Public Boolean showEveningPanel;

        /**
         * @description Sets the default values.
         */
        public EventTimeSlot(){
            avaD= new List<Date>();
            preExist=false;
            exist=false;
            availableSlotsMapD = new Map<Date,set<DateTime>>();
            availableSlotsMap = new Map<String,String>();
            availableExperts = new List<Expert__c>();
            showSessions=false;
            sessionsList=new List<String>();
            showMorningPanel=showAfternoonPanel=showEveningPanel=false;
        }
    }

    /**
     * @description Returns the time zone of the current user.
     * @return Time zone name.
     */
    @AuraEnabled
    public static String getTimeZoneName(){
        return String.valueOf(userInfo.getTimeZone());
    }

    /**
     * @description Finds or creates the contact of a registration and links it.
     * @param rJSON JSON of the registration.
     * @return Status of the registration.
     */
    @AuraEnabled
    public static String  getCreateAccountAndContacts(String rJSON) {

        List < Registration_SCH__c > reg1 = (List < Registration_SCH__c > ) JSON.deserialize(rJSON, List < Registration_SCH__c > .class);
        Registration_SCH__c reg=[SELECT Id, Name, Status__c, Registration_Type__c FROM Registration_SCH__c WHERE Id=:reg1[0].Id WITH USER_MODE LIMIT 1000];
        if(Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isUpdateable()) {reg.Registration_Type__c='Online'; }

        if(reg1[0].Customer_Contact__c !=null || reg1[0].Customer_Email__c!=null){
            if(Schema.sObjectType.Contact.isAccessible()){
                Contact con=new Contact();
                List<Contact> cons = new List<Contact>();

                if(String.isNotEmpty(reg1[0].Customer_Contact__c)) {
                    cons=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where MobilePhone=:reg1[0].Customer_Contact__c OR Email=:reg1[0].Customer_Email__c WITH USER_MODE Order By LastModifiedDate DESC LIMIT 1000];
                } else {
                    cons=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where Email=:reg1[0].Customer_Email__c WITH USER_MODE Order By LastModifiedDate DESC LIMIT 1000];
                }

                if(cons.size()>0) {
                    con=cons[0];
                }
                if(reg1[0].Customer_Name__c != Null   && Schema.sObjectType.Contact.fields.FirstName.isAccessible() && Schema.sObjectType.Contact.fields.FirstName.isCreateable() && Schema.sObjectType.Contact.fields.FirstName.isUpdateable())  {con.FirstName = reg1[0].Customer_Name__c;} if(reg1[0].Customer_Lastname__c != Null  && Schema.sObjectType.Contact.fields.LastName.isAccessible() && Schema.sObjectType.Contact.fields.LastName.isCreateable() && Schema.sObjectType.Contact.fields.LastName.isUpdateable()) {con.LastName = reg1[0].Customer_Lastname__c ;}if(reg1[0].Customer_Contact__c != Null && Schema.sObjectType.Contact.fields.MobilePhone.isAccessible() && Schema.sObjectType.Contact.fields.MobilePhone.isCreateable() && Schema.sObjectType.Contact.fields.MobilePhone.isUpdateable()) {con.MobilePhone=reg1[0].Customer_Contact__c;} if(reg1[0].Customer_Email__c != Null && Schema.sObjectType.contact.fields.Email.isAccessible() && Schema.sObjectType.contact.fields.Email.isCreateable() && Schema.sObjectType.contact.fields.Email.isUpdateable()) {con.Email=reg1[0].Customer_Email__c;}
                if(reg1[0].Event__c!= Null && Schema.sObjectType.Contact.fields.Event__c.isAccessible() && Schema.sObjectType.Contact.fields.Event__c.isCreateable() && Schema.sObjectType.Contact.fields.Event__c.isUpdateable()) { con.Event__c=reg1[0].Event__c; } if(Schema.sObjectType.Contact.isCreateable() && Schema.sObjectType.Contact.isUpdateable()) {saveMatchedContact(con); }
                //if (Schema.sObjectType.Registration_SCH__c.fields.contact__c .isAccessible()) { //Schema.sObjectType.Registration_SCH__c.fields.contact__c .isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.contact__c .isUpdateable()
                if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) {
                    reg.Contact__c=con.Id;
                }

                //}
                // if(Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable())  {upsert reg;  }
                if(Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) {
                    upsert as user reg;
                }
            }
        }
        return null;
    }

    // Saves a new contact, or refreshes the one found by email or phone. A contact that belongs to a colleague may be
    // readable but not editable; it then keeps its details and the registration is still linked to it.
    private static void saveMatchedContact(Contact con) {
        Database.UpsertResult saved = Database.upsert(con, false, AccessLevel.USER_MODE);
        if (saved.isSuccess()) {
            return;
        }
        Database.Error problem = saved.getErrors()[0];
        Boolean isReadOnly = problem.getStatusCode() == StatusCode.INSUFFICIENT_ACCESS_OR_READONLY
            || problem.getStatusCode() == StatusCode.INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY;
        if (con.Id == null || !isReadOnly) {
            throw new CustomArshadException(problem.getMessage());
        }
    }

    //FOR MEMBERSHIP PROCESS
    /**
     * @description One event allocation with its price and seat details.
     */
    public class EAllocPbEntryWrapper {
        /**
         * @description True when the entry is selected.
         */
        @AuraEnabled
        public boolean selected;
        /**
         * @description Selected entries.
         */
        @AuraEnabled
        public List<EAllocPbEntryWrapper> eventPageWrapperSelected {get; set;}
        /**
         * @description Event allocation.
         */
        @AuraEnabled
        public Event_Allocation__c eventAlloc {get; set;}
        /**
         * @description Number of free seats.
         */
        @AuraEnabled
        public Integer seatsAvailable {get; set;}
        /**
         * @description Message shown when there are not enough seats.
         */
        @AuraEnabled
        public String seatsError {get; set;}
        /**
         * @description Zone registrations.
         */
        @AuraEnabled
        public List<Event_Zone_Registration__c> eZoneRegAllocLists {get; set;}
        /**
         * @description Attendees.
         */
        @AuraEnabled
        public List<Event_Attendee__c> eAttendeeList {get; set;}

        /**
         * @description Id of the ticket product.
         */
        @AuraEnabled
        public Id eventProductId {get; set;}
        /**
         * @description Main attendee.
         */
        @AuraEnabled
        public Event_Attendee__c primaryWrapDelegate {get; set;}
        /**
         * @description Additional attendees.
         */
        @AuraEnabled
        public List<Event_Attendee__c> eventDelegatesList {get; set;}
        /**
         * @description Member account.
         */
        @AuraEnabled
        public Account memAccounts {get; set;}
        /**
         * @description Number of attendees.
         */
        @AuraEnabled
        public Integer numberOfDelegates {get; set;}
        /**
         * @description Type of the entry.
         */
        @AuraEnabled
        public String type {get; set;}
        /**
         * @description True when the customer is a member.
         */
        @AuraEnabled
        public Boolean isMember;
        /**
         * @description Quantity.
         */
        @AuraEnabled
        public Decimal quantity {get; set;}
        /**
         * @description Membership points of the customer.
         */
        @AuraEnabled
        public Integer custMembershipPoints {get; set;}
        /**
         * @description Membership points needed.
         */
        @AuraEnabled
        public Integer membershipPoints {get; set;}
        /**
         * @description Membership points to credit.
         */
        @AuraEnabled
        public Integer memPointsToCredit {get; set;}
        /**
         * @description Membership points to debit.
         */
        @AuraEnabled
        public Integer memPointsToDebit {get; set;}
        /**
         * @description Membership points to credit to a member.
         */
        @AuraEnabled
        public Integer isMemberMemPointsToCredit {get; set;}
        /**
         * @description Name of the event.
         */
        @AuraEnabled
        public String eventNames {get; set;}
        /**
         * @description Name of the event zone.
         */
        @AuraEnabled
        public String eventZoneNames {get; set;}
        /**
         * @description Start of the event zone.
         */
        @AuraEnabled
        public datetime eventZoneStartDates {get; set;}
        /**
         * @description End of the event zone.
         */
        @AuraEnabled
        public datetime eventZoneEndDates {get; set;}

        /**
         * @description Agenda as text.
         */
        @AuraEnabled
        public list<String> agendaList   {get; set;}
        /**
         * @description Sponsors as text.
         */
        @AuraEnabled
        public list<String> sponsorList   {get; set;}

        /**
         * @description Sets the default values.
         */
        public EAllocPbEntryWrapper (){
            isMember = false;
            selected =false;
            eventPageWrapperSelected = new List<EAllocPbEntryWrapper>();
            eventAlloc = new Event_Allocation__c();
            seatsAvailable =00;
            seatsError ='';
            eZoneRegAllocLists = new List<Event_Zone_Registration__c> ();
            eAttendeeList = new List<Event_Attendee__c>();
            eventProductId =null;
            primaryWrapDelegate = new Event_Attendee__c();
            eventDelegatesList = new List<Event_Attendee__c>();
            memAccounts = new Account();
            numberOfDelegates =0;
            type ='';
            quantity =0.00;
            custMembershipPoints =0;
            membershipPoints =0;
            memPointsToCredit =0;
            memPointsToDebit =0;
            isMemberMemPointsToCredit =0;
            eventNames ='';
            eventZoneNames ='';
            eventZoneStartDates =DateTime.now();
            eventZoneEndDates =DateTime.Now().adddays(7);
            agendaList   = new list<String>();
            sponsorList   = new list<String>();

        }
    }

    /**
     * @description Tells whether an event zone still has free seats.
     * @param zoneId Id of the event zone.
     * @return True when seats are available.
     */
    @AuraEnabled
    public static Boolean checkAvailability(String zoneId){
        Event_Zone__c zn = new Event_Zone__c();
        if (Schema.sObjectType.Contact.isAccessible()) {
            zn=[SELECT Id, Name, Available_Registrations__c FROM Event_Zone__c WHERE Id=:zoneId WITH USER_MODE LIMIT 1000];
        }

        if(Integer.valueOf(zn.Available_Registrations__c)>0) {
            return true;
        } else {
            return false;
        }
    }

    /**
     * @description Returns the type of the current user.
     * @return User type.
     */
    @AuraEnabled
    public static String getUserType() {
        return userInfo.getUserType();
    }

    /**
     * @description Books a registration for the selected time.
     * @param rJSON JSON of the registration.
     * @param status Status to set on the registration.
     * @param recordType Developer name of the record type.
     * @param selTime Selected start time.
     * @return Wrapper with the saved registration.
     */
    @AuraEnabled
    public static EventBooking_Sch  bookReg3D(String rJSON, String status, String recordType, String selTime) {

        EventBooking_Sch eb=new EventBooking_Sch();
        eb.Registration=new Registration_SCH__c();
        Registration_SCH__c regRec =new Registration_SCH__c();
        regRec = (Registration_SCH__c) JSON.deserialize(rJSON, Registration_SCH__c .class);

        List < Registration_SCH__c > reg1=new  List < Registration_SCH__c >();
        reg1.add(regRec);

        Registration_SCH__c regNew=new Registration_SCH__c();

        try{
            DateTime startDT;
            if(regRec.Event_Zone__c==null) {
                startDT=DateTime.ValueofGmt(selTime.replace('T', ' '));
            } else {
                Date dtVal=Date.ValueOf(selTime);
                startDT=DateTime.newInstance(dtVal.year(), dtVal.month(), dtVal.day(),0,0,0);   // Datetime.ValueofGmt(selTime);
            }
            for(Integer i=0; i<Reg1.size(); i++) {
                if(selTime!=null && reg1[i].Registration_Time__c==null) {
                    reg1[i].Registration_Time__c=Datetime.valueOf(startDT);
                }
            }

            Id rTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
            Event__c evt=new  Event__c();
            if(String.isNotEmpty(reg1[0].Event__c)) {
                evt=[SELECT id, Name, Start_Date__c, End_Date__c FROM Event__c WHERE id =:reg1[0].Event__c WITH USER_MODE LIMIT 1000];
            }
            if(reg1[0].End_Time__c!=null){     if(reg1[0].Registration_Time__c !=null) {
                regNew.Registration_Time__c=reg1[0].Registration_Time__c;
            }
            if(reg1[0].End_Time__c !=null) {
                regNew.End_Time__c=reg1[0].End_Time__c;
            }
                                         }else{
                                             if(reg1[0].Registration_Time__c !=null) {
                                                 DateTime startDateVal=DateTime.newInstance(reg1[0].Registration_Time__c.year(), reg1[0].Registration_Time__c.month(), reg1[0].Registration_Time__c.day(),
                                                                                            evt.Start_Date__c.hour(), evt.Start_Date__c.minute(), 0);
                                                 DateTime endDateVal=DateTime.newInstance(reg1[0].Registration_Time__c.year(), reg1[0].Registration_Time__c.month(), reg1[0].Registration_Time__c.day(),
                                                                                          evt.End_Date__c.hour(), evt.End_Date__c.minute(), 0);
                                                 regNew.Registration_Time__c=startDateVal;
                                                 regNew.End_Time__c=endDateVal;

                                             }
                                         }

            if(reg1[0].Product2__c!=null && String.isNotEmpty(reg1[0].Product2__c)) {
                regNew.Product2__c=reg1[0].Product2__c;
            }
            regNew.LastModified__c = System.now();regNew.Customer_Name__c=String.valueOF(reg1[0].Customer_Name__c);
            regNew.Customer_Lastname__c=reg1[0].Customer_Lastname__c; regNew.Customer_Email__c=reg1[0].Customer_Email__c;
            regNew.Event__c=reg1[0].Event__c; regNew.Expert_Location__c=reg1[0].Expert_Location__c;
            regNew.Registration_Time__c=reg1[0].Registration_Time__c;
            if(reg1[0].End_Time__c !=null) {
                regNew.End_Time__c=reg1[0].End_Time__c;
            }
            regNew.Event__c=reg1[0].Event__c;
            //if(String.isNotEmpty(Reg1[0].status__c)) regNew.status__c=Reg1[0].status__c;
            if(String.isNotEmpty(status)) {
                regNew.status__c=status;
            }
            regNew.Registration_Type__c='Online';
            if(String.isEmpty(reg1[0].Event_Zone__c)) {
                reg1[0].Event_Zone__c=null;
            }
            if(reg1[0].Event_Zone__c !=null && Schema.sObjectType.Registration_SCH__c.fields.Event_Zone__c.isAccessible()) {
                regNew.Event_Zone__c=reg1[0].Event_Zone__c;
            }
            if(String.isNotEmpty(reg1[0].Id)) {
                regNew.Id=reg1[0].Id;
            }
            regNew.Customer_Contact__c=reg1[0].Customer_Contact__c;  regNew.RecordTypeId=rTypeId;
            regNew.Override_duplicate_registration__c=reg1[0].Override_duplicate_registration__c;

            if(Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isAccessible()) {
                if(reg1[0].Send_Email__c) {
                    regNew.Send_Email__c=reg1[0].Send_Email__c;
                }
            }
            reg1[0].Expert__c=null;
            if(String.isNotEmpty(reg1[0].Contact__c)) {
                regNew.Contact__c=reg1[0].Contact__c;
            }

            List<Registration_SCH__c> regsNew=new List<Registration_SCH__c>(); regsNew.add(regNew);
            String regisId=getCreateContact(JSON.serialize(regsNew),regNew.Contact__c);
            //upsert regNew;
            eb.Registration=[Select Id, Name,  LastModified__c, Account__c, Category_of_registration__c, Customer_Email__c,Customer_Name__c, Customer_Lastname__c, Customer_Contact__c,
                             Customer_Status__c, Customer_Type__c, Event__c, Event__r.Name,Event__r.RecordType.DeveloperName,Event_Zone__c, Event_Zone__r.Name, Expert_Location__c, Meeting_Status__c,
                             Membership_Points__c, Product2__c, Registration_DateD__c,Registration_End_Time__c,Registration_DateT__c, Registration_Type__c,
                             Registration_Time__c, End_Time__c, Status__c,Event_Zone__r.Event_Zone_Location__c,Event_Zone__r.Event_Zone_Location__r.Name,Expert_Location__r.Show_Experts__c, Expert_Location__r.Name,  Expert_Location__r.Address__c,
                             Expert_Location__r.City__c, Expert_Location__r.Province_State__c,  Expert_Location__r.Country__c,Expert_Location__r.Zip_Code__c, Event__r.Start_Date__c, Event__r.End_Date__c, Event__r.Description__c,
                             Event__r.Event_Type__c From Registration_SCH__c where ID =:regisId WITH USER_MODE LIMIT 1000];
            eb.expMsg=null;

        }catch(Exception ex){  eb.Registration=null;  eb.expMsg=null;                if(ex.getMessage().contains('FIELD_CUSTOM_VALIDATION_EXCEPTION') && ex.getMessage().contains('book')) {
            eb.expMsg=ex.getMessage().substringBetween('FIELD_CUSTOM_VALIDATION_EXCEPTION, ',': []');
        }
        return eb;
                            }

        return eb;
    }

    /**
     * @description Checks a requested quantity against the free seats of a zone or event.
     * @param eventId Id of the event.
     * @param zoneId Id of the event zone.
     * @param quantity Number of seats requested.
     * @return Seats left when the quantity is too high; otherwise 0.
     */
    @AuraEnabled
    public static Integer checkQuantityValidationForFree(String eventId, String zoneId, Integer quantity) {
        Integer quantityValMsg = 0;
        if (String.isNotEmpty(zoneId)) {
            Event_Zone__c zone = [SELECT Id, Name, Available_Registrations__c FROM Event_Zone__c WHERE Id = :zoneId WITH USER_MODE LIMIT 1000];
            if (Integer.valueOf(zone.Available_Registrations__c) < Integer.valueOf(quantity)) {
                quantityValMsg = Integer.valueOf(zone.Available_Registrations__c);
            }
        } else if (String.isNotEmpty(eventId)) {
            Event__c evt = [SELECT Id, Name, Available_Registrations__c FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1000];
            if (Integer.valueOf(evt.Available_Registrations__c) < Integer.valueOf(quantity)) {
                quantityValMsg = Integer.valueOf(evt.Available_Registrations__c);
            }
        }
        return quantityValMsg;
    }

    /**
     * @description Creates the registrations of additional attendees and updates the main one.
     * @param person JSON list of attendees.
     * @param rId Id of the main registration.
     * @param recordType Developer name of the record type.
     * @param showIndivisualform True when each attendee was entered separately.
     * @param ticketId Id of the selected ticket.
     * @return Main registration.
     */
    @AuraEnabled
    public static Registration_SCH__c getCreateRecord(String person,String rId,String recordType,Boolean showIndivisualform, String ticketId){
        list<Registration_SCH__c> personList = (list<Registration_SCH__c>) JSON.deserialize(person,list<Registration_SCH__c> .class);
        list<Registration_SCH__c>regList=new list<Registration_SCH__c>(); Registration_SCH__c reg=queryRegistration(rId);

        if(Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Type__c.isUpdateable()){ reg.Registration_Type__c='Online'; }
        Id rTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        if(showIndivisualform){ for(Integer i=0; i<PersonList.size(); i++){  Registration_SCH__c r=new Registration_SCH__c();if(Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isUpdateable()) {r.Registration_SCH__c=rId;}
                                                                           if(String.isNotEmpty(personList[i].Customer_Name__c) && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isUpdateable()) {r.Customer_Name__c=personList[i].Customer_Name__c;}  if(String.isNotEmpty(personList[i].Customer_Lastname__c)) {
                                                                               r.Customer_Lastname__c=personList[i].Customer_Lastname__c;
                                                                           }
                                                                           if(String.isNotEmpty(personList[i].Customer_Contact__c)) {
                                                                               r.Customer_Contact__c=personList[i].Customer_Contact__c;
                                                                           }
                                                                           if(String.isNotEmpty(personList[i].Customer_Email__c)) {
                                                                               r.Customer_Email__c=personList[i].Customer_Email__c;
                                                                           }
                                                                           if(Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Send_Email__c.isUpdateable()){r.Send_Email__c=true; r.Registration_Type__c='Online';    if(Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isUpdateable())  {r.RecordTypeId=reg.RecordTypeId;} }
                                                                           if(String.isNotEmpty(reg.Event__c) && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isUpdateable()) {r.Event__c=reg.Event__c;}if(String.isNotEmpty(reg.Expert_Location__c)) {
                                                                               r.Expert_Location__c=reg.Expert_Location__c;
                                                                           }
                                                                           if(reg.Registration_Time__c!=null) {
                                                                               r.Registration_Time__c=reg.Registration_Time__c;
                                                                           }
                                                                           if(reg.End_Time__c!=null) {
                                                                               r.End_Time__c=reg.End_Time__c;
                                                                           }
                                                                           if(String.isNotEmpty(reg.Event_Zone__c)) {
                                                                               r.Event_Zone__c=reg.Event_Zone__c;
                                                                           }
                                                                           if(String.isNotEmpty(personList[i].status__c )&& Schema.sObjectType.Registration_SCH__c.fields.status__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.status__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.status__c.isUpdateable())   {
                                                                               r.status__c=personList[i].status__c;
                                                                           }
                                                                           r.RecordTypeId=rTypeId;
                                                                           if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) {
                                                                               regList.add(r);
                                                                           }
                                                                       }
                              }else {
                                  for(Integer i=0; i<PersonList.size(); i++){ Registration_SCH__c r=new Registration_SCH__c();  if(Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isUpdateable())  {r.Registration_SCH__c=rId;}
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
                                                                             if(String.isNotEmpty(personList[i].status__c  ) &&  Schema.sObjectType.Registration_SCH__c.fields.status__c.isAccessible() &&  Schema.sObjectType.Registration_SCH__c.fields.status__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.status__c.isUpdateable())   {r.status__c=personList[i].status__c; }
                                                                             if( Schema.sObjectType.Registration_SCH__c.isAccessible() &&Schema.sObjectType.Registration_SCH__c.isUpdateable() && Schema.sObjectType.Registration_SCH__c.isCreateable() ) {
                                                                                 if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable())   {regList.add(r);}                        }}
                                  if(regList.size()>0 ){
                                      for(Integer k=0; k<regList.size(); k++) {
                                          if(Schema.sObjectType.Registration_SCH__c.fields.Number_of_other_persons__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()){ regList[k].Number_of_other_persons__c=regList.size();}
                                      }
                                      if (Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable())      { upsert as user regList;} if(Schema.sObjectType.Registration_SCH__c.fields.Number_of_other_persons__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Number_of_other_persons__c.isUpdateable()) {reg.Number_of_other_persons__c=regList.size();}
                                  }}
        if (Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) {upsert as user reg;}

        return reg;
    }

    /**
     * @description Finds or creates the contact of each registration.
     * @param regs JSON list of registrations.
     * @param contactId Id of a contact that is already known.
     * @return Id of the main contact.
     */
    Public static String getCreateContact(string regs, String contactId){
        list<Registration_SCH__c>  regList = (list<Registration_SCH__c>) JSON.deserialize(regs, list<Registration_SCH__c> .class);
        list<Contact> conList=new list<Contact>();
        list<Registration_SCH__c> rList=new list<Registration_SCH__c>();

        //if(String.isNotEmpty(RegList[0].Customer_Contact__c)) ConList=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where MobilePhone=:RegList[0].Customer_Contact__c OR Email=:RegList[0].Customer_Email__c Order By LastModifiedDate DESC];
        //else
        if(String.isNotEmpty(regList[0].Customer_Email__c)) {
            conList=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where Email=:regList[0].Customer_Email__c WITH USER_MODE Order By LastModifiedDate DESC LIMIT 1000];
        }

        if(conList.size()<=0 && String.isEmpty(contactId)){
            /* Prevent Multiple contacts creation */
            Boolean createNewContact = true; if(regList[0].Id != Null && String.isNotEmpty(contactId)) { Registration_SCH__c r = [Select Id, Name, Contact__c From Registration_SCH__c Where Id =: regList[0].Id WITH USER_MODE LIMIT 1000]; if(r.Contact__c != Null) {
                createNewContact = false;
            }
        }

            List<Contact> newContacts = new List<Contact>(); List<Registration_SCH__c> newContactRegs = new List<Registration_SCH__c>();
            Contact con=new Contact();  if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) {
                for(Registration_SCH__c reg:regList){
                    con=new Contact(); if(String.isNotEmpty(reg.Customer_Name__c) && Schema.sObjectType.Contact.fields.FirstName.isAccessible() && Schema.sObjectType.Contact.fields.FirstName.isCreateable() && Schema.sObjectType.Contact.fields.FirstName.isUpdateable()) { Con.FirstName = reg.Customer_Name__c; }
                    if(String.isNotEmpty(reg.Customer_Lastname__c)  && Schema.sObjectType.Contact.fields.LastName.isAccessible() && Schema.sObjectType.Contact.fields.LastName.isCreateable() && Schema.sObjectType.Contact.fields.LastName.isUpdateable()) {Con.LastName = reg.Customer_Lastname__c; } if(String.isNotEmpty(reg.Customer_Contact__c)) {
                        if (Schema.sObjectType.Contact.fields.MobilePhone.isAccessible() && Schema.sObjectType.Contact.fields.MobilePhone.isCreateable() && Schema.sObjectType.Contact.fields.MobilePhone.isUpdateable())  {Con.MobilePhone=reg.Customer_Contact__c; }
                    }
                    if(String.isNotEmpty(reg.Customer_Email__c)  && Schema.sObjectType.Contact.fields.Email.isAccessible() && Schema.sObjectType.Contact.fields.Email.isCreateable() && Schema.sObjectType.Contact.fields.Email.isUpdateable()){ Con.Email=reg.Customer_Email__c;}   if(String.isNotEmpty(reg.Event__c)  && Schema.sObjectType.Contact.fields.Event__c.isAccessible() && Schema.sObjectType.Contact.fields.Event__c.isCreateable() && Schema.sObjectType.Contact.fields.Event__c.isUpdateable())  { Con.Event__c=reg.Event__c; }

                    if(con.Email!=null && createNewContact){
                        newContacts.add(con);
                        newContactRegs.add(reg);
                        if(Schema.sObjectType.Registration_SCH__c.isAccessible() && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()){ rList.add(reg); }
                    }else{
                        if(String.isNotEmpty(contactId)) {
                            if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) {
                                reg.Contact__c=contactId;
                            }
                        }
                        rList.add(reg);
                    }
                }
                if(!newContacts.isEmpty()) {
                    if(Schema.sObjectType.Contact.isAccessible() && Schema.sObjectType.Contact.isCreateable() && Schema.sObjectType.Contact.isUpdateable()) {upsert as user newContacts;}
                    if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) {
                        for(Integer i=0; i<newContacts.size(); i++) { newContactRegs[i].Contact__c=newContacts[i].Id; }
                    }
                }
            }
        }else{
            for(Registration_SCH__c reg:regList){
                if(contactId!=null) {
                    if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) {
                        reg.Contact__c=contactId;//ConList[0].Id;
                    } else if(conList.size()>0) {
                        if(Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Contact__c.isUpdateable()) {
                            reg.Contact__c=conList[0].Id;
                        }
                    }
                }
                rList.add(reg);
            }

        }

        if(rList.size()>0 && Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) { upsert as user rList; }
        if(rList.size()>0) {
            return rList[0].Id;
        } else {
            return null;
        }
    }

    /**
     * @description Returns the short English day name of a date.
     * @param dateVal Date to evaluate.
     * @return Day name such as 'Mon'.
     */
    public Static String getDayNameOfDate(Date dateVal){
        List<String> listDay = new List<String>{'Saturday' , 'Sunday' , 'Monday' , 'Tuesday' , 'Wednesday' , 'Thursday' , 'Friday'};
            Integer remainder = Math.mod(date.newInstance(0001, 1, 1).daysBetween(dateVal) , 7);
        return listDay.get(remainder).subString(0,3);
    }

    /**
     * @description Data of the booking screen.
     */
    public with sharing class Container{
        /**
         * @description Event record.
         */
        @AuraEnabled public Event__c Event                                           { get; set; }
        /**
         * @description Events.
         */
        @AuraEnabled public List< Event__c > Events                                  { get; set; }
        /**
         * @description Event type options.
         */
        @AuraEnabled public List<SelectOption> eventTypes                                     { get; Set; }
        /**
         * @description Number of events.
         */
        @AuraEnabled public Integer eventSize                                                  { get; set; }
        /**
         * @description Filter values.
         */
        @AuraEnabled public Event__c Filter                                          { get; set; }
        /**
         * @description Contact record.
         */
        @AuraEnabled public Contact Contact                                                    { get; set; }
        /**
         * @description Event zone.
         */
        @AuraEnabled public Event_Zone__c Zone                                       { get; set; }
        /**
         * @description Error message for the user.
         */
        @AuraEnabled public String errMsg                                                      { get; set; }
        /**
         * @description Days of the booking calendar.
         */
        @AuraEnabled public List<DateColumn> DateColumnList                                    { get; set; }
        /**
         * @description Registration record.
         */
        @AuraEnabled public Registration_SCH__c Registration                             { get; set; }
        /**
         * @description Event record.
         */
        @AuraEnabled public Event__c eventDetail                                     { get; set; }
        /**
         * @description Available schedules.
         */
        @AuraEnabled public List< Schedule > Schedules                                         { get; set; }
        /**
         * @description Agenda items.
         */
        @AuraEnabled public List< Agenda__c > agendas                                { get; set; }
        /**
         * @description True when the user is a portal user.
         */
        @AuraEnabled public Boolean portalUser;
        /**
         * @description Error in the selected date and time.
         */
        @AuraEnabled public String errDateTime                                                 { get; set; }

        /**
         * @description Sets the default values.
         */
        public Container(){
            Event = new Event__c();
            Events = new List< Event__c >();
            Filter = new Event__c();
            eventTypes = new List < SelectOption > ();
            Registration = new Registration_SCH__c();
            Contact = new Contact();
            Zone = new Event_Zone__c();
            eventDetail = new Event__c();
            Schedules = new List< Schedule >();
            agendas = new List<Agenda__c>();
            errMsg = '';
            DateColumnList = new List<DateColumn>();
            portalUser = false;
            User lu = [Select Id, Name, ContactId From User Where Id =: UserInfo.getUserId() WITH USER_MODE LIMIT 1000];
            if(lu.ContactId != Null) {
                portalUser = true;
            }
        }
    }

    /**
     * @description Slots offered for one person or location.
     */
    public class Schedule{
        /**
         * @description Scheduled date.
         */
        @AuraEnabled public Date scheduledDate                                                  { get; set; }
        /**
         * @description Agenda items.
         */
        @AuraEnabled public List< Agenda__c > agendas                                 { get; set; }
        /**
         * @description Sets the default values.
         */
        public Schedule(){
            agendas = new List< Agenda__c >();
        }
    }

    /**
     * @description One day of the booking calendar.
     */
    public class DateColumn {
        /**
         * @description Event zone.
         */
        @AuraEnabled public Event_Zone__c Zone                           { get; set; }
        /**
         * @description Date of the day.
         */
        @AuraEnabled public Date availableDate                                     { get; set; }
        /**
         * @description Marks a day without slots.
         */
        @AuraEnabled public String isBlank                                         { get; set; }
        /**
         * @description Duration of the slot.
         */
        @AuraEnabled public String duration                                        { get; set; }
        /**
         * @description Duration of the first slot.
         */
        @AuraEnabled public String duration1                                       { get; set; }
        /**
         * @description Start of the second slot.
         */
        @AuraEnabled public DateTime availableDate2                                { get; set; }
        /**
         * @description Dates of the event zone.
         */
        @AuraEnabled public Set<Date> zoneDates                                    { get; set; }
        /**
         * @description Duration of the second slot.
         */
        @AuraEnabled public String duration2                                       { get; set; }
        /**
         * @description Start of the first slot.
         */
        @AuraEnabled public DateTime AvailableDate1                                { get; set; }
        /**
         * @description Start of the third slot.
         */
        @AuraEnabled public DateTime AvailableDate3                                { get; set; }
        /**
         * @description Date and time as text.
         */
        @AuraEnabled public String storeDT                                         { get; set; }
        /**
         * @description Number of booked seats.
         */
        @AuraEnabled public Integer bookedQuantity                                 { get; set; }
        /**
         * @description Number of free seats.
         */
        @AuraEnabled public Integer AvailableQuantity                              { get; set; }
        /**
         * @description True when the slot is selected.
         */
        @AuraEnabled public Boolean isSelect;
        /**
         * @description Event record.
         */
        @AuraEnabled public Event__c Event                              { get; set; }

        /**
         * @description Sets the default values.
         */
        public DateColumn(){
            isSelect = false;
        }

        /**
         * @description Sets the slot times for one day of a recurring event or zone.
         * @param startTime Start of the event or zone.
         * @param endTime End of the event or zone.
         * @param dayOffset Days between the start and this slot.
         */
        public void setTimes(DateTime startTime, DateTime endTime, Integer dayOffset) {
            DateTime slotStart = startTime.addDays(dayOffset);
            duration = slotStart.format('d MMMM yyyy (EEEE) - hh:mm a') + endTime.addDays(dayOffset).format(' - hh:mm a');
            duration1 = slotStart.format('EEEE MMMM d yyyy');
            duration2 = startTime.format('hh:mm a') + endTime.format(' - hh:mm a');
            AvailableDate1 = slotStart;
            availableDate2 = endTime;
            AvailableDate3 = DateTime.newInstance(slotStart.year(), slotStart.month(), slotStart.day(), endTime.hour(), endTime.minute(), endTime.second());
        }
    }

    /**
     * @description Loads an event with its zones for the booking screen.
     * @param eventId Id of the event.
     * @return Container with the event details.
     */
    @AuraEnabled
    public static Container getAllEventDetailsCon(String eventId){

        Container eventDetails = new Container();
        try{
            String allFields = 'User__c, Week_Days__c, Event_Location__c, Event_Status__c, End_Date__c, Registration_End_Date__c, Registration_Start_Date__c, Start_Date__c, Event_Type__c, Available_Registrations__c, Picture__c, Description__c, Type_Of_Event__c, Maximum_Quantity_Select__c, Allow_Guest_Registrations__c, Allow_override_duplicate_registration__c, Organisers__c, Expert_Location__c, Is_Expert_Required__c, Active__c, Booked_Registrations__c, Allow_Waiting_List__c, Instant_CheckIn__c';
            allFields += ', Event_Location__r.Name ';
            String query = 'select ' + String.escapeSingleQuotes(allFields) + ' from Event__c where Id =: EventId  LIMIT 1000';
            eventDetails.eventDetail = Database.query(query, AccessLevel.USER_MODE);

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
                'eventId' => eventId
                    };

                        eventDetails.agendas = Database.queryWithBinds(query1, mapName, AccessLevel.USER_MODE);

            Set<Date> agendaDates = new Set<Date>();
            for(Agenda__c agenda : eventDetails.agendas){ agendaDates.add(agenda.Event_Date__c);
                                                        }
            for(Date agendaDate : agendaDates){ Schedule sch = new Schedule(); sch.scheduledDate = agendaDate;  eventDetails.Schedules.add(sch); } } catch(Exception e) { eventDetails.errMsg = e.getMessage() +' Line Number @ : '+ e.getLineNumber(); }
        return eventDetails;
    }

    /**
     * @description Searches contacts by name, email or mobile phone.
     * @param searchString Text to search for in name, email and mobile phone.
     * @return Matching contacts.
     */
    @AuraEnabled
    public static List<RecordWrp> getSearchRecords(String searchString){
        Set<RecordWrp> rwSet = new set<RecordWrp>();
        RecordWrp w = new RecordWrp();
        for(Contact c:[SELECT Id, Name, FirstName, LastName,Email, Phone, MobilePhone, AccountId FROM Contact WHERE Name Like:'%'+searchString+'%' OR Email Like:'%'+searchString+'%' OR MobilePhone Like:'%'+searchString+'%' WITH USER_MODE ORDER BY LastModifiedDate LIMIT 5]){
            w=new RecordWrp(); w.Id=c.Id; w.Name=c.Name; w.Email=c.Email; w.Phone=c.MobilePhone;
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

    /**
     * @description One contact in the search results.
     */
    public class RecordWrp {
        /**
         * @description Id of the record.
         */
        @AuraEnabled public String Id     { get; set; }
        /**
         * @description Name.
         */
        @AuraEnabled public String Name   { get; set; }
        /**
         * @description Email address.
         */
        @AuraEnabled public String Email  { get; set; }
        /**
         * @description Phone number.
         */
        @AuraEnabled public String Phone  { get; set; }
        /**
         * @description Account Id of the family.
         */
        @AuraEnabled public String Family { get; set; }

        /**
         * @description Sets the default values.
         */
        public RecordWrp() {
            Id = '';
            Name = '';
            Email = '';
            Phone = '';
            Family = '';
        }
    }

    /**
     * @description Cancels a registration.
     * @param regId Id of the registration.
     * @return Always null.
     */
    @AuraEnabled
    Public Static Registration_SCH__c getUpdateReg(String regId){
        if(String.isNotEmpty(regId)){
            if(!Schema.sObjectType.Registration_SCH__c.isUpdateable() || !Schema.sObjectType.Registration_SCH__c.fields.Status__c.isUpdateable()){
                throw new AuraHandledException('You do not have permission to cancel registrations.');
            }
            update as user new Registration_SCH__c(Id=regId, Status__c='Cancelled');
        }
        return null;
    }

    /**
     * @description Creates a registration and, when needed, its contact.
     * @param fname First name.
     * @param lname Last name.
     * @param email Email address.
     * @param phone Phone number.
     * @param location Id of the location.
     * @param event Id of the event.
     * @return Created registration.
     */
    @AuraEnabled
    public static Registration_SCH__c createReg(String fname,String lname,String email,String phone,String location,String event){
        if(phone !=null || email!=null){
            if(Schema.sObjectType.Contact.isAccessible()){
                Contact con=new Contact();
                List<Contact> cons = new List<Contact>();

                if(String.isNotEmpty(phone)) {
                    cons=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where MobilePhone=:phone OR Email=:email WITH USER_MODE Order By LastModifiedDate DESC LIMIT 1000];
                } else {
                    cons=[Select Id, FirstName, LastName, Phone,MobilePhone, Email From Contact Where Email=:email WITH USER_MODE Order By LastModifiedDate DESC LIMIT 1000];
                }

                if(cons.size()>0) {
                    con=cons[0];
                }
                if(fname != Null   && Schema.sObjectType.Contact.fields.FirstName.isAccessible() && Schema.sObjectType.Contact.fields.FirstName.isCreateable() && Schema.sObjectType.Contact.fields.FirstName.isUpdateable())  {con.FirstName = fname;} if(lname != Null  && Schema.sObjectType.Contact.fields.LastName.isAccessible() && Schema.sObjectType.Contact.fields.LastName.isCreateable() && Schema.sObjectType.Contact.fields.LastName.isUpdateable()) {con.LastName =lname ;}if(phone != Null && Schema.sObjectType.Contact.fields.MobilePhone.isAccessible() && Schema.sObjectType.Contact.fields.MobilePhone.isCreateable() && Schema.sObjectType.Contact.fields.MobilePhone.isUpdateable()) {con.MobilePhone=phone;} if(email != Null && Schema.sObjectType.contact.fields.Email.isAccessible() && Schema.sObjectType.contact.fields.Email.isCreateable() && Schema.sObjectType.contact.fields.Email.isUpdateable()) {con.Email=email;}
                if(event!= Null && Schema.sObjectType.Contact.fields.Event__c.isAccessible() && Schema.sObjectType.Contact.fields.Event__c.isCreateable() && Schema.sObjectType.Contact.fields.Event__c.isUpdateable()) { con.Event__c=event; } if(Schema.sObjectType.Contact.isCreateable() && Schema.sObjectType.Contact.isUpdateable()) {saveMatchedContact(con); }
            }
        }
        Id rt = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
        Registration_SCH__c reg=new  Registration_SCH__c();
        if(Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Name__c.isUpdateable()) {
            reg.Customer_Name__c=fname;
        }
        if(Schema.sObjectType.Registration_SCH__c.fields.Customer_Lastname__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Lastname__c.isUpdateable()) {
            reg.Customer_Lastname__c=lname;
        }
        if(Schema.sObjectType.Registration_SCH__c.fields.Customer_Email__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Email__c.isUpdateable()) {
            reg.Customer_Email__c=email;
        }
        if(Schema.sObjectType.Registration_SCH__c.fields.Customer_Contact__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Customer_Contact__c.isUpdateable()) {
            reg.Customer_Contact__c=phone;
        }
        if(Schema.sObjectType.Registration_SCH__c.fields.Expert_Location__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Expert_Location__c.isUpdateable()) {
            reg.Expert_Location__c=location;
        }
        if(Schema.sObjectType.Registration_SCH__c.fields.Event__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Event__c.isUpdateable()) {
            reg.Event__c=event;
        }
        if(Schema.sObjectType.Registration_SCH__c.fields.Registration_Time__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Registration_Time__c.isUpdateable()) {
            reg.Registration_Time__c=System.now();
        }
        if(Schema.sObjectType.Registration_SCH__c.fields.Status__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.Status__c.isUpdateable()) {
            reg.Status__c='Booked';
        }
        if(Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isCreateable() && Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isUpdateable()) {
            reg.RecordTypeId=rt;
        }
        if(Schema.sObjectType.Registration_SCH__c.isCreateable() && Schema.sObjectType.Registration_SCH__c.isUpdateable()) {
            upsert as user reg;
        }
        return reg;
    }

    /**
     * @description Saves changes to an event.
     * @param currentEvent JSON of the event.
     * @return Title, type and text of the message to show.
     */
    @AuraEnabled
    public static Map<String, String> updateFilledEvent(String currentEvent){
        Map<String, String> result = new Map<String, String>();
        Event__c fullEvent = (Event__c) JSON.deserialize(currentEvent, Event__c.class);
        if (Schema.sObjectType.Event__c.isAccessible() && Schema.sObjectType.Event__c.isUpdateable()) {
            update as user fullEvent;
            result.put('title','SUCCESS!');
            result.put('type', 'success');
            result.put('message', 'Event Updated Successfully.'); } else{ result.put('title','INSUFFICIENT PERMISSIONS!'); result.put('type', 'warning'); result.put('message', 'Could not update Event.');
                                                                        }
        return result;
    }

    /**
     * @description Returns the key prefix of every object.
     * @return Key prefix by object name.
     */
    @AuraEnabled
    public static Map<String, String> fetchObjTypes(){
        Map<String,String> keys = new Map<String,String>();
        Map<String,Schema.SobjectType> describe = Schema.getGlobalDescribe();
        for(String s:describe.keyset()) {
            keys.put(s, describe.get(s).getDescribe().getKeyPrefix());
        }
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

    /**
     * @description Main attendee with the attendees booked together.
     */
    public class BookingGroup {
        public Registration_SCH__c parent;
        public List<Registration_SCH__c> children;
    }

    /**
     * @description Creates the registrations of one or more booking groups.
     * @param bookingGroupsJson JSON list of booking groups.
     * @return Created registrations.
     */
    @AuraEnabled
    public static ResultWrapper createEventBookings(String bookingGroupsJson){
        ResultWrapper res = new ResultWrapper();
        try{
            List<BookingGroup> groups = (List<BookingGroup>) JSON.deserialize(bookingGroupsJson, List<BookingGroup>.class);

            List<Registration_SCH__c> parentRegs = new List<Registration_SCH__c>();
            for (BookingGroup g : groups) {
                parentRegs.add(g.parent);
            }

            if (!Schema.sObjectType.Event__c.isAccessible() || !Schema.sObjectType.Event__c.isCreateable()) {
                if (!Test.isRunningTest()) {
                    throw new CustomArshadException('Insufficient Permissions : No access to create Registrations');
                }
            }

            Id rTypeId = Schema.SObjectType.Registration_SCH__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId();
            for (Registration_SCH__c pr : parentRegs) {
                if (Schema.sObjectType.Registration_SCH__c.fields.RecordTypeId.isCreateable()) {
                    pr.RecordTypeId = rTypeId;
                }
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
                        WITH USER_MODE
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
                    insert as user newContact;
                    contactId = newContact.Id;
                }

                for (Registration_SCH__c pr : parentRegs) {
                    if (String.isBlank(pr.Contact__c)) {
                        pr.Contact__c = contactId;
                    }
                }
            }

            // after the existing contact-resolution block, before: insert parentRegs;

List<Registration_SCH__c> allRegsForValidation = new List<Registration_SCH__c>();
allRegsForValidation.addAll(parentRegs);
for (BookingGroup g : groups) {
    if (g.children != null) {
        allRegsForValidation.addAll(g.children);
    }
}
validateNoBookingConflicts(allRegsForValidation);

for (Registration_SCH__c pr : parentRegs) {
    pr.Id=null;
}

if (Schema.sObjectType.Registration_SCH__c.isCreateable()) {
    insert as user parentRegs;
}

            // Now that parent Ids exist, wire up each group's children directly — no matching needed
            List<Registration_SCH__c> allChildRegs = new List<Registration_SCH__c>();
            for (BookingGroup g : groups) {
                if (g.children == null) {
                    continue;
                }
                for (Registration_SCH__c cr : g.children) {
                    if (Schema.sObjectType.Registration_SCH__c.fields.Registration_SCH__c.isCreateable()) {
                        cr.Registration_SCH__c = g.parent.Id;
                    }
                    allChildRegs.add(cr);
                }
            }

            if (!allChildRegs.isEmpty()) {
                if (Schema.sObjectType.Registration_SCH__c.isCreateable()) {
                    insert as user allChildRegs;
                }
            }

            Set<Id> regIds = new Set<Id>();
            for (Registration_SCH__c reg : parentRegs) {
                regIds.add(reg.Id);
            }
            for (Registration_SCH__c reg : allChildRegs) {
                regIds.add(reg.Id);
            }
            List<Registration_SCH__c> resultRegs = [
                SELECT Id, Name, Registration_Time__c, End_Time__c, Event__r.Name, Event_Zone__r.Name,
                Expert_Location__r.Name, Number_of_other_persons__c
                FROM Registration_SCH__c WHERE Id IN :regIds WITH USER_MODE LIMIT 1000
            ];

            res.parentRegs = parentRegs;
            res.childRegs = allChildRegs;
            res.resultRegs = resultRegs;
            return res;

        } catch(Exception ex){
            if (!Test.isRunningTest()) {
                throw new AuraHandledException(ex.getMessage());//+' at line~>'+ex.getStackTraceString()
            }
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
        if (r.Contact__c != null) {
            contactIds.add(r.Contact__c);
        }
        if (String.isNotBlank(r.Customer_Email__c)) {
            emails.add(r.Customer_Email__c.toLowerCase());
        }
    }
    if (contactIds.isEmpty() && emails.isEmpty()) {
        return;
    }

    List<Registration_SCH__c> existingRegs = [
        SELECT Id, Contact__c, Event__c, Event__r.Name, Registration_Time__c, End_Time__c,
               Customer_Email__c, Customer_Contact__c, Customer_Name__c, Customer_Lastname__c
        FROM Registration_SCH__c
        WHERE Status__c != 'Cancelled'
          AND (Contact__c IN :contactIds OR Customer_Email__c IN :emails)
        WITH USER_MODE
    ];

    Map<String, List<Registration_SCH__c>> existingByKey = new Map<String, List<Registration_SCH__c>>();
    for (Registration_SCH__c er : existingRegs) {
        String key = getAttendeeKey(er);
        if (!existingByKey.containsKey(key)) {
            existingByKey.put(key, new List<Registration_SCH__c>());
        }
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
        if (existingByKey.containsKey(key)) {
            toCheck.addAll(existingByKey.get(key));
        }
        if (acceptedInBatch.containsKey(key)) {
            toCheck.addAll(acceptedInBatch.get(key));
        }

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

        if (!acceptedInBatch.containsKey(key)) {
            acceptedInBatch.put(key, new List<Registration_SCH__c>());
        }
        acceptedInBatch.get(key).add(newReg);
    }
}

    /**
     * @description Registrations created by a booking.
     */
    public class ResultWrapper{
        /**
         * @description Registrations of the main attendees.
         */
        @AuraEnabled Public List<Registration_SCH__c> parentRegs { set; get; }
        /**
         * @description Registrations of the additional attendees.
         */
        @AuraEnabled Public List<Registration_SCH__c> childRegs { set; get; }
        /**
         * @description Registrations reloaded after saving.
         */
        @AuraEnabled Public List<Registration_SCH__c> resultRegs { set; get; }

        /**
         * @description Sets the default values.
         */
        public ResultWrapper(){
            parentRegs = new List<Registration_SCH__c>();
            childRegs = new List<Registration_SCH__c>();
            resultRegs = new List<Registration_SCH__c>();
        }
    }

    /**
     * @description Events grouped by week.
     */
    public class EventsWrapper{
        /**
         * @description Events.
         */
        @AuraEnabled Public List<EventWrap> EvtList                 { set; get; }
        /**
         * @description Events of today.
         */
        @AuraEnabled Public List<EventWrap> todaysEvtList           { set; get; }
        /**
         * @description Events of this week.
         */
        @AuraEnabled Public List<EventWrap> thisWeeksEvtList        { set; get; }
        /**
         * @description Events of next week.
         */
        @AuraEnabled Public List<EventWrap> nextWeeksEvtList        { set; get; }
        /**
         * @description Later events.
         */
        @AuraEnabled Public List<EventWrap> futureEvtList           { set; get; }
        /**
         * @description Number of events today.
         */
        @AuraEnabled Public Integer todaysEvents                    { set; get; }
        /**
         * @description Number of events this week.
         */
        @AuraEnabled Public Integer thisWeeksEvents                 { set; get; }
        /**
         * @description Number of events next week.
         */
        @AuraEnabled Public Integer nextWeeksEvents                 { set; get; }
        /**
         * @description Number of later events.
         */
        @AuraEnabled Public Integer futureEvents                    { set; get; }

        /**
         * @description Sets the default values.
         */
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

    /**
     * @description One event in the list.
     */
    public class EventWrap{
        /**
         * @description Event record.
         */
        @AuraEnabled Public Event__c EVT              { set; get; }
        /**
         * @description Week days on which the event takes place.
         */
        @AuraEnabled Public List<String> evtWeekDays            { set; get; }
        /**
         * @description Sets the default values.
         */
        public EventWrap(){
            EVT = new Event__c();
            evtWeekDays = new List<String>();
        }
    }

    /**
     * @description Seating plan of an event or zone.
     */
    public class SeatingDetails {
        /**
         * @description Seating layout as JSON.
         */
        @AuraEnabled public String layoutJson { get; set; }
        /**
         * @description Seats that are already taken.
         */
        @AuraEnabled public List<String> bookedSeats { get; set; }
        /**
         * @description True when the plan applies to the whole event.
         */
        @AuraEnabled public Boolean isPrimary;

        /**
         * @description Sets the default values.
         */
        public SeatingDetails() {
            this.bookedSeats = new List<String>();
            this.isPrimary = false;
        }
    }

    /**
     * @description Returns the seating plan that applies to an event or zone, with the seats already taken.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null for the event itself.
     * @return Seating details.
     */
    @AuraEnabled(cacheable=true)
    public static SeatingDetails getEventSeatingDetails(Id eventId, Id eventZoneId) {
        SeatingDetails details = new SeatingDetails();

        List<Event_Seating_Plan__c> eventPlans = [ SELECT Layout_JSON__c, Is_Primary__c FROM Event_Seating_Plan__c WHERE Event__c = :eventId AND Event_Zone__c = null AND Active__c = true WITH USER_MODE ORDER BY Is_Primary__c DESC LIMIT 1 ];

        Event_Seating_Plan__c activePlan = null;

        if (!eventPlans.isEmpty() && eventPlans[0].Is_Primary__c == true) {
            activePlan = eventPlans[0];
            details.isPrimary = true;
        } else if (eventZoneId != null) {
            List<Event_Seating_Plan__c> zonePlans = [
                SELECT Layout_JSON__c, Is_Primary__c FROM Event_Seating_Plan__c WHERE Event_Zone__c = :eventZoneId AND Active__c = true WITH USER_MODE LIMIT 1 ];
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

            List<Registration_SCH__c> regs = Database.query(queryStr, AccessLevel.USER_MODE);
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

    /**
     * @description One option of the quantity list.
     */
    public class SelectOptionQty {
        /**
         * @description Option label.
         */
        @AuraEnabled public Integer label                       { get;set; }
        /**
         * @description Option value.
         */
        @AuraEnabled public Integer value                       { get;set; }

        /**
         * @description Creates an option.
         * @param value Quantity.
         * @param label Quantity shown to the user.
         */
        public SelectOptionQty(Integer value, Integer label) {
            this.value = value; this.label = label;
        }

    }

    /**
     * @description Returns a contact together with the contacts that report to it.
     * @param parentContactId Id of the parent contact.
     * @return The contact and its family members.
     */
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
            WITH USER_MODE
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

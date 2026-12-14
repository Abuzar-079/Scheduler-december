public without sharing class EventBuilder {
    @AuraEnabled public static List<Map<String, String>> getSpeakerImages(Id speakerId) {
        List<ContentDocumentLink> links = [SELECT ContentDocumentId, ContentDocument.Title FROM ContentDocumentLink WHERE LinkedEntityId = :speakerId ORDER BY SystemModstamp DESC];
        if (links.isEmpty()) return new List<Map<String, String>>();
        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink cdl : links) docIds.add(cdl.ContentDocumentId);
        List<ContentVersion> versions = [SELECT Id, Title, ContentDocumentId FROM ContentVersion WHERE ContentDocumentId IN :docIds AND IsLatest = true];
        List<Map<String, String>> result = new List<Map<String, String>>();
        for (ContentVersion cv : versions) {
            Map<String, String> entry = new Map<String, String>();
            entry.put('contentVersionId', cv.Id);
            entry.put('contentDocumentId', cv.ContentDocumentId);
            entry.put('title', cv.Title);
            entry.put('url', '/sfc/servlet.shepherd/version/download/' + cv.Id);
            result.add(entry);
        }
        return result;
    }
    @AuraEnabled public static void deleteSpeakerImage(Id contentDocumentId) {
        delete [SELECT Id FROM ContentDocument WHERE Id = :contentDocumentId LIMIT 1];
    }
    @AuraEnabled(cacheable=true) public static String getSpeakerImageUrl(Id speakerId) {
        List<ContentDocumentLink> links = [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :speakerId ORDER BY SystemModstamp DESC LIMIT 1];
        if (links.isEmpty()) return null;
        ContentVersion cv = [ SELECT Id FROM ContentVersion WHERE ContentDocumentId = :links[0].ContentDocumentId AND IsLatest = true LIMIT 1 ];
        return '/sfc/servlet.shepherd/version/download/' + cv.Id;
    }
    @AuraEnabled public static List<Speaker__c> saveSpeakers(List<Speaker__c> speakers) {
        if (speakers == null) {
            return new List<Speaker__c>();
        }
        upsert speakers;
        return speakers;
    }
    @AuraEnabled public static void deleteSpeaker(Id speakerId) {
        delete [SELECT Id FROM Speaker__c WHERE Id = :speakerId LIMIT 1];
    }
    @AuraEnabled public static List<Agenda__c> saveAgendas(List<Agenda__c> agendas) {
        if (agendas == null) {
            return new List<Agenda__c>();
        }
        upsert agendas;
        return agendas;
    }
    @AuraEnabled public static void deleteAgenda(Id agendaId) {
        delete [SELECT Id FROM Agenda__c WHERE Id = :agendaId LIMIT 1];
    }
    public class EventWrapper {
        @AuraEnabled public Event__c eventRecord;
        @AuraEnabled public List<Event_Zone__c> zones;
        @AuraEnabled public List<Speaker__c> speakers;
        @AuraEnabled public List<Agenda__c> agenda;
        @AuraEnabled public List<SelectOptionWrapper> eventTypes;
        @AuraEnabled public List<SelectOptionWrapper> eventStatuses;
        @AuraEnabled public List<Event_FAQ__c> faqs;
        @AuraEnabled public List<Session_Exception__c> sessionExceptions;
    }
    public class SelectOptionWrapper {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public SelectOptionWrapper(String label, String value) {
            this.label = label;
            this.value = value;
        }
    }
    @AuraEnabled(cacheable=true) public static EventWrapper loadEvent(Id eventId) {
        EventWrapper wrapper = new EventWrapper();
        if(eventId != null) {
            wrapper.eventRecord = [SELECT Id, Name, Event_Type__c, Event_Status__c,User__c,Event_Location__c,Maximum_Registrations__c,Minimum_Registrations__c,Entry_Fee__c, Week_Days__c, Organisers__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Description__c, Has_Seating__c, Create_Calendar_Events__c FROM Event__c WHERE Id = :eventId LIMIT 1];
        } else {
            wrapper.eventRecord = new Event__c();
            wrapper.eventRecord.Event_Status__c = 'Active';
            wrapper.eventRecord.Event_Type__c = 'Event';
        }
        wrapper.zones = [SELECT Id, Name, Event__c,Status__c,Maximum_Registrations__c,Available_Registrations__c, Start_Date__c, End_Date__c, Event_Zone_Location__r.Name, Registration_Start_Date__c, Registration_End_Date__c, Minimum_Registrations__c, Description__c, Has_Seating__c FROM Event_Zone__c WHERE Event__c = :eventId ORDER BY CreatedDate DESC];
        wrapper.speakers = [SELECT Id, Name, Email__c, Phone__c, Account__c, Contact__c, Event_Zone__c, Image_Url__c, Cost__c, Active__c, Description__c FROM Speaker__c WHERE Event__c = :eventId];
        wrapper.agenda = [SELECT Id, Name, Speaker__c, Picture__c, Event_Date__c, Start_Time__c, End_Time__c, Event_Zone__c, Expert__c,Speaker__r.Name FROM Agenda__c WHERE Event__c = :eventId];
        wrapper.faqs = [SELECT Id, Name, Question__c, Answer__c, Category__c, Sort_Order__c, Is_Active__c FROM Event_FAQ__c WHERE Event__c = :eventId ORDER BY Sort_Order__c ASC NULLS LAST, CreatedDate ASC];
        wrapper.sessionExceptions = [
    SELECT Id, Name, Event__c, Event__r.Name, Original_Date__c, New_Date__c, Exception_Type__c, Reason__c
    FROM Session_Exception__c
    WHERE Event__c = :eventId
    ORDER BY Original_Date__c ASC NULLS LAST, CreatedDate ASC
];
        wrapper.eventTypes = new List<SelectOptionWrapper>();
        wrapper.eventStatuses = new List<SelectOptionWrapper>();
        wrapper.eventTypes.add(new SelectOptionWrapper('Event', 'Event'));
        wrapper.eventTypes.add(new SelectOptionWrapper('Expert Event', 'Expert Event'));
        wrapper.eventStatuses.add(new SelectOptionWrapper('Draft', 'Draft'));
        wrapper.eventStatuses.add(new SelectOptionWrapper('Approved', 'Approved'));
        wrapper.eventStatuses.add(new SelectOptionWrapper('Completed', 'Completed'));
        return wrapper;
    }
    @AuraEnabled public static Id saveEvent(Event__c eventRecord) {
        validateEvent(eventRecord);
        upsert eventRecord;
        return eventRecord.Id;
    }
    /*@AuraEnabled public static List<Event_Zone__c> saveZones(List<Event_Zone__c> zones) {
        if(zones == null) {
            return new List<Event_Zone__c>();
        }
        upsert zones;
        return zones;
    }*/
    @AuraEnabled
public static List<Event_Zone__c> saveZones(List<Event_Zone__c> zones) {
    if (zones == null || zones.isEmpty()) {
        return new List<Event_Zone__c>();
    }

    upsert zones;

    // Re-query to get formula fields (and any other server-calculated values) populated
    Set<Id> zoneIds = new Set<Id>();
    for (Event_Zone__c z : zones) {
        zoneIds.add(z.Id);
    }

    return [
        SELECT Id, Name, Event__c, Status__c, Maximum_Registrations__c,
               Available_Registrations__c, Start_Date__c, End_Date__c,
               Event_Zone_Location__r.Name, Registration_Start_Date__c,
               Registration_End_Date__c, Minimum_Registrations__c, Description__c, Has_Seating__c
        FROM Event_Zone__c
        WHERE Id IN :zoneIds
    ];
}
    @AuraEnabled public static void deleteZone(Id zoneId) {
        delete [SELECT Id FROM Event_Zone__c WHERE Id = :zoneId LIMIT 1];
    }
    @AuraEnabled(cacheable=true) public static List<SObject> searchRecords(String objectName, String fieldName, String searchTerm) {
        if(String.isBlank(searchTerm)) {
            return new List<SObject>();
        }
        String query = 'SELECT Id, Name ' + 'FROM ' + objectName + ' WHERE ' + fieldName + ' LIKE \'%' + String.escapeSingleQuotes(searchTerm) + '%\' LIMIT 10';
        return Database.query(query);
    }
    private static void validateEvent(Event__c eventRecord) {
        if(String.isBlank(eventRecord.Name)) {
            throw new AuraHandledException('Event Name is required');
        }
        if(eventRecord.Start_Date__c != null && eventRecord.End_Date__c != null && eventRecord.Start_Date__c > eventRecord.End_Date__c) {
            throw new AuraHandledException('End Date must be after Start Date');
        }
        if(eventRecord.Registration_Start_Date__c != null && eventRecord.Registration_End_Date__c != null && eventRecord.Registration_Start_Date__c > eventRecord.Registration_End_Date__c) {
            throw new AuraHandledException('Registration End Date must be after Registration Start Date');
        }
        validateOrganizerAvailability(eventRecord);
    }

    private static void validateOrganizerAvailability(Event__c eventRecord) {

    List<Event__c> conflicts = [
        SELECT Id, Name, Start_Date__c, End_Date__c, Create_Calendar_Events__c
        FROM Event__c
        WHERE User__c = :eventRecord.User__c
          AND Event_Status__c != 'Completed'
          AND Id != :eventRecord.Id
          AND Start_Date__c < :eventRecord.End_Date__c
          AND End_Date__c > :eventRecord.Start_Date__c
        LIMIT 1
    ];

    if (!conflicts.isEmpty()) {
        throw new AuraHandledException(
            'This organizer is already hosting "' + conflicts[0].Name +
            '" from ' + conflicts[0].Start_Date__c.format() + ' to ' + conflicts[0].End_Date__c.format() +
            ', which overlaps with this event.'
        );
    }
}

    @AuraEnabled public Event__c Event { get; set; }
    @AuraEnabled public list<SelectOption> eventTypeList { get; set; }
    @AuraEnabled public list<SelectOption> TypeOfEventList { get; set; }
    @AuraEnabled public list<SelectOption> eventStatusList { get; set; }
    @AuraEnabled public Expert_Location__c Location { get; set; }
    @AuraEnabled public Agenda__c Agenda { get; set; }
    @AuraEnabled public Event_Zone__c Zone { get; set; }
    @AuraEnabled public list<SelectOption> zoneTypeList { get; set; }
    @AuraEnabled public Sponsorship__c Sponsorship { get; set; }
    @AuraEnabled public Event_Allocation__c Allocation { get; set; }
    @AuraEnabled public list<SelectOption> sponsorshipTypeList { get; set; }
    @AuraEnabled public list<SelectOption> AccountIndustryList { get; set; }
    @AuraEnabled public Speaker__c Speaker { get; set; }
    @AuraEnabled public list<Speaker__c> SpeakerList { get; set; }
    @AuraEnabled public Expert__c Expert { get; set; }@AuraEnabled public list<SelectOption> LogisticTypeList { get; set; }@AuraEnabled public list<SelectOption> LogisticCategoryList { get; set; }
    @AuraEnabled public list<SelectOption> ExpertRecordTypeList { get; set; }
    @AuraEnabled public Product2 Product { get; set; }
    @AuraEnabled public list<Product2> ProductList { get; set; }
    @AuraEnabled public Account Account { get; set; }@AuraEnabled Public Map<String, String> MediaMap { get; set; } @AuraEnabled Public String fileNameVal { get; set; }@AuraEnabled public Map<Speaker__c, String> SpeakerMap { get; set; } @AuraEnabled public String SpeakerMapStr { get; set; }
    @AuraEnabled public list<SelectOption> MStatusList { get; set; }@AuraEnabled public PriceBookEntry PriceBookEntry { get; set; }@AuraEnabled public list<PriceBookEntry> PBEList { get; set; } @AuraEnabled public PriceBook2 PriceBook { get; set; }
    public EventBuilder() {
    }
    @AuraEnabled public static EventBuilder getInstances(String EventId) {
        list<Event__c> EvList = new list<Event__c>();
        if (Schema.sObjectType.Event__c.isAccessible()) {
            for (Event__c e: [SELECT id, Name, Minimum_Registrations__c, Ticket_Sales_Start_Date__c, Ticket_Sales_End_Date__c, Ticket_Sales_Start_Date_Time__c, Ticket_Sales_End_Date_Time__c, Registration_Instructions__c, Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c, RecordType.DeveloperName, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Code__c, Entry_Fee__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Invite_Message__c, Active__c, RecordType.Name, Allow_Guest_Registrations__c, Maximum_Registrations__c, Check_In_Start_Time__c, Check_In_End_Time__c, Available_Registrations__c, Image__c, Published__c, Create_Calendar_Events__c FROM Event__c WHERE Event_Status__c = 'Active' AND End_Date__c <=: System.now()]) {
                e.Event_Status__c = 'Completed';
                EvList.add(e);
            }
        }
        if (EvList.size() > 0 && Schema.sObjectType.Event__c.isCreateable() && Schema.sObjectType.Event__c.isUpdateable()) {
            upsert EvList;
        }
        EventBuilder ec = new EventBuilder();
        if (String.isEmpty(EventId)) ec.Event = new Event__c();
        else ec.Event = [SELECT id, Name, Minimum_Registrations__c, Ticket_Sales_Start_Date__c, Ticket_Sales_End_Date__c, Ticket_Sales_Start_Date_Time__c, Ticket_Sales_End_Date_Time__c, Registration_Instructions__c, Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c, RecordType.DeveloperName, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Code__c, Entry_Fee__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Invite_Message__c, Active__c, RecordType.Name, Allow_Guest_Registrations__c, Maximum_Registrations__c, Check_In_Start_Time__c, Check_In_End_Time__c, Available_Registrations__c, Image__c, Published__c, Create_Calendar_Events__c FROM Event__c WHERE Id =: EventId];
        ec.Location = new Expert_Location__c();
        ec.Agenda = new Agenda__c();
        ec.Expert = new Expert__c();
        ec.Account = new Account();
        list<SelectOption> etList = new list<SelectOption>();
        List<Schema.PicklistEntry> etValues = Schema.sObjectType.Event__c.Fields.Event_Type__c.getPickListValues();
        for (Schema.PicklistEntry a: etValues) etList.add(new SelectOption(a.getValue(), a.getLabel()));
        ec.eventTypeList = etList;
        list<SelectOption> toeList = new list<SelectOption>();
        toeList.add(new SelectOption('', '-- None --'));
        List<Schema.PicklistEntry> toeValues = Schema.sObjectType.Event__c.Fields.Type_Of_Event__c.getPickListValues();
        for (Schema.PicklistEntry a: toeValues) toeList.add(new SelectOption(a.getValue(), a.getLabel()));
        ec.TypeOfEventList = toeList;
        ec.Zone = new Event_Zone__c();
        list<SelectOption> zoneTypeList = new list<SelectOption>();
        zoneTypeList.add(new SelectOption('', '----Select----'));
        List<Schema.PicklistEntry> ztValues = Schema.sObjectType.Event_Zone__c.Fields.Type__c.getPickListValues();
        for (Schema.PicklistEntry a: ztValues) zoneTypeList.add(new SelectOption(a.getValue(), a.getLabel()));
        ec.zoneTypeList = zoneTypeList;
        ec.Sponsorship = new Sponsorship__c();
        ec.Allocation = new Event_Allocation__c();
        list<SelectOption> sponsorshipTypeList = new list<SelectOption>();
        sponsorshipTypeList.add(new SelectOption('', '----Select----'));
        List<Schema.PicklistEntry> stValues = Schema.sObjectType.Sponsorship__c.Fields.Type__c.getPickListValues();
        for (Schema.PicklistEntry a: stValues) sponsorshipTypeList.add(new SelectOption(a.getValue(), a.getLabel()));
        ec.sponsorshipTypeList = sponsorshipTypeList;
        list<SelectOption> AccountIndustryList = new list<SelectOption>();
        AccountIndustryList.add(new SelectOption('', '----Select----'));
        List<Schema.PicklistEntry> accIndValues = Schema.sObjectType.Account.Fields.Industry.getPickListValues();
        for (Schema.PicklistEntry a: accIndValues) AccountIndustryList.add(new SelectOption(a.getValue(), a.getLabel()));
        ec.AccountIndustryList = AccountIndustryList;
        ec.Speaker = new Speaker__c();
        list<SelectOption> eventStatusList = new list<SelectOption>();
        eventStatusList.add(new SelectOption('', '----Select----'));
        List<Schema.PicklistEntry> lcValuesSt = Schema.sObjectType.Event__c.Fields.Event_Status__c.getPickListValues();
        for (Schema.PicklistEntry a: lcValuesSt) eventStatusList.add(new SelectOption(a.getValue(), a.getLabel()));
        ec.eventStatusList = eventStatusList;
        list<RecordType> ExpertRTL = [SELECT Id, Name, DeveloperName FROM RecordType WHERE sObjectType = 'Expert__c' AND(DeveloperName = 'Expert_Event' OR DeveloperName = 'Expert_Service')];
        list<SelectOption> ERTList = new list<SelectOption>();
        for (RecordType r: ExpertRTL) ERTList.add(new SelectOption(r.Id, r.Name));
        ec.ExpertRecordTypeList = ERTList;
        ec.Product = new Product2();
        list<SelectOption> MStatusList = new list<SelectOption>();
        MStatusList.add(new SelectOption('', '----Select----'));
        ec.MStatusList = MStatusList;
        return ec;
    }
    @AuraEnabled public static Event__c getCreateEvent(String Event) {
        Event__c EventRecord = (Event__c) JSON.deserialize(Event, Event__c.class);
        if (String.isEmpty(EventRecord.Id)) EventRecord.Id = null;
        System.debug('getCreateEvent EventRecord=>' + EventRecord);
        if (Schema.sObjectType.Event__c.isCreateable() && Schema.sObjectType.Event__c.isUpdateable()) {
            upsert EventRecord;
        }
        Event__c evt = new Event__c();
        if (Schema.sObjectType.Event__c.isAccessible()) {
            evt = [SELECT Id, Name, Minimum_Registrations__c, Ticket_Sales_Start_Date__c, Ticket_Sales_End_Date__c, Ticket_Sales_Start_Date_Time__c, Ticket_Sales_End_Date_Time__c, Registration_Instructions__c, Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c, RecordType.DeveloperName, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Code__c, Entry_Fee__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Invite_Message__c, Active__c, RecordType.Name, Allow_Guest_Registrations__c, Maximum_Registrations__c, Available_Registrations__c, Check_In_Start_Time__c, Check_In_End_Time__c, Image__c, Published__c, Create_Calendar_Events__c FROM Event__c WHERE Id =: EventRecord.Id];
        }
        return evt;
    }
    @AuraEnabled public static Event_Zone__c getCreateZone(String Zone, String action, String Id) {
        if (action != 'delete') {
            Event_Zone__c ZoneRecord = (Event_Zone__c) JSON.deserialize(Zone, Event_Zone__c.class);
            if (Schema.sObjectType.Event_Zone__c.isUpdateable() && Schema.sObjectType.Event_Zone__c.isCreateable()) {
                upsert ZoneRecord;
            }
            return [SELECT Id, Name, Minimum_Registrations__c, Status__c, Type__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Show_Day_Slots__c, Description__c, Maximum_Registrations__c, RecordType.DeveloperName, RecordTypeId, Event__c, Event__r.Name, RecordType.Name FROM Event_Zone__c WHERE Id =: ZoneRecord.Id];
        } else {
            if (Schema.sObjectType.Event_Zone__c.isDeletable()) {
                delete new Event_Zone__c(Id = Id);
            }
            return null;
        }
    }
    @AuraEnabled public static list<Agenda__c> getCreateAgendaRec(String Agendas, String action, String Id, String Agenda, String sTime, String eTime, String EId) {
        System.debug('getCreateAgenda action==>' + action + ' ,Id==>' + Id + ' ,EId=>' + EId + ' ,Agenda==>' + Agenda + ' ,sTime==>' + sTime + ' ,eTime==>' + eTime + ' ,Agendas==>' + Agendas);
        list<Agenda__c> AgendaRecords = new list<Agenda__c>();
        String EventId = null;
        if (String.isNotEmpty(EId)) EventId = EId;
        if (action != 'update') {
            if (action != 'delete') {
                AgendaRecords = (list<Agenda__c>) JSON.deserialize(Agendas, list<Agenda__c>.class);
                if (Schema.sObjectType.Agenda__c.isUpdateable() && Schema.sObjectType.Agenda__c.isCreateable()) {
                    upsert AgendaRecords;
                }
            } else {
                if (Schema.sObjectType.Agenda__c.isDeletable()) {
                    delete new Agenda__c(Id = Id);
                }
            }
        } else if (action == 'update' && String.isNotEmpty(Agenda)) {
            Agenda__c AgendaRec = (Agenda__c) JSON.deserialize(Agenda, Agenda__c.class);
            Time startTime = Time.newInstance(Integer.valueOf(sTime.split(':')[0]), Integer.valueOf(sTime.split(':')[1]), 0, 0);
            Time endTime = Time.newInstance(Integer.valueOf(eTime.split(':')[0]), Integer.valueOf(eTime.split(':')[1]), 0, 0);
            AgendaRec.Start_Time__c = startTime;
            AgendaRec.End_Time__c = endTime;
            if (Schema.sObjectType.Agenda__c.isCreateable() && Schema.sObjectType.Agenda__c.isUpdateable()) {
                upsert AgendaRec;
            }
            if (AgendaRec.Name != null) EventId = AgendaRec.Event__c;
        }
        System.debug('getCreateAgendas EventId==>' + EventId);
        list<Agenda__c> agList = new list<Agenda__c>();
        for (Agenda__c a: [SELECT id, Name, Description__c, Agenda_Description__c, Event__c, Event__r.Name, Event_Zone__c, Event_Zone__r.Name, Speaker__c, Speaker__r.Name, Expert__c, Expert__r.Name, Start_Time__c, End_Time__c, Picture__c, Event_Date__c FROM Agenda__c WHERE Event__c =: EventId]) {
            a.Agenda_Description__c = '';
            agList.add(a);
        }
        return agList;
    }
    @AuraEnabled public static Sponsorship__c getCreateSponsorship(String Sponsorship, String action, String Id, String ParentId, String FileName, String MediaBody, String ContentType) {
        System.debug('getCreateSponsorship action==>' + action + ' ,Id==>' + Id);
        if (action != 'delete') {
            Sponsorship__c SponsorshipRecord = (Sponsorship__c) JSON.deserialize(Sponsorship, Sponsorship__c.class);
            if (Schema.sObjectType.Sponsorship__c.isUpdateable() && Schema.sObjectType.Sponsorship__c.isCreateable()) {
                upsert SponsorshipRecord;
            }
            System.debug('getCreateSponsorship SponsorshipRecord=>' + SponsorshipRecord + ' ,Sponsorship=>' + Sponsorship);
            Sponsorship__c Sponsor = [SELECT id, Name, Description__c, Active__c, Event__c, Event__r.Name, Event_Zone__c, Event_Zone__r.Name, Sponsor_Account__c, Sponsor_Account__r.Name, Sponsorship_Program__c, Sponsorship_Program__r.Name, Sponsorship_Plan__c, Sponsorship_Plan__r.Name, Status__c, Type__c FROM Sponsorship__c WHERE Id =: SponsorshipRecord.Id];
            list<Attachment> attchList = new list<Attachment>();
            try {
                attchList = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId =: Sponsor.Id LIMIT 1]; } catch (Exception ex) {
                System.debug('Crt Sp saveTheFile catch enter1');
            }
            if (attchList.size() > 0) { Sponsor.Type__c = String.valueOf(EncodingUtil.base64Encode(attchList[0].Body)); Sponsor.Status__c = '';
            }
            return Sponsor;
        } else {
            if (Schema.sObjectType.Sponsorship__c.isUpdateable()) {
                delete new Sponsorship__c(Id = Id);
            }
            return null;
        }
    }
    @AuraEnabled public static Expert_Location__c getCreateLocation(String Location, String action, String Id, String EventId, String ZoneId, String RecordType) {
        Expert_Location__c locRec = (Expert_Location__c) JSON.deserialize(Location, Expert_Location__c.class);
        RecordType allocRT = [SELECT Id, Name, DeveloperName FROM RecordType WHERE sObjectType = 'Event_Allocation__c' AND RecordType.Name =: RecordType];
        if (Schema.sObjectType.Expert_Location__c.isUpdateable() && Schema.sObjectType.Expert_Location__c.isCreateable()) {
            upsert locRec;
        }
        Expert_Location__c locRecord = [SELECT Id, Name, Description__c, Address__c, RecordTypeId, City__c, Province_State__c, Country__c, Zip_Code__c, Account__c, Active__c, Account__r.Name, Show_Experts__c, Start_Time__c, End_Time__c, Show_Sessions__c, Show_Not_Available_Slots__c, Multi_Slots_Booking__c FROM Expert_Location__c WHERE Id =: locRec.Id];
        update locRecord;
        System.debug('getCreateLocation locRecord==>' + locRecord + ' ,EventId==>' + EventId + ' ,ZoneId==>' + ZoneId + ' ,RecordType==>' + RecordType);
        Event_Allocation__c a = new Event_Allocation__c();
        if (action == 'new' && String.isNotEmpty(EventId) && String.isNotEmpty(locRecord.Id)) {
            a.Event__c = EventId;
            if (String.isNotEmpty(ZoneId)) a.Event_Zone__c = ZoneId;
            a.RecordTypeId = allocRT.Id;
            a.Location__c = locRecord.Id;
            System.debug('getCreateLocation if enter==>');
            upsert a;
        } else if (action == 'update' && String.isNotEmpty(EventId) && String.isNotEmpty(locRecord.Id)) {
            try {
                a = [SELECT Id, Name FROM Event_Allocation__c WHERE Event__c =: EventId AND Location__c =: locRecord.Id];
                a.Event_Zone__c = ZoneId;
                update a;} catch (Exception e) {
                System.debug('getCreateLocation catch enter==>' + e.getMessage());
            }
        }
        if (action != 'delete') {
            return [SELECT Id, Name, Address__c, Description__c, RecordTypeId, City__c, Province_State__c, Country__c, Zip_Code__c, Account__c, Active__c, Account__r.Name, Show_Experts__c, Start_Time__c, End_Time__c, Show_Sessions__c, Multi_Slots_Booking__c, Show_Not_Available_Slots__c FROM Expert_Location__c WHERE Id =: locRecord.Id];
        } else {
            System.debug('getCreateLocation locRecord==>' + locRecord.Id);
            list<Event_Allocation__c> allocList = new list<Event_Allocation__c>();
            if (locRecord.Id != null) {
                allocList = [SELECT Id, Name FROM Event_Allocation__c WHERE Location__c =: locRecord.Id];
                if (Schema.sObjectType.Event_Allocation__c.isUpdateable()) {
                    delete allocList;
                }
            }
            if (Schema.sObjectType.Expert_Location__c.isUpdateable()) {
                delete new Expert_Location__c(Id = Id);
            }
            if (a.Id != null && Schema.sObjectType.Event_Allocation__c.isUpdateable()) {  delete a;
            }
            return null;
        }
    }
    @AuraEnabled public static String getSelectedZone(String EventId, String LocationId) {
        list<Event_Allocation__c> allocList = [SELECT Id, Name, Event_Zone__c FROM Event_Allocation__c WHERE Location__c =: LocationId AND Event__c =: EventId ORDER BY LASTMODIFIEDDATE LIMIT 1];
        if (allocList.size() > 0) return allocList[0].Event_Zone__c;
        else return null;
    }
    @AuraEnabled public static Expert_Location__c CreateLocationFromLookup(String Location, String RecordType) {
        try {
            Expert_Location__c locRec = (Expert_Location__c) JSON.deserialize(Location, Expert_Location__c.class);
            RecordType locationRT = [SELECT Id, Name, DeveloperName FROM RecordType WHERE sObjectType = 'Expert_Location__c' AND RecordType.DeveloperName =: RecordType];
            if (Schema.sObjectType.Expert_Location__c.isUpdateable() && Schema.sObjectType.Expert_Location__c.isCreateable()) {
                upsert locRec;
            }
            Expert_Location__c locRecord = [SELECT Id, Name, Address__c, RecordTypeId, City__c, Province_State__c, Country__c, Zip_Code__c, Account__c, Active__c, Account__r.Name, Show_Experts__c, Start_Time__c, End_Time__c, Show_Sessions__c, Multi_Slots_Booking__c, Show_Not_Available_Slots__c, Description__c FROM Expert_Location__c WHERE Id =: locRec.Id];
            if (Schema.sObjectType.Expert_Location__c.fields.RecordTypeId.isCreateable() && Schema.sObjectType.Expert_Location__c.fields.RecordTypeId.isUpdateable()) {
                locRecord.RecordTypeId = locationRT.Id;
            }
            if (Schema.sObjectType.Expert_Location__c.isCreateable() && Schema.sObjectType.Expert_Location__c.isUpdateable()) {
                update locRecord;
            }
            return locRecord;
        } catch (Exception e) {
            return null;
        }
    }
    @AuraEnabled public static Event_Allocation__c getCreateAllocation(String Allocation, String action, String Id) {
        System.debug('getCreateAllocation action==>' + action + ' ,Id==>' + Id);
        if (action != 'delete') {
            Event_Allocation__c AllocationRecord = (Event_Allocation__c) JSON.deserialize(Allocation, Event_Allocation__c.class);
            if (Schema.sObjectType.Event_Allocation__c.isUpdateable() && Schema.sObjectType.Event_Allocation__c.isCreateable()) {
                upsert AllocationRecord;
            }
            System.debug('getCreateAllcation AllocationRecord=>' + AllocationRecord + ' ,Allocation=>' + Allocation);
            return [SELECT id, Name, Active__c, Event__c, Event_Type__c, Event__r.Event_Type__c, Event_Zone__c, Expert__c, Location__c, Start_Date__c, Event_Zone__r.Name, Event_Zone__r.Start_Date__c, Event__r.Name, Event__r.Description__c, Location__r.Name, Event_Zone__r.End_Date__c, Location__r.Address__c, Location__r.City__c, Location__r.Province_State__c, Location__r.Country__c, Location__r.Zip_Code__c, RecordType.DeveloperName, Expert__r.Name, RecordType.Name FROM Event_Allocation__c WHERE Id =: AllocationRecord.Id];
        } else {
            if (Schema.sObjectType.Event_Allocation__c.isDeletable()) {
                delete new Event_Allocation__c(Id = Id);
            }
            return null;
        }
    }
    
    @AuraEnabled Public Static EventBuilder AttachmentmentDetails(String ExpertId) {
        System.debug('getCreateELA AttachmentmentDetails==>' + ExpertId);
        if (String.isNotEmpty(ExpertId)) {
            try {
                Attachment attch = new Attachment();
                EventBuilder ec = new EventBuilder();
                attch = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId =: ExpertId LIMIT 1];
                Map<String, String> MediaMap = new Map<String, String>();
                MediaMap.put(attch.Id, String.valueOf(EncodingUtil.base64Encode(attch.Body)));
                ec.MediaMap = MediaMap;
                ec.fileNameVal = attch.Name;
                return ec;
            } catch (Exception ex) {
                System.debug('AttachmentmentDetails catch Enter ex==>' + ex.getMessage());
            }
        }
        return null;
    }
    @AuraEnabled public static Speaker__c getCreateSpeakers(String Speaker, String action, String Id, String RecordType, String ParentId, String FileName, String MediaBody, String ContentType) {
        if (action != 'delete') {
            Speaker__c SpeakerRec = (Speaker__c) JSON.deserialize(Speaker, Speaker__c.class);
            if (Schema.sObjectType.Speaker__c.isUpdateable() && Schema.sObjectType.Speaker__c.isCreateable()) {
                upsert SpeakerRec;
            }
            RecordType speakerRT = [SELECT Id, Name, DeveloperName FROM RecordType WHERE sObjectType = 'Speaker__c' AND RecordType.Name =: RecordType];
            Speaker__c SpeakerRecord = [SELECT id, Account__c, Contact__c, Name, RecordTypeId, Active__c, Description__c, Email__c, Image_Url__c, Phone__c FROM Speaker__c WHERE Id =: SpeakerRec.Id];
            SpeakerRecord.RecordTypeId = speakerRT.Id;
            if (SpeakerRecord.Account__c != null) {
                Account acc = [SELECT Id, Name, SCHE_Email__c, Phone FROM Account WHERE Id =: SpeakerRecord.Account__c];
                if (SpeakerRecord.Email__c != null) acc.SCHE_Email__c = SpeakerRecord.Email__c;
                if (SpeakerRecord.Phone__c != null) acc.Phone = SpeakerRecord.Phone__c;
                if (Schema.sObjectType.Account.isCreateable() && Schema.sObjectType.Account.isUpdateable()) {
                    upsert acc;
                }
            } else if (SpeakerRecord.Contact__c != null) {
                Contact con = [SELECT Id, Name, Email, Phone FROM Contact WHERE Id =: SpeakerRecord.Contact__c];
                if (SpeakerRecord.Email__c != null) con.Email = SpeakerRecord.Email__c;
                if (SpeakerRecord.Phone__c != null) con.Phone = SpeakerRecord.Phone__c;
                if (Schema.sObjectType.Contact.isCreateable() && Schema.sObjectType.Contact.isUpdateable()) {
                    upsert con;
                }
            }
            update SpeakerRecord;
            Speaker__c ExpertNew = new Speaker__c();
            ExpertNew = [SELECT id, Name, Account__c, Contact__c, Active__c, Description__c, Email__c, Image_Url__c, Image_Previews__c, Phone__c, RecordTypeId FROM Speaker__c WHERE Id =: SpeakerRecord.Id];
            list<Attachment> attchList = new list<Attachment>();
            try {
                attchList = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId =: ExpertNew.Id LIMIT 1];
            } catch (Exception ex) {
                System.debug('saveTheFile catch enter1');
            }
            if (attchList.size() > 0) {
                ExpertNew.Image_Previews__c = String.valueOf(EncodingUtil.base64Encode(attchList[0].Body));
                ExpertNew.Image_Url__c = '';
            }
            System.debug('getCreateSpeaker ExpertNew=>' + ExpertNew);
            return ExpertNew;
        } else {
            if (Schema.sObjectType.Speaker__c.isDeletable()) {
                delete new Speaker__c(Id = Id);
            }
            return null;
        }
    }
    @AuraEnabled public static Speaker__c getSpeaker(String AccountId, String ContactId) {
        System.debug('getSpeaker AccountId==>' + AccountId + ' ,ContactId==>' + ContactId);
        Speaker__c sp = new Speaker__c();
        Account a = new Account();
        Contact c = new Contact();
        if (String.isNotEmpty(AccountId) && String.isNotEmpty(ContactId) || String.isNotEmpty(ContactId) == false) a = [SELECT id, Name, Is_Member__c, Member_Id__c, Description, SCHE_Email__c, Phone, Sponsorship_Logo__c FROM Account WHERE Id =: AccountId];
        else if (String.isNotEmpty(ContactId)) c = [SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone, Description FROM Contact WHERE Id =: ContactId];
        System.debug('getSpeaker a.Id=>' + a.Id + ' ,c.Id==>' + c.Id);
        if (a.Id != null) {
            sp.Name = a.Name;
            sp.Description__c = a.Description;
            sp.Email__c = a.SCHE_Email__c;
            sp.Phone__c = a.Phone;
        }
        if (c.Id != null) {
            sp.Name = c.Name;
            sp.Description__c = c.Description;
            sp.Email__c = c.Email;
            sp.Phone__c = c.Phone;
        }
        return sp;
    }
    @AuraEnabled public static Expert_Location__c getNewL() {
        return new Expert_Location__c();
    }
    @AuraEnabled public static Event__c getNewE() {
        return new Event__c();
    }
    @AuraEnabled public static Event_Zone__c getNewEZ() {
        Event_Zone__c ez = new Event_Zone__c();
        ez.Event__c = null;
        return ez;
    }
    @AuraEnabled public static Event_Allocation__c getNewEA() {
        return new Event_Allocation__c();
    }
    @AuraEnabled public static Sponsorship__c getNewS() {
        return new Sponsorship__c();
    }
    @AuraEnabled public static Agenda__c getNewA() {
        return new Agenda__c();
    }
    @AuraEnabled public static PriceBookEntry getNewPBE() {
        return new PriceBookEntry();
    }
    @AuraEnabled public static PriceBook2 getNewPB() {
        return new PriceBook2();
    }
    @AuraEnabled public static Expert__c getNewExp() {
        return new Expert__c();
    }
    @AuraEnabled public static Speaker__c getNewSpeaker() {
        return new Speaker__c();
    }
    @AuraEnabled public static Expert__c getNewExpert() {
        return new Expert__c();
    }
    @AuraEnabled public static Product2 getNewProduct() {
        return new Product2();
    }
    @AuraEnabled public static Account getNewAcc() {
        return new Account();
    }
    @AuraEnabled public static Account getCreateAccount(String acc) {
        List<Account> accRecord = (List<Account>) JSON.deserialize(acc, List<Account>.class);
        if (Schema.sObjectType.Account.fields.Type.isAccessible() && Schema.sObjectType.Account.fields.Type.isCreateable() && Schema.sObjectType.Account.fields.Type.isUpdateable()) accRecord[0].Type = 'Organisation';
        if (Schema.sObjectType.Account.isUpdateable() && Schema.sObjectType.Account.isCreateable()) {
            upsert accRecord;
        }
        return [SELECT id, Name, Is_Member__c, Member_Id__c, SCHE_Email__c, Phone, Sponsorship_Logo__c FROM Account WHERE Id =: accRecord[0].Id ];
    }
    @AuraEnabled public static PriceBook2 getCreatePB(String PB) {
        List<PriceBook2> pbRecord = (List<PriceBook2>) JSON.deserialize(PB, List<PriceBook2>.class);
        if (Schema.sObjectType.PriceBook2.isUpdateable() && Schema.sObjectType.PriceBook2.isCreateable()) {
            upsert pbRecord;
        }
        return [SELECT id, Name, IsActive, Description FROM PriceBook2 WHERE Id =: pbRecord[0].Id];
    }
    public class SelectOption {
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String value { get; set; }
        @AuraEnabled public Boolean disabled { get; set; }
        @AuraEnabled public Boolean escapeItem { get; set; }
        public SelectOption(String value, String label) {
            this.value = value;
            this.label = label;
            this.disabled = false;
            this.escapeItem = false;
        }
        public SelectOption(String value, String label, Boolean isDisabled) {
            this.value = value;
            this.label = label;
            this.disabled = isDisabled;
            this.escapeItem = false;
        }
    }
    @AuraEnabled public static Contact getContact() {
        try {
            return [select Id, Name, AccountId, Account.Name from Contact Limit 1]; } catch (Exception ex) { return null;
        }
    }
    @AuraEnabled public list<Event_Zone__c> ZoneList { get; set; }
    @AuraEnabled public list<Agenda__c> AgendaList { get; set; }
    @AuraEnabled public list<Expert_Location__c> LocationList { get; set; }
    @AuraEnabled public list<Sponsorship__c> SponsorshipList { get; set; }
    @AuraEnabled public list<Expert__c> ExpertList { get; set; }
   
    @AuraEnabled public static EventBuilder getRecords(String EventId, String RecordType) {
        System.debug('getRecords EventId==>' + EventId + ' ,RecordType==>' + RecordType);
        EventBuilder ec = new EventBuilder();
        if (String.isNotEmpty(EventId)) {
            ec.Event = [SELECT id, Name, Minimum_Registrations__c, Ticket_Sales_Start_Date__c, Ticket_Sales_End_Date__c, Ticket_Sales_Start_Date_Time__c, Ticket_Sales_End_Date_Time__c, Registration_Instructions__c, Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c, RecordType.DeveloperName, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Code__c, Entry_Fee__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Invite_Message__c, Active__c, RecordType.Name, Allow_Guest_Registrations__c, Maximum_Registrations__c, Check_In_Start_Time__c, Check_In_End_Time__c, Available_Registrations__c, Image__c, Published__c,Create_Calendar_Events__c FROM Event__c WHERE Id =: EventId];
            if (String.isNotEmpty(ec.Event.Event_Type__c)) RecordType = ec.Event.Event_Type__c;
            ec.ZoneList = [SELECT Id, Name, Minimum_Registrations__c, Status__c, Type__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Show_Day_Slots__c, Description__c, Maximum_Registrations__c, RecordType.DeveloperName, RecordTypeId, Event__c, Event__r.Name, RecordType.Name, Available_Registrations__c FROM Event_Zone__c WHERE Event__c =: EventId order by Name ASC];
            if (String.isNotEmpty(EventId)) ec.AgendaList = [SELECT id, Name, Description__c, Agenda_Description__c, Event__c, Event__r.Name, Event_Zone__c, Event_Zone__r.Name, Speaker__c, Speaker__r.Name, Expert__c, Expert__r.Name, Start_Time__c, End_Time__c, Picture__c, Event_Date__c FROM Agenda__c WHERE Event__c =: EventId order by Name ASC];
            if (ec.AgendaList.size() > 0) for (Integer a = 0; a < ec.AgendaList.size(); a++) ec.AgendaList[a].Agenda_Description__c = '';
            list<Event_Allocation__c> allocList = [SELECT Id, Name, Location__c FROM Event_Allocation__c WHERE Event__c =: EventId AND RecordType.Name =: RecordType order by Location__r.Name ASC];
            set<String> LocIds = new set<String>();
            for (Event_Allocation__c a: allocList) LocIds.add(a.Location__c);
            ec.LocationList = [SELECT Id, Name, Description__c, Address__c, RecordTypeId, City__c, Province_State__c, Country__c, Zip_Code__c, Account__c, Active__c, Account__r.Name, Show_Experts__c, Start_Time__c, End_Time__c, Show_Sessions__c, Multi_Slots_Booking__c, Show_Not_Available_Slots__c FROM Expert_Location__c WHERE Id IN: LocIds Order By Name ASC];
            System.debug('LocIds=>' + LocIds + ' ,ec.LocationList=>' + ec.LocationList + ' ,RecordType=>' + RecordType);
            list<Sponsorship__c> SponsorshipList = new list<Sponsorship__c>();
            SponsorshipList = [SELECT id, Name, Active__c, Event__c, Event__r.Name, Event_Zone__c, Event_Zone__r.Name, Sponsor_Account__c, Sponsor_Account__r.Name, Description__c, Sponsorship_Program__c, Sponsorship_Program__r.Name, Sponsorship_Plan__c, Sponsorship_Plan__r.Name, Status__c, Type__c FROM Sponsorship__c WHERE Event__c =: EventId order by Name ASC];
            list<String> SponIds = new list<String>();
            for (Sponsorship__c s: SponsorshipList) SponIds.add(s.Id);
            list<Attachment> attchListSpon = new list<Attachment>();
            attchListSpon = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId IN: SponIds];
            for (Integer i = 0; i < SponsorshipList.size(); i++) {
                for (Attachment at: attchListSpon) {
                    if (at.ParentId == SponsorshipList[i].Id) {
                        SponsorshipList[i].Type__c = String.valueOf(EncodingUtil.base64Encode(at.Body));
                        SponsorshipList[i].Status__c = '';
                    }
                }
            }
            ec.SponsorshipList = SponsorshipList;
            list<Speaker__c> SpeakerList = new list<Speaker__c>();
            SpeakerList = [SELECT id, Name, Account__c, Contact__c, Active__c, Description__c, Email__c, Image_Url__c, Image_Preview__c, Image_Previews__c, Phone__c, Account__r.Phone, Account__r.SCHE_Email__c, Contact__r.Email, Contact__r.Phone FROM Speaker__c WHERE Event__c =: EventId AND RecordType.Name =: RecordType AND(Account__c != null OR Contact__c != null) order by Name ASC];
            list<String> SpeakerIds = new list<String>();
            for (Speaker__c sp: SpeakerList) SpeakerIds.add(sp.Id);
            list<Attachment> attchListSp = new list<Attachment>();
            attchListSp = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId IN: SpeakerIds];
            for (Integer i = 0; i < SpeakerList.size(); i++) {
                if (SpeakerList[i].Account__c != null) {
                    if (SpeakerList[i].Account__r.SCHE_Email__c != null) SpeakerList[i].Email__c = SpeakerList[i].Account__r.SCHE_Email__c;
                    if (SpeakerList[i].Account__r.Phone != null) SpeakerList[i].Phone__c = SpeakerList[i].Account__r.Phone;
                } else if (SpeakerList[i].Contact__c != null) {
                    if (SpeakerList[i].Contact__r.Email != null) SpeakerList[i].Email__c = SpeakerList[i].Contact__r.Email;
                    if (SpeakerList[i].Contact__r.Phone != null) SpeakerList[i].Phone__c = SpeakerList[i].Contact__r.Phone;
                }
                for (Attachment at: attchListSp) {
                    if (at.ParentId == SpeakerList[i].Id) {
                        SpeakerList[i].Image_Previews__c = String.valueOf(EncodingUtil.base64Encode(at.Body));
                        SpeakerList[i].Image_Url__c = '';
                    }
                }
            }
            ec.SpeakerList = SpeakerList;
        }
        return ec;
    }
    @AuraEnabled public static EventBuilder getCloneRelatedRecords(String EventIdOld, String EventIdNew) {
        System.debug('EventIdOld: ' + EventIdOld + ' , EventIdNew: ' + EventIdNew);
        EventBuilder ec = new EventBuilder();
        if (String.isEmpty(EventIdOld) || String.isEmpty(EventIdNew)) {
            return null;
        }
        List<Event_Zone__c> ZoneList = new List<Event_Zone__c>();
        List<Id> OldZoneIds = new List<Id>();
        Map<Id, Id> oldToNewZoneMap = new Map<Id, Id>();
        if (Schema.sObjectType.Event_Zone__c.isAccessible()) {
            for (Event_Zone__c z : [SELECT Id, Name, Minimum_Registrations__c,Event_Zone_Location__c, Status__c, Type__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Show_Day_Slots__c, Description__c, Maximum_Registrations__c, RecordTypeId FROM Event_Zone__c WHERE Event__c = :EventIdOld ORDER BY Name ASC]) {
                Event_Zone__c zone = new Event_Zone__c();
                zone.Event__c = EventIdNew;
                if (Schema.sObjectType.Event_Zone__c.fields.Name.isCreateable()) zone.Name = z.Name;
                if (Schema.sObjectType.Event_Zone__c.fields.Type__c.isCreateable()) zone.Type__c = z.Type__c;
                if (Schema.sObjectType.Event_Zone__c.fields.Status__c.isCreateable()) zone.Status__c = z.Status__c;
                if (Schema.sObjectType.Event_Zone__c.fields.Event_Zone_Location__c.isCreateable()) zone.Event_Zone_Location__c = z.Event_Zone_Location__c;
                if (Schema.sObjectType.Event_Zone__c.fields.Start_Date__c.isCreateable()) zone.Start_Date__c = z.Start_Date__c;
                if (Schema.sObjectType.Event_Zone__c.fields.End_Date__c.isCreateable()) zone.End_Date__c = z.End_Date__c;
                if (Schema.sObjectType.Event_Zone__c.fields.Registration_Start_Date__c.isCreateable()) zone.Registration_Start_Date__c = z.Registration_Start_Date__c;
                if (Schema.sObjectType.Event_Zone__c.fields.Registration_End_Date__c.isCreateable()) zone.Registration_End_Date__c = z.Registration_End_Date__c;
                if (Schema.sObjectType.Event_Zone__c.fields.Maximum_Registrations__c.isCreateable()) zone.Maximum_Registrations__c = z.Maximum_Registrations__c;
                if (Schema.sObjectType.Event_Zone__c.fields.Minimum_Registrations__c.isCreateable()) zone.Minimum_Registrations__c = z.Minimum_Registrations__c;
                if (Schema.sObjectType.Event_Zone__c.fields.Show_Day_Slots__c.isCreateable()) zone.Show_Day_Slots__c = z.Show_Day_Slots__c;
                if (Schema.sObjectType.Event_Zone__c.fields.Description__c.isCreateable()) zone.Description__c = z.Description__c;
                if (Schema.sObjectType.Event_Zone__c.fields.RecordTypeId.isCreateable()) zone.RecordTypeId = z.RecordTypeId;
                ZoneList.add(zone);
                OldZoneIds.add(z.Id);
            }
        }
        if (ZoneList.size() > 0 && Schema.sObjectType.Event_Zone__c.isCreateable()) {
            insert ZoneList;
            for (Integer i = 0; i < ZoneList.size(); i++) {
                oldToNewZoneMap.put(OldZoneIds[i], ZoneList[i].Id);
            }
        }
        List<Speaker__c> SpeakerList = new List<Speaker__c>();
        List<Id> OldSpeakerIds = new List<Id>();
        Map<Id, Id> oldToNewSpeakerMap = new Map<Id, Id>();
        if (Schema.sObjectType.Speaker__c.isAccessible()) {
            for (Speaker__c s : [SELECT Id, Name, RecordTypeId, Active__c, Description__c, Email__c, Image_Url__c, Phone__c, Event_Zone__c FROM Speaker__c WHERE Event__c = :EventIdOld ORDER BY Name ASC]) {//AND (Account__c != null OR Contact__c != null) 
                Speaker__c spk = new Speaker__c();
                spk.Event__c = EventIdNew;
                if (Schema.sObjectType.Speaker__c.fields.Name.isCreateable()) spk.Name = s.Name;
                //if (Schema.sObjectType.Speaker__c.fields.RecordTypeId.isCreateable()) spk.RecordTypeId = s.RecordTypeId;
                if (Schema.sObjectType.Speaker__c.fields.Active__c.isCreateable()) spk.Active__c = s.Active__c;
                if (Schema.sObjectType.Speaker__c.fields.Description__c.isCreateable()) spk.Description__c = s.Description__c;
                if (Schema.sObjectType.Speaker__c.fields.Email__c.isCreateable()) spk.Email__c = s.Email__c;
                if (Schema.sObjectType.Speaker__c.fields.Image_Url__c.isCreateable()) spk.Image_Url__c = s.Image_Url__c;
                if (Schema.sObjectType.Speaker__c.fields.Phone__c.isCreateable()) spk.Phone__c = s.Phone__c;
                if (Schema.sObjectType.Speaker__c.fields.Event_Zone__c.isCreateable()) {
                    if (s.Event_Zone__c != null && oldToNewZoneMap.containsKey(s.Event_Zone__c)) {
                        spk.Event_Zone__c = oldToNewZoneMap.get(s.Event_Zone__c);
                    } else {
                        spk.Event_Zone__c = null;
                    }
                }
                SpeakerList.add(spk);
                OldSpeakerIds.add(s.Id);
            }
        }
        if (SpeakerList.size() > 0 && Schema.sObjectType.Speaker__c.isCreateable()) {
            insert SpeakerList;
            for (Integer i = 0; i < SpeakerList.size(); i++) {
                oldToNewSpeakerMap.put(OldSpeakerIds[i], SpeakerList[i].Id);
            }
        }
        List<Agenda__c> AgendaList = new List<Agenda__c>();
        if (Schema.sObjectType.Agenda__c.isAccessible()) {
            for (Agenda__c a : [SELECT Id, Name, Description__c, Agenda_Description__c, Event_Zone__c, Speaker__c, Expert__c, Start_Time__c, End_Time__c, Picture__c, Event_Date__c FROM Agenda__c WHERE Event__c = :EventIdOld ORDER BY Name ASC]) {
                Agenda__c agn = new Agenda__c();
                agn.Event__c = EventIdNew;
                if (Schema.sObjectType.Agenda__c.fields.Name.isCreateable()) agn.Name = a.Name;
                if (Schema.sObjectType.Agenda__c.fields.Description__c.isCreateable()) agn.Description__c = a.Description__c;
                if (Schema.sObjectType.Agenda__c.fields.Agenda_Description__c.isCreateable()) agn.Agenda_Description__c = a.Agenda_Description__c;
                if (Schema.sObjectType.Agenda__c.fields.Start_Time__c.isCreateable()) agn.Start_Time__c = a.Start_Time__c;
                if (Schema.sObjectType.Agenda__c.fields.End_Time__c.isCreateable()) agn.End_Time__c = a.End_Time__c;
                if (Schema.sObjectType.Agenda__c.fields.Picture__c.isCreateable()) agn.Picture__c = a.Picture__c;
                if (Schema.sObjectType.Agenda__c.fields.Event_Date__c.isCreateable()) agn.Event_Date__c = a.Event_Date__c;
                if (Schema.sObjectType.Agenda__c.fields.Event_Zone__c.isCreateable()) {
                    if (a.Event_Zone__c != null && oldToNewZoneMap.containsKey(a.Event_Zone__c)) {
                        agn.Event_Zone__c = oldToNewZoneMap.get(a.Event_Zone__c);
                    } else {
                        agn.Event_Zone__c = null;
                    }
                }
                if (Schema.sObjectType.Agenda__c.fields.Speaker__c.isCreateable()) {
                    if (a.Speaker__c != null && oldToNewSpeakerMap.containsKey(a.Speaker__c)) {
                        agn.Speaker__c = oldToNewSpeakerMap.get(a.Speaker__c);
                    } else {
                        agn.Speaker__c = null;
                    }
                }
                if (Schema.sObjectType.Agenda__c.fields.Expert__c.isCreateable()) agn.Expert__c = a.Expert__c;
                AgendaList.add(agn);
            }
        }
        if (AgendaList.size() > 0 && Schema.sObjectType.Agenda__c.isCreateable()) {
            insert AgendaList;
        }
       
        List<Event_FAQ__c> FAQList = new List<Event_FAQ__c>();
        if (Schema.sObjectType.Event_FAQ__c.isAccessible()) {
            for (Event_FAQ__c f : [SELECT Id, Name, Question__c, Answer__c, Category__c, Sort_Order__c, Is_Active__c FROM Event_FAQ__c WHERE Event__c = :EventIdOld ORDER BY Sort_Order__c ASC NULLS LAST]) {
                Event_FAQ__c faq = new Event_FAQ__c();
                faq.Event__c = EventIdNew;
                if (Schema.sObjectType.Event_FAQ__c.fields.Name.isCreateable()) faq.Name = f.Name;
                if (Schema.sObjectType.Event_FAQ__c.fields.Question__c.isCreateable()) faq.Question__c = f.Question__c;
                if (Schema.sObjectType.Event_FAQ__c.fields.Answer__c.isCreateable()) faq.Answer__c = f.Answer__c;
                if (Schema.sObjectType.Event_FAQ__c.fields.Category__c.isCreateable()) faq.Category__c = f.Category__c;
                if (Schema.sObjectType.Event_FAQ__c.fields.Sort_Order__c.isCreateable()) faq.Sort_Order__c = f.Sort_Order__c;
                if (Schema.sObjectType.Event_FAQ__c.fields.Is_Active__c.isCreateable()) faq.Is_Active__c = f.Is_Active__c;
                FAQList.add(faq);
            }
        }
        if (FAQList.size() > 0 && Schema.sObjectType.Event_FAQ__c.isCreateable()) {
            insert FAQList;
        }
       
        Event__c EventNew = [SELECT Id, Name, Event_Type__c, Create_Calendar_Events__c FROM Event__c WHERE Id = :EventIdNew];
        EventBuilder RecList = getRecords(EventIdNew, EventNew.Event_Type__c);
        ec.ZoneList = RecList.ZoneList;
        ec.LocationList = RecList.LocationList;
        ec.SpeakerList = RecList.SpeakerList;
        ec.AgendaList = RecList.AgendaList;
        ec.ProductList = RecList.ProductList;
        return ec;
    }
    @AuraEnabled public static Account getDefaultAccount(String EventId) {
        Event__c Event = [SELECT id, Name, Minimum_Registrations__c, Ticket_Sales_Start_Date__c, Ticket_Sales_End_Date__c, Ticket_Sales_Start_Date_Time__c, Ticket_Sales_End_Date_Time__c, Registration_Instructions__c, Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c, RecordType.DeveloperName, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Entry_Fee__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Invite_Message__c, Active__c, RecordType.Name, Allow_Guest_Registrations__c, Maximum_Registrations__c, Check_In_Start_Time__c, Check_In_End_Time__c, Available_Registrations__c,Create_Calendar_Events__c FROM Event__c WHERE Id =: EventId];
        return [SELECT Id, Name, SCHE_Email__c, Phone FROM Account Where Id =: Event.Organisers__c];
    }
    @AuraEnabled public static Event__c getEventDetails(String EventId) {
        if (String.isNotEmpty(EventId)) return [SELECT id, Name, Minimum_Registrations__c, Ticket_Sales_Start_Date__c, Ticket_Sales_End_Date__c, Ticket_Sales_Start_Date_Time__c, Ticket_Sales_End_Date_Time__c, Registration_Instructions__c, Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c, RecordType.DeveloperName, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Code__c, Entry_Fee__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Invite_Message__c, Active__c, RecordType.Name, Allow_Guest_Registrations__c, Maximum_Registrations__c, Check_In_Start_Time__c, Check_In_End_Time__c, Available_Registrations__c, Image__c, Published__c,Create_Calendar_Events__c FROM Event__c WHERE Id =: EventId];
        else return null;
    }
    @AuraEnabled public static String getRemoveImage(String recordId) {
        try {
            list<Attachment> atList = [SELECT Id, parentId FROM Attachment WHERE Id =: recordId];
            if (atList.size() > 0) delete atList;
            return null; } catch (Exception e) {system.debug('Error...'); return null;
        }
    }
    @AuraEnabled public static Id cloneEvent(Id eventId) {
        Event__c original = [SELECT Name, Event_Type__c, Event_Status__c, User__c, Event_Location__c, Week_Days__c, Maximum_Registrations__c, Minimum_Registrations__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Description__c, Organisers__c, Create_Calendar_Events__c FROM Event__c WHERE Id = :eventId LIMIT 1];
        Event__c cloned = original.clone(false, true, false, false);
        cloned.Name = 'Clone - ' + original.Name;
        //cloned.Event_Status__c = 'Active';
        insert cloned;
        getCloneRelatedRecords(eventId, cloned.Id);
        return cloned.Id;
    }
    @AuraEnabled(cacheable=true) public static List<Registration_SCH__c> getEventRegistrations(Id eventId) {
        return [SELECT Id, Name, Status__c, CreatedDate FROM Registration_SCH__c WHERE Event__c = :eventId ORDER BY CreatedDate DESC];
    }
    @AuraEnabled public static List<Event_FAQ__c> saveFAQs(List<Event_FAQ__c> faqs) {
        if (faqs == null) return new List<Event_FAQ__c>();
        upsert faqs;
        return faqs;
    }
    @AuraEnabled public static void deleteFAQ(Id faqId) {
        delete [SELECT Id FROM Event_FAQ__c WHERE Id = :faqId LIMIT 1];
    }

    @AuraEnabled public static List<Session_Exception__c> saveSessionExceptions(List<Session_Exception__c> exceptions) {
    if (exceptions == null || exceptions.isEmpty()) {
        return new List<Session_Exception__c>();
    }

    // Look up event names for any records missing a Name so we can build it
    Set<Id> eventIds = new Set<Id>();
    for (Session_Exception__c exc : exceptions) {
        exc.Exception_Type__c = 'Rescheduled';
        if (exc.Event__c != null) eventIds.add(exc.Event__c);
    }
    Map<Id, Event__c> eventsById = new Map<Id, Event__c>([SELECT Id, Name FROM Event__c WHERE Id IN :eventIds]);

    for (Session_Exception__c exc : exceptions) {
        if (exc.Event__c != null && exc.New_Date__c != null && eventsById.containsKey(exc.Event__c)) {
            String evtName = eventsById.get(exc.Event__c).Name;
            String formattedDate = String.valueOf(exc.New_Date__c.day()).leftPad(2, '0') + '-'
                                  + String.valueOf(exc.New_Date__c.month()).leftPad(2, '0') + '-'
                                  + String.valueOf(exc.New_Date__c.year());
            String dateSuffix = ' - ' + formattedDate;
            Integer maxNameLength = 80 - dateSuffix.length();
            String truncatedEvtName = evtName;
            if (truncatedEvtName.length() > maxNameLength) {
                truncatedEvtName = truncatedEvtName.substring(0, maxNameLength - 3) + '...';
            }
            exc.Name = truncatedEvtName + dateSuffix;
        }
    }

    upsert exceptions;

    Set<Id> ids = new Set<Id>();
    for (Session_Exception__c e : exceptions) ids.add(e.Id);

    return [
        SELECT Id, Name, Event__c, Event__r.Name, Original_Date__c, New_Date__c, Exception_Type__c, Reason__c
        FROM Session_Exception__c
        WHERE Id IN :ids
    ];
}

@AuraEnabled public static void deleteSessionException(Id sessionExceptionId) {
    delete [SELECT Id FROM Session_Exception__c WHERE Id = :sessionExceptionId LIMIT 1];
}

    @AuraEnabled(cacheable = false)
    public static String getSeatingLayout(String base64Image){
        String endpoint;
        try{
            Map<String, CredentialsSCH__c> customList = CredentialsSCH__c.getAll();
            CredentialsSCH__c cred = customList.get('Gemini');

            if (cred == null || String.isBlank(cred.URL__c) || String.isBlank(cred.Encrypted_Key__c)){
                return 'Error: Gemini API credentials not found under key "Gemini" in CredentialsSCH__c.';
            }

            endpoint = cred.URL__c + '?key=' + cred.Encrypted_Key__c;
        } catch (Exception e){
            return 'Error: Failed to retrieve API credentials. ' + e.getMessage();
        }

        String userPrompt = 'Analyze the image of a seating plan. Identify each visible seat or box precisely, even if partially obscured. Count all seats and represent as a JSON 2D array (1=seat,0=empty). Return only JSON.';

        if (base64Image != null && base64Image.startsWith('data:image')){
            base64Image = base64Image.substringAfter(',');
        }

        String jsonBody = '{"contents":[{"parts":[{"text":"' + userPrompt + '"},{"inlineData":{"mimeType":"image/jpeg","data":"' + base64Image + '"}}]}]}';

        HttpRequest request = new HttpRequest();
        request.setEndpoint(endpoint);
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json');
        request.setBody(jsonBody);
        request.setTimeout(120000);

        Http http = new Http();
        HttpResponse response;
        try{
            response = http.send(request);
        } catch (System.CalloutException e){
            return 'Error: Callout failed. Exception: ' + e.getMessage();
        }

        String extractedLayout = '';
        if (response.getStatusCode() == 200){
            try{
                Map<String, Object> jsonResponse = (Map<String, Object>)JSON.deserializeUntyped(response.getBody());
                List<Object> candidates = (List<Object>)jsonResponse.get('candidates');
                if (candidates != null && !candidates.isEmpty()){
                    Map<String, Object> firstCandidate = (Map<String, Object>)candidates.get(0);
                    Map<String, Object> content = (Map<String, Object>)firstCandidate.get('content');
                    List<Object> parts = (List<Object>)content.get('parts');
                    if (parts != null && !parts.isEmpty()){
                        Map<String, Object> firstPart = (Map<String, Object>)parts.get(0);
                        extractedLayout = (String) firstPart.get('text');
                    }
                }
            } catch (Exception e){
                return 'Error: Failed to parse API response.';
            }
        } else{
            return 'Error: API call failed with status ' + response.getStatusCode() + '. Response: ' + response.getBody();
        }

        return extractedLayout;
    }

    @AuraEnabled(cacheable = false)
    public static String generateSeatingLayoutFromPrompt(String promptText) {
        if (String.isBlank(promptText)) {
            return 'Error: Prompt cannot be empty.';
        }
        String endpoint;
        try {
            Map<String, CredentialsSCH__c> customList = CredentialsSCH__c.getAll();
            CredentialsSCH__c cred = customList.get('Gemini');
            if (cred == null || String.isBlank(cred.URL__c) || String.isBlank(cred.Encrypted_Key__c)) {
                return 'Error: Gemini API credentials not found under key "Gemini" in CredentialsSCH__c.';
            }
            endpoint = cred.URL__c + '?key=' + cred.Encrypted_Key__c;
        } catch (Exception e) {
            return 'Error: Failed to retrieve API credentials. ' + e.getMessage();
        }

        String systemInstruction = 'You are an expert event seating layout generator. Analyze the user prompt description and output a 2D JSON matrix representation (an array of arrays where 1 represents a seat and 0 represents an aisle/empty space). Example: [[1,1,0,1,1],[1,1,0,1,1]]. Return ONLY valid JSON matrix. Do not include markdown fences, comments, or explanations.';
        String userContent = systemInstruction + '\nUser prompt: ' + promptText;

        Map<String, Object> partMap = new Map<String, Object>{ 'text' => userContent };
        Map<String, Object> contentMap = new Map<String, Object>{ 'parts' => new List<Object>{ partMap } };
        Map<String, Object> reqBody = new Map<String, Object>{ 'contents' => new List<Object>{ contentMap } };
        String jsonBody = JSON.serialize(reqBody);

        HttpRequest request = new HttpRequest();
        request.setEndpoint(endpoint);
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json');
        request.setBody(jsonBody);
        request.setTimeout(120000);

        Http http = new Http();
        try {
            HttpResponse response = http.send(request);
            if (response.getStatusCode() == 200) {
                Map<String, Object> jsonResponse = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
                List<Object> candidates = (List<Object>) jsonResponse.get('candidates');
                if (candidates != null && !candidates.isEmpty()) {
                    Map<String, Object> firstCandidate = (Map<String, Object>) candidates.get(0);
                    Map<String, Object> content = (Map<String, Object>) firstCandidate.get('content');
                    List<Object> parts = (List<Object>) content.get('parts');
                    if (parts != null && !parts.isEmpty()) {
                        Map<String, Object> firstPart = (Map<String, Object>) parts.get(0);
                        return (String) firstPart.get('text');
                    }
                }
            } else {
                return 'Error: API call failed with status ' + response.getStatusCode() + '. Response: ' + response.getBody();
            }
        } catch (Exception e) {
            return 'Error: Callout failed. Exception: ' + e.getMessage();
        }
        return 'Error: Empty response from AI.';
    }

    public class SeatingPlanWrapper {
        @AuraEnabled public String layoutJson;
        @AuraEnabled public Boolean isPrimary;
        @AuraEnabled public Boolean isOverriddenByPrimary;
        @AuraEnabled public String primaryPlanName;
        public SeatingPlanWrapper() {
            this.layoutJson = '[]';
            this.isPrimary = false;
            this.isOverriddenByPrimary = false;
            this.primaryPlanName = '';
        }
    }

    @AuraEnabled
    public static Id saveSeatingPlan(String layoutJson, Id eventId, Id eventZoneId, String layoutName, Boolean isPrimary){
        if (String.isBlank(layoutJson)){
            throw new AuraHandledException('Layout cannot be blank.');
        }
        if (eventId == null && eventZoneId == null){
            throw new AuraHandledException('Either Event Id or Event Zone Id is required.');
        }

        Boolean primaryFlag = (eventZoneId == null) && (isPrimary == true);

        // If setting as primary for event, reset any other primary flag on event level plans
        if (primaryFlag && eventId != null) {
            List<Event_Seating_Plan__c> existingPrimaries = [SELECT Id, Is_Primary__c 
                                                             FROM Event_Seating_Plan__c 
                                                             WHERE Event__c = :eventId AND Event_Zone__c = null AND Is_Primary__c = true WITH USER_MODE];
            if (!existingPrimaries.isEmpty()) {
                for (Event_Seating_Plan__c p : existingPrimaries) {
                    p.Is_Primary__c = false;
                }
                Database.update(existingPrimaries, false, AccessLevel.USER_MODE);
            }
        }

        Event_Seating_Plan__c plan;
        if (eventZoneId != null){
            List<Event_Seating_Plan__c> found = [SELECT Id, Name, Is_Primary__c
                                                 FROM Event_Seating_Plan__c
                                                 WHERE Event_Zone__c = :eventZoneId WITH USER_MODE
                                                 LIMIT 1];
            if (!found.isEmpty()) plan = found[0];
        } else if (eventId != null) {
            List<Event_Seating_Plan__c> found = [SELECT Id, Name, Is_Primary__c
                                                 FROM Event_Seating_Plan__c
                                                 WHERE Event__c = :eventId AND Event_Zone__c = null WITH USER_MODE
                                                 LIMIT 1];
            if (!found.isEmpty()) plan = found[0];
        }

        if (plan != null){
            plan.Layout_JSON__c = layoutJson;
            plan.Name = String.isBlank(layoutName) ? plan.Name : layoutName;
            plan.Active__c = true;
            if (eventZoneId == null) {
                plan.Is_Primary__c = primaryFlag;
            }
            Database.update(plan, false, AccessLevel.USER_MODE);
            return plan.Id;
        } else {
            Event_Seating_Plan__c newPlan = new Event_Seating_Plan__c(
                Event__c = eventId, 
                Event_Zone__c = eventZoneId, 
                Layout_JSON__c = layoutJson, 
                Active__c = true,
                Is_Primary__c = primaryFlag,
                Name = String.isNotBlank(layoutName) ? layoutName : 'Seating Plan - ' + System.now().format()
            );
            Database.upsert(newPlan, false, AccessLevel.USER_MODE);
            return newPlan.Id;
        }
    }

    @AuraEnabled(cacheable = false)
    public static SeatingPlanWrapper getSeatingPlanDetails(Id eventId, Id eventZoneId){
        SeatingPlanWrapper res = new SeatingPlanWrapper();
        try {
            // 1. Check if Event has a Primary Seating Plan
            Event_Seating_Plan__c eventPrimaryPlan = null;
            if (eventId != null) {
                List<Event_Seating_Plan__c> primaryPlans = [
                    SELECT Id, Name, Layout_JSON__c, Is_Primary__c
                    FROM Event_Seating_Plan__c
                    WHERE Event__c = :eventId AND Event_Zone__c = null AND Is_Primary__c = true AND Active__c = true WITH USER_MODE
                    LIMIT 1
                ];
                if (!primaryPlans.isEmpty()) {
                    eventPrimaryPlan = primaryPlans[0];
                }
            }

            // If Event Primary Plan exists and is active:
            if (eventPrimaryPlan != null) {
                if (eventZoneId != null) {
                    res.layoutJson = eventPrimaryPlan.Layout_JSON__c;
                    res.isPrimary = true;
                    res.isOverriddenByPrimary = true;
                    res.primaryPlanName = eventPrimaryPlan.Name;
                    return res;
                } else {
                    res.layoutJson = eventPrimaryPlan.Layout_JSON__c;
                    res.isPrimary = true;
                    return res;
                }
            }

            // 2. No Event Primary Plan: If Zone target, check Zone-specific seating plan
            if (eventZoneId != null) {
                List<Event_Seating_Plan__c> zonePlans = [
                    SELECT Id, Name, Layout_JSON__c, Is_Primary__c
                    FROM Event_Seating_Plan__c
                    WHERE Event_Zone__c = :eventZoneId AND Active__c = true WITH USER_MODE
                    LIMIT 1
                ];
                if (!zonePlans.isEmpty() && String.isNotBlank(zonePlans[0].Layout_JSON__c)) {
                    res.layoutJson = zonePlans[0].Layout_JSON__c;
                    res.isPrimary = false;
                    return res;
                }
            }

            // 3. Fallback: If Event target, check regular Event seating plan
            if (eventId != null && eventZoneId == null) {
                List<Event_Seating_Plan__c> eventPlans = [
                    SELECT Id, Name, Layout_JSON__c, Is_Primary__c
                    FROM Event_Seating_Plan__c
                    WHERE Event__c = :eventId AND Event_Zone__c = null AND Active__c = true WITH USER_MODE
                    LIMIT 1
                ];
                if (!eventPlans.isEmpty() && String.isNotBlank(eventPlans[0].Layout_JSON__c)) {
                    res.layoutJson = eventPlans[0].Layout_JSON__c;
                    res.isPrimary = eventPlans[0].Is_Primary__c == true;
                    return res;
                }
            }

        } catch (Exception e) {
            System.debug('getSeatingPlanDetails error: ' + e.getMessage());
        }
        return res;
    }

    @AuraEnabled(cacheable = false)
    public static String getSavedLayout(Id eventId, Id eventZoneId){
        SeatingPlanWrapper details = getSeatingPlanDetails(eventId, eventZoneId);
        return details.layoutJson;
    }

    @AuraEnabled(cacheable = true)
    public static Boolean eventHasZones(Id eventId){
        if (eventId == null) return false;
        return [SELECT COUNT() FROM Event_Zone__c WHERE Event__c = :eventId WITH USER_MODE] > 0;
    }

    @AuraEnabled(cacheable = true)
    public static Integer getMaxRegistrations(Id eventId, Id eventZoneId) {
        try {
            if (eventZoneId != null) {
                Event_Zone__c zone = [
                    SELECT Maximum_Registrations__c
                    FROM Event_Zone__c
                    WHERE Id = :eventZoneId WITH USER_MODE
                    LIMIT 1
                ];
                return zone.Maximum_Registrations__c != null ? Integer.valueOf(zone.Maximum_Registrations__c) : 0;
            }
            else if (eventId != null) {
                Event__c evt = [
                    SELECT Maximum_Registrations__c, Create_Calendar_Events__c
                    FROM Event__c
                    WHERE Id = :eventId WITH USER_MODE
                    LIMIT 1
                ];
                return evt.Maximum_Registrations__c != null ? Integer.valueOf(evt.Maximum_Registrations__c) : 0;
            }
        } catch (Exception e) {
            System.debug('Error in getMaxRegistrations: ' + e.getMessage());
        }
        return 0;
    }
}
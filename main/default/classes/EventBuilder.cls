// Code-style metrics are accepted for this class: its @AuraEnabled methods and their data shapes are the contract with the Lightning components. No security rule is suppressed.
/**
 * @description Server side of the event builder.
 */
@SuppressWarnings('PMD.AvoidBooleanMethodParameters,PMD.AvoidDeeplyNestedIfStmts,PMD.CognitiveComplexity,PMD.CyclomaticComplexity,PMD.ExcessiveParameterList,PMD.ExcessivePublicCount,PMD.NcssCount')
public without sharing class EventBuilder {
    /**
     * @description Returns the images uploaded for a speaker.
     * @param speakerId Id of the speaker.
     * @return Details of each image.
     */
    @AuraEnabled public static List<Map<String, String>> getSpeakerImages(Id speakerId) {
        List<ContentDocumentLink> links = [SELECT ContentDocumentId, ContentDocument.Title FROM ContentDocumentLink WHERE LinkedEntityId = :speakerId WITH USER_MODE ORDER BY SystemModstamp DESC];
        if (links.isEmpty()) {
            return new List<Map<String, String>>();
        }
        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink cdl : links) {
            docIds.add(cdl.ContentDocumentId);
        }
        List<ContentVersion> versions = [SELECT Id, Title, ContentDocumentId FROM ContentVersion WHERE ContentDocumentId IN :docIds AND IsLatest = true WITH USER_MODE];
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
    /**
     * @description Deletes an image of a speaker.
     * @param contentDocumentId Id of the image document.
     */
    @AuraEnabled public static void deleteSpeakerImage(Id contentDocumentId) {
        delete as user [SELECT Id FROM ContentDocument WHERE Id = :contentDocumentId WITH USER_MODE LIMIT 1];
    }
    /**
     * @description Returns the link to the newest image of a speaker.
     * @param speakerId Id of the speaker.
     * @return Image URL, or null when there is none.
     */
    @AuraEnabled(cacheable=true) public static String getSpeakerImageUrl(Id speakerId) {
        List<ContentDocumentLink> links = [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :speakerId WITH USER_MODE ORDER BY SystemModstamp DESC LIMIT 1];
        if (links.isEmpty()) {
            return null;
        }
        ContentVersion cv = [ SELECT Id FROM ContentVersion WHERE ContentDocumentId = :links[0].ContentDocumentId AND IsLatest = true WITH USER_MODE LIMIT 1 ];
        return '/sfc/servlet.shepherd/version/download/' + cv.Id;
    }
    /**
     * @description Saves speakers.
     * @param speakers Records to save.
     * @return Saved records.
     */
    @AuraEnabled public static List<Speaker__c> saveSpeakers(List<Speaker__c> speakers) {
        if (speakers == null) {
            return new List<Speaker__c>();
        }
        upsert as user speakers;
        return speakers;
    }
    /**
     * @description Deletes a speaker.
     * @param speakerId Id of the speaker.
     */
    @AuraEnabled public static void deleteSpeaker(Id speakerId) {
        delete as user [SELECT Id FROM Speaker__c WHERE Id = :speakerId WITH USER_MODE LIMIT 1];
    }
    /**
     * @description Saves agenda items.
     * @param agendas Records to save.
     * @return Saved records.
     */
    @AuraEnabled public static List<Agenda__c> saveAgendas(List<Agenda__c> agendas) {
        if (agendas == null) {
            return new List<Agenda__c>();
        }
        upsert as user agendas;
        return agendas;
    }
    /**
     * @description Deletes an agenda item.
     * @param agendaId Id of the agenda item.
     */
    @AuraEnabled public static void deleteAgenda(Id agendaId) {
        delete as user [SELECT Id FROM Agenda__c WHERE Id = :agendaId WITH USER_MODE LIMIT 1];
    }
    /**
     * @description Event with its related records and picklist options.
     */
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
    /**
     * @description One picklist option.
     */
    public class SelectOptionWrapper {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        /**
         * @description Creates an option.
         * @param label Option label.
         * @param value Option value.
         */
        public SelectOptionWrapper(String label, String value) {
            this.label = label;
            this.value = value;
        }
    }
    /**
     * @description Loads an event with its zones, speakers, agenda, questions and session exceptions.
     * @param eventId Id of the event.
     * @return Event with related records.
     */
    @AuraEnabled(cacheable=true) public static EventWrapper loadEvent(Id eventId) {
        EventWrapper wrapper = new EventWrapper();
        if(eventId != null) {
            wrapper.eventRecord = [SELECT Id, Name, Event_Type__c, Event_Status__c,User__c,Event_Location__c,Maximum_Registrations__c,Minimum_Registrations__c,Entry_Fee__c, Week_Days__c, Organisers__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Description__c, Has_Seating__c, Create_Calendar_Events__c FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1];
        } else {
            wrapper.eventRecord = new Event__c();
            wrapper.eventRecord.Event_Status__c = 'Active';
            wrapper.eventRecord.Event_Type__c = 'Event';
        }
        wrapper.zones = [SELECT Id, Name, Event__c,Status__c,Maximum_Registrations__c,Available_Registrations__c, Start_Date__c, End_Date__c, Event_Zone_Location__r.Name, Registration_Start_Date__c, Registration_End_Date__c, Minimum_Registrations__c, Description__c, Has_Seating__c FROM Event_Zone__c WHERE Event__c = :eventId WITH USER_MODE ORDER BY CreatedDate DESC];
        wrapper.speakers = [SELECT Id, Name, Email__c, Phone__c, Account__c, Contact__c, Event_Zone__c, Image_Url__c, Cost__c, Active__c, Description__c FROM Speaker__c WHERE Event__c = :eventId WITH USER_MODE];
        wrapper.agenda = [SELECT Id, Name, Speaker__c, Picture__c, Event_Date__c, Start_Time__c, End_Time__c, Event_Zone__c, Expert__c,Speaker__r.Name FROM Agenda__c WHERE Event__c = :eventId WITH USER_MODE];
        wrapper.faqs = [SELECT Id, Name, Question__c, Answer__c, Category__c, Sort_Order__c, Is_Active__c FROM Event_FAQ__c WHERE Event__c = :eventId WITH USER_MODE ORDER BY Sort_Order__c ASC NULLS LAST, CreatedDate ASC];
        wrapper.sessionExceptions = [
    SELECT Id, Name, Event__c, Event__r.Name, Original_Date__c, New_Date__c, Exception_Type__c, Reason__c
    FROM Session_Exception__c
    WHERE Event__c = :eventId
    WITH USER_MODE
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
    /**
     * @description Saves an event.
     * @param eventRecord Event to save.
     * @return Id of the saved event.
     */
    @AuraEnabled public static Id saveEvent(Event__c eventRecord) {
        validateEvent(eventRecord);
        upsert as user eventRecord;
        return eventRecord.Id;
    }
    /*@AuraEnabled public static List<Event_Zone__c> saveZones(List<Event_Zone__c> zones) {
        if(zones == null) {
            return new List<Event_Zone__c>();
        }
        upsert zones;
        return zones;
    }*/
    /**
     * @description Saves the zones of an event.
     * @param zones Records to save.
     * @return Saved records.
     */
    @AuraEnabled
public static List<Event_Zone__c> saveZones(List<Event_Zone__c> zones) {
    if (zones == null || zones.isEmpty()) {
        return new List<Event_Zone__c>();
    }

    upsert as user zones;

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
        WHERE Id IN :zoneIds WITH USER_MODE
    ];
}
    /**
     * @description Deletes an event zone.
     * @param zoneId Id of the event zone.
     */
    @AuraEnabled public static void deleteZone(Id zoneId) {
        delete as user [SELECT Id FROM Event_Zone__c WHERE Id = :zoneId WITH USER_MODE LIMIT 1];
    }
    /**
     * @description Searches records for a lookup. Only objects and fields on the allow list are accepted.
     * @param objectName Object to search.
     * @param fieldName Field to search in.
     * @param searchTerm Text to search for.
     * @return Matching records.
     */
    @AuraEnabled(cacheable=true) public static List<SObject> searchRecords(String objectName, String fieldName, String searchTerm) {
        if(String.isBlank(searchTerm)) {
            return new List<SObject>();
        }
        String objectApiName = UtilClass_Sch.getQueryableObjectName(objectName);
        String fieldApiName = UtilClass_Sch.getQueryableFieldName(objectName, fieldName);
        Map<String, Object> binds = new Map<String, Object>{ 'searchKey' => '%' + searchTerm + '%' };
        return Database.queryWithBinds(
            'SELECT Id, Name FROM ' + String.escapeSingleQuotes(objectApiName)
                + ' WHERE ' + String.escapeSingleQuotes(fieldApiName) + ' LIKE :searchKey LIMIT 10',
            binds,
            AccessLevel.USER_MODE
        );
    }
    /**
     * @description Returns the events changed most recently, newest first.
     * @return Up to 10 events with their status and location name.
     */
    @AuraEnabled public static List<Event__c> getRecentEvents() {
        return [SELECT Id, Name, Event_Status__c, Event_Location__r.Name FROM Event__c WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 10];
    }
    /**
     * @description Finds records by name for the lookups of the event builder. Blank text lists the first records.
     * @param objectName Object to search: Event__c, User, Expert_Location__c or Contact.
     * @param searchTerm Text typed by the user.
     * @param eventId Event being edited, which is left out of the events found.
     * @return Up to 10 matching records with their names.
     */
    @AuraEnabled public static List<SObject> searchBuilderRecords(String objectName, String searchTerm, Id eventId) {
        String searchText = '%' + (searchTerm == null ? '' : searchTerm.trim()) + '%';
        switch on objectName {
            when 'Event__c' {
                return [SELECT Id, Name FROM Event__c WHERE Name LIKE :searchText AND Id != :eventId WITH USER_MODE ORDER BY Name LIMIT 10];
            }
            when 'User' {
                return [SELECT Id, Name FROM User WHERE Name LIKE :searchText AND IsActive = TRUE WITH USER_MODE ORDER BY Name LIMIT 10];
            }
            when 'Expert_Location__c' {
                return [SELECT Id, Name FROM Expert_Location__c WHERE Name LIKE :searchText WITH USER_MODE ORDER BY Name LIMIT 10];
            }
            when 'Contact' {
                return [SELECT Id, Name FROM Contact WHERE Name LIKE :searchText WITH USER_MODE ORDER BY Name LIMIT 10];
            }
            when else {
                throw new AuraHandledException('The requested object is not available.');
            }
        }
    }
    /**
     * @description Address details typed into the new location window.
     */
    public class QuickLocationRequest {
        /** @description Name of the location. */
        @AuraEnabled public String name { get; set; }
        /** @description Street address. */
        @AuraEnabled public String address { get; set; }
        /** @description City. */
        @AuraEnabled public String city { get; set; }
        /** @description State or province. */
        @AuraEnabled public String stateProvince { get; set; }
        /** @description Country. */
        @AuraEnabled public String country { get; set; }
        /** @description Postal code. */
        @AuraEnabled public String zipCode { get; set; }
    }
    /**
     * @description Creates a location from the new location window. It is active, because only active locations can be booked.
     * @param request Address details; the name is required.
     * @return The new location with its id and name.
     */
    @AuraEnabled public static Expert_Location__c createQuickLocation(QuickLocationRequest request) {
        if (request == null || String.isBlank(request.name)) {
            throw new AuraHandledException('Location Name is required.');
        }
        Expert_Location__c location = new Expert_Location__c(
            Name = request.name.trim(),
            Active__c = true,
            Address__c = request.address,
            City__c = request.city,
            Province_State__c = request.stateProvince,
            Country__c = request.country,
            Zip_Code__c = request.zipCode
        );
        insert as user location;
        return location;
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
        WITH USER_MODE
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

    /**
     * @description Event record.
     */
    @AuraEnabled public Event__c event { get; set; }
    /**
     * @description Event type options.
     */
    @AuraEnabled public list<SelectOption> eventTypeList { get; set; }
    /**
     * @description Options for the kind of event.
     */
    @AuraEnabled public list<SelectOption> typeOfEventList { get; set; }
    /**
     * @description Event status options.
     */
    @AuraEnabled public list<SelectOption> eventStatusList { get; set; }
    /**
     * @description Location record.
     */
    @AuraEnabled public Expert_Location__c location { get; set; }
    /**
     * @description Agenda item.
     */
    @AuraEnabled public Agenda__c agenda { get; set; }
    /**
     * @description Event zone.
     */
    @AuraEnabled public Event_Zone__c zone { get; set; }
    /**
     * @description Zone type options.
     */
    @AuraEnabled public list<SelectOption> zoneTypeList { get; set; }
    /**
     * @description Sponsorship record.
     */
    @AuraEnabled public Sponsorship__c sponsorship { get; set; }
    /**
     * @description Event allocation.
     */
    @AuraEnabled public Event_Allocation__c allocation { get; set; }
    /**
     * @description Sponsorship type options.
     */
    @AuraEnabled public list<SelectOption> sponsorshipTypeList { get; set; }
    /**
     * @description Industry options.
     */
    @AuraEnabled public list<SelectOption> accountIndustryList { get; set; }
    /**
     * @description Speaker record.
     */
    @AuraEnabled public Speaker__c speaker { get; set; }
    /**
     * @description Speakers.
     */
    @AuraEnabled public list<Speaker__c> speakerList { get; set; }
    /**
     * @description Expert record.
     */
    @AuraEnabled public Expert__c expert { get; set; }
    /**
     * @description Logistic type options.
     */
    @AuraEnabled public list<SelectOption> logisticTypeList { get; set; }
    /**
     * @description Logistic category options.
     */
    @AuraEnabled public list<SelectOption> logisticCategoryList { get; set; }
    /**
     * @description Expert record type options.
     */
    @AuraEnabled public list<SelectOption> expertRecordTypeList { get; set; }
    /**
     * @description Product record.
     */
    @AuraEnabled public Product2 product { get; set; }
    /**
     * @description Products.
     */
    @AuraEnabled public list<Product2> productList { get; set; }
    /**
     * @description Account record.
     */
    @AuraEnabled public Account account { get; set; }
    /**
     * @description Base64 file content by attachment Id.
     */
    @AuraEnabled Public Map<String, String> mediaMap { get; set; }
    /**
     * @description Name of the file.
     */
    @AuraEnabled Public String fileNameVal { get; set; }
    /**
     * @description Speaker files by attachment Id.
     */
    @AuraEnabled public Map<Speaker__c, String> speakerMap { get; set; }
    /**
     * @description Speaker files as text.
     */
    @AuraEnabled public String speakerMapStr { get; set; }
    /**
     * @description Status options.
     */
    @AuraEnabled public list<SelectOption> mStatusList { get; set; }
    /**
     * @description Price book entry.
     */
    @AuraEnabled public PriceBookEntry priceBookEntry { get; set; }
    /**
     * @description Price book entries.
     */
    @AuraEnabled public list<PriceBookEntry> pbeList { get; set; }
    /**
     * @description Price book.
     */
    @AuraEnabled public PriceBook2 priceBook { get; set; }
    /**
     * @description Loads the picklist options and records needed to open the event builder.
     * @param eventId Id of the event.
     * @return Data of the event builder.
     */
    @AuraEnabled public static EventBuilder getInstances(String eventId) {
        list<Event__c> evList = new list<Event__c>();
        if (Schema.sObjectType.Event__c.isAccessible()) {
            for (Event__c e: [SELECT Id, Event_Status__c FROM Event__c WHERE Event_Status__c = 'Active' AND End_Date__c <=: System.now() WITH USER_MODE]) {
                e.Event_Status__c = 'Completed';
                evList.add(e);
            }
        }
        if (evList.size() > 0 && Schema.sObjectType.Event__c.isCreateable() && Schema.sObjectType.Event__c.isUpdateable()) {
            upsert as user evList;
        }
        EventBuilder ec = new EventBuilder();
        if (String.isEmpty(eventId)) {
            ec.Event = new Event__c();
        } else {
            ec.Event = queryEvent(eventId);
        }
        ec.Location = new Expert_Location__c();
        ec.Agenda = new Agenda__c();
        ec.Expert = new Expert__c();
        ec.Account = new Account();
        list<SelectOption> etList = new list<SelectOption>();
        List<Schema.PicklistEntry> etValues = Schema.sObjectType.Event__c.Fields.Event_Type__c.getPickListValues();
        for (Schema.PicklistEntry a: etValues) {
            etList.add(new SelectOption(a.getValue(), a.getLabel()));
        }
        ec.eventTypeList = etList;
        list<SelectOption> toeList = new list<SelectOption>();
        toeList.add(new SelectOption('', '-- None --'));
        List<Schema.PicklistEntry> toeValues = Schema.sObjectType.Event__c.Fields.Type_Of_Event__c.getPickListValues();
        for (Schema.PicklistEntry a: toeValues) {
            toeList.add(new SelectOption(a.getValue(), a.getLabel()));
        }
        ec.typeOfEventList = toeList;
        ec.Zone = new Event_Zone__c();
        list<SelectOption> zoneTypeList = new list<SelectOption>();
        zoneTypeList.add(new SelectOption('', '----Select----'));
        List<Schema.PicklistEntry> ztValues = Schema.sObjectType.Event_Zone__c.Fields.Type__c.getPickListValues();
        for (Schema.PicklistEntry a: ztValues) {
            zoneTypeList.add(new SelectOption(a.getValue(), a.getLabel()));
        }
        ec.zoneTypeList = zoneTypeList;
        ec.Sponsorship = new Sponsorship__c();
        ec.Allocation = new Event_Allocation__c();
        list<SelectOption> sponsorshipTypeList = new list<SelectOption>();
        sponsorshipTypeList.add(new SelectOption('', '----Select----'));
        List<Schema.PicklistEntry> stValues = Schema.sObjectType.Sponsorship__c.Fields.Type__c.getPickListValues();
        for (Schema.PicklistEntry a: stValues) {
            sponsorshipTypeList.add(new SelectOption(a.getValue(), a.getLabel()));
        }
        ec.sponsorshipTypeList = sponsorshipTypeList;
        list<SelectOption> accountIndustryList = new list<SelectOption>();
        accountIndustryList.add(new SelectOption('', '----Select----'));
        List<Schema.PicklistEntry> accIndValues = Schema.sObjectType.Account.Fields.Industry.getPickListValues();
        for (Schema.PicklistEntry a: accIndValues) {
            accountIndustryList.add(new SelectOption(a.getValue(), a.getLabel()));
        }
        ec.AccountIndustryList = accountIndustryList;
        ec.Speaker = new Speaker__c();
        list<SelectOption> eventStatusList = new list<SelectOption>();
        eventStatusList.add(new SelectOption('', '----Select----'));
        List<Schema.PicklistEntry> lcValuesSt = Schema.sObjectType.Event__c.Fields.Event_Status__c.getPickListValues();
        for (Schema.PicklistEntry a: lcValuesSt) {
            eventStatusList.add(new SelectOption(a.getValue(), a.getLabel()));
        }
        ec.eventStatusList = eventStatusList;
        list<RecordType> expertRTL = [SELECT Id, Name, DeveloperName FROM RecordType WHERE sObjectType = 'Expert__c' AND(DeveloperName = 'Expert_Event' OR DeveloperName = 'Expert_Service') WITH USER_MODE];
        list<SelectOption> ertList = new list<SelectOption>();
        for (RecordType r: expertRTL) {
            ertList.add(new SelectOption(r.Id, r.Name));
        }
        ec.expertRecordTypeList = ertList;
        ec.Product = new Product2();
        list<SelectOption> mStatusList = new list<SelectOption>();
        mStatusList.add(new SelectOption('', '----Select----'));
        ec.MStatusList = mStatusList;
        return ec;
    }
    /**
     * @description Saves an event.
     * @param event JSON of the event.
     * @return Saved event.
     */
    @AuraEnabled public static Event__c getCreateEvent(String event) {
        Event__c eventRecord = (Event__c) JSON.deserialize(event, Event__c.class);
        if (String.isEmpty(eventRecord.Id)) {
            eventRecord.Id = null;
        }
        if (Schema.sObjectType.Event__c.isCreateable() && Schema.sObjectType.Event__c.isUpdateable()) {
            upsert as user eventRecord;
        }
        Event__c evt = new Event__c();
        if (Schema.sObjectType.Event__c.isAccessible()) {
            evt = [SELECT Id, Name, Minimum_Registrations__c, Ticket_Sales_Start_Date__c, Ticket_Sales_End_Date__c, Ticket_Sales_Start_Date_Time__c, Ticket_Sales_End_Date_Time__c, Registration_Instructions__c, Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c, RecordType.DeveloperName, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Code__c, Entry_Fee__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Invite_Message__c, Active__c, RecordType.Name, Allow_Guest_Registrations__c, Maximum_Registrations__c, Available_Registrations__c, Check_In_Start_Time__c, Check_In_End_Time__c, Image__c, Published__c, Create_Calendar_Events__c FROM Event__c WHERE Id =: eventRecord.Id WITH USER_MODE];
        }
        return evt;
    }
    /**
     * @description Saves or deletes an event zone.
     * @param zone JSON of the record.
     * @param action Pass 'delete' to delete the record; any other value saves it.
     * @param id Id of the record to delete.
     * @return Saved record, or null after a delete.
     */
    @AuraEnabled public static Event_Zone__c getCreateZone(String zone, String action, String id) {
        if (action != 'delete') {
            Event_Zone__c zoneRecord = (Event_Zone__c) JSON.deserialize(zone, Event_Zone__c.class);
            if (Schema.sObjectType.Event_Zone__c.isUpdateable() && Schema.sObjectType.Event_Zone__c.isCreateable()) {
                upsert as user zoneRecord;
            }
            return [SELECT Id, Name, Minimum_Registrations__c, Status__c, Type__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Show_Day_Slots__c, Description__c, Maximum_Registrations__c, RecordType.DeveloperName, RecordTypeId, Event__c, Event__r.Name, RecordType.Name FROM Event_Zone__c WHERE id =: zoneRecord.Id WITH USER_MODE];
        } else {
            if (Schema.sObjectType.Event_Zone__c.isDeletable()) {
                delete as user new Event_Zone__c(id = id);
            }
            return null;
        }
    }
    /**
     * @description Saves or deletes an agenda item.
     * @param agendas JSON of the current agenda items.
     * @param action Pass 'delete' to delete the record; any other value saves it.
     * @param id Id of the record to delete.
     * @param agenda JSON of the agenda item.
     * @param sTime Start time.
     * @param eTime End time.
     * @param eId Id of the event.
     * @return Agenda items of the event.
     */
    @AuraEnabled public static list<Agenda__c> getCreateAgendaRec(String agendas, String action, String id, String agenda, String sTime, String eTime, String eId) {
        list<Agenda__c> agendaRecords = new list<Agenda__c>();
        String eventId = null;
        if (String.isNotEmpty(eId)) {
            eventId = eId;
        }
        if (action != 'update') {
            if (action != 'delete') {
                agendaRecords = (list<Agenda__c>) JSON.deserialize(agendas, list<Agenda__c>.class);
                if (Schema.sObjectType.Agenda__c.isUpdateable() && Schema.sObjectType.Agenda__c.isCreateable()) {
                    upsert as user agendaRecords;
                }
            } else {
                if (Schema.sObjectType.Agenda__c.isDeletable()) {
                    delete as user new Agenda__c(id = id);
                }
            }
        } else if (action == 'update' && String.isNotEmpty(agenda)) {
            Agenda__c agendaRec = (Agenda__c) JSON.deserialize(agenda, Agenda__c.class);
            Time startTime = Time.newInstance(Integer.valueOf(sTime.split(':')[0]), Integer.valueOf(sTime.split(':')[1]), 0, 0);
            Time endTime = Time.newInstance(Integer.valueOf(eTime.split(':')[0]), Integer.valueOf(eTime.split(':')[1]), 0, 0);
            agendaRec.Start_Time__c = startTime;
            agendaRec.End_Time__c = endTime;
            if (Schema.sObjectType.Agenda__c.isCreateable() && Schema.sObjectType.Agenda__c.isUpdateable()) {
                upsert as user agendaRec;
            }
            if (agendaRec.Name != null) {
                eventId = agendaRec.Event__c;
            }
        }
        list<Agenda__c> agList = new list<Agenda__c>();
        for (Agenda__c a: [SELECT id, Name, Description__c, Agenda_Description__c, Event__c, Event__r.Name, Event_Zone__c, Event_Zone__r.Name, Speaker__c, Speaker__r.Name, Expert__c, Expert__r.Name, Start_Time__c, End_Time__c, Picture__c, Event_Date__c FROM Agenda__c WHERE Event__c =: eventId WITH USER_MODE]) {
            a.Agenda_Description__c = '';
            agList.add(a);
        }
        return agList;
    }
    /**
     * @description Saves or deletes a sponsorship and its logo.
     * @param sponsorship JSON of the record.
     * @param action Pass 'delete' to delete the record; any other value saves it.
     * @param id Id of the record to delete.
     * @param parentId Id of the record the file belongs to.
     * @param fileName Name of the uploaded file.
     * @param mediaBody Base64 content of the uploaded file.
     * @param contentType MIME type of the uploaded file.
     * @return Saved record, or null after a delete.
     */
    @AuraEnabled public static Sponsorship__c getCreateSponsorship(String sponsorship, String action, String id, String parentId, String fileName, String mediaBody, String contentType) {
        if (action != 'delete') {
            Sponsorship__c sponsorshipRecord = (Sponsorship__c) JSON.deserialize(sponsorship, Sponsorship__c.class);
            if (Schema.sObjectType.Sponsorship__c.isUpdateable() && Schema.sObjectType.Sponsorship__c.isCreateable()) {
                upsert as user sponsorshipRecord;
            }
            Sponsorship__c sponsor = [SELECT id, Name, Description__c, Active__c, Event__c, Event__r.Name, Event_Zone__c, Event_Zone__r.Name, Sponsor_Account__c, Sponsor_Account__r.Name, Sponsorship_Program__c, Sponsorship_Program__r.Name, Sponsorship_Plan__c, Sponsorship_Plan__r.Name, Status__c, Type__c FROM Sponsorship__c WHERE id =: sponsorshipRecord.Id WITH USER_MODE];
            list<Attachment> attchList = new list<Attachment>();
            try {
                attchList = [SELECT Id, Name, Body, parentId FROM Attachment WHERE parentId =: sponsor.Id WITH USER_MODE LIMIT 1];
            } catch (Exception ex) {
                attchList.clear(); // The logo is optional, so the sponsorship is still returned.
            }
            if (attchList.size() > 0) { sponsor.Type__c = String.valueOf(EncodingUtil.base64Encode(attchList[0].Body)); sponsor.Status__c = '';
            }
            return sponsor;
        } else {
            if (Schema.sObjectType.Sponsorship__c.isUpdateable()) {
                delete as user new Sponsorship__c(id = id);
            }
            return null;
        }
    }
    /**
     * @description Saves or deletes a location and its allocation to the event.
     * @param location JSON of the record.
     * @param action Pass 'delete' to delete the record; any other value saves it.
     * @param id Id of the record to delete.
     * @param eventId Id of the event.
     * @param zoneId Id of the event zone.
     * @param recordType Developer name of the record type.
     * @return Saved record, or null after a delete.
     */
    @AuraEnabled public static Expert_Location__c getCreateLocation(String location, String action, String id, String eventId, String zoneId, String recordType) {
        Expert_Location__c locRec = (Expert_Location__c) JSON.deserialize(location, Expert_Location__c.class);
        RecordType allocRT = [SELECT Id, Name, DeveloperName FROM RecordType WHERE sObjectType = 'Event_Allocation__c' AND recordType.Name =: recordType WITH USER_MODE];
        if (Schema.sObjectType.Expert_Location__c.isUpdateable() && Schema.sObjectType.Expert_Location__c.isCreateable()) {
            upsert as user locRec;
        }
        Expert_Location__c locRecord = [SELECT Id, Name, Description__c, Address__c, RecordTypeId, City__c, Province_State__c, Country__c, Zip_Code__c, Account__c, Active__c, Account__r.Name, Show_Experts__c, Start_Time__c, End_Time__c, Show_Sessions__c, Show_Not_Available_Slots__c, Multi_Slots_Booking__c FROM Expert_Location__c WHERE id =: locRec.Id WITH USER_MODE];
        update as user locRecord;
        Event_Allocation__c a = new Event_Allocation__c();
        if (action == 'new' && String.isNotEmpty(eventId) && String.isNotEmpty(locRecord.Id)) {
            a.Event__c = eventId;
            if (String.isNotEmpty(zoneId)) {
                a.Event_Zone__c = zoneId;
            }
            a.RecordTypeId = allocRT.Id;
            a.Location__c = locRecord.Id;
            upsert as user a;
        } else if (action == 'update' && String.isNotEmpty(eventId) && String.isNotEmpty(locRecord.Id)) {
            List<Event_Allocation__c> existing = [SELECT Id, Name FROM Event_Allocation__c WHERE Event__c =: eventId AND Location__c =: locRecord.Id WITH USER_MODE LIMIT 2];
            // The allocation is only moved when it is unambiguous; a failed move must not undo the location change.
            if (existing.size() == 1) {
                existing[0].Event_Zone__c = zoneId;
                Database.update(existing, false, AccessLevel.USER_MODE);
            }
        }
        if (action != 'delete') {
            return [SELECT Id, Name, Address__c, Description__c, RecordTypeId, City__c, Province_State__c, Country__c, Zip_Code__c, Account__c, Active__c, Account__r.Name, Show_Experts__c, Start_Time__c, End_Time__c, Show_Sessions__c, Multi_Slots_Booking__c, Show_Not_Available_Slots__c FROM Expert_Location__c WHERE id =: locRecord.Id WITH USER_MODE];
        } else {
            list<Event_Allocation__c> allocList = new list<Event_Allocation__c>();
            if (locRecord.Id != null) {
                allocList = [SELECT Id, Name FROM Event_Allocation__c WHERE Location__c =: locRecord.Id WITH USER_MODE];
                if (Schema.sObjectType.Event_Allocation__c.isUpdateable()) {
                    delete as user allocList;
                }
            }
            if (Schema.sObjectType.Expert_Location__c.isUpdateable()) {
                delete as user new Expert_Location__c(id = id);
            }
            if (a.Id != null && Schema.sObjectType.Event_Allocation__c.isUpdateable()) {  delete as user a;
            }
            return null;
        }
    }
    /**
     * @description Returns the zone a location is allocated to.
     * @param eventId Id of the event.
     * @param locationId Id of the location.
     * @return Id of the zone, or null.
     */
    @AuraEnabled public static String getSelectedZone(String eventId, String locationId) {
        list<Event_Allocation__c> allocList = [SELECT Id, Name, Event_Zone__c FROM Event_Allocation__c WHERE Location__c =: locationId AND Event__c =: eventId WITH USER_MODE ORDER BY LASTMODIFIEDDATE LIMIT 1];
        if (allocList.size() > 0) {
            return allocList[0].Event_Zone__c;
        } else {
            return null;
        }
    }
    /**
     * @description Creates a location from the lookup dialog.
     * @param location JSON of the location.
     * @param recordType Developer name of the record type.
     * @return Saved location.
     */
    @AuraEnabled public static Expert_Location__c createLocationFromLookup(String location, String recordType) {
        try {
            Expert_Location__c locRec = (Expert_Location__c) JSON.deserialize(location, Expert_Location__c.class);
            RecordType locationRT = [SELECT Id, Name, DeveloperName FROM RecordType WHERE sObjectType = 'Expert_Location__c' AND recordType.DeveloperName =: recordType WITH USER_MODE];
            if (Schema.sObjectType.Expert_Location__c.isUpdateable() && Schema.sObjectType.Expert_Location__c.isCreateable()) {
                upsert as user locRec;
            }
            Expert_Location__c locRecord = [SELECT Id, Name, Address__c, RecordTypeId, City__c, Province_State__c, Country__c, Zip_Code__c, Account__c, Active__c, Account__r.Name, Show_Experts__c, Start_Time__c, End_Time__c, Show_Sessions__c, Multi_Slots_Booking__c, Show_Not_Available_Slots__c, Description__c FROM Expert_Location__c WHERE Id =: locRec.Id WITH USER_MODE];
            if (Schema.sObjectType.Expert_Location__c.fields.RecordTypeId.isCreateable() && Schema.sObjectType.Expert_Location__c.fields.RecordTypeId.isUpdateable()) {
                locRecord.RecordTypeId = locationRT.Id;
            }
            if (Schema.sObjectType.Expert_Location__c.isCreateable() && Schema.sObjectType.Expert_Location__c.isUpdateable()) {
                update as user locRecord;
            }
            return locRecord;
        } catch (Exception e) {
            return null;
        }
    }
    /**
     * @description Saves or deletes an event allocation.
     * @param allocation JSON of the record.
     * @param action Pass 'delete' to delete the record; any other value saves it.
     * @param id Id of the record to delete.
     * @return Saved record, or null after a delete.
     */
    @AuraEnabled public static Event_Allocation__c getCreateAllocation(String allocation, String action, String id) {
        if (action != 'delete') {
            Event_Allocation__c allocationRecord = (Event_Allocation__c) JSON.deserialize(allocation, Event_Allocation__c.class);
            if (Schema.sObjectType.Event_Allocation__c.isUpdateable() && Schema.sObjectType.Event_Allocation__c.isCreateable()) {
                upsert as user allocationRecord;
            }
            return [SELECT id, Name, Active__c, Event__c, Event_Type__c, Event__r.Event_Type__c, Event_Zone__c, Expert__c, Location__c, Start_Date__c, Event_Zone__r.Name, Event_Zone__r.Start_Date__c, Event__r.Name, Event__r.Description__c, Location__r.Name, Event_Zone__r.End_Date__c, Location__r.Address__c, Location__r.City__c, Location__r.Province_State__c, Location__r.Country__c, Location__r.Zip_Code__c, RecordType.DeveloperName, Expert__r.Name, RecordType.Name FROM Event_Allocation__c WHERE id =: allocationRecord.Id WITH USER_MODE];
        } else {
            if (Schema.sObjectType.Event_Allocation__c.isDeletable()) {
                delete as user new Event_Allocation__c(id = id);
            }
            return null;
        }
    }

    /**
     * @description Returns the attachment of an expert.
     * @param expertId Id of the expert.
     * @return Wrapper with the file, or null when there is none.
     */
    @AuraEnabled Public Static EventBuilder attachmentmentDetails(String expertId) {
        if (String.isNotEmpty(expertId)) {
            try {
                Attachment attch = new Attachment();
                EventBuilder ec = new EventBuilder();
                attch = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId =: expertId WITH USER_MODE LIMIT 1];
                Map<String, String> mediaMap = new Map<String, String>();
                mediaMap.put(attch.Id, String.valueOf(EncodingUtil.base64Encode(attch.Body)));
                ec.MediaMap = mediaMap;
                ec.fileNameVal = attch.Name;
                return ec;
            } catch (Exception ex) {
                return null; // The expert has no readable attachment.
            }
        }
        return null;
    }
    /**
     * @description Saves or deletes a speaker and the picture.
     * @param speaker JSON of the record.
     * @param action Pass 'delete' to delete the record; any other value saves it.
     * @param id Id of the record to delete.
     * @param recordType Developer name of the record type.
     * @param parentId Id of the record the file belongs to.
     * @param fileName Name of the uploaded file.
     * @param mediaBody Base64 content of the uploaded file.
     * @param contentType MIME type of the uploaded file.
     * @return Saved record, or null after a delete.
     */
    @AuraEnabled public static Speaker__c getCreateSpeakers(String speaker, String action, String id, String recordType, String parentId, String fileName, String mediaBody, String contentType) {
        if (action != 'delete') {
            Speaker__c speakerRec = (Speaker__c) JSON.deserialize(speaker, Speaker__c.class);
            if (Schema.sObjectType.Speaker__c.isUpdateable() && Schema.sObjectType.Speaker__c.isCreateable()) {
                upsert as user speakerRec;
            }
            RecordType speakerRT = [SELECT Id, Name, DeveloperName FROM RecordType WHERE sObjectType = 'Speaker__c' AND recordType.Name =: recordType WITH USER_MODE];
            Speaker__c speakerRecord = [SELECT id, Account__c, Contact__c, Name, RecordTypeId, Active__c, Description__c, Email__c, Image_Url__c, Phone__c FROM Speaker__c WHERE id =: speakerRec.Id WITH USER_MODE];
            speakerRecord.RecordTypeId = speakerRT.Id;
            if (speakerRecord.Account__c != null) {
                Account acc = [SELECT Id, Name, SCHE_Email__c, Phone FROM Account WHERE id =: speakerRecord.Account__c WITH USER_MODE];
                if (speakerRecord.Email__c != null) {
                    acc.SCHE_Email__c = speakerRecord.Email__c;
                }
                if (speakerRecord.Phone__c != null) {
                    acc.Phone = speakerRecord.Phone__c;
                }
                if (Schema.sObjectType.Account.isCreateable() && Schema.sObjectType.Account.isUpdateable()) {
                    upsert as user acc;
                }
            } else if (speakerRecord.Contact__c != null) {
                Contact con = [SELECT Id, Name, Email, Phone FROM Contact WHERE id =: speakerRecord.Contact__c WITH USER_MODE];
                if (speakerRecord.Email__c != null) {
                    con.Email = speakerRecord.Email__c;
                }
                if (speakerRecord.Phone__c != null) {
                    con.Phone = speakerRecord.Phone__c;
                }
                if (Schema.sObjectType.Contact.isCreateable() && Schema.sObjectType.Contact.isUpdateable()) {
                    upsert as user con;
                }
            }
            update as user speakerRecord;
            Speaker__c expertNew = new Speaker__c();
            expertNew = [SELECT id, Name, Account__c, Contact__c, Active__c, Description__c, Email__c, Image_Url__c, Image_Previews__c, Phone__c, RecordTypeId FROM Speaker__c WHERE id =: speakerRecord.Id WITH USER_MODE];
            list<Attachment> attchList = new list<Attachment>();
            try {
                attchList = [SELECT Id, Name, Body, parentId FROM Attachment WHERE parentId =: expertNew.Id WITH USER_MODE LIMIT 1];
            } catch (Exception ex) {
                attchList.clear(); // The photo is optional, so the speaker is still returned.
            }
            if (attchList.size() > 0) {
                expertNew.Image_Previews__c = String.valueOf(EncodingUtil.base64Encode(attchList[0].Body));
                expertNew.Image_Url__c = '';
            }
            return expertNew;
        } else {
            if (Schema.sObjectType.Speaker__c.isDeletable()) {
                delete as user new Speaker__c(id = id);
            }
            return null;
        }
    }
    /**
     * @description Prepares a speaker from an account or a contact.
     * @param accountId Id of the account.
     * @param contactId Id of the contact.
     * @return Speaker that is not saved.
     */
    @AuraEnabled public static Speaker__c getSpeaker(String accountId, String contactId) {
        Speaker__c sp = new Speaker__c();
        Account a = new Account();
        Contact c = new Contact();
        if (String.isNotEmpty(accountId) && String.isNotEmpty(contactId) || String.isNotEmpty(contactId) == false) {
            a = [SELECT id, Name, Is_Member__c, Member_Id__c, Description, SCHE_Email__c, Phone, Sponsorship_Logo__c FROM Account WHERE Id =: accountId WITH USER_MODE];
        } else if (String.isNotEmpty(contactId)) {
            c = [SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone, Description FROM Contact WHERE Id =: contactId WITH USER_MODE];
        }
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
    /**
     * @description Returns an empty location for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Expert_Location__c getNewL() {
        return new Expert_Location__c();
    }
    /**
     * @description Returns an empty event for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Event__c getNewE() {
        return new Event__c();
    }
    /**
     * @description Returns an empty event zone for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Event_Zone__c getNewEZ() {
        Event_Zone__c ez = new Event_Zone__c();
        ez.Event__c = null;
        return ez;
    }
    /**
     * @description Returns an empty event allocation for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Event_Allocation__c getNewEA() {
        return new Event_Allocation__c();
    }
    /**
     * @description Returns an empty sponsorship for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Sponsorship__c getNewS() {
        return new Sponsorship__c();
    }
    /**
     * @description Returns an empty agenda item for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Agenda__c getNewA() {
        return new Agenda__c();
    }
    /**
     * @description Returns an empty price book entry for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static PriceBookEntry getNewPBE() {
        return new PriceBookEntry();
    }
    /**
     * @description Returns an empty price book for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static PriceBook2 getNewPB() {
        return new PriceBook2();
    }
    /**
     * @description Returns an empty expert for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Expert__c getNewExp() {
        return new Expert__c();
    }
    /**
     * @description Returns an empty speaker for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Speaker__c getNewSpeaker() {
        return new Speaker__c();
    }
    /**
     * @description Returns an empty expert for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Expert__c getNewExpert() {
        return new Expert__c();
    }
    /**
     * @description Returns an empty product for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Product2 getNewProduct() {
        return new Product2();
    }
    /**
     * @description Returns an empty account for a new form.
     * @return New record that is not saved.
     */
    @AuraEnabled public static Account getNewAcc() {
        return new Account();
    }
    /**
     * @description Saves an account.
     * @param acc JSON of the account.
     * @return Saved account.
     */
    @AuraEnabled public static Account getCreateAccount(String acc) {
        List<Account> accRecord = (List<Account>) JSON.deserialize(acc, List<Account>.class);
        if (Schema.sObjectType.Account.fields.Type.isAccessible() && Schema.sObjectType.Account.fields.Type.isCreateable() && Schema.sObjectType.Account.fields.Type.isUpdateable()) {
            accRecord[0].Type = 'Organisation';
        }
        if (Schema.sObjectType.Account.isUpdateable() && Schema.sObjectType.Account.isCreateable()) {
            upsert as user accRecord;
        }
        return [SELECT id, Name, Is_Member__c, Member_Id__c, SCHE_Email__c, Phone, Sponsorship_Logo__c FROM Account WHERE Id =: accRecord[0].Id WITH USER_MODE ];
    }
    /**
     * @description Saves a price book.
     * @param pb JSON of the price book.
     * @return Saved price book.
     */
    @AuraEnabled public static PriceBook2 getCreatePB(String pb) {
        List<PriceBook2> pbRecord = (List<PriceBook2>) JSON.deserialize(pb, List<PriceBook2>.class);
        if (Schema.sObjectType.PriceBook2.isUpdateable() && Schema.sObjectType.PriceBook2.isCreateable()) {
            upsert as user pbRecord;
        }
        return [SELECT id, Name, IsActive, Description FROM PriceBook2 WHERE Id =: pbRecord[0].Id WITH USER_MODE];
    }
    /**
     * @description One picklist option.
     */
    public class SelectOption {
        /**
         * @description Option label.
         */
        @AuraEnabled public String label { get; set; }
        /**
         * @description Option value.
         */
        @AuraEnabled public String value { get; set; }
        /**
         * @description True when the option cannot be selected.
         */
        @AuraEnabled public Boolean disabled;
        /**
         * @description True when the label is escaped.
         */
        @AuraEnabled public Boolean escapeItem;
        /**
         * @description Creates an option.
         * @param value Option value.
         * @param label Option label.
         */
        public SelectOption(String value, String label) {
            this.value = value;
            this.label = label;
            this.disabled = false;
            this.escapeItem = false;
        }
        /**
         * @description Creates an option.
         * @param value Option value.
         * @param label Option label.
         * @param isDisabled True when the option cannot be selected.
         */
        public SelectOption(String value, String label, Boolean isDisabled) {
            this.value = value;
            this.label = label;
            this.disabled = isDisabled;
            this.escapeItem = false;
        }
    }
    /**
     * @description Returns the contact of the current user.
     * @return Contact record.
     */
    @AuraEnabled public static Contact getContact() {
        try {
            return [select Id, Name, AccountId, Account.Name from Contact WITH USER_MODE Limit 1]; } catch (Exception ex) { return null;
        }
    }
    /**
     * @description Event zones.
     */
    @AuraEnabled public list<Event_Zone__c> zoneList { get; set; }
    /**
     * @description Agenda items.
     */
    @AuraEnabled public list<Agenda__c> agendaList { get; set; }
    /**
     * @description Locations.
     */
    @AuraEnabled public list<Expert_Location__c> locationList { get; set; }
    /**
     * @description Sponsorships.
     */
    @AuraEnabled public list<Sponsorship__c> sponsorshipList { get; set; }
    /**
     * @description Experts.
     */
    @AuraEnabled public list<Expert__c> expertList { get; set; }

    /**
     * @description Loads the records related to an event.
     * @param eventId Id of the event.
     * @param recordType Developer name of the record type.
     * @return Wrapper with the related records.
     */
    @AuraEnabled public static EventBuilder getRecords(String eventId, String recordType) {
        EventBuilder ec = new EventBuilder();
        if (String.isNotEmpty(eventId)) {
            ec.Event = queryEvent(eventId);
            if (String.isNotEmpty(ec.Event.Event_Type__c)) {
                recordType = ec.Event.Event_Type__c;
            }
            ec.zoneList = [SELECT Id, Name, Minimum_Registrations__c, Status__c, Type__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Show_Day_Slots__c, Description__c, Maximum_Registrations__c, recordType.DeveloperName, RecordTypeId, Event__c, Event__r.Name, recordType.Name, Available_Registrations__c FROM Event_Zone__c WHERE Event__c =: eventId WITH USER_MODE order by Name ASC];
            if (String.isNotEmpty(eventId)) {
                ec.AgendaList = [SELECT id, Name, Description__c, Agenda_Description__c, Event__c, Event__r.Name, Event_Zone__c, Event_Zone__r.Name, Speaker__c, Speaker__r.Name, Expert__c, Expert__r.Name, Start_Time__c, End_Time__c, Picture__c, Event_Date__c FROM Agenda__c WHERE Event__c =: eventId WITH USER_MODE order by Name ASC];
            }
            if (ec.AgendaList.size() > 0) {
                for (Integer a = 0; a < ec.AgendaList.size(); a++) {
                    ec.AgendaList[a].Agenda_Description__c = '';
                }
            }
            list<Event_Allocation__c> allocList = [SELECT Id, Name, Location__c FROM Event_Allocation__c WHERE Event__c =: eventId AND recordType.Name =: recordType WITH USER_MODE order by Location__r.Name ASC];
            set<String> locIds = new set<String>();
            for (Event_Allocation__c a: allocList) {
                locIds.add(a.Location__c);
            }
            ec.locationList = [SELECT Id, Name, Description__c, Address__c, RecordTypeId, City__c, Province_State__c, Country__c, Zip_Code__c, Account__c, Active__c, Account__r.Name, Show_Experts__c, Start_Time__c, End_Time__c, Show_Sessions__c, Multi_Slots_Booking__c, Show_Not_Available_Slots__c FROM Expert_Location__c WHERE Id IN: locIds WITH USER_MODE Order By Name ASC];
            list<Sponsorship__c> sponsorshipList = new list<Sponsorship__c>();
            sponsorshipList = [SELECT id, Name, Active__c, Event__c, Event__r.Name, Event_Zone__c, Event_Zone__r.Name, Sponsor_Account__c, Sponsor_Account__r.Name, Description__c, Sponsorship_Program__c, Sponsorship_Program__r.Name, Sponsorship_Plan__c, Sponsorship_Plan__r.Name, Status__c, Type__c FROM Sponsorship__c WHERE Event__c =: eventId WITH USER_MODE order by Name ASC];
            list<String> sponIds = new list<String>();
            for (Sponsorship__c s: sponsorshipList) {
                sponIds.add(s.Id);
            }
            list<Attachment> attchListSpon = new list<Attachment>();
            attchListSpon = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId IN: sponIds WITH USER_MODE];
            for (Integer i = 0; i < SponsorshipList.size(); i++) {
                for (Attachment at: attchListSpon) {
                    if (at.ParentId == sponsorshipList[i].Id) {
                        sponsorshipList[i].Type__c = String.valueOf(EncodingUtil.base64Encode(at.Body));
                        sponsorshipList[i].Status__c = '';
                    }
                }
            }
            ec.SponsorshipList = sponsorshipList;
            list<Speaker__c> speakerList = new list<Speaker__c>();
            speakerList = [SELECT id, Name, Account__c, Contact__c, Active__c, Description__c, Email__c, Image_Url__c, Image_Preview__c, Image_Previews__c, Phone__c, Account__r.Phone, Account__r.SCHE_Email__c, Contact__r.Email, Contact__r.Phone FROM Speaker__c WHERE Event__c =: eventId AND recordType.Name =: recordType AND(Account__c != null OR Contact__c != null) WITH USER_MODE order by Name ASC];
            list<String> speakerIds = new list<String>();
            for (Speaker__c sp: speakerList) {
                speakerIds.add(sp.Id);
            }
            list<Attachment> attchListSp = new list<Attachment>();
            attchListSp = [SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId IN: speakerIds WITH USER_MODE];
            for (Integer i = 0; i < SpeakerList.size(); i++) {
                if (speakerList[i].Account__c != null) {
                    if (speakerList[i].Account__r.SCHE_Email__c != null) {
                        speakerList[i].Email__c = speakerList[i].Account__r.SCHE_Email__c;
                    }
                    if (speakerList[i].Account__r.Phone != null) {
                        speakerList[i].Phone__c = speakerList[i].Account__r.Phone;
                    }
                } else if (speakerList[i].Contact__c != null) {
                    if (speakerList[i].Contact__r.Email != null) {
                        speakerList[i].Email__c = speakerList[i].Contact__r.Email;
                    }
                    if (speakerList[i].Contact__r.Phone != null) {
                        speakerList[i].Phone__c = speakerList[i].Contact__r.Phone;
                    }
                }
                for (Attachment at: attchListSp) {
                    if (at.ParentId == speakerList[i].Id) {
                        speakerList[i].Image_Previews__c = String.valueOf(EncodingUtil.base64Encode(at.Body));
                        speakerList[i].Image_Url__c = '';
                    }
                }
            }
            ec.SpeakerList = speakerList;
        }
        return ec;
    }
    /**
     * @description Copies the related records of one event to another.
     * @param eventIdOld Id of the source event.
     * @param eventIdNew Id of the target event.
     * @return Wrapper with the copied records.
     */
    @AuraEnabled public static EventBuilder getCloneRelatedRecords(String eventIdOld, String eventIdNew) {
        EventBuilder ec = new EventBuilder();
        if (String.isEmpty(eventIdOld) || String.isEmpty(eventIdNew)) {
            return null;
        }
        List<Event_Zone__c> zoneList = new List<Event_Zone__c>();
        List<Id> oldZoneIds = new List<Id>();
        Map<Id, Id> oldToNewZoneMap = new Map<Id, Id>();
        if (Schema.sObjectType.Event_Zone__c.isAccessible()) {
            for (Event_Zone__c z : [SELECT Id, Name, Minimum_Registrations__c,Event_Zone_Location__c, Status__c, Type__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Show_Day_Slots__c, Description__c, Maximum_Registrations__c, RecordTypeId FROM Event_Zone__c WHERE Event__c = :eventIdOld WITH USER_MODE ORDER BY Name ASC]) {
                Event_Zone__c zone = new Event_Zone__c();
                zone.Event__c = eventIdNew;
                if (Schema.sObjectType.Event_Zone__c.fields.Name.isCreateable()) {
                    zone.Name = z.Name;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Type__c.isCreateable()) {
                    zone.Type__c = z.Type__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Status__c.isCreateable()) {
                    zone.Status__c = z.Status__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Event_Zone_Location__c.isCreateable()) {
                    zone.Event_Zone_Location__c = z.Event_Zone_Location__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Start_Date__c.isCreateable()) {
                    zone.Start_Date__c = z.Start_Date__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.End_Date__c.isCreateable()) {
                    zone.End_Date__c = z.End_Date__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Registration_Start_Date__c.isCreateable()) {
                    zone.Registration_Start_Date__c = z.Registration_Start_Date__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Registration_End_Date__c.isCreateable()) {
                    zone.Registration_End_Date__c = z.Registration_End_Date__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Maximum_Registrations__c.isCreateable()) {
                    zone.Maximum_Registrations__c = z.Maximum_Registrations__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Minimum_Registrations__c.isCreateable()) {
                    zone.Minimum_Registrations__c = z.Minimum_Registrations__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Show_Day_Slots__c.isCreateable()) {
                    zone.Show_Day_Slots__c = z.Show_Day_Slots__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.Description__c.isCreateable()) {
                    zone.Description__c = z.Description__c;
                }
                if (Schema.sObjectType.Event_Zone__c.fields.RecordTypeId.isCreateable()) {
                    zone.RecordTypeId = z.RecordTypeId;
                }
                zoneList.add(zone);
                oldZoneIds.add(z.Id);
            }
        }
        if (zoneList.size() > 0 && Schema.sObjectType.Event_Zone__c.isCreateable()) {
            insert as user zoneList;
            for (Integer i = 0; i < zoneList.size(); i++) {
                oldToNewZoneMap.put(oldZoneIds[i], zoneList[i].Id);
            }
        }
        List<Speaker__c> speakerList = new List<Speaker__c>();
        List<Id> oldSpeakerIds = new List<Id>();
        Map<Id, Id> oldToNewSpeakerMap = new Map<Id, Id>();
        if (Schema.sObjectType.Speaker__c.isAccessible()) {
            for (Speaker__c s : [SELECT Id, Name, RecordTypeId, Active__c, Description__c, Email__c, Image_Url__c, Phone__c, Event_Zone__c FROM Speaker__c WHERE Event__c = :eventIdOld WITH USER_MODE ORDER BY Name ASC]) {//AND (Account__c != null OR Contact__c != null)
                Speaker__c spk = new Speaker__c();
                spk.Event__c = eventIdNew;
                if (Schema.sObjectType.Speaker__c.fields.Name.isCreateable()) {
                    spk.Name = s.Name;
                }
                //if (Schema.sObjectType.Speaker__c.fields.RecordTypeId.isCreateable()) spk.RecordTypeId = s.RecordTypeId;
                if (Schema.sObjectType.Speaker__c.fields.Active__c.isCreateable()) {
                    spk.Active__c = s.Active__c;
                }
                if (Schema.sObjectType.Speaker__c.fields.Description__c.isCreateable()) {
                    spk.Description__c = s.Description__c;
                }
                if (Schema.sObjectType.Speaker__c.fields.Email__c.isCreateable()) {
                    spk.Email__c = s.Email__c;
                }
                if (Schema.sObjectType.Speaker__c.fields.Image_Url__c.isCreateable()) {
                    spk.Image_Url__c = s.Image_Url__c;
                }
                if (Schema.sObjectType.Speaker__c.fields.Phone__c.isCreateable()) {
                    spk.Phone__c = s.Phone__c;
                }
                if (Schema.sObjectType.Speaker__c.fields.Event_Zone__c.isCreateable()) {
                    if (s.Event_Zone__c != null && oldToNewZoneMap.containsKey(s.Event_Zone__c)) {
                        spk.Event_Zone__c = oldToNewZoneMap.get(s.Event_Zone__c);
                    } else {
                        spk.Event_Zone__c = null;
                    }
                }
                speakerList.add(spk);
                oldSpeakerIds.add(s.Id);
            }
        }
        if (speakerList.size() > 0 && Schema.sObjectType.Speaker__c.isCreateable()) {
            insert as user speakerList;
            for (Integer i = 0; i < SpeakerList.size(); i++) {
                oldToNewSpeakerMap.put(oldSpeakerIds[i], speakerList[i].Id);
            }
        }
        List<Agenda__c> agendaList = new List<Agenda__c>();
        if (Schema.sObjectType.Agenda__c.isAccessible()) {
            for (Agenda__c a : [SELECT Id, Name, Description__c, Agenda_Description__c, Event_Zone__c, Speaker__c, Expert__c, Start_Time__c, End_Time__c, Picture__c, Event_Date__c FROM Agenda__c WHERE Event__c = :eventIdOld WITH USER_MODE ORDER BY Name ASC]) {
                Agenda__c agn = new Agenda__c();
                agn.Event__c = eventIdNew;
                if (Schema.sObjectType.Agenda__c.fields.Name.isCreateable()) {
                    agn.Name = a.Name;
                }
                if (Schema.sObjectType.Agenda__c.fields.Description__c.isCreateable()) {
                    agn.Description__c = a.Description__c;
                }
                if (Schema.sObjectType.Agenda__c.fields.Agenda_Description__c.isCreateable()) {
                    agn.Agenda_Description__c = a.Agenda_Description__c;
                }
                if (Schema.sObjectType.Agenda__c.fields.Start_Time__c.isCreateable()) {
                    agn.Start_Time__c = a.Start_Time__c;
                }
                if (Schema.sObjectType.Agenda__c.fields.End_Time__c.isCreateable()) {
                    agn.End_Time__c = a.End_Time__c;
                }
                if (Schema.sObjectType.Agenda__c.fields.Picture__c.isCreateable()) {
                    agn.Picture__c = a.Picture__c;
                }
                if (Schema.sObjectType.Agenda__c.fields.Event_Date__c.isCreateable()) {
                    agn.Event_Date__c = a.Event_Date__c;
                }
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
                if (Schema.sObjectType.Agenda__c.fields.Expert__c.isCreateable()) {
                    agn.Expert__c = a.Expert__c;
                }
                agendaList.add(agn);
            }
        }
        if (agendaList.size() > 0 && Schema.sObjectType.Agenda__c.isCreateable()) {
            insert as user agendaList;
        }

        List<Event_FAQ__c> faqList = new List<Event_FAQ__c>();
        if (Schema.sObjectType.Event_FAQ__c.isAccessible()) {
            for (Event_FAQ__c f : [SELECT Id, Name, Question__c, Answer__c, Category__c, Sort_Order__c, Is_Active__c FROM Event_FAQ__c WHERE Event__c = :eventIdOld WITH USER_MODE ORDER BY Sort_Order__c ASC NULLS LAST]) {
                Event_FAQ__c faq = new Event_FAQ__c();
                faq.Event__c = eventIdNew;
                if (Schema.sObjectType.Event_FAQ__c.fields.Name.isCreateable()) {
                    faq.Name = f.Name;
                }
                if (Schema.sObjectType.Event_FAQ__c.fields.Question__c.isCreateable()) {
                    faq.Question__c = f.Question__c;
                }
                if (Schema.sObjectType.Event_FAQ__c.fields.Answer__c.isCreateable()) {
                    faq.Answer__c = f.Answer__c;
                }
                if (Schema.sObjectType.Event_FAQ__c.fields.Category__c.isCreateable()) {
                    faq.Category__c = f.Category__c;
                }
                if (Schema.sObjectType.Event_FAQ__c.fields.Sort_Order__c.isCreateable()) {
                    faq.Sort_Order__c = f.Sort_Order__c;
                }
                if (Schema.sObjectType.Event_FAQ__c.fields.Is_Active__c.isCreateable()) {
                    faq.Is_Active__c = f.Is_Active__c;
                }
                faqList.add(faq);
            }
        }
        if (faqList.size() > 0 && Schema.sObjectType.Event_FAQ__c.isCreateable()) {
            insert as user faqList;
        }

        Event__c eventNew = [SELECT Id, Name, Event_Type__c, Create_Calendar_Events__c FROM Event__c WHERE Id = :eventIdNew WITH USER_MODE];
        EventBuilder recList = getRecords(eventIdNew, eventNew.Event_Type__c);
        ec.zoneList = recList.zoneList;
        ec.locationList = recList.locationList;
        ec.SpeakerList = recList.SpeakerList;
        ec.AgendaList = recList.AgendaList;
        ec.ProductList = recList.ProductList;
        return ec;
    }
    /**
     * @description Returns the organiser account of an event.
     * @param eventId Id of the event.
     * @return Account record.
     */
    @AuraEnabled public static Account getDefaultAccount(String eventId) {
        Event__c event = [SELECT Id, Organisers__c FROM Event__c WHERE Id =: eventId WITH USER_MODE];
        return [SELECT Id, Name, SCHE_Email__c, Phone FROM Account Where Id =: event.Organisers__c WITH USER_MODE];
    }
    /**
     * @description Loads one event.
     * @param eventId Id of the event.
     * @return Event record.
     */
    @AuraEnabled public static Event__c getEventDetails(String eventId) {
        if (String.isNotEmpty(eventId)) {
            return queryEvent(eventId);
        } else {
            return null;
        }
    }
    /**
     * @description Deletes an attachment.
     * @param recordId Id of the attachment.
     * @return Always null.
     */
    @AuraEnabled public static String getRemoveImage(String recordId) {
        try {
            list<Attachment> atList = [SELECT Id, parentId FROM Attachment WHERE Id =: recordId WITH USER_MODE];
            if (atList.size() > 0) {
                delete as user atList;
            }
            return null; } catch (Exception e) { return null;
        }
    }
    /**
     * @description Copies an event with its related records.
     * @param eventId Id of the event.
     * @return Id of the new event.
     */
    @AuraEnabled public static Id cloneEvent(Id eventId) {
        Event__c original = [SELECT Name, Event_Type__c, Event_Status__c, User__c, Event_Location__c, Week_Days__c, Maximum_Registrations__c, Minimum_Registrations__c, Start_Date__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Description__c, Organisers__c, Create_Calendar_Events__c FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1];
        Event__c cloned = original.clone(false, true, false, false);
        cloned.Name = 'Clone - ' + original.Name;
        //cloned.Event_Status__c = 'Active';
        insert as user cloned;
        getCloneRelatedRecords(eventId, cloned.Id);
        return cloned.Id;
    }
    /**
     * @description Returns the registrations of an event.
     * @param eventId Id of the event.
     * @return Registrations.
     */
    @AuraEnabled(cacheable=true) public static List<Registration_SCH__c> getEventRegistrations(Id eventId) {
        return [SELECT Id, Name, Status__c, CreatedDate FROM Registration_SCH__c WHERE Event__c = :eventId WITH USER_MODE ORDER BY CreatedDate DESC];
    }
    /**
     * @description Saves the questions and answers of an event.
     * @param faqs Records to save.
     * @return Saved records.
     */
    @AuraEnabled public static List<Event_FAQ__c> saveFAQs(List<Event_FAQ__c> faqs) {
        if (faqs == null) {
            return new List<Event_FAQ__c>();
        }
        upsert as user faqs;
        return faqs;
    }
    /**
     * @description Deletes a question of an event.
     * @param faqId Id of the question.
     */
    @AuraEnabled public static void deleteFAQ(Id faqId) {
        delete as user [SELECT Id FROM Event_FAQ__c WHERE Id = :faqId WITH USER_MODE LIMIT 1];
    }

    /**
     * @description Saves cancelled or moved sessions of an event.
     * @param exceptions Records to save.
     * @return Saved records.
     */
    @AuraEnabled public static List<Session_Exception__c> saveSessionExceptions(List<Session_Exception__c> exceptions) {
    if (exceptions == null || exceptions.isEmpty()) {
        return new List<Session_Exception__c>();
    }

    // Look up event names for any records missing a Name so we can build it
    Set<Id> eventIds = new Set<Id>();
    for (Session_Exception__c exc : exceptions) {
        exc.Exception_Type__c = 'Rescheduled';
        if (exc.Event__c != null) {
            eventIds.add(exc.Event__c);
        }
    }
    Map<Id, Event__c> eventsById = new Map<Id, Event__c>([SELECT Id, Name FROM Event__c WHERE Id IN :eventIds WITH USER_MODE]);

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

    upsert as user exceptions;

    Set<Id> ids = new Set<Id>();
    for (Session_Exception__c e : exceptions) {
        ids.add(e.Id);
    }

    return [
        SELECT Id, Name, Event__c, Event__r.Name, Original_Date__c, New_Date__c, Exception_Type__c, Reason__c
        FROM Session_Exception__c
        WHERE Id IN :ids WITH USER_MODE
    ];
}

/**
 * @description Deletes a session exception.
 * @param sessionExceptionId Id of the session exception.
 */
@AuraEnabled public static void deleteSessionException(Id sessionExceptionId) {
    delete as user [SELECT Id FROM Session_Exception__c WHERE Id = :sessionExceptionId WITH USER_MODE LIMIT 1];
}

    /**
     * @description Creates a seating layout from a picture of the room.
     * @param base64Image Base64 content of the picture.
     * @return Layout JSON or an error message.
     */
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
                extractedLayout = readGeminiText(response.getBody(), '');
            } catch (Exception e){
                return 'Error: Failed to parse API response.';
            }
        } else{
            return 'Error: API call failed with status ' + response.getStatusCode() + '. Response: ' + response.getBody();
        }

        return extractedLayout;
    }

    /**
     * @description Creates a seating layout from a text description.
     * @param promptText Description of the room.
     * @return Layout JSON or an error message.
     */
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
                return readGeminiText(response.getBody(), 'Error: Empty response from AI.');
            } else {
                return 'Error: API call failed with status ' + response.getStatusCode() + '. Response: ' + response.getBody();
            }
        } catch (Exception e) {
            return 'Error: Callout failed. Exception: ' + e.getMessage();
        }
    }

    /**
     * @description Reads the generated text from a Gemini response.
     * @param responseBody JSON body of the response.
     * @param fallback Text to return when the response holds no answer.
     * @return Generated text or the fallback.
     */
    private static String readGeminiText(String responseBody, String fallback) {
        Map<String, Object> jsonResponse = (Map<String, Object>) JSON.deserializeUntyped(responseBody);
        List<Object> candidates = (List<Object>) jsonResponse.get('candidates');
        if (candidates == null || candidates.isEmpty()) {
            return fallback;
        }
        Map<String, Object> firstCandidate = (Map<String, Object>) candidates.get(0);
        Map<String, Object> content = (Map<String, Object>) firstCandidate.get('content');
        List<Object> parts = (List<Object>) content.get('parts');
        if (parts == null || parts.isEmpty()) {
            return fallback;
        }
        return (String) ((Map<String, Object>) parts.get(0)).get('text');
    }

    /**
     * @description Loads one event with all fields of the event builder.
     * @param eventId Id of the event.
     * @return Event record.
     */
    private static Event__c queryEvent(String eventId) {
        return [SELECT id, Name, Minimum_Registrations__c, Ticket_Sales_Start_Date__c, Ticket_Sales_End_Date__c, Ticket_Sales_Start_Date_Time__c, Ticket_Sales_End_Date_Time__c, Registration_Instructions__c, Type_Of_Event__c, Organisers__c, Organisers__r.Name, Start_Date__c, Description__c, Event_Location__r.Name, Event_Location__c, End_Date__c, Registration_Start_Date__c, Registration_End_Date__c, Expert_Location__c, Event_Type__c, Event_Status__c, RecordType.DeveloperName, Event_Location__r.Address__c, Event_Location__r.City__c, Event_Location__r.Province_State__c, Code__c, Entry_Fee__c, Event_Location__r.Zip_Code__c, Event_Location__r.Country__c, Invite_Message__c, Active__c, RecordType.Name, Allow_Guest_Registrations__c, Maximum_Registrations__c, Check_In_Start_Time__c, Check_In_End_Time__c, Available_Registrations__c, Image__c, Published__c, Create_Calendar_Events__c FROM Event__c WHERE Id =: eventId WITH USER_MODE];
    }

    /**
     * @description Seating plan of an event or zone.
     */
    public class SeatingPlanWrapper {
        @AuraEnabled public String layoutJson;
        @AuraEnabled public Boolean isPrimary;
        @AuraEnabled public Boolean isOverriddenByPrimary;
        @AuraEnabled public String primaryPlanName;
        /**
         * @description Sets the default values.
         */
        public SeatingPlanWrapper() {
            this.layoutJson = '[]';
            this.isPrimary = false;
            this.isOverriddenByPrimary = false;
            this.primaryPlanName = '';
        }
    }

    /**
     * @description Saves the seating plan of an event or zone.
     * @param layoutJson Layout to save.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null for the event itself.
     * @param layoutName Name of the plan.
     * @param isPrimary True when the plan applies to the whole event.
     * @return Id of the saved plan.
     */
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
            if (!found.isEmpty()) {
                plan = found[0];
            }
        } else if (eventId != null) {
            List<Event_Seating_Plan__c> found = [SELECT Id, Name, Is_Primary__c
                                                 FROM Event_Seating_Plan__c
                                                 WHERE Event__c = :eventId AND Event_Zone__c = null WITH USER_MODE
                                                 LIMIT 1];
            if (!found.isEmpty()) {
                plan = found[0];
            }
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

    /**
     * @description Returns the seating plan that applies to an event or zone.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null for the event itself.
     * @return Seating plan.
     */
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
            return res; // No readable plan: the caller shows an empty layout.
        }
        return res;
    }

    /**
     * @description Returns the saved seating layout of an event or zone.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null for the event itself.
     * @return Layout JSON.
     */
    @AuraEnabled(cacheable = false)
    public static String getSavedLayout(Id eventId, Id eventZoneId){
        SeatingPlanWrapper details = getSeatingPlanDetails(eventId, eventZoneId);
        return details.layoutJson;
    }

    /**
     * @description Tells whether an event has zones.
     * @param eventId Id of the event.
     * @return True when at least one zone exists.
     */
    @AuraEnabled(cacheable = true)
    public static Boolean eventHasZones(Id eventId){
        if (eventId == null) {
            return false;
        }
        return [SELECT COUNT() FROM Event_Zone__c WHERE Event__c = :eventId WITH USER_MODE] > 0;
    }

    /**
     * @description Returns the maximum number of registrations of an event or zone.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null for the event itself.
     * @return Maximum, or 0 when none is set.
     */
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
            return 0; // No readable record: no limit is known.
        }
        return 0;
    }
}

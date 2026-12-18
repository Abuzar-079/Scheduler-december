/**
 * @description Server side of the event builder. Events, zones and other records are saved by the screen
 * with Lightning Data Service; the work that needs Apex is done here and in EventService, EventCloneService,
 * SeatingPlanService, SeatingPlanReader and SeatingLayoutAiService, which read and save in user mode.
 */
public with sharing class EventBuilder {

    /**
     * @description Returns the images uploaded for a speaker.
     * @param speakerId Id of the speaker.
     * @return Details of each image.
     */
    @AuraEnabled
    public static List<Map<String, String>> getSpeakerImages(Id speakerId) {
        Set<Id> documentIds = new Set<Id>();
        for (ContentDocumentLink link : [
            SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :speakerId
            WITH USER_MODE ORDER BY SystemModstamp DESC
        ]) {
            documentIds.add(link.ContentDocumentId);
        }
        List<Map<String, String>> images = new List<Map<String, String>>();
        if (documentIds.isEmpty()) {
            return images;
        }
        for (ContentVersion version : [
            SELECT Id, Title, ContentDocumentId FROM ContentVersion
            WHERE ContentDocumentId IN :documentIds AND IsLatest = true WITH USER_MODE
        ]) {
            images.add(new Map<String, String>{
                'contentVersionId' => version.Id,
                'contentDocumentId' => version.ContentDocumentId,
                'title' => version.Title,
                'url' => '/sfc/servlet.shepherd/version/download/' + version.Id
            });
        }
        return images;
    }

    /**
     * @description Loads an event with its zones, speakers, agenda, questions and session exceptions.
     * @param eventId Id of the event, or null for a new event.
     * @return Event with related records.
     */
    @AuraEnabled(cacheable=true)
    public static EventWrapper loadEvent(Id eventId) {
        EventWrapper wrapper = new EventWrapper();
        if (eventId != null) {
            wrapper.eventRecord = [
                SELECT Id, Name, Event_Type__c, Event_Status__c, User__c, Event_Location__c, Maximum_Registrations__c,
                    Minimum_Registrations__c, Entry_Fee__c, Week_Days__c, Organisers__c, Start_Date__c, End_Date__c,
                    Registration_Start_Date__c, Registration_End_Date__c, Description__c, Has_Seating__c,
                    Create_Calendar_Events__c
                FROM Event__c WHERE Id = :eventId WITH USER_MODE LIMIT 1
            ];
        } else {
            wrapper.eventRecord = new Event__c(Event_Status__c = 'Active', Event_Type__c = 'Event');
        }
        wrapper.zones = [
            SELECT Id, Name, Event__c, Status__c, Maximum_Registrations__c, Available_Registrations__c, Start_Date__c,
                End_Date__c, Event_Zone_Location__r.Name, Registration_Start_Date__c, Registration_End_Date__c,
                Minimum_Registrations__c, Description__c, Has_Seating__c
            FROM Event_Zone__c WHERE Event__c = :eventId WITH USER_MODE ORDER BY CreatedDate DESC
        ];
        wrapper.speakers = [
            SELECT Id, Name, Email__c, Phone__c, Account__c, Contact__c, Event_Zone__c, Image_Url__c, Cost__c,
                Active__c, Description__c
            FROM Speaker__c WHERE Event__c = :eventId WITH USER_MODE
        ];
        wrapper.agenda = [
            SELECT Id, Name, Speaker__c, Picture__c, Event_Date__c, Start_Time__c, End_Time__c, Event_Zone__c,
                Expert__c, Speaker__r.Name
            FROM Agenda__c WHERE Event__c = :eventId WITH USER_MODE
        ];
        wrapper.faqs = [
            SELECT Id, Name, Question__c, Answer__c, Category__c, Sort_Order__c, Is_Active__c
            FROM Event_FAQ__c WHERE Event__c = :eventId
            WITH USER_MODE ORDER BY Sort_Order__c ASC NULLS LAST, CreatedDate ASC
        ];
        wrapper.sessionExceptions = [
            SELECT Id, Name, Event__c, Event__r.Name, Original_Date__c, New_Date__c, Exception_Type__c, Reason__c
            FROM Session_Exception__c WHERE Event__c = :eventId
            WITH USER_MODE ORDER BY Original_Date__c ASC NULLS LAST, CreatedDate ASC
        ];
        wrapper.eventTypes = new List<SelectOptionWrapper>{
            new SelectOptionWrapper('Event', 'Event'),
            new SelectOptionWrapper('Expert Event', 'Expert Event')
        };
        wrapper.eventStatuses = new List<SelectOptionWrapper>{
            new SelectOptionWrapper('Draft', 'Draft'),
            new SelectOptionWrapper('Approved', 'Approved'),
            new SelectOptionWrapper('Completed', 'Completed')
        };
        return wrapper;
    }

    /**
     * @description Saves an event.
     * @param eventRecord Event to save.
     * @return Id of the saved event.
     */
    @AuraEnabled
    public static Id saveEvent(Event__c eventRecord) {
        return EventService.saveEvent(eventRecord);
    }

    /**
     * @description Returns one zone with its calculated fields, for the zone list of the event builder.
     * @param zoneId Id of the event zone.
     * @return The zone.
     */
    @AuraEnabled
    public static Event_Zone__c getZone(Id zoneId) {
        return [
            SELECT Id, Name, Event__c, Status__c, Maximum_Registrations__c, Available_Registrations__c, Start_Date__c,
                End_Date__c, Event_Zone_Location__r.Name, Registration_Start_Date__c, Registration_End_Date__c,
                Minimum_Registrations__c, Description__c, Has_Seating__c
            FROM Event_Zone__c WHERE Id = :zoneId WITH USER_MODE LIMIT 1
        ];
    }

    /**
     * @description Returns the events changed most recently, newest first.
     * @return Up to 10 events with their status and location name.
     */
    @AuraEnabled
    public static List<Event__c> getRecentEvents() {
        return [
            SELECT Id, Name, Event_Status__c, Event_Location__r.Name FROM Event__c
            WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 10
        ];
    }

    /**
     * @description Finds records by name for the lookups of the event builder. Blank text lists the first records.
     * @param objectName Object to search: Event__c, User, Expert_Location__c or Contact, with or without the
     *                   package namespace.
     * @param searchTerm Text typed by the user.
     * @param eventId Event being edited, which is left out of the events found.
     * @return Up to 10 matching records with their names.
     */
    @AuraEnabled
    public static List<SObject> searchBuilderRecords(String objectName, String searchTerm, Id eventId) {
        String searchText = '%' + (searchTerm == null ? '' : searchTerm.trim()) + '%';
        switch on toLocalObjectName(objectName) {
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
     * @description Removes the package namespace from the name of a searchable custom object. In an installed
     *              package the screen sends full API names, such as Event__c; in an org without a namespace
     *              the full name has no prefix. Any other name is returned unchanged.
     * @param objectName Object name sent by the screen.
     * @return Object name without the namespace.
     */
    private static String toLocalObjectName(String objectName) {
        String name = objectName == null ? '' : objectName.trim();
        if (name.equalsIgnoreCase(Event__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getName())) {
            return 'Event__c';
        }
        if (name.equalsIgnoreCase(Expert_Location__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getName())) {
            return 'Expert_Location__c';
        }
        return name;
    }

    /**
     * @description Copies an event with its zones, speakers, agenda and questions.
     * @param eventId Id of the event.
     * @return Id of the new event.
     */
    @AuraEnabled
    public static Id cloneEvent(Id eventId) {
        return EventService.cloneEvent(eventId);
    }

    /**
     * @description Returns the registrations of an event.
     * @param eventId Id of the event.
     * @return Registrations, newest first.
     */
    @AuraEnabled(cacheable=true)
    public static List<Registration_SCH__c> getEventRegistrations(Id eventId) {
        return [
            SELECT Id, Name, Status__c, CreatedDate FROM Registration_SCH__c
            WHERE Event__c = :eventId WITH USER_MODE ORDER BY CreatedDate DESC
        ];
    }

    /**
     * @description Creates a seating layout from a picture of the room.
     * @param base64Image Base64 content of the picture.
     * @return Layout JSON, or a message that starts with 'Error:'.
     */
    @AuraEnabled
    public static String getSeatingLayout(String base64Image) {
        return SeatingLayoutAiService.readLayoutFromImage(base64Image);
    }

    /**
     * @description Creates a seating layout from a description of the room.
     * @param promptText Description of the room.
     * @return Layout JSON, or a message that starts with 'Error:'.
     */
    @AuraEnabled
    public static String generateSeatingLayoutFromPrompt(String promptText) {
        return SeatingLayoutAiService.generateLayout(promptText);
    }

    /**
     * @description Saves the seating plan of an event or zone. Only the layout, event, zone, name and
     * primary flag of the given plan are used.
     * @param plan Seating plan to save.
     * @return Id of the saved plan.
     */
    @AuraEnabled
    public static Id saveSeatingPlan(Event_Seating_Plan__c plan) {
        return SeatingPlanService.savePlan(new Event_Seating_Plan__c(
            Layout_JSON__c = plan.Layout_JSON__c,
            Event__c = plan.Event__c,
            Event_Zone__c = plan.Event_Zone__c,
            Name = plan.Name,
            Is_Primary__c = plan.Is_Primary__c == true
        ));
    }

    /**
     * @description Returns the seating plan that applies to an event or zone.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null for the event itself.
     * @return Seating plan; the layout is '[]' when no plan applies.
     */
    @AuraEnabled
    public static SeatingPlanWrapper getSeatingPlanDetails(Id eventId, Id eventZoneId) {
        return SeatingPlanReader.getDetails(eventId, eventZoneId);
    }

    /**
     * @description Returns the maximum number of registrations of a zone, or of the event when no zone is given.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null.
     * @return Maximum registrations, or 0 when none is set or the record cannot be read.
     */
    @AuraEnabled(cacheable=true)
    public static Integer getMaxRegistrations(Id eventId, Id eventZoneId) {
        return SeatingPlanReader.getMaxRegistrations(eventId, eventZoneId);
    }

    /**
     * @description Event with its related records and picklist options.
     */
    public class EventWrapper {
        /**
         * @description Event record.
         */
        @AuraEnabled public Event__c eventRecord;
        /**
         * @description Zones of the event.
         */
        @AuraEnabled public List<Event_Zone__c> zones;
        /**
         * @description Speakers of the event.
         */
        @AuraEnabled public List<Speaker__c> speakers;
        /**
         * @description Agenda items of the event.
         */
        @AuraEnabled public List<Agenda__c> agenda;
        /**
         * @description Event type options.
         */
        @AuraEnabled public List<SelectOptionWrapper> eventTypes;
        /**
         * @description Event status options.
         */
        @AuraEnabled public List<SelectOptionWrapper> eventStatuses;
        /**
         * @description Questions and answers of the event.
         */
        @AuraEnabled public List<Event_FAQ__c> faqs;
        /**
         * @description Cancelled and moved sessions of the event.
         */
        @AuraEnabled public List<Session_Exception__c> sessionExceptions;
    }

    /**
     * @description One picklist option.
     */
    public class SelectOptionWrapper {
        /**
         * @description Option label.
         */
        @AuraEnabled public String label;
        /**
         * @description Option value.
         */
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
     * @description Seating plan of an event or zone.
     */
    public class SeatingPlanWrapper {
        /**
         * @description Layout of the plan as JSON.
         */
        @AuraEnabled public String layoutJson;
        /**
         * @description True when the plan is the primary plan of the event.
         */
        @AuraEnabled public Boolean isPrimary;
        /**
         * @description True when a zone uses the primary plan of the event.
         */
        @AuraEnabled public Boolean isOverriddenByPrimary;
        /**
         * @description Name of the primary plan that a zone uses.
         */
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
}

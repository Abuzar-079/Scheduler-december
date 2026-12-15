/**
 * @description Loads the agenda, sponsors, speakers, location and questions shown on the event page
 * of the booking screen. A part the user cannot read is left empty.
 */
public with sharing class EventDetailService {

    /**
     * @description Details of an event.
     */
    public class EventDetails {
        /**
         * @description Agenda items.
         */
        @AuraEnabled public List<Agenda__c> agendaList { get; set; }
        /**
         * @description Active sponsorships, with the sponsor logo in Type__c.
         */
        @AuraEnabled public List<Sponsorship__c> sponsorshipList { get; set; }
        /**
         * @description Active speakers, with the latest photo in Image_Url__c.
         */
        @AuraEnabled public List<Speaker__c> speakerList { get; set; }
        /**
         * @description Location record.
         */
        @AuraEnabled public Expert_Location__c location { get; set; }
        /**
         * @description Active questions and answers.
         */
        @AuraEnabled public List<Event_FAQ__c> faqList { get; set; }
    }

    /**
     * @description Loads the details of an event.
     * @param eventId Id of the event.
     * @param zoneId Id of the event zone, or blank for all zones.
     * @param locId Id of the location, or blank.
     * @return Event details.
     */
    public static EventDetails getDetails(String eventId, String zoneId, String locId) {
        Map<String, Object> binds = new Map<String, Object>{ 'eventId' => eventId };
        if (String.isNotEmpty(zoneId)) {
            binds.put('zoneId', zoneId);
        }
        EventDetails details = new EventDetails();
        details.agendaList = getAgenda(binds);
        details.sponsorshipList = getSponsorships(binds);
        details.speakerList = getSpeakers(binds);
        details.location = getLocation(locId);
        details.faqList = getFaqs(eventId);
        return details;
    }

    private static String zoneFilter(Map<String, Object> binds) {
        return binds.containsKey('zoneId') ? ' AND Event_Zone__c = :zoneId' : '';
    }

    private static List<Agenda__c> getAgenda(Map<String, Object> binds) {
        if (!Schema.SObjectType.Agenda__c.isAccessible()) {
            return null;
        }
        return Database.queryWithBinds(
            'SELECT Id, Name, Speaker__c, Speaker__r.Name, Picture__c, Event_Date__c, Start_Time__c, End_Time__c, '
            + 'Event_Zone__c, Event_Zone__r.Name, Expert__c, Description__c FROM Agenda__c '
            + 'WHERE Event__c = :eventId AND Description__c != null AND Start_Time__c != null AND End_Time__c != null'
            + zoneFilter(binds) + ' LIMIT 1000',
            binds,
            AccessLevel.USER_MODE
        );
    }

    private static List<Sponsorship__c> getSponsorships(Map<String, Object> binds) {
        if (!Schema.SObjectType.Sponsorship__c.isAccessible()) {
            return null;
        }
        List<Sponsorship__c> sponsorships = Database.queryWithBinds(
            'SELECT Id, Name, Description__c, Sponsor_Account__r.Website, Event_Zone__c, Event_Zone__r.Name, '
            + 'Sponsor_Account__c, Sponsor_Account__r.Sponsorship_Logo__c, Sponsorship_Plan__c FROM Sponsorship__c '
            + 'WHERE Event__c = :eventId AND Active__c = true' + zoneFilter(binds)
            + ' ORDER BY CreatedDate ASC LIMIT 1000',
            binds,
            AccessLevel.USER_MODE
        );
        if (!sponsorships.isEmpty()) {
            addLogos(sponsorships);
        }
        return sponsorships;
    }

    private static void addLogos(List<Sponsorship__c> sponsorships) {
        Set<Id> sponsorshipIds = new Map<Id, Sponsorship__c>(sponsorships).keySet();
        Map<Id, Attachment> logoBySponsorship = new Map<Id, Attachment>();
        for (Attachment logo : [
            SELECT Id, Name, Body, ParentId FROM Attachment WHERE ParentId IN :sponsorshipIds WITH USER_MODE LIMIT 1000
        ]) {
            logoBySponsorship.put(logo.ParentId, logo);
        }
        for (Sponsorship__c sponsorship : sponsorships) {
            Attachment logo = logoBySponsorship.get(sponsorship.Id);
            if (logo != null) {
                sponsorship.Type__c = EncodingUtil.base64Encode(logo.Body);
                sponsorship.Status__c = '';
            }
        }
    }

    private static List<Speaker__c> getSpeakers(Map<String, Object> binds) {
        if (!Schema.SObjectType.Speaker__c.isAccessible()) {
            return null;
        }
        List<Speaker__c> speakers = Database.queryWithBinds(
            'SELECT Id, Name, Email__c, Phone__c, Account__c, Contact__c, Event_Zone__c, Image_Url__c, Cost__c, '
            + 'Active__c, Description__c FROM Speaker__c WHERE Event__c = :eventId AND Active__c = true'
            + zoneFilter(binds) + ' ORDER BY CreatedDate ASC LIMIT 1000',
            binds,
            AccessLevel.USER_MODE
        );
        if (!speakers.isEmpty() && canReadFiles()) {
            addPhotos(speakers);
        }
        return speakers;
    }

    private static Boolean canReadFiles() {
        return Schema.SObjectType.ContentDocumentLink.isAccessible() && Schema.SObjectType.ContentVersion.isAccessible();
    }

    // Speaker photos are uploaded as Files in Event Builder. The latest File of each speaker is shown
    // through Image_Url__c in memory only; the speaker record is not saved.
    private static void addPhotos(List<Speaker__c> speakers) {
        Map<Id, Id> versionBySpeaker = getLatestVersionBySpeaker(new Map<Id, Speaker__c>(speakers).keySet());
        if (versionBySpeaker.isEmpty()) {
            return;
        }
        Map<Id, ContentVersion> versions = new Map<Id, ContentVersion>([
            SELECT Id, VersionData, FileType FROM ContentVersion WHERE Id IN :versionBySpeaker.values() WITH USER_MODE
        ]);
        for (Speaker__c speaker : speakers) {
            ContentVersion photo = versions.get(versionBySpeaker.get(speaker.Id));
            if (photo != null && photo.VersionData != null) {
                speaker.Image_Url__c = toDataUri(photo);
            }
        }
    }

    private static Map<Id, Id> getLatestVersionBySpeaker(Set<Id> speakerIds) {
        Map<Id, ContentDocumentLink> latestBySpeaker = new Map<Id, ContentDocumentLink>();
        for (ContentDocumentLink link : [
            SELECT ContentDocumentId, LinkedEntityId, ContentDocument.LatestPublishedVersionId,
                ContentDocument.FileType, ContentDocument.CreatedDate
            FROM ContentDocumentLink WHERE LinkedEntityId IN :speakerIds WITH USER_MODE
        ]) {
            ContentDocumentLink latest = latestBySpeaker.get(link.LinkedEntityId);
            if (latest == null || link.ContentDocument.CreatedDate > latest.ContentDocument.CreatedDate) {
                latestBySpeaker.put(link.LinkedEntityId, link);
            }
        }
        Map<Id, Id> versionBySpeaker = new Map<Id, Id>();
        for (Id speakerId : latestBySpeaker.keySet()) {
            versionBySpeaker.put(speakerId, latestBySpeaker.get(speakerId).ContentDocument.LatestPublishedVersionId);
        }
        return versionBySpeaker;
    }

    private static String toDataUri(ContentVersion photo) {
        String mimeType = 'image/' + (String.isBlank(photo.FileType) ? 'png' : photo.FileType.toLowerCase());
        return 'data:' + mimeType + ';base64,' + EncodingUtil.base64Encode(photo.VersionData);
    }

    private static Expert_Location__c getLocation(String locId) {
        if (String.isEmpty(locId) || !Schema.SObjectType.Expert_Location__c.isAccessible()) {
            return null;
        }
        List<Expert_Location__c> locations = [
            SELECT Id, Name, Address__c, City__c, Province_State__c, Country__c, Zip_Code__c
            FROM Expert_Location__c WHERE Id = :locId WITH USER_MODE LIMIT 1
        ];
        return locations.isEmpty() ? null : locations[0];
    }

    private static List<Event_FAQ__c> getFaqs(String eventId) {
        if (!Schema.SObjectType.Event_FAQ__c.isAccessible()) {
            return null;
        }
        return [
            SELECT Id, Name, Question__c, Answer__c, Category__c, Sort_Order__c, Is_Active__c
            FROM Event_FAQ__c WHERE Event__c = :eventId AND Is_Active__c = true
            WITH USER_MODE ORDER BY Sort_Order__c ASC NULLS LAST, CreatedDate ASC LIMIT 1000
        ];
    }
}

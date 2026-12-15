@IsTest
public class EventBooking_SchTestClass_Additional {

    @TestSetup
    static void makeData() {
        SchedulerStaffTestData.createAdmin();
        EventBooking_SchTestDataFactory.createBaseData();
        insert as user new Attachment(
            Name = 'logo.png',
            Body = Blob.valueOf('logo'),
            ParentId = [SELECT Id FROM Sponsorship__c WITH USER_MODE LIMIT 1].Id
        );
        ContentVersion photo = new ContentVersion(Title = 'photo', PathOnClient = 'photo.png', VersionData = Blob.valueOf('photo'));
        insert as user photo;
        insert as user new ContentDocumentLink(
            ContentDocumentId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :photo.Id WITH USER_MODE].ContentDocumentId,
            LinkedEntityId = [SELECT Id FROM Speaker__c WITH USER_MODE LIMIT 1].Id,
            ShareType = 'V'
        );
    }

    @IsTest
    static void shouldShowSponsorLogoAndSpeakerPhoto() {
        Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            EventDetailService.EventDetails details = EventBooking_Sch.getEventDetail(evt.Id, '', '');
            Test.stopTest();

            Assert.areEqual(EncodingUtil.base64Encode(Blob.valueOf('logo')), details.sponsorshipList[0].Type__c,
                'The sponsor logo should be returned with the sponsorship');
            Assert.areEqual('data:image/png;base64,' + EncodingUtil.base64Encode(Blob.valueOf('photo')),
                details.speakerList[0].Image_Url__c, 'The latest speaker photo should be returned as a data address');
        }
    }

    @IsTest
    static void shouldNameWeekDays() {
        System.runAs(SchedulerStaffTestData.getUser(SchedulerStaffTestData.ADMIN_ALIAS)) {
            Test.startTest();
            String wednesday = EventScheduleDays.getDayName(Date.newInstance(2026, 2, 25));
            String tuesday = EventScheduleDays.getDayName(Date.newInstance(2026, 12, 15));
            Test.stopTest();

            Assert.areEqual('Wed', wednesday, '25 February 2026 is a Wednesday');
            Assert.areEqual('Tue', tuesday, '15 December 2026 is a Tuesday');
        }
    }
}

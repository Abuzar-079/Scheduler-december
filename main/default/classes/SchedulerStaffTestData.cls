/**
 * @description Test data for flows that run as a staff member who holds only the Axolt Scheduler permission set.
 */
@IsTest
public class SchedulerStaffTestData {
    public static final String STAFF_ALIAS = 'axstaff';
    public static final String OWNER_ALIAS = 'axowner';
    public static final String ADMIN_ALIAS = 'axadmin';

    /**
     * @description Creates the staff member, a second user without the permission set and an event with everything that
     *              belongs to it. Call it from a test setup method.
     */
    public static void create() {
        User admin = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE];
        System.runAs(admin) {
            Id profileId = [
                SELECT Id FROM Profile
                WHERE Name IN ('Minimum Access - Salesforce', 'Standard User')
                WITH USER_MODE
                ORDER BY Name
                LIMIT 1
            ].Id;
            List<User> users = new List<User>{
                newUser(STAFF_ALIAS, profileId),
                newUser(OWNER_ALIAS, profileId)
            };
            insert users;
            insert new PermissionSetAssignment(
                AssigneeId = users[0].Id,
                PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = 'Axolt_Scheduler_PS' WITH USER_MODE LIMIT 1].Id
            );
        }

        EventBooking_SchTestDataFactory.createBaseData();
        Event__c evt = [SELECT Id FROM Event__c WITH USER_MODE LIMIT 1];
        evt.Week_Days__c = 'Mon;Tue;Wed;Thu;Fri;Sat;Sun';
        evt.Maximum_Registrations__c = 50;
        update evt;
        Event_Zone__c zone = [SELECT Id FROM Event_Zone__c WITH USER_MODE LIMIT 1];
        zone.Maximum_Registrations__c = 40;
        update zone;
        Registration_SCH__c reg = [SELECT Id FROM Registration_SCH__c WITH USER_MODE LIMIT 1];
        reg.Booked_Seats__c = 'A1,A2';
        update reg;
        insert new Event_Allocation__c(
            Event__c = evt.Id,
            Event_Zone__c = zone.Id,
            Location__c = [SELECT Id FROM Expert_Location__c WITH USER_MODE LIMIT 1].Id,
            Active__c = true,
            RecordTypeId = Schema.SObjectType.Event_Allocation__c.getRecordTypeInfosByDeveloperName().get('Event').getRecordTypeId()
        );
        insert new Event_FAQ__c(Name = 'Parking', Event__c = evt.Id, Question__c = 'Is there parking?', Answer__c = 'Yes', Is_Active__c = true);
        insert new Event_Seating_Plan__c(Event__c = evt.Id, Layout_JSON__c = '{}', Is_Primary__c = true, Active__c = true);
        insert new Attachment(Name = 'logo.png', Body = Blob.valueOf('logo'), ParentId = [SELECT Id FROM Sponsorship__c WITH USER_MODE LIMIT 1].Id);
        ContentVersion photo = new ContentVersion(Title = 'photo', PathOnClient = 'photo.png', VersionData = Blob.valueOf('photo'));
        insert photo;
        insert new ContentDocumentLink(
            ContentDocumentId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :photo.Id WITH USER_MODE].ContentDocumentId,
            LinkedEntityId = [SELECT Id FROM Speaker__c WITH USER_MODE LIMIT 1].Id,
            ShareType = 'V'
        );
        // An administrator creates the first check-in code; it also creates the signing key.
        CheckinTokenService.generateToken(evt.Id);
    }

    /**
     * @description Gives the staff member the permission set that shows all clients of the org.
     */
    public static void showAllClients() {
        User admin = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE];
        System.runAs(admin) {
            insert new PermissionSetAssignment(
                AssigneeId = getUser(STAFF_ALIAS).Id,
                PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = 'Axolt_Scheduler_All_Clients_PS' WITH USER_MODE LIMIT 1].Id
            );
        }
    }

    /**
     * @description Creates a test user with an administrator profile (one that can modify all data) and
     *              the Axolt Scheduler permission set, which gives access to the fields of the app.
     */
    public static void createAdmin() {
        User current = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId() WITH USER_MODE];
        System.runAs(current) {
            Id profileId = [
                SELECT Id FROM Profile WHERE PermissionsModifyAllData = true AND UserType = 'Standard'
                WITH USER_MODE ORDER BY CreatedDate LIMIT 1
            ].Id;
            User admin = newUser(ADMIN_ALIAS, profileId);
            insert admin;
            insert new PermissionSetAssignment(
                AssigneeId = admin.Id,
                PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = 'Axolt_Scheduler_PS' WITH USER_MODE LIMIT 1].Id
            );
        }
    }

    /**
     * @description Returns a test user created by this class.
     * @param userAlias Alias of the user.
     * @return The user.
     */
    public static User getUser(String userAlias) {
        return [SELECT Id FROM User WHERE Alias = :userAlias WITH USER_MODE LIMIT 1];
    }

    private static User newUser(String userAlias, Id profileId) {
        return new User(
            Alias = userAlias,
            LastName = userAlias,
            Email = userAlias + '@example.com',
            Username = userAlias + UserInfo.getOrganizationId() + '@example.com.scheduler',
            ProfileId = profileId,
            TimeZoneSidKey = 'GMT',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
    }
}

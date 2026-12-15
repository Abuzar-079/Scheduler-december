/**
 * @description Tests the schema helpers used by dynamic queries.
 */
@IsTest
private class UtilClass_SchTest {

    @IsTest
    static void shouldListReadableFields() {
        System.runAs(currentUser()) {
            Test.startTest();
            List<String> contactFields = UtilClass_Sch.selectStarFromSObject('Contact').split(',');
            String unknown = UtilClass_Sch.selectStarFromSObject('No_Such_Object__c');
            String blank = UtilClass_Sch.selectStarFromSObject(null);
            Test.stopTest();

            Assert.isTrue(contactFields.contains('email'), 'A readable field should be listed');
            Assert.isFalse(contactFields.contains('isdeleted'), 'System fields should be left out');
            Assert.areEqual(' Name ', unknown, 'An unknown object should fall back to Name');
            Assert.areEqual(' Name ', blank, 'A missing object name should fall back to Name');
        }
    }

    @IsTest
    static void shouldResolveSchemaNames() {
        System.runAs(currentUser()) {
            Test.startTest();
            String objectName = UtilClass_Sch.getQueryableObjectName(' contact ');
            String fieldName = UtilClass_Sch.getQueryableFieldName('contact', ' email ');
            Test.stopTest();

            Assert.areEqual('Contact', objectName, 'The schema name of the object should be returned');
            Assert.areEqual('Email', fieldName, 'The schema name of the field should be returned');
        }
    }

    @IsTest
    static void shouldRefuseUnknownNames() {
        System.runAs(currentUser()) {
            Test.startTest();
            String unknownObject = getError('No_Such_Object__c', null);
            String unknownField = getError('Contact', 'No_Such_Field__c');
            String blankField = getError('Contact', ' ');
            Test.stopTest();

            Assert.areEqual('The requested object is not available.', unknownObject, 'An unknown object should be refused');
            Assert.areEqual('The requested field is not available.', unknownField, 'An unknown field should be refused');
            Assert.areEqual('The requested field is not available.', blankField, 'A blank field should be refused');
        }
    }

    private static String getError(String objectName, String fieldName) {
        try {
            if (fieldName == null) {
                UtilClass_Sch.getQueryableObjectName(objectName);
            } else {
                UtilClass_Sch.getQueryableFieldName(objectName, fieldName);
            }
            return null;
        } catch (AuraHandledException e) {
            return e.getMessage();
        }
    }

    private static User currentUser() {
        return [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
    }
}

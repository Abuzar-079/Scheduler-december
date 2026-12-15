/**
 * @description Schema helpers for dynamic queries: the fields of an object the running user can read, and the schema
 *              API names of objects and fields supplied by a client.
 */
public with sharing class UtilClass_Sch {

    private static final Set<String> IGNORED_FIELDS = new Set<String>{ 'isdeleted', 'systemmodstamp', 'lastvieweddate', 'lastreferenceddate' };

    /**
     * @description Builds a comma-separated list of the fields of an object the running user can read.
     * @param sObjectName API name of the object.
     * @return Escaped comma-separated field list, or Name when the object is unknown or has no readable fields.
     */
    public static String selectStarFromSObject(String sObjectName) {
        Schema.SObjectType objectType = String.isBlank(sObjectName) ? null : Schema.getGlobalDescribe().get(sObjectName);
        String allFields = objectType == null ? '' : buildFieldList(objectType.getDescribe(SObjectDescribeOptions.DEFERRED));
        return String.escapeSingleQuotes(String.isEmpty(allFields) ? ' Name ' : allFields);
    }

    /**
     * @description Resolves an object name supplied by a client to the API name held in the schema, so that only
     *              real objects the running user can read ever reach a dynamic query.
     * @param objectName Requested object API name.
     * @return Schema API name of the object.
     */
    public static String getQueryableObjectName(String objectName) {
        return getReadableObject(objectName).getName();
    }

    /**
     * @description Resolves a field name supplied by a client to the API name held in the schema.
     * @param objectName Requested object API name.
     * @param fieldName Requested field API name.
     * @return Schema API name of the field.
     */
    public static String getQueryableFieldName(String objectName, String fieldName) {
        Map<String, Schema.SObjectField> fieldMap = getReadableObject(objectName).fields.getMap();
        Schema.SObjectField field = String.isBlank(fieldName) ? null : fieldMap.get(fieldName.trim());
        if (field == null || !field.getDescribe().isAccessible()) {
            throw toAuraError('The requested field is not available.');
        }
        return field.getDescribe().getName();
    }

    private static Schema.DescribeSObjectResult getReadableObject(String objectName) {
        Schema.SObjectType objectType = String.isBlank(objectName) ? null : Schema.getGlobalDescribe().get(objectName.trim());
        Schema.DescribeSObjectResult describeResult = objectType == null ? null : objectType.getDescribe(SObjectDescribeOptions.DEFERRED);
        if (describeResult == null || !describeResult.isAccessible()) {
            throw toAuraError('The requested object is not available.');
        }
        return describeResult;
    }

    private static String buildFieldList(Schema.DescribeSObjectResult describeResult) {
        Map<String, Schema.SObjectField> fieldMap = describeResult.fields.getMap();
        List<String> readableFields = new List<String>();
        for (String fieldName : fieldMap.keySet()) {
            if (!IGNORED_FIELDS.contains(fieldName) && fieldMap.get(fieldName).getDescribe().isAccessible()) {
                readableFields.add(fieldName);
            }
        }
        return String.join(readableFields, ',');
    }

    private static AuraHandledException toAuraError(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }
}

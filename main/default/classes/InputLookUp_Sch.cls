/**
 * @description Lookup search endpoints used by the scheduler Lightning web components.
 */
public with sharing class InputLookUp_Sch {
    private static final Integer MAX_RESULTS = 20;

    /**
     * @description Search criteria sent by the lookup components.
     */
    public class LookupRequest {
        /** @description Text typed by the user. */
        @AuraEnabled public String searchKeyWord { get; set; }
        /** @description API name of the object to search. */
        @AuraEnabled public String objectName { get; set; }
        /** @description Reserved. Free-form filters are rejected because they cannot be bound safely. */
        @AuraEnabled public String queryFilter { get; set; }
        /** @description API name of the field to match on. */
        @AuraEnabled public String searchField { get; set; }
    }

    /**
     * @description Returns up to 20 matching records, with the shortest name listed first when the search is truncated.
     * @param request Search criteria.
     * @return Matching records.
     */
    @AuraEnabled
    public static List<SObject> fetchLookUpValues(LookupRequest request) {
        if (request == null) {
            throw new AuraHandledException('Lookup criteria are required.');
        }
        if (String.isNotBlank(request.queryFilter)) {
            throw new AuraHandledException('Custom lookup filters are not supported.');
        }

        String keyWord = request.searchKeyWord == null ? '' : request.searchKeyWord;
        String objectApiName = UtilClass_Sch.getQueryableObjectName(request.objectName);
        String fieldApiName = UtilClass_Sch.getQueryableFieldName(request.objectName, request.searchField);
        Map<String, Object> binds = new Map<String, Object>{ 'searchKey' => '%' + keyWord + '%' };

        List<SObject> matches = Database.queryWithBinds(
            'SELECT Id, ' + String.escapeSingleQuotes(fieldApiName)
                + ' FROM ' + String.escapeSingleQuotes(objectApiName)
                + ' WHERE ' + String.escapeSingleQuotes(fieldApiName) + ' LIKE :searchKey'
                + ' ORDER BY CreatedDate DESC LIMIT 50',
            binds,
            AccessLevel.USER_MODE
        );
        return limitResults(matches, keyWord);
    }

    /**
     * @description Returns a single record so that a stored lookup id can be shown by name.
     * @param objectName API name of the object.
     * @param searchField API name of the display field.
     * @param recordId Id of the record.
     * @return The record, or null when it does not exist.
     */
    @AuraEnabled
    public static SObject fetchLookUpValueById(String objectName, String searchField, String recordId) {
        String objectApiName = UtilClass_Sch.getQueryableObjectName(objectName);
        String fieldApiName = UtilClass_Sch.getQueryableFieldName(objectName, searchField);
        Map<String, Object> binds = new Map<String, Object>{ 'recordId' => recordId };

        List<SObject> matches = Database.queryWithBinds(
            'SELECT Id, ' + String.escapeSingleQuotes(fieldApiName)
                + ' FROM ' + String.escapeSingleQuotes(objectApiName)
                + ' WHERE Id = :recordId LIMIT 1',
            binds,
            AccessLevel.USER_MODE
        );
        return matches.isEmpty() ? null : matches[0];
    }

    /**
     * @description Returns up to 10 records whose name starts with the search text.
     * @param searchKey Text typed by the user.
     * @param objectName API name of the object to search.
     * @return Matching records.
     */
    @AuraEnabled(cacheable=true)
    public static List<SObject> findRecords(String searchKey, String objectName) {
        String objectApiName = UtilClass_Sch.getQueryableObjectName(objectName);
        Map<String, Object> binds = new Map<String, Object>{
            'searchText' => (searchKey == null ? '' : searchKey) + '%'
        };
        return Database.queryWithBinds(
            'SELECT Id, Name FROM ' + String.escapeSingleQuotes(objectApiName)
                + ' WHERE Name LIKE :searchText LIMIT 10',
            binds,
            AccessLevel.USER_MODE
        );
    }

    /**
     * @description Finds contacts by name, email or phone, most recently changed first.
     * @param searchKey Text typed by the user; blank text lists the latest contacts.
     * @return Up to 20 contacts with the details needed to fill in a check-in.
     */
    @AuraEnabled
    public static List<Contact> searchContacts(String searchKey) {
        String searchText = '%' + (searchKey == null ? '' : searchKey.trim()) + '%';
        return [
            SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone
            FROM Contact
            WHERE Name LIKE :searchText
                OR Email LIKE :searchText
                OR Phone LIKE :searchText
                OR MobilePhone LIKE :searchText
            WITH USER_MODE
            ORDER BY LastModifiedDate DESC
            LIMIT :MAX_RESULTS
        ];
    }

    private static List<SObject> limitResults(List<SObject> matches, String keyWord) {
        if (matches.size() <= MAX_RESULTS) {
            return matches;
        }
        List<SObject> results = new List<SObject>();
        for (Integer i = 0; i < MAX_RESULTS; i++) {
            results.add(matches[i]);
        }
        if (String.isNotEmpty(keyWord)) {
            results[0] = matches[getShortestNameIndex(matches)];
        }
        return results;
    }

    private static Integer getShortestNameIndex(List<SObject> matches) {
        Integer shortestIndex = 0;
        Integer shortestLength = null;
        for (Integer i = 0; i < matches.size(); i++) {
            Object nameValue = matches[i].getPopulatedFieldsAsMap().get('Name');
            if (nameValue == null) {
                continue;
            }
            Integer nameLength = String.valueOf(nameValue).length();
            if (shortestLength == null || nameLength < shortestLength) {
                shortestLength = nameLength;
                shortestIndex = i;
            }
        }
        return shortestIndex;
    }
}

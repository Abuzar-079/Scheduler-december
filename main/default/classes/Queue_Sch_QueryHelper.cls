/**
 * @description Searches the registrations shown on the queue screen. Filters are passed as bind variables, and the
 *              queries run with the access of the current user.
 */
public with sharing class Queue_Sch_QueryHelper {
    private static final String FIELDS =
        'SELECT Id, Name, User__c, Customer_Name__c, Wait_Time_Exceeded__c, Queue_Number__c, Customer_Lastname__c, Customer_Email__c, ' +
        'Booked_Current_Status__c, Customer_Contact__c, Expert_Location__c, Expert_Location__r.Name, Product2__r.SCH_Wait_Threshold__c, ' +
        'Product2__r.Name, Company__c, Status__c, waiting_Time__c, Booked_Date__c, Registration_Time__c, Checked_in_Date_Time__c';
    private static final String BOOKED =
        FIELDS + ', Appointment_DateDt__c, End_Time__c, Contact__c, Contact__r.Name FROM Registration_SCH__c ' +
        'WHERE Status__c = :bookVal AND Product2__c != NULL AND Registration_Time__c != NULL AND End_Time__c != NULL ' +
        'AND Appointment_DateDt__c != NULL';
    private static final String WAITING =
        FIELDS + ' FROM Registration_SCH__c WHERE Registration_Time__c = NULL AND Product2__c != NULL AND Status__c != :canVal';
    private static final String BOOKED_ORDER = ' ORDER BY LastModifiedDate DESC LIMIT 100';
    private static final String SEARCH_CONDITION =
        '(Name LIKE :searchVal OR Customer_Name__c LIKE :searchVal OR Customer_Lastname__c LIKE :searchVal ' +
        'OR Customer_Email__c LIKE :searchVal OR Customer_Contact__c LIKE :searchVal)';
    private static final Map<String, String> DATE_CONDITIONS = new Map<String, String>{
        'Today' => 'DAY_ONLY(Registration_Time__c) = TODAY',
        'Future' => 'DAY_ONLY(Registration_Time__c) > TODAY',
        'Past' => 'DAY_ONLY(Registration_Time__c) < TODAY'
    };

    /**
     * @description Returns the booked appointments that match the filters of the Booked tab.
     * @param request Location, service, date filter (Today, Future or Past) and search text. Blank filters are ignored.
     * @return Up to 100 booked registrations, most recently changed first.
     */
    @AuraEnabled
    public static List<Registration_SCH__c> getBookedRegsList(Queue_Sch_GetBookedRegsListRequest request) {
        Queue_Sch_GetBookedRegsListRequest criteria = request == null ? new Queue_Sch_GetBookedRegsListRequest() : request;
        String searchText = String.isBlank(criteria.searchfilterby) ? null : '%' + criteria.searchfilterby + '%';
        Filter filter = new Filter()
            .add('Expert_Location__c = :locationVal', 'locationVal', criteria.location)
            .add('Product2__c = :serviceVal', 'serviceVal', criteria.service)
            .add(SEARCH_CONDITION, 'searchVal', searchText)
            .add(getDateCondition(criteria.datefilterby), null, null);
        try {
            return query(BOOKED + filter.toWhere() + BOOKED_ORDER, filter.bindsWith('bookVal', 'Booked'));
        } catch (Exception e) {
            throw toAuraError(e.getMessage());
        }
    }

    /**
     * @description Returns the queue of a location: the registrations still waiting for a time and the booked
     *              appointments, filtered by service and staff member when they are given.
     * @param location Id of the location.
     * @param service Id of the service, or blank for all services.
     * @param eventid Id of the staff member (User__c), or blank for all staff.
     * @return Queue, location name, waiting registrations (also keyed by position) and booked appointments.
     */
    @AuraEnabled
    public static Queue_Sch_Wrapper getRegLocationqueueRecords(String location, String service, String eventid) {
        Filter filter = new Filter()
            .add('Expert_Location__c = :locationVal', 'locationVal', location)
            .add('Product2__c = :serviceVal', 'serviceVal', service)
            .add('User__c = :userVal', 'userVal', eventid);
        Queue_Sch_Wrapper result = new Queue_Sch_Wrapper();
        try {
            result.getLocation = String.isBlank(service) ? getLatestQueue(location) : getLatestActiveQueue(location);
            result.records = query(WAITING + filter.toWhere() + ' ORDER BY Booked_Date__c ASC LIMIT 500', filter.bindsWith('canVal', 'Cancelled'));
            result.bookedAppointment = query(BOOKED + filter.toWhere() + BOOKED_ORDER, filter.bindsWith('bookVal', 'Booked'));
        } catch (Exception e) {
            throw toAuraError(e.getMessage());
        }
        result.indexRecords();
        return result;
    }

    private static List<Registration_SCH__c> query(String soql, Map<String, Object> binds) {
        return (List<Registration_SCH__c>) Database.queryWithBinds(soql, binds, AccessLevel.USER_MODE);
    }

    private static AuraHandledException toAuraError(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }

    private static String getDateCondition(String dateFilter) {
        for (String period : DATE_CONDITIONS.keySet()) {
            if (String.isNotBlank(dateFilter) && dateFilter.contains(period)) {
                return DATE_CONDITIONS.get(period);
            }
        }
        return null;
    }

    private static List<Queue__c> getLatestQueue(String location) {
        return [SELECT Id, Location__c, Location__r.Name FROM Queue__c WHERE Location__c = :location WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 1];
    }

    private static List<Queue__c> getLatestActiveQueue(String location) {
        return [SELECT Id, Location__c, Location__r.Name FROM Queue__c WHERE Location__c = :location AND Status__c = 'Active' WITH USER_MODE ORDER BY LastModifiedDate DESC LIMIT 1];
    }

    /**
     * Conditions of a WHERE clause and the bind variables they use. A condition is added only when its value is given.
     */
    private class Filter {
        private final List<String> conditions = new List<String>();
        private final Map<String, Object> binds = new Map<String, Object>();

        private Filter add(String condition, String bindName, String value) {
            if (condition == null || (bindName != null && String.isBlank(value))) {
                return this;
            }
            conditions.add(condition);
            if (bindName != null) {
                binds.put(bindName, value);
            }
            return this;
        }

        private String toWhere() {
            return conditions.isEmpty() ? '' : ' AND ' + String.join(conditions, ' AND ');
        }

        private Map<String, Object> bindsWith(String bindName, Object value) {
            Map<String, Object> all = binds.clone();
            all.put(bindName, value);
            return all;
        }
    }
}

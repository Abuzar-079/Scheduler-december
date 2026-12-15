/**
 * @description What the queue screen gets back from the server: the queue of a location, its booked appointments, the
 *              token being served and the next token number. errMsg is set when a request could not be completed.
 */
public class Queue_Sch_Wrapper {
    /**
     * @description Registration being served now, or the first one waiting when nobody is being served.
     */
    @AuraEnabled public Registration_SCH__c tokenReg { get; set; }
    /**
     * @description Registrations in the queue.
     */
    @AuraEnabled public List<Registration_SCH__c> records { get; set; }
    /**
     * @description The same registrations keyed by their position in records, as the screen reads them.
     */
    @AuraEnabled public Map<String, Registration_SCH__c> mapOfRecords { get; set; }
    /**
     * @description Booked appointments of the location.
     */
    @AuraEnabled public List<Registration_SCH__c> bookedAppointment { get; set; }
    /**
     * @description Queue of the location, with the location name. Empty when the location has no queue.
     */
    @AuraEnabled public List<Queue__c> getLocation { get; set; }
    /**
     * @description Id of the location the screen opened on.
     */
    @AuraEnabled public String floc { get; set; }
    /**
     * @description Message for the user when the request could not be completed.
     */
    @AuraEnabled public String errMsg { get; set; }
    /**
     * @description Name of the location.
     */
    @AuraEnabled public String locationName { get; set; }
    /**
     * @description Token number the next check-in of today will get.
     */
    @AuraEnabled public String nextTokenNumber { get; set; }

    /**
     * @description Starts with empty lists so the screen never receives null collections.
     */
    public Queue_Sch_Wrapper() {
        tokenReg = new Registration_SCH__c();
        records = new List<Registration_SCH__c>();
        mapOfRecords = new Map<String, Registration_SCH__c>();
        bookedAppointment = new List<Registration_SCH__c>();
        getLocation = new List<Queue__c>();
        floc = '';
    }

    /**
     * @description Fills mapOfRecords from records, keyed by position, and takes the location name from getLocation.
     */
    public void indexRecords() {
        for (Integer index = 0; index < records.size(); index++) {
            mapOfRecords.put(String.valueOf(index), records[index]);
        }
        if (!getLocation.isEmpty() && getLocation[0].Location__c != null) {
            locationName = getLocation[0].Location__r.Name;
        }
    }
}

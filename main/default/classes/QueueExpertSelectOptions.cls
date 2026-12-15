/**
 * @description One entry of a picklist on the Queue Expert screen, such as an appointment category.
 */
public with sharing class QueueExpertSelectOptions {
    /**
     * @description Text shown to the user.
     */
    @AuraEnabled public String label { get; set; }
    /**
     * @description Value sent back to the server.
     */
    @AuraEnabled public String value { get; set; }

    /**
     * @description Creates an entry.
     * @param lab Text shown to the user.
     * @param val Value sent back to the server.
     */
    public QueueExpertSelectOptions(String lab, String val) {
        label = lab;
        value = val;
    }
}

/**
 * @description One entry of a picklist that can be shown as already chosen.
 */
public class Queue_Sch_SelectOptions {
    /**
     * @description Text shown to the user.
     */
    @AuraEnabled public String label { get; set; }
    /**
     * @description Value sent back to the server.
     */
    @AuraEnabled public String value { get; set; }
    /**
     * @description True when the entry is shown as chosen. Not chosen unless set after creating the entry.
     */
    @AuraEnabled public Boolean selected = false;

    /**
     * @description Creates an entry that is not chosen.
     * @param lab Text shown to the user.
     * @param val Value sent back to the server.
     */
    public Queue_Sch_SelectOptions(String lab, String val) {
        label = lab;
        value = val;
    }
}

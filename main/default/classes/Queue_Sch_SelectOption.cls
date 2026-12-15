/**
 * @description One entry of a picklist on the queue screen, such as a cancellation reason.
 */
public class Queue_Sch_SelectOption {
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
     * @param value Value sent back to the server.
     * @param label Text shown to the user.
     */
    public Queue_Sch_SelectOption(String value, String label) {
        this.value = value;
        this.label = label;
    }
}

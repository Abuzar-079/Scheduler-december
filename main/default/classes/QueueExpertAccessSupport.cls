/**
 * @description Checks what the Queue Expert screen sends before anything is read or saved: record Ids must be
 *              registration Ids, form values must be a JSON list of text, and saving needs edit access to
 *              registrations.
 */
public with sharing class QueueExpertAccessSupport {
    private static final String INVALID_ID = 'Invalid registration record id.';
    private static final String INVALID_FORM = 'Invalid record update payload.';

    /**
     * @description Turns the text sent by the screen into a registration Id.
     * @param value Id sent by the screen.
     * @return The registration Id.
     */
    public static Id toRegistrationId(String value) {
        if (String.isBlank(value)) {
            throw new Queue_Sch_CustomException(INVALID_ID);
        }
        Id recordId;
        try {
            recordId = Id.valueOf(value.trim());
        } catch (StringException e) {
            throw new Queue_Sch_CustomException(INVALID_ID);
        }
        if (recordId.getSObjectType() != Registration_SCH__c.SObjectType) {
            throw new Queue_Sch_CustomException('The target record must be a registration.');
        }
        return recordId;
    }

    /**
     * @description Reads the values of the details form.
     * @param payload JSON list of text sent by the screen.
     * @return The values in the order of the form.
     */
    public static List<String> toFormValues(String payload) {
        if (String.isBlank(payload)) {
            throw new Queue_Sch_CustomException(INVALID_FORM);
        }
        try {
            List<String> values = (List<String>) JSON.deserialize(payload, List<String>.class);
            return values == null ? new List<String>() : values;
        } catch (JSONException e) {
            throw new Queue_Sch_CustomException(INVALID_FORM);
        }
    }

    /**
     * @description Stops the request when the current user cannot edit registrations.
     */
    public static void assertCanEdit() {
        if (!Schema.SObjectType.Registration_SCH__c.isUpdateable()) {
            throw new Queue_Sch_CustomException('Insufficient access to update registrations.');
        }
    }
}

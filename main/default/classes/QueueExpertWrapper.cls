/**
 * @description What the Queue Expert screen gets back from the server: the queue of a staff member, the registration
 *              being served with its notes, files, owner and record type, and the screen's setup.
 */
public with sharing class QueueExpertWrapper {
    /**
     * @description Appointment categories the queue can be filtered by.
     */
    @AuraEnabled public List<QueueExpertSelectOptions> allCategory { get; set; }
    /**
     * @description Registrations in the queue.
     */
    @AuraEnabled public List<Registration_SCH__c> records { get; set; }
    /**
     * @description The same registrations keyed by their position in records, as the screen reads them.
     */
    @AuraEnabled public Map<String, Object> mapOfRecords { get; set; }
    /**
     * @description True when a registration in the queue is being served.
     */
    @AuraEnabled public Boolean inProgress = false;
    /**
     * @description Registration shown in the detail panel: the one being served, or the one the user opened.
     */
    @AuraEnabled public List<Registration_SCH__c> objectValues { get; set; }
    /**
     * @description Owner of the registration in the detail panel.
     */
    @AuraEnabled public List<User> userName { get; set; }
    /**
     * @description Record type of the registration in the detail panel.
     */
    @AuraEnabled public List<RecordType> recordTypeName { get; set; }
    /**
     * @description Files of the registration in the detail panel.
     */
    @AuraEnabled public List<Attachment> attachments { get; set; }
    /**
     * @description Notes of the registration in the detail panel.
     */
    @AuraEnabled public List<Note> notes { get; set; }
    /**
     * @description Message for the user when the screen could not be loaded.
     */
    @AuraEnabled public String errmsg { get; set; }
    /**
     * @description Fields of the WB_Appointment_Details field set.
     */
    @AuraEnabled public List<String> appointmentFields { get; set; }
    /**
     * @description Fields of the WB_Customer_Details field set.
     */
    @AuraEnabled public List<String> customerFields { get; set; }
    /**
     * @description Fields of the WB_Meeting_Details field set.
     */
    @AuraEnabled public List<String> meetingFields { get; set; }
    /**
     * @description Name of the staff member whose queue is shown.
     */
    @AuraEnabled public String selectedUserName { get; set; }
    /**
     * @description Category the queue was loaded with.
     */
    @AuraEnabled public String appointmentFiler { get; set; }

    /**
     * @description Starts with empty lists so the screen never receives null collections.
     */
    public QueueExpertWrapper() {
        allCategory = new List<QueueExpertSelectOptions>();
        records = new List<Registration_SCH__c>();
        mapOfRecords = new Map<String, Object>();
        objectValues = new List<Registration_SCH__c>();
        userName = new List<User>();
        recordTypeName = new List<RecordType>();
        attachments = new List<Attachment>();
        notes = new List<Note>();
        appointmentFields = new List<String>();
        customerFields = new List<String>();
        meetingFields = new List<String>();
        selectedUserName = '';
        appointmentFiler = 'Todays Appointments';
    }
}

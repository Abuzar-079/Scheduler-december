/**
 * @description Server side of the self check-in and check-out screen and of the screen that manages a registration.
 *              The records are read by SelfCheckInService and RegistrationService with the access of the current user.
 */
public with sharing class SelfCheckInAndCheckOut {

    /**
     * @description Event record.
     */
    @AuraEnabled public Event__c evt = new Event__c();

    /**
     * @description Registrations of the event.
     */
    @AuraEnabled public List<RegWrap> regs = new List<RegWrap>();

    /**
     * @description Active zones of the event.
     */
    @AuraEnabled public List<Event_Zone__c> evtZones = new List<Event_Zone__c>();

    /**
     * @description One registration with its selection state.
     */
    public class RegWrap {
        /**
         * @description Registration record.
         */
        @AuraEnabled public Registration_SCH__c regn { get; set; }
        /**
         * @description True when the registration is selected.
         */
        @AuraEnabled public Boolean checked;

        /**
         * @description Wraps a registration that is not selected.
         * @param reg Registration record.
         */
        public RegWrap(Registration_SCH__c reg) {
            regn = reg;
            checked = false;
        }
    }

    /**
     * @description Returns the active events that run today and are open for check-in now.
     * @param eventName Text to look for in the event name; every event when blank.
     * @return Events.
     */
    @AuraEnabled
    public static List<Event__c> fetchActiveEvents(String eventName) {
        try {
            return SelfCheckInService.getOpenEvents(eventName);
        } catch (Exception e) {
            throw toAuraError(e);
        }
    }

    /**
     * @description Loads an event that runs today with its active zones and registrations.
     * @param evtId Id of the event.
     * @return Event, zones and registrations.
     */
    @AuraEnabled
    public static SelfCheckInAndCheckOut fetchEventandRegs(String evtId) {
        try {
            return load(evtId);
        } catch (Exception e) {
            throw toAuraError(e);
        }
    }

    /**
     * @description Searches the registrations of an event.
     * @param regName Text to look for in the registration number, first name or last name.
     * @param evtId Id of the event.
     * @return Matching registrations.
     */
    @AuraEnabled
    public static List<RegWrap> fetchSearchRegs(String regName, String evtId) {
        List<RegWrap> found;
        try {
            found = toWraps(SelfCheckInService.getRegistrations(SelfCheckInService.getEvent(evtId), regName));
        } catch (Exception e) {
            throw toAuraError(e);
        }
        if (found.isEmpty()) {
            throw toAuraError(new SelfCheckInService.CheckInException('No registrations found.'));
        }
        return found;
    }

    /**
     * @description Checks registrations in.
     * @param regsList JSON list of the selected registrations.
     * @return Registrations of the event after the change.
     */
    @AuraEnabled
    public static SelfCheckInAndCheckOut saveCheckInRegs(String regsList) {
        return saveRegistrationStatus(regsList, SelfCheckInService.CHECKED_IN);
    }

    /**
     * @description Checks registrations out.
     * @param regsList JSON list of the selected registrations.
     * @return Registrations of the event after the change.
     */
    @AuraEnabled
    public static SelfCheckInAndCheckOut saveCheckOutRegs(String regsList) {
        return saveRegistrationStatus(regsList, SelfCheckInService.CHECKED_OUT);
    }

    /**
     * @description Returns the key prefixes the screen uses to tell a scanned event Id from a scanned registration Id.
     * @return Key prefix of event__c and of registration_sch__c.
     */
    @AuraEnabled
    public static Map<String, String> fetchObjTypes() {
        return new Map<String, String>{
            'event__c' => Event__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix(),
            'registration_sch__c' => Registration_SCH__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getKeyPrefix()
        };
    }

    /**
     * @description Loads one registration.
     * @param regId Id of the registration.
     * @return Registration record.
     */
    @AuraEnabled
    public static Registration_SCH__c getRegistration(Id regId) {
        return [
            SELECT Id, Name, Customer_Name__c, Customer_Lastname__c, Customer_Email__c,
                   Customer_Contact__c, Purpose__c, Status__c, Registration_Time__c,
                   End_Time__c, Registration_SCH__c, Registration_SCH__r.Name, Event__r.Entry_Fee__c
            FROM Registration_SCH__c
            WHERE Id = :regId
            WITH USER_MODE
            LIMIT 1
        ];
    }

    /**
     * @description Returns the cancellation reasons.
     * @return Label and value of each active reason.
     */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getCancellationReasons() {
        List<Map<String, String>> options = new List<Map<String, String>>();
        for (Schema.PicklistEntry entry : Registration_SCH__c.Cancellation_Reasons__c.getDescribe().getPicklistValues()) {
            if (entry.isActive()) {
                options.add(new Map<String, String>{ 'label' => entry.getLabel(), 'value' => entry.getValue() });
            }
        }
        return options;
    }

    /**
     * @description Returns the other active registrations with the same parent as the one being cancelled, so the
     *              user can cancel them together.
     * @param parentId Id of the parent registration.
     * @param excludeId Id of the registration that is already being cancelled.
     * @return Active registrations with the same parent.
     */
    @AuraEnabled
    public static List<Registration_SCH__c> getSiblingRegistrations(Id parentId, Id excludeId) {
        if (parentId == null) {
            return new List<Registration_SCH__c>();
        }
        return [
            SELECT Id, Name, Customer_Name__c, Customer_Lastname__c, Status__c, Registration_Time__c
            FROM Registration_SCH__c
            WHERE Registration_SCH__c = :parentId
              AND Id != :excludeId
              AND Status__c != 'Cancelled'
            WITH USER_MODE
        ];
    }

    /**
     * @description Cancels registrations.
     * @param regIds Ids of the registrations.
     * @param reason Reason chosen by the user.
     */
    @AuraEnabled
    public static void cancelRegistrations(List<Id> regIds, String reason) {
        if (regIds == null || regIds.isEmpty()) {
            return;
        }
        RegistrationService.cancelRegistrations(regIds, reason);
    }

    private static SelfCheckInAndCheckOut load(String evtId) {
        Event__c evt = SelfCheckInService.getEvent(evtId);
        if (!SelfCheckInService.runsToday(evt)) {
            throw new SelfCheckInService.CheckInException('This Event is not active today.');
        }
        SelfCheckInAndCheckOut result = new SelfCheckInAndCheckOut();
        result.evt = evt;
        result.evtZones = SelfCheckInService.getActiveZones(evt.Id);
        result.regs = toWraps(SelfCheckInService.getRegistrations(evt, null));
        return result;
    }

    private static SelfCheckInAndCheckOut saveRegistrationStatus(String regsList, String newStatus) {
        try {
            List<RegWrap> selected = (List<RegWrap>) JSON.deserialize(regsList, List<RegWrap>.class);
            List<Registration_SCH__c> changes = SelfCheckInService.toStatusChanges(selected, newStatus);
            update as user changes;
            SelfCheckInAndCheckOut result = new SelfCheckInAndCheckOut();
            result.regs = load(selected[0].regn.Event__c).regs;
            return result;
        } catch (Exception e) {
            throw toAuraError(e);
        }
    }

    private static List<RegWrap> toWraps(List<Registration_SCH__c> registrations) {
        List<RegWrap> wraps = new List<RegWrap>();
        for (Registration_SCH__c registration : registrations) {
            wraps.add(new RegWrap(registration));
        }
        return wraps;
    }

    private static AuraHandledException toAuraError(Exception error) {
        String message = error instanceof DmlException ? ((DmlException) error).getDmlMessage(0) : error.getMessage();
        AuraHandledException auraError = new AuraHandledException(message);
        auraError.setMessage(message);
        return auraError;
    }
}

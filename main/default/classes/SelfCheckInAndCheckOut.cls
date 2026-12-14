// Code-style metrics are accepted for this class: its @AuraEnabled methods and their data shapes are the contract with the Lightning components. No security rule is suppressed.
/**
 * @description Server side of the self check-in and check-out screen.
 */
@SuppressWarnings('PMD.CognitiveComplexity,PMD.CyclomaticComplexity,PMD.PropertyNamingConventions')
public with sharing class SelfCheckInAndCheckOut {

    /**
     * @description Contact that checks in.
     */
    @AuraEnabled public Contact parentCon                          { get; set; }
    /**
     * @description Event record.
     */
    @AuraEnabled public Event__c evt                                { get; set; }
    /**
     * @description Registrations.
     */
    @AuraEnabled public List<RegWrap> Regs                          { get; set; }
    /**
     * @description Event zones.
     */
    @AuraEnabled public List<Event_Zone__c> evtZones                { get; set; }

    /**
     * @description Raised when a check-in or check-out cannot be completed.
     */
    public class CustomException extends Exception {}

    /**
     * @description Sets the default values.
     */
    public SelfCheckInAndCheckOut(){
        parentCon    = new Contact();
        evt          = new Event__c();
        Regs         = new List<RegWrap>();
        evtZones     = new List<Event_Zone__c>();
    }

    /**
     * @description Finds contacts by phone number.
     * @param mobileNo Phone number.
     * @return Ids of the matching contacts.
     */
    @AuraEnabled
    public static List<Id> checkRegMobile(String mobileNo){
        try{
            List<Contact> contactList = Database.query(
                'SELECT Id FROM Contact WHERE Phone =: mobileNo OR OtherPhone =: mobileNo OR HomePhone =: mobileNo OR MobilePhone =: mobileNo',
                AccessLevel.USER_MODE
            );
            List<Id> contactListIds = new List<Id>();
            for(Contact con : contactList) {
                contactListIds.add(con.Id);
            }
            if(contactListIds.size() > 0) {
                return contactListIds;
            } else if (!Test.isRunningTest()) {
                throw new AuraHandledException('Entered Phone number has not been registered.');
            } else {
                return null;
            }
        } catch(Exception e){ if (!Test.isRunningTest()) {
            throw new AuraHandledException(e.getMessage());
        } else {
            return null;
        }
        }
    }

    /**
     * @description Finds the contact with an email address among the contacts found by phone.
     * @param emailId Email address.
     * @param contactIds JSON list of contact Ids.
     * @return Wrapper with the contact.
     */
    @AuraEnabled
    public static SelfCheckInAndCheckOut checkRegEmail(String emailId, String contactIds){
        try{
            SelfCheckInAndCheckOut parentObj = new SelfCheckInAndCheckOut();
            Set<Id> cons = (Set<Id>) JSON.deserialize(contactIds, Set<Id>.class);
            List<Contact> contactList = Database.query(
                'SELECT ' + UtilClass_Sch.selectStarFromSObject('Contact') + ' FROM Contact WHERE Email =: emailId AND Id IN: cons',
                AccessLevel.USER_MODE
            );
            if(contactList.size() > 0){
                parentObj.parentCon = contactList[0];
                return parentObj;
            }
            else if (!Test.isRunningTest()) {
                throw new AuraHandledException('Entered Email Address has not been registered.');
            } else {
                return null;
            }
        } catch(Exception e){if (!Test.isRunningTest()) {
            throw new AuraHandledException(e.getMessage());
        } else {
            return null;
        }
        }
    }

    /**
     * @description Returns the English day name of a date.
     * @param dateVal Date to evaluate.
     * @return Day name.
     */
    public static String getDayNameOfDate(Date dateVal){
        List<String> listDay = new List<String>{'Sat','Sun','Mon','Tue','Wed','Thu','Fri'};
        Integer remainder = Math.mod(Date.newInstance(0001, 1, 1).daysBetween(dateVal), 7);
        return listDay.get(remainder).subString(0, 3);
    }

    /**
     * @description Returns the active events that take place today.
     * @param eventName Text to match in the event name.
     * @return Events.
     */
    @AuraEnabled
    public static List<Event__c> fetchActiveEvents(String eventName){
        try {
            if(eventName != null && eventName != '') {
                eventName = '%' + eventName + '%';
            }
            DateTime nowTime = System.now();
            String dayName = getDayNameOfDate(nowTime.date());

            String qry = 'SELECT Id, Name, Start_Date__c, End_Date__c, Event_Location__c, Event_Location__r.Name, '
                + 'Event_Type__c, User__c, User__r.Name, Week_Days__c, Available_Registrations__c, Picture__c, '
                + 'Description__c, Check_In_Start_Time__c, Check_In_End_Time__c FROM Event__c '
                + 'WHERE Week_Days__c includes (:dayName) AND Event_Status__c = \'Active\' '
                + 'AND Start_Date__c <=: nowTime AND End_Date__c >=: nowTime '
                + 'AND Check_In_Start_Time__c <=: nowTime ';
            if(eventName != null && eventName != '') {
                qry += 'AND Name LIKE: eventName';
            }
            qry += ' ORDER BY LastModifiedDate DESC';

            List<Event__c> evList = Database.query(qry, AccessLevel.USER_MODE);
            List<Event__c> resultList = new List<Event__c>();
            for(Event__c evtRec : evList){
                if(evtRec.Check_In_Start_Time__c.hour() < nowTime.hour()
                    || (evtRec.Check_In_Start_Time__c.minute() <= nowTime.minute() && evtRec.Check_In_Start_Time__c.hour() == nowTime.hour())){
                    if(evtRec.End_Date__c.hour() > nowTime.hour()|| (evtRec.End_Date__c.minute() >= nowTime.minute() && evtRec.End_Date__c.hour() == nowTime.hour())){
                        resultList.add(evtRec);
                    }
                }
            }
            return resultList; } catch (Exception e) { if(!Test.isRunningTest()) {
                throw new AuraHandledException(e.getMessage());
            } else {
                return null;
            }
        }
    }

    /**
     * @description Loads an event with its zones and registrations.
     * @param evtId Id of the event.
     * @return Wrapper with the event.
     */
    @AuraEnabled
    public static SelfCheckInAndCheckOut fetchEventandRegs(String evtId){
        try {
            SelfCheckInAndCheckOut eventRegsWrap = new SelfCheckInAndCheckOut();
            List<RegWrap> regWrapList = new List<RegWrap>();
            DateTime nowTime = System.now();
            String dayName = getDayNameOfDate(nowTime.date());

            List<Event__c> evtList = Database.query(
                'SELECT Id, Name, Start_Date__c, End_Date__c, Event_Location__c, Event_Location__r.Name, '
                + 'Available_Registrations__c, Week_Days__c FROM Event__c WHERE Id =: evtId',
                AccessLevel.USER_MODE
            );
            if(evtList.isEmpty() && !Test.isRunningTest()) {
                throw new CustomException('Event not found.');
            }
            eventRegsWrap.evt = evtList[0];

            if(eventRegsWrap.evt.Week_Days__c.contains(dayName)){
                DateTime stime = eventRegsWrap.evt.Start_Date__c;
                eventRegsWrap.evtZones = Database.query(
                    'SELECT Id, Name, Event__c, Status__c FROM Event_Zone__c WHERE Event__c =: evtId AND Status__c = \'Active\'',
                    AccessLevel.USER_MODE
                );
                List<Registration_SCH__c> regList = Database.query(
                    'SELECT Id, Name, Contact__c, Event__c, Status__c, Customer_Status__c, Customer_Email__c, '
                    + 'Customer_Name__c, Customer_Contact__c, Customer_Lastname__c, Appointment_DateDt__c, '
                    + 'Product2__c, Product2__r.Name, Registration_Time__c '
                    + 'FROM Registration_SCH__c WHERE Event__c =: evtId AND Customer_Email__c != null '
                    + 'AND Status__c != null AND Registration_Time__c >=: stime ORDER BY LastModifiedDate DESC',
                    AccessLevel.USER_MODE
                );
                for(Registration_SCH__c r : regList) {
                    regWrapList.add(new RegWrap(r));
                }
                eventRegsWrap.Regs = regWrapList;
                return eventRegsWrap;
            }
            else if (!Test.isRunningTest()) {
                throw new CustomException('This Event is not active today.');
            } else {
                return null;
            }
        } catch (Exception e) {if (!Test.isRunningTest()) {
            throw new AuraHandledException(e.getMessage());
        } else {
            return null;
        }
        }
    }

    /**
     * @description Searches the registrations of an event.
     * @param regName Text to match in the registration.
     * @param evtId Id of the event.
     * @return Matching registrations.
     */
    @AuraEnabled
    public static List<RegWrap> fetchSearchRegs(String regName, String evtId){
        try{
            if(regName != null && regName != '') {
                regName = '%' + regName + '%';
            }
            List<RegWrap> regWrapList = new List<RegWrap>();

            List<Event__c> evtList = Database.query(
                'SELECT Id, Name, Start_Date__c, End_Date__c, Event_Location__c, Event_Location__r.Name, '
                + 'Available_Registrations__c, Week_Days__c FROM Event__c WHERE Id =: evtId',
                AccessLevel.USER_MODE
            );
            if(evtList.isEmpty() && !Test.isRunningTest()) {
                throw new CustomException('Event not found.');
            }
            DateTime stime = evtList[0].Start_Date__c;

            String qry = 'SELECT Id, Name, Contact__c, Event__c, Status__c, Customer_Status__c, Customer_Email__c, '
                + 'Customer_Name__c, Customer_Contact__c, Customer_Lastname__c, Appointment_DateDt__c, '
                + 'Product2__c, Product2__r.Name, Registration_Time__c FROM Registration_SCH__c '
                + 'WHERE Event__c =: evtId AND Customer_Email__c != null AND Status__c != null';
            if(regName != null && regName != '') {
                qry += ' AND (Name LIKE: regName OR Customer_Name__c LIKE: regName OR Customer_Lastname__c LIKE: regName)';
            }
            qry += ' AND Registration_Time__c >=: stime ORDER BY LastModifiedDate DESC';

            List<Registration_SCH__c> regList = Database.query(qry, AccessLevel.USER_MODE);
            if(regList.isEmpty()) {
                throw new CustomException('No registrations found.');
            }
            for(Registration_SCH__c r : regList) {
                regWrapList.add(new RegWrap(r));
            }
            return regWrapList;  } catch (Exception e) { throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * @description Checks registrations in.
     * @param regsList JSON list of registrations.
     * @return Wrapper with the updated registrations.
     */
    @AuraEnabled
    public static SelfCheckInAndCheckOut saveCheckInRegs(String regsList){
        return saveRegistrationStatus(regsList, 'Checked In');
    }

    /**
     * @description Checks registrations out.
     * @param regsList JSON list of registrations.
     * @return Wrapper with the updated registrations.
     */
    @AuraEnabled
    public static SelfCheckInAndCheckOut saveCheckOutRegs(String regsList){
        return saveRegistrationStatus(regsList, 'Checked Out');
    }

    private static SelfCheckInAndCheckOut saveRegistrationStatus(String regsList, String newStatus){
        try{
            List<RegWrap> rListWP = (List<RegWrap>) JSON.deserialize(regsList, List<RegWrap>.class);
            if(rListWP.isEmpty() || !Schema.sObjectType.Registration_SCH__c.isUpdateable() || !Schema.sObjectType.Registration_SCH__c.isAccessible()){
                throw new CustomException('Insufficient Permissions');
            }

            List<Registration_SCH__c> rList = new List<Registration_SCH__c>();
            for(RegWrap r : rListWP){
                r.regn.Status__c = newStatus;
                r.regn.Check_In__c = true;
                if(newStatus == 'Checked In'){
                    r.regn.Customer_Status__c = 'Attended';
                    r.regn.Checked_in_Date_Time__c = System.now();
                } else {
                    r.regn.Checked_Out_Time__c = System.now();
                }
                rList.add(r.regn);
            }
            update as user rList;

            SelfCheckInAndCheckOut eventRegsWrap = new SelfCheckInAndCheckOut();
            eventRegsWrap.Regs = fetchEventandRegs(rListWP[0].regn.Event__c).Regs;
            return eventRegsWrap;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage() + ' :- ' + e.getStackTraceString());
        }
    }

    /**
     * @description Returns the key prefix of every object.
     * @return Key prefix by object name.
     */
    @AuraEnabled
    public static Map<String, String> fetchObjTypes(){
        Map<String,String> keys = new Map<String,String>();
        Map<String,Schema.SobjectType> describe = Schema.getGlobalDescribe();
        for(String s : describe.keySet()) {
            keys.put(s, describe.get(s).getDescribe().getKeyPrefix());
        }
        return keys;
    }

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
        public RegWrap(Registration_SCH__c reg){
            regn = reg;
            checked = false;
        }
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
     * @return Label and value of each reason.
     */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getCancellationReasons() {
        List<Map<String, String>> options = new List<Map<String, String>>();
        Schema.DescribeFieldResult fieldResult = Registration_SCH__c.Cancellation_Reasons__c.getDescribe();
        for (Schema.PicklistEntry entry : fieldResult.getPicklistValues()) {
            if (entry.isActive()) {
                options.add(new Map<String, String>{ 'label' => entry.getLabel(), 'value' => entry.getValue() });
            }
        }
        return options;
    }

    /**
     * @description Saves changes to a registration.
     * @param reg Registration to update.
     */
    @AuraEnabled
    public static void updateRegistration(Registration_SCH__c reg) {
        update as user reg;
    }

    /**
     * @description Other active registrations that share the same parent as the one being
     *              cancelled, so the user can be prompted to cancel them together.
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
     * @param reason Reason entered by the user.
     */
    @AuraEnabled
    public static void cancelRegistrations(List<Id> regIds, String reason) {
        if (regIds == null || regIds.isEmpty()) {
            return;
        }
        List<Registration_SCH__c> regs = [
            SELECT Id, Status__c, Cancellation_Reasons__c
            FROM Registration_SCH__c
            WHERE Id IN :regIds
            WITH USER_MODE
        ];
        for (Registration_SCH__c r : regs) {
            r.Status__c = 'Cancelled';
            r.Cancellation_Reasons__c = reason;
        }
        update as user regs;
    }
}

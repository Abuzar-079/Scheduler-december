/**
 * @description Server side of the event booking screen. The work is done in
 * EventCatalogService, EventDetailService, EventScheduleService, EventSeatingService,
 * BookingContactService and EventBookingService, which read and save in user mode.
 */
public with sharing class EventBooking_Sch {

    /**
     * @description Raised when a booking cannot be completed.
     */
    public class CustomArshadException extends Exception {}

    /**
     * @description Returns the bookable events, grouped by week.
     * @param eventName Text to match in the event name.
     * @param eventLocation Location to filter by.
     * @param eventType Event type to filter by.
     * @return Events of today, this week, next week and later.
     */
    @AuraEnabled
    public static EventsWrapper fetchEventList(String eventName, String eventLocation, String eventType) {
        try {
            return EventCatalogService.getBookableEvents(eventName, eventLocation, eventType);
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    /**
     * @description Loads the agenda, sponsors, speakers, location and questions of an event.
     * @param eventId Id of the event.
     * @param zoneId Id of the event zone, or blank for all zones.
     * @param locId Id of the location, or blank.
     * @return Event details.
     */
    @AuraEnabled
    public static EventDetailService.EventDetails getEventDetail(String eventId, String zoneId, String locId) {
        try {
            return EventDetailService.getDetails(eventId, zoneId, locId);
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    /**
     * @description Builds the calendar of available days and slots of an event.
     * @param eventId Id of the event.
     * @param regId Id of the registration being changed, or blank for a new booking.
     * @return Container with the available days.
     */
    @AuraEnabled
    public static Container getAllDaysCon(String eventId, String regId) {
        try {
            return EventScheduleService.getSchedule(eventId, regId);
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    /**
     * @description Finds contacts by name, email or mobile phone.
     * @param searchString Text to search for.
     * @return Up to five matching contacts.
     */
    @AuraEnabled
    public static List<RecordWrp> getSearchRecords(String searchString) {
        try {
            return BookingContactService.search(searchString);
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    /**
     * @description Returns a contact and the contacts that report to it.
     * @param parentContactId Id of the parent contact.
     * @return The contact and its family members.
     */
    @AuraEnabled
    public static List<RecordWrp> getParentAndChildContacts(String parentContactId) {
        try {
            return BookingContactService.getFamily(parentContactId);
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    /**
     * @description Creates the registrations of one or more booking groups.
     * @param bookingGroupsJson JSON list of booking groups.
     * @return Created registrations.
     */
    @AuraEnabled
    public static ResultWrapper createEventBookings(String bookingGroupsJson) {
        try {
            return EventBookingService.createFromScreen(bookingGroupsJson);
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    /**
     * @description Returns the seating layout of an event or zone and the seats already booked.
     * @param eventId Id of the event.
     * @param eventZoneId Id of the event zone, or null for the event itself.
     * @return Seating details.
     */
    @AuraEnabled(cacheable=true)
    public static SeatingDetails getEventSeatingDetails(Id eventId, Id eventZoneId) {
        try {
            return EventSeatingService.getDetails(eventId, eventZoneId);
        } catch (Exception error) {
            throw toAuraError(error);
        }
    }

    private static AuraHandledException toAuraError(Exception error) {
        AuraHandledException auraError = new AuraHandledException(error.getMessage());
        auraError.setMessage(error.getMessage());
        return auraError;
    }

    /**
     * @description Calendar of an event for the booking screen.
     */
    public class Container {
        /**
         * @description Event record.
         */
        @AuraEnabled public Event__c event { get; set; }
        /**
         * @description Contact of the portal user, if any.
         */
        @AuraEnabled public Contact contact { get; set; }
        /**
         * @description Registration being changed, if any.
         */
        @AuraEnabled public Registration_SCH__c registration { get; set; }
        /**
         * @description Days of the booking calendar.
         */
        @AuraEnabled public List<DateColumn> dateColumnList { get; set; }
        /**
         * @description Message shown when no day can be booked.
         */
        @AuraEnabled public String errMsg { get; set; }
        /**
         * @description True when the user is a portal user.
         */
        @AuraEnabled public Boolean portalUser;

        /**
         * @description Sets the default values.
         */
        public Container() {
            event = new Event__c();
            contact = new Contact();
            registration = new Registration_SCH__c();
            dateColumnList = new List<DateColumn>();
            errMsg = '';
            portalUser = false;
        }
    }

    /**
     * @description One bookable day of the calendar.
     */
    public class DateColumn {
        /**
         * @description Event record.
         */
        @AuraEnabled public Event__c event { get; set; }
        /**
         * @description Event zone, or null when the event has no zones.
         */
        @AuraEnabled public Event_Zone__c zone { get; set; }
        /**
         * @description Date of the day.
         */
        @AuraEnabled public Date availableDate { get; set; }
        /**
         * @description Start of the slot.
         */
        @AuraEnabled public DateTime availableDate1 { get; set; }
        /**
         * @description End of the event or zone.
         */
        @AuraEnabled public DateTime availableDate2 { get; set; }
        /**
         * @description End of the slot.
         */
        @AuraEnabled public DateTime availableDate3 { get; set; }
        /**
         * @description Date and times of the slot as text.
         */
        @AuraEnabled public String duration { get; set; }
        /**
         * @description Date of the slot as text.
         */
        @AuraEnabled public String duration1 { get; set; }
        /**
         * @description Times of the slot as text.
         */
        @AuraEnabled public String duration2 { get; set; }
        /**
         * @description 'No' for a day with slots.
         */
        @AuraEnabled public String isBlank { get; set; }
        /**
         * @description Date and time as text.
         */
        @AuraEnabled public String storeDT { get; set; }
        /**
         * @description Number of booked seats.
         */
        @AuraEnabled public Integer bookedQuantity { get; set; }
        /**
         * @description Number of free seats.
         */
        @AuraEnabled public Integer availableQuantity { get; set; }
        /**
         * @description True when the slot is selected.
         */
        @AuraEnabled public Boolean isSelect;

        /**
         * @description Sets the default values.
         */
        public DateColumn() {
            isSelect = false;
        }

        /**
         * @description Sets the slot times for one day of a recurring event or zone.
         * @param startTime Start of the event or zone.
         * @param endTime End of the event or zone.
         * @param dayOffset Days between the start and this slot.
         */
        public void setTimes(DateTime startTime, DateTime endTime, Integer dayOffset) {
            DateTime slotStart = startTime.addDays(dayOffset);
            duration = slotStart.format('d MMMM yyyy (EEEE) - hh:mm a') + endTime.addDays(dayOffset).format(' - hh:mm a');
            duration1 = slotStart.format('EEEE MMMM d yyyy');
            duration2 = startTime.format('hh:mm a') + endTime.format(' - hh:mm a');
            availableDate1 = slotStart;
            availableDate2 = endTime;
            availableDate3 = DateTime.newInstance(slotStart.year(), slotStart.month(), slotStart.day(), endTime.hour(), endTime.minute(), endTime.second());
        }
    }

    /**
     * @description A contact offered in the booking screen.
     */
    public class RecordWrp {
        /**
         * @description Id of the contact.
         */
        @AuraEnabled public String id { get; set; }
        /**
         * @description Name of the contact.
         */
        @AuraEnabled public String name { get; set; }
        /**
         * @description Email of the contact.
         */
        @AuraEnabled public String email { get; set; }
        /**
         * @description Phone of the contact.
         */
        @AuraEnabled public String phone { get; set; }
        /**
         * @description Relationship to the searched contact.
         */
        @AuraEnabled public String family { get; set; }

        /**
         * @description Creates an empty row.
         */
        public RecordWrp() {
            id = '';
            name = '';
            email = '';
            phone = '';
            family = '';
        }
    }

    /**
     * @description One booking: the main registration and the registrations of the people booked with it.
     */
    public class BookingGroup {
        /**
         * @description Main registration.
         */
        public Registration_SCH__c parent;
        /**
         * @description Registrations of the additional attendees.
         */
        public List<Registration_SCH__c> children;
    }

    /**
     * @description Registrations created by a booking.
     */
    public class ResultWrapper {
        /**
         * @description Main registrations.
         */
        @AuraEnabled public List<Registration_SCH__c> parentRegs { get; set; }
        /**
         * @description Registrations of the additional attendees.
         */
        @AuraEnabled public List<Registration_SCH__c> childRegs { get; set; }
        /**
         * @description All created registrations.
         */
        @AuraEnabled public List<Registration_SCH__c> resultRegs { get; set; }

        /**
         * @description Sets the default values.
         */
        public ResultWrapper() {
            parentRegs = new List<Registration_SCH__c>();
            childRegs = new List<Registration_SCH__c>();
            resultRegs = new List<Registration_SCH__c>();
        }
    }

    /**
     * @description Bookable events, grouped by week.
     */
    public class EventsWrapper {
        /**
         * @description All bookable events.
         */
        @AuraEnabled public List<EventWrap> evtList { get; set; }
        /**
         * @description Events running today.
         */
        @AuraEnabled public List<EventWrap> todaysEvtList { get; set; }
        /**
         * @description Events ending this week.
         */
        @AuraEnabled public List<EventWrap> thisWeeksEvtList { get; set; }
        /**
         * @description Events ending next week.
         */
        @AuraEnabled public List<EventWrap> nextWeeksEvtList { get; set; }
        /**
         * @description Events ending later.
         */
        @AuraEnabled public List<EventWrap> futureEvtList { get; set; }
        /**
         * @description Number of events running today.
         */
        @AuraEnabled public Integer todaysEvents { get; set; }
        /**
         * @description Number of events ending this week.
         */
        @AuraEnabled public Integer thisWeeksEvents { get; set; }
        /**
         * @description Number of events ending next week.
         */
        @AuraEnabled public Integer nextWeeksEvents { get; set; }
        /**
         * @description Number of events ending later.
         */
        @AuraEnabled public Integer futureEvents { get; set; }

        /**
         * @description Sets the default values.
         */
        public EventsWrapper() {
            evtList = new List<EventWrap>();
            todaysEvtList = new List<EventWrap>();
            thisWeeksEvtList = new List<EventWrap>();
            nextWeeksEvtList = new List<EventWrap>();
            futureEvtList = new List<EventWrap>();
            todaysEvents = 0;
            thisWeeksEvents = 0;
            nextWeeksEvents = 0;
            futureEvents = 0;
        }
    }

    /**
     * @description An event with its week days.
     */
    public class EventWrap {
        /**
         * @description Event record.
         */
        @AuraEnabled public Event__c evt { get; set; }
        /**
         * @description Week days on which the event runs.
         */
        @AuraEnabled public List<String> evtWeekDays { get; set; }

        /**
         * @description Sets the default values.
         */
        public EventWrap() {
            evt = new Event__c();
            evtWeekDays = new List<String>();
        }
    }

    /**
     * @description Seating layout and booked seats of an event or zone.
     */
    public class SeatingDetails {
        /**
         * @description Layout of the seating plan as JSON.
         */
        @AuraEnabled public String layoutJson { get; set; }
        /**
         * @description Seats already booked.
         */
        @AuraEnabled public List<String> bookedSeats { get; set; }
        /**
         * @description True when the event-level plan applies to all zones.
         */
        @AuraEnabled public Boolean isPrimary;

        /**
         * @description Sets the default values.
         */
        public SeatingDetails() {
            bookedSeats = new List<String>();
            isPrimary = false;
        }
    }
}

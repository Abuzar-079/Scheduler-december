/**
 * @description Works out the bookable days of an event or event zone: every day from the start to the
 * end that is today or later and falls on one of the event's week days.
 */
public with sharing class EventScheduleDays {

    private static final List<String> DAY_NAMES = new List<String>{
        'Saturday', 'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'
    };

    /**
     * @description Period, week days and capacity of an event, or of one of its zones.
     */
    public class DayRange {
        private Event__c event;
        private Event_Zone__c zone;
        private Set<String> weekDays;

        /**
         * @description Creates the range of an event.
         * @param event Event record.
         * @param weekDays Short names of the week days on which the event runs, such as 'Mon'.
         */
        public DayRange(Event__c event, Set<String> weekDays) {
            this.event = event;
            this.weekDays = weekDays;
        }

        /**
         * @description Uses the period and capacity of a zone of the event.
         * @param zone Event zone.
         * @return This range.
         */
        public DayRange withZone(Event_Zone__c zone) {
            this.zone = zone;
            return this;
        }

        /**
         * @description Returns the start of the zone, or of the event.
         * @return Start date and time.
         */
        public DateTime startTime() {
            return zone == null ? event.Start_Date__c : zone.Start_Date__c;
        }

        /**
         * @description Returns the end of the zone, or of the event.
         * @return End date and time.
         */
        public DateTime endTime() {
            return zone == null ? event.End_Date__c : zone.End_Date__c;
        }

        /**
         * @description Returns the free places of the zone, or of the event.
         * @return Number of free places.
         */
        public Decimal capacity() {
            return zone == null ? event.Available_Registrations__c : zone.Available_Registrations__c;
        }

        /**
         * @description Tells whether the event runs on a week day.
         * @param dayName Short name of the week day, such as 'Mon'.
         * @return True when the event runs on that day.
         */
        public Boolean runsOn(String dayName) {
            return weekDays.contains(dayName);
        }
    }

    /**
     * @description Returns the bookable days of an event without zones. A registration counts as
     * booked on every day from its start to its end.
     * @param range Range of the event.
     * @param registrations Registrations of the event.
     * @return Bookable days.
     */
    public static List<EventBooking_Sch.DateColumn> forEvent(DayRange range, List<Registration_SCH__c> registrations) {
        List<EventBooking_Sch.DateColumn> days = new List<EventBooking_Sch.DateColumn>();
        for (Integer offset : getBookableOffsets(range)) {
            EventBooking_Sch.DateColumn day = newDay(range, offset, days.size() + 1);
            day.bookedQuantity = countBookingsOn(registrations, day.availableDate);
            days.add(day);
        }
        return days;
    }

    /**
     * @description Returns the bookable days of an event zone. Every timed registration of the zone
     * counts as booked on each day.
     * @param range Range of the zone.
     * @param registrations Registrations of the zone, or null when it has none.
     * @return Bookable days.
     */
    public static List<EventBooking_Sch.DateColumn> forZone(DayRange range, List<Registration_SCH__c> registrations) {
        Integer booked = countBookings(registrations);
        List<EventBooking_Sch.DateColumn> days = new List<EventBooking_Sch.DateColumn>();
        for (Integer offset : getBookableOffsets(range)) {
            EventBooking_Sch.DateColumn day = newDay(range, offset, days.size() + 1);
            day.zone = range.zone;
            day.bookedQuantity = booked;
            days.add(day);
        }
        return days;
    }

    /**
     * @description Returns the short English day name of a date.
     * @param day Date to evaluate.
     * @return Day name such as 'Mon'.
     */
    public static String getDayName(Date day) {
        return DAY_NAMES.get(Math.mod(Date.newInstance(1, 1, 1).daysBetween(day), 7)).substring(0, 3);
    }

    private static List<Integer> getBookableOffsets(DayRange range) {
        List<Integer> offsets = new List<Integer>();
        DateTime startTime = range.startTime();
        Integer length = startTime.date().daysBetween(range.endTime().date());
        Date today = System.now().date();
        for (Integer offset = 0; offset <= length; offset++) {
            Date day = startTime.addDays(offset).date();
            if (day >= today && range.runsOn(getDayName(day))) {
                offsets.add(offset);
            }
        }
        return offsets;
    }

    private static EventBooking_Sch.DateColumn newDay(DayRange range, Integer offset, Integer position) {
        DateTime startTime = range.startTime();
        Decimal capacity = range.capacity();
        EventBooking_Sch.DateColumn day = new EventBooking_Sch.DateColumn();
        day.event = range.event;
        day.availableDate = startTime.date().addDays(offset);
        day.setTimes(startTime, range.endTime(), offset);
        day.isBlank = 'No';
        day.storeDT = String.valueOf(startTime.addDays(position));
        day.availableQuantity = capacity > 0 ? Integer.valueOf(capacity) : 0;
        day.bookedQuantity = 0;
        return day;
    }

    private static Integer countBookings(List<Registration_SCH__c> registrations) {
        Integer booked = 0;
        for (Registration_SCH__c registration : registrations == null ? new List<Registration_SCH__c>() : registrations) {
            if (registration.Registration_Time__c != null && registration.End_Time__c != null) {
                booked++;
            }
        }
        return booked;
    }

    private static Integer countBookingsOn(List<Registration_SCH__c> registrations, Date day) {
        Integer booked = 0;
        for (Registration_SCH__c registration : registrations) {
            if (registration.Registration_Time__c != null && registration.End_Time__c != null
                && registration.Registration_Time__c.date() <= day && registration.End_Time__c.date() >= day) {
                booked++;
            }
        }
        return booked;
    }
}

import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
// EventBooking_Sch Apex
import getEventList from '@salesforce/apex/EventBooking_Sch.fetchEventList';
import getAllDaysCon from '@salesforce/apex/EventBooking_Sch.getAllDaysCon';
import getEventDetail from '@salesforce/apex/EventBooking_Sch.getEventDetail';
import createEventBookings from '@salesforce/apex/EventBooking_Sch.createEventBookings';
import getSearchRecords from '@salesforce/apex/EventBooking_Sch.getSearchRecords';
import getParentAndChildContacts from '@salesforce/apex/EventBooking_Sch.getParentAndChildContacts';
import getEventSeatingDetails from '@salesforce/apex/EventBooking_Sch.getEventSeatingDetails';
import getUpdateReg from '@salesforce/apex/EventBooking_Sch.getUpdateReg';
// SelfCheckInAndCheckOut Apex
import fetchActiveEvents from '@salesforce/apex/SelfCheckInAndCheckOut.fetchActiveEvents';
import fetchEventandRegs from '@salesforce/apex/SelfCheckInAndCheckOut.fetchEventandRegs';
import fetchSearchRegs from '@salesforce/apex/SelfCheckInAndCheckOut.fetchSearchRegs';
import saveCheckInRegs from '@salesforce/apex/SelfCheckInAndCheckOut.save_CheckInRegs';
import saveCheckOutRegs from '@salesforce/apex/SelfCheckInAndCheckOut.save_CheckOutRegs';
// ClientRegistration Apex (Attendance & Client Intake)
import getAttendanceEvents from '@salesforce/apex/ClientRegistration.getEvents';
import getRegistrations from '@salesforce/apex/ClientRegistration.getRegistrations';
import getAttendanceForDate from '@salesforce/apex/ClientRegistration.getAttendanceForDate';
import saveAttendance from '@salesforce/apex/ClientRegistration.saveAttendance';
import getWeeklyAttendanceSummary from '@salesforce/apex/ClientRegistration.getWeeklyAttendanceSummary';
import getAttendanceForDateRange from '@salesforce/apex/ClientRegistration.getAttendanceForDateRange';
import generateCheckinToken from '@salesforce/apex/ClientRegistration.generateCheckinToken';
import getAllInitDetails from '@salesforce/apex/ClientRegistration.getAllInitDetails';
import getAllContactDetailsEO from '@salesforce/apex/ClientRegistration.getContactDetailsEO';
import getSearchRecordEO from '@salesforce/apex/ClientRegistration.getSearchRecord';
import SaveRecordsEO from '@salesforce/apex/ClientRegistration.SaveContactsEO';
import getConsentSettings from '@salesforce/apex/ClientRegistration.getConsentSettings';

import {
    getEventInitials,
    getEventBadgeStyle,
    getEventStripeStyle,
    extractErrorMessage,
    formatTimeDisplay,
    formatDateDisplay,
    formatDateTimeDisplay,
    formatCurrency,
    formatLocationAddress,
    toIsoDate,
    normalizeWeekDays,
    buildCalendarMonth,
    parseSeatingLayout,
    autoPickSeats,
    buildQrSvgDataUri,
    buildCsvContent,
    buildBookingIcsContent,
    triggerTextDownload
} from './eventBookingUtils';
import { createEventBookingAxo } from './eventBookingAxo';

const SAVED_EVENTS_STORAGE_KEY = 'axolt.eventBookingNextGen.savedIds';
const DAY_NAMES = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const emptyClient = () => ({
    isOrganization: false,
    Account: { Name: '' },
    Contact: { FirstName: '', LastName: '', Phone: '', Email: '', MobilePhone: '', Relationship__c: '', Is_Adult__c: false },
    isNew: true,
    Day: '',
    Month: '',
    Year: '',
    hasSignedConsent: false
});

let intakeChildCounter = 0;
const newIntakeChild = () => {
    intakeChildCounter += 1;
    return { key: `child-${intakeChildCounter}-${Date.now()}`, data: emptyClient(), contactId: '' };
};

export default class EventBookingNextGen extends LightningElement {
    @api recordId;

    @track activeTab = 'discover'; // discover | desk | attendance | clients
    @track activeKpiFilter = '';
    @track isLoading = false;
    @track bannerError = '';

    // ---- Discover Catalog ----
    @track allEvents = [];
    @track todaysEventsList = [];
    @track thisWeeksEventsList = [];
    @track nextWeeksEventsList = [];
    @track futureEventsList = [];
    @track todaysEventsCount = 0;
    @track thisWeeksEventsCount = 0;
    @track nextWeeksEventsCount = 0;
    @track futureEventsCount = 0;

    @track discoverPeriod = 'all';
    @track quickFilter = 'all';
    @track viewMode = 'grid';
    @track showFilterDrawer = false;
    @track filterName = '';
    @track filterLocation = '';
    @track filterType = '';
    @track savedEventIds = [];
    @track calYear = new Date().getFullYear();
    @track calMonth = new Date().getMonth();

    // ---- Booking Wizard ----
    @track activeBookingEventId = '';
    @track selectedEventRecord = {};
    @track bookingStep = 'step1';
    @track scheduleSlots = [];
    @track scheduleErrMsg = '';
    @track selectedZoneLocationId = '';
    @track detailSubTab = 'agenda';
    @track agendaList = [];
    @track speakerList = [];
    @track sponsorList = [];
    @track faqList = [];
    @track venueLocation = null;

    @track isSeatingEnabled = false;
    @track seatingLayoutJson = '';
    @track bookedSeats = [];
    @track selectedSeats = [];
    @track searchClientString = '';
    @track clientSearchResults = [];
    @track showSearchDropdown = false;
    @track selectedContactList = [];
    @track regQuantity = 1;
    @track guestFirstName = '';
    @track guestLastName = '';
    @track guestEmail = '';
    @track guestPhone = '';
    @track additionalAttendees = [];
    @track showQuickClientModal = false;
    @track resultRegs = [];
    @track primaryResultRegId = '';
    @track primaryResultRegName = '';

    // ---- Desk Check-In / Out ----
    @track deskActiveEvents = [];
    @track deskSelectedEvent = {};
    @track deskSelectedEventId = '';
    @track deskAllWraps = [];
    @track deskStatusFilter = 'all';
    @track deskSearchText = '';
    @track deskSelectedIds = [];
    @track deskPassPreviewRow = null;
    @track deskCancelRow = null;
    _deskLoaded = false;

    // ---- Attendance & Weekly QR ----
    @track attEvents = [];
    @track attSelectedEventId = '';
    @track attSelectedDate = toIsoDate(new Date());
    @track attSubTab = 'roster';
    @track attRows = [];
    @track attSnapshot = [];
    @track attSearchTerm = '';
    @track attIsDirty = false;
    @track attDashWeekStart = null;
    @track attDashboardDays = [];
    @track attWeekTotals = { present: 0, late: 0, absent: 0, unmarked: 0 };
    @track attCheckinToken = '';

    // ---- Client Intake ----
    @track intakeParent = emptyClient();
    @track intakeChildren = [];
    @track intakeParentId = '';
    @track intakeSearchStr = '';
    @track intakeSearchResults = [];
    @track intakeShowSearch = false;
    @track intakeRelOptions = [];
    @track intakeDayOptions = [];
    @track intakeMonthOptions = [];
    @track intakeYearOptions = [];
    @track intakeRequireConsent = false;
    @track intakeConsentMessage = '';
    @track intakeConsentAccepted = false;
    _intakeInitLoaded = false;

    _searchDebounce;
    _deskSearchTimer;
    _axoEngineInstance;
    @track showAssistantDrawer = false;
    @track assistantPrompt = '';
    @track assistantMessages = [];

    connectedCallback() {
        this.attDashWeekStart = this.getMondayOf(new Date());
        this.loadSavedIdsFromStorage();
        this.fetchCatalog();
        if (this.recordId) {
            this.openEventBookingFlow(this.recordId);
        }
    }

    disconnectedCallback() {
        clearTimeout(this._searchDebounce);
        clearTimeout(this._deskSearchTimer);
    }

    @wire(getAttendanceEvents)
    wiredAttEvents({ data }) {
        if (data) {
            this.attEvents = data;
            if (!this.attSelectedEventId && data.length > 0) {
                this.attSelectedEventId = data[0].Id;
            }
        }
    }

    loadSavedIdsFromStorage() {
        try {
            const raw = window.localStorage.getItem(SAVED_EVENTS_STORAGE_KEY);
            const parsed = raw ? JSON.parse(raw) : [];
            if (Array.isArray(parsed)) {
                this.savedEventIds = parsed;
            }
        } catch (e) {
            this.savedEventIds = [];
        }
    }

    persistSavedIds() {
        try {
            window.localStorage.setItem(SAVED_EVENTS_STORAGE_KEY, JSON.stringify(this.savedEventIds));
        } catch (e) {
            // Ignored cleanly
        }
    }

    /* ================= CATALOG & BOOKING LOGIC ================= */

    async fetchCatalog() {
        this.isLoading = true;
        this.bannerError = '';
        try {
            const res = await getEventList({
                eventName: this.filterName || '',
                eventLocation: this.filterLocation || '',
                eventType: this.filterType || ''
            });
            this.allEvents = res?.EvtList || [];
            this.todaysEventsList = res?.todaysEvtList || [];
            this.thisWeeksEventsList = res?.thisWeeksEvtList || [];
            this.nextWeeksEventsList = res?.nextWeeksEvtList || [];
            this.futureEventsList = res?.futureEvtList || [];
            this.todaysEventsCount = res?.todaysEvents || this.todaysEventsList.length;
            this.thisWeeksEventsCount = res?.thisWeeksEvents || this.thisWeeksEventsList.length;
            this.nextWeeksEventsCount = res?.nextWeeksEvents || this.nextWeeksEventsList.length;
            this.futureEventsCount = res?.futureEvents || this.futureEventsList.length;
        } catch (err) {
            this.bannerError = extractErrorMessage(err);
        } finally {
            this.isLoading = false;
        }
    }

    async openEventBookingFlow(eventId) {
        if (!eventId) {
            return;
        }
        this.isLoading = true;
        this.bannerError = '';
        this.activeTab = 'discover';
        this.activeBookingEventId = eventId;
        this.bookingStep = 'step1';
        this.resetBookingSelections();

        try {
            const [daysRes, detailRes] = await Promise.all([
                getAllDaysCon({ EventId: eventId, RegId: '' }),
                getEventDetail({ eventId, zoneId: '', LocId: '' })
            ]);
            this.selectedEventRecord = daysRes?.Event || this.findCatalogEventById(eventId) || {};
            this.scheduleErrMsg = daysRes?.errMsg || '';
            this.scheduleSlots = (daysRes?.DateColumnList || []).map((dc, idx) => this.decorateScheduleSlot(dc, idx));
            this.agendaList = (detailRes?.agendaList || []).map((ag) => ({
                ...ag,
                SpeakerName: ag.Speaker__r?.Name || '',
                formattedTime: `${formatTimeDisplay(ag.Start_Time__c)} – ${formatTimeDisplay(ag.End_Time__c)}`
            }));
            this.speakerList = (detailRes?.speakerList || []).map((sp) => ({
                ...sp,
                initials: getEventInitials(sp.Name)
            }));
            this.sponsorList = (detailRes?.sponsorshipList || []).map((s) => ({
                ...s,
                sponsorName: s.Sponsor_Account__r?.Name || s.Name || 'Sponsor'
            }));
            this.faqList = detailRes?.faqList || [];
            this.venueLocation = detailRes?.Location || null;
        } catch (err) {
            this.bannerError = extractErrorMessage(err);
        } finally {
            this.isLoading = false;
        }
    }

    findCatalogEventById(id) {
        const found = (this.allEvents || []).find((w) => (w.EVT?.Id || w.Id) === id);
        return found ? found.EVT || found : null;
    }

    decorateScheduleSlot(dc, idx) {
        const zoneId = dc.Zone?.Id || 'primary';
        const avail = Number(dc.AvailableQuantity || 0);
        const allowWaitlist = Boolean(dc.Zone?.Allow_Waiting_List__c || this.selectedEventRecord?.Allow_Waiting_List__c);
        return {
            key: `${zoneId}-${dc.availableDate || idx}-${idx}`,
            raw: dc,
            selected: false,
            zoneId: dc.Zone?.Id || null,
            zoneName: dc.Zone?.Name || '',
            locationId: dc.Zone?.Event_Zone_Location__c || dc.Event?.Event_Location__c || '',
            locationName: dc.Zone?.Event_Zone_Location__r?.Name || dc.Event?.Event_Location__r?.Name || '',
            dateLabel: dc.duration1 || formatDateDisplay(dc.availableDate),
            timeLabel: dc.duration2 || `${formatTimeDisplay(dc.AvailableDate1)} – ${formatTimeDisplay(dc.AvailableDate3)}`,
            availableQty: avail,
            allowWaitlist,
            availLabel: avail > 0 ? `${avail} spots left` : allowWaitlist ? 'Waitlist' : 'Full',
            availPillClass: `pill ${avail > 0 ? 'pill-ok' : allowWaitlist ? 'pill-warn' : 'pill-bad'}`,
            ariaLabel: `Select schedule ${dc.duration1 || idx}`,
            cardClass: 'slot-row'
        };
    }

    resetBookingSelections() {
        this.selectedZoneLocationId = '';
        this.isSeatingEnabled = false;
        this.seatingLayoutJson = '';
        this.bookedSeats = [];
        this.selectedSeats = [];
        this.searchClientString = '';
        this.clientSearchResults = [];
        this.showSearchDropdown = false;
        this.selectedContactList = [];
        this.regQuantity = 1;
        this.guestFirstName = '';
        this.guestLastName = '';
        this.guestEmail = '';
        this.guestPhone = '';
        this.additionalAttendees = [];
        this.resultRegs = [];
        this.primaryResultRegId = '';
        this.primaryResultRegName = '';
    }

    /* ================= ASK AXO ENGINE ================= */

    get axoSuggestions() {
        return [
            { label: 'Upcoming open events', prompt: 'Show upcoming events with open spots' },
            { label: 'Free admission events', prompt: 'Which free events can we book today?' },
            { label: 'Check total capacity', prompt: 'Check open seat capacity across events' },
            { label: 'Desk & attendance summary', prompt: 'Summarise desk check-ins and attendance rate' }
        ];
    }

    get axoEngine() {
        if (!this._axoEngineInstance) {
            this._axoEngineInstance = createEventBookingAxo({
                getContext: () => ({
                    allEvents: this.allEvents,
                    todaysCount: this.todaysEventsCount,
                    thisWeeksCount: this.thisWeeksEventsCount,
                    deskStats: {
                        checkedIn: this.deskCheckedInCount,
                        booked: this.deskBookedCount,
                        checkedOut: this.deskCheckedOutCount
                    },
                    attendanceStats: {
                        present: this.attPresentCount,
                        late: this.attLateCount,
                        absent: this.attAbsentCount,
                        rate: this.attRatePct
                    }
                }),
                onAction: (actionId) => this.handleAxoAction(actionId)
            });
        }
        return this._axoEngineInstance;
    }

    handleAxoAction(actionId) {
        if (actionId.startsWith('book:')) {
            this.showAssistantDrawer = false;
            this.openEventBookingFlow(actionId.slice(5));
        } else if (actionId.startsWith('tab:')) {
            this.showAssistantDrawer = false;
            this.activateTab(actionId.slice(4));
        }
    }

    async handleOpenAssistant() {
        this.showAssistantDrawer = true;
        if (this.assistantMessages.length === 0) {
            await this.submitAssistantPrompt('overview', { echoUser: false });
        }
    }

    handleCloseAssistant() {
        this.showAssistantDrawer = false;
    }

    handleAssistantChip(event) {
        const prompt = event.currentTarget.dataset.prompt;
        if (prompt) {
            this.submitAssistantPrompt(prompt, { echoUser: true });
        }
    }

    handleAssistantInput(event) {
        this.assistantPrompt = event.target.value;
    }

    handleAssistantKeydown(event) {
        if (event.key === 'Enter') {
            event.preventDefault();
            this.handleAssistantSend();
        }
    }

    handleAssistantSend() {
        const text = (this.assistantPrompt || '').trim();
        if (!text) {
            return;
        }
        this.assistantPrompt = '';
        this.submitAssistantPrompt(text, { echoUser: true });
    }

    handleAssistantAction(event) {
        const actionId = event.currentTarget.dataset.actionid;
        if (actionId) {
            this.axoEngine.act(actionId);
        }
    }

    async submitAssistantPrompt(text, { echoUser = true } = {}) {
        const next = [...this.assistantMessages];
        if (echoUser) {
            next.push({
                id: `u-${Date.now()}-${next.length}`,
                isUser: true,
                cssClass: 'copilot-msg msg-user',
                text
            });
        }
        const replies = (await this.axoEngine.respond({ text })) || [];
        replies.forEach((rep, rIdx) => {
            const blocks = (rep.blocks || []).map((b, bIdx) => {
                if (b.kind === 'hero') {
                    return { ...b, key: `blk-${bIdx}`, isHero: true };
                }
                if (b.kind === 'note') {
                    const noteText = (b.parts || []).map((p) => p.t).join(' ');
                    return { key: `blk-${bIdx}`, isNote: true, text: noteText };
                }
                if (b.kind === 'cards') {
                    return {
                        key: `blk-${bIdx}`,
                        isCards: true,
                        items: (b.items || []).map((c) => ({
                            ...c,
                            badgeStyle: getEventBadgeStyle(c.title || c.badge || '')
                        }))
                    };
                }
                if (b.kind === 'list') {
                    return {
                        key: `blk-${bIdx}`,
                        isList: true,
                        items: (b.items || []).map((it) => ({
                            k: it.k,
                            text: (it.parts || []).map((p) => p.t).join(' '),
                            sub: it.sub || ''
                        }))
                    };
                }
                return { key: `blk-${bIdx}` };
            });
            const actions = (rep.actions || []).map((a) => ({
                ...a,
                btnClass: a.primary ? 'btn btn-xs btn-primary' : 'btn btn-xs'
            }));
            next.push({
                id: `b-${Date.now()}-${next.length}-${rIdx}`,
                isUser: false,
                cssClass: 'copilot-msg msg-bot',
                blocks,
                actions,
                hasActions: actions.length > 0
            });
        });
        this.assistantMessages = next;
    }

    /* ================= SHELL GETTERS ================= */

    get totalEventsCount() {
        return (this.allEvents || []).length;
    }
    get totalOpenSpots() {
        return (this.allEvents || []).reduce((sum, w) => sum + Number(w.EVT?.Available_Registrations__c || 0), 0);
    }
    get openEventsCount() {
        return (this.allEvents || []).filter((w) => Number(w.EVT?.Available_Registrations__c || 0) > 0).length;
    }
    get waitlistEnabledCount() {
        return (this.allEvents || []).filter((w) => Boolean(w.EVT?.Allow_Waiting_List__c)).length;
    }

    get deskBookedCount() {
        return this.deskAllWraps.filter((w) => w.regn?.Status__c === 'Booked').length;
    }
    get deskCheckedInCount() {
        return this.deskAllWraps.filter((w) => w.regn?.Status__c === 'Checked In').length;
    }
    get deskCheckedOutCount() {
        return this.deskAllWraps.filter((w) => w.regn?.Status__c === 'Checked Out').length;
    }
    get deskCheckedInDisplay() {
        return this.deskSelectedEventId ? `${this.deskCheckedInCount}` : 'Desk';
    }
    get deskTotalDisplay() {
        return this.deskSelectedEventId ? `${this.deskAllWraps.length}` : 'Live';
    }
    get deskSubLabel() {
        return this.deskSelectedEventId
            ? `${this.deskBookedCount} booked · ${this.deskCheckedOutCount} checked out`
            : 'Open Registrations & Desk to inspect arrivals';
    }

    get attPresentCount() {
        return this.attRows.filter((r) => r.status === 'Present').length;
    }
    get attLateCount() {
        return this.attRows.filter((r) => r.status === 'Late').length;
    }
    get attAbsentCount() {
        return this.attRows.filter((r) => r.status === 'Absent').length;
    }
    get attUnmarkedCount() {
        return this.attRows.filter((r) => !r.status).length;
    }
    get attUnsavedCount() {
        return this.attRows.filter((r) => r.isDirty).length;
    }
    get attRatePct() {
        if (!this.attRows.length) {
            return 0;
        }
        return Math.round(((this.attPresentCount + this.attLateCount) / this.attRows.length) * 100);
    }
    get attendanceRateDisplay() {
        return this.attRows.length ? `${this.attRatePct}%` : '--';
    }
    get attendanceSubLabel() {
        return this.attRows.length
            ? `${this.attPresentCount} present · ${this.attLateCount} late`
            : 'Open Attendance tab to track roster';
    }

    get kpiEventsClass() {
        return `kpi${this.activeKpiFilter === 'events' ? ' active-filter' : ''}`;
    }
    get kpiCapacityClass() {
        return `kpi${this.activeKpiFilter === 'capacity' ? ' active-filter' : ''}`;
    }
    get kpiDeskClass() {
        return `kpi${this.activeKpiFilter === 'desk' ? ' active-filter' : ''}`;
    }
    get kpiAttendanceClass() {
        return `kpi${this.activeKpiFilter === 'attendance' ? ' active-filter' : ''}`;
    }

    get isDiscoverTab() {
        return this.activeTab === 'discover';
    }
    get isDeskTab() {
        return this.activeTab === 'desk';
    }
    get isAttendanceTab() {
        return this.activeTab === 'attendance';
    }
    get isClientsTab() {
        return this.activeTab === 'clients';
    }
    get tabDiscoverClass() {
        return `tab${this.isDiscoverTab ? ' active' : ''}`;
    }
    get tabDeskClass() {
        return `tab${this.isDeskTab ? ' active' : ''}`;
    }
    get tabAttendanceClass() {
        return `tab${this.isAttendanceTab ? ' active' : ''}`;
    }
    get tabClientsClass() {
        return `tab${this.isClientsTab ? ' active' : ''}`;
    }
    get isCatalogView() {
        return !this.activeBookingEventId;
    }
    get disableHeaderExport() {
        if (this.isDeskTab) {
            return !this.hasDeskVisibleRows;
        }
        if (this.isAttendanceTab) {
            return !this.attSelectedEventId;
        }
        return !this.hasFilteredEvents;
    }

    /* ================= DISCOVER CATALOG GETTERS ================= */

    get locationOptions() {
        const seen = new Map();
        (this.allEvents || []).forEach((w) => {
            const loc = w.EVT?.Event_Location__r;
            if (loc?.Id && loc?.Name && !seen.has(loc.Id)) {
                seen.set(loc.Id, { value: loc.Id, label: loc.Name, selected: loc.Id === this.filterLocation });
            }
        });
        return [...seen.values()];
    }

    get eventTypeOptions() {
        const seen = new Set();
        (this.allEvents || []).forEach((w) => {
            if (w.EVT?.Event_Type__c) {
                seen.add(w.EVT.Event_Type__c);
            }
        });
        return [...seen].map((t) => ({ value: t, label: t, selected: t === this.filterType }));
    }

    get periodChips() {
        const defs = [
            { id: 'all', label: 'All Events', count: this.allEvents.length },
            { id: 'today', label: "Today's Events", count: this.todaysEventsList.length },
            { id: 'thisWeek', label: 'This Week', count: this.thisWeeksEventsList.length },
            { id: 'nextWeek', label: 'Next Week', count: this.nextWeeksEventsList.length },
            { id: 'future', label: 'Future Events', count: this.futureEventsList.length }
        ];
        return defs.map((d) => ({ ...d, cssClass: `chip${this.discoverPeriod === d.id ? ' active' : ''}` }));
    }

    get quickAttributeChips() {
        const defs = [
            { id: 'all', label: 'All attributes' },
            { id: 'open', label: 'Spots available' },
            { id: 'free', label: 'Free entry' },
            { id: 'saved', label: `Saved (${this.savedEventIds.length})` }
        ];
        return defs.map((d) => ({ ...d, cssClass: `chip${this.quickFilter === d.id ? ' active' : ''}` }));
    }

    get basePeriodList() {
        switch (this.discoverPeriod) {
            case 'today':
                return this.todaysEventsList;
            case 'thisWeek':
                return this.thisWeeksEventsList;
            case 'nextWeek':
                return this.nextWeeksEventsList;
            case 'future':
                return this.futureEventsList;
            default:
                return this.allEvents;
        }
    }

    get filteredRawEvents() {
        const q = (this.filterName || '').trim().toLowerCase();
        const savedSet = new Set(this.savedEventIds);
        return (this.basePeriodList || []).filter((item) => {
            const evt = item.EVT || item;
            if (!evt || !evt.Id) {
                return false;
            }
            if (this.filterLocation && evt.Event_Location__c !== this.filterLocation) {
                return false;
            }
            if (this.filterType && evt.Event_Type__c !== this.filterType) {
                return false;
            }
            if (this.quickFilter === 'open' && Number(evt.Available_Registrations__c || 0) <= 0) {
                return false;
            }
            if (this.quickFilter === 'free' && Number(evt.Entry_Fee__c || 0) > 0) {
                return false;
            }
            if (this.quickFilter === 'saved' && !savedSet.has(evt.Id)) {
                return false;
            }
            if (q) {
                const hay = `${evt.Name || ''} ${evt.Description__c || ''} ${evt.Event_Location__r?.Name || ''} ${evt.Event_Type__c || ''}`.toLowerCase();
                if (!hay.includes(q)) {
                    return false;
                }
            }
            return true;
        });
    }

    get decoratedEvents() {
        const savedSet = new Set(this.savedEventIds);
        return this.filteredRawEvents.map((item) => {
            const evt = item.EVT || item;
            const initials = getEventInitials(evt.Name);
            const avail = Number(evt.Available_Registrations__c || 0);
            const booked = Number(evt.Booked_Registrations__c || 0);
            const cap = avail + booked;
            const pct = cap > 0 ? Math.min(100, Math.round((booked / cap) * 100)) : 0;
            const isFull = avail <= 0;
            const allowWaitlist = Boolean(evt.Allow_Waiting_List__c);
            const bookingClosed = isFull && !allowWaitlist;
            const saved = savedSet.has(evt.Id);
            const weekDays = normalizeWeekDays(item.evtWeekDays || evt.Week_Days__c);
            const fee = Number(evt.Entry_Fee__c || 0);

            return {
                id: evt.Id,
                name: evt.Name,
                initials,
                initialsTooltip: `${initials} — ${evt.Name}`,
                badgeStyle: getEventBadgeStyle(evt.Name),
                stripeStyle: getEventStripeStyle(evt.Name),
                eventType: evt.Event_Type__c || 'Event',
                isSeatedType: Boolean(evt.Type_Of_Event__c && String(evt.Type_Of_Event__c).toLowerCase().includes('seat')),
                description: evt.Description__c || '',
                shortDesc: evt.Description__c ? evt.Description__c.slice(0, 72) : '',
                dateRangeLabel: `${formatDateDisplay(evt.Start_Date__c)} → ${formatDateDisplay(evt.End_Date__c)}`,
                locationName: evt.Event_Location__r?.Name || 'Location TBD',
                ageRange: evt.Age_Range__c || '',
                weekDays,
                weekDaysText: weekDays.join(', '),
                feeLabel: formatCurrency(fee),
                feePillClass: `pill tabular ${fee === 0 ? 'pill-ok' : 'pill-neutral'}`,
                restrictGuests: evt.Allow_Guest_Registrations__c === false,
                isFull,
                fullStatusLabel: allowWaitlist ? 'Full · Waitlist' : 'Event Full',
                fullStatusPillClass: `pill ${allowWaitlist ? 'pill-warn' : 'pill-bad'}`,
                capacitySummary: cap > 0 ? `${avail} spots left (${booked}/${cap})` : `${avail} spots`,
                capacityPct: pct,
                capacityFillClass: `cap-fill${isFull ? ' full' : pct >= 75 ? ' low' : ''}`,
                capacityBarStyle: `width:${pct}%`,
                footNote: evt.Instant_CheckIn__c ? 'Instant Check-In Enabled' : `${evt.Maximum_Quantity_Select__c || 5} max/booking`,
                bookCtaLabel: isFull ? (allowWaitlist ? 'Join Waitlist' : 'Closed') : 'Book Spot →',
                bookBtnClass: `btn btn-sm ${isFull ? '' : 'btn-primary'}`,
                bookingClosed,
                saveBtnLabel: saved ? '★ Saved' : '☆ Save',
                saveBtnClass: `btn btn-xs ${saved ? 'btn-axo' : ''}`,
                saveBtnTitle: saved ? 'Remove bookmark' : 'Bookmark event'
            };
        });
    }

    get hasFilteredEvents() {
        return this.decoratedEvents.length > 0;
    }
    get isGridView() {
        return this.viewMode === 'grid';
    }
    get isListView() {
        return this.viewMode === 'list';
    }
    get isCalendarView() {
        return this.viewMode === 'calendar';
    }
    get gridViewClass() {
        return this.isGridView ? 'active' : '';
    }
    get listViewClass() {
        return this.isListView ? 'active' : '';
    }
    get calViewClass() {
        return this.isCalendarView ? 'active' : '';
    }
    get filterToggleLabel() {
        return this.showFilterDrawer ? '▲ Hide Scope Filters' : '▼ Scope Filters';
    }
    get calendarDayHeaders() {
        return ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    }
    get calendarModel() {
        return buildCalendarMonth(this.filteredRawEvents, this.calYear, this.calMonth);
    }
    get calendarMonthLabel() {
        return this.calendarModel.monthLabel;
    }
    get calendarCells() {
        return this.calendarModel.cells;
    }

    /* ================= BOOKING WIZARD GETTERS ================= */

    get activeEventInitials() {
        return getEventInitials(this.selectedEventRecord?.Name);
    }
    get activeEventBadgeStyle() {
        return getEventBadgeStyle(this.selectedEventRecord?.Name);
    }
    get activeEventFeeLabel() {
        return formatCurrency(this.selectedEventRecord?.Entry_Fee__c);
    }
    get activeEventLocationLabel() {
        return this.venueLocation?.Name || this.selectedEventRecord?.Event_Location__r?.Name || 'Location TBD';
    }
    get activeEventDateLabel() {
        return this.selectedEventRecord?.Start_Date__c
            ? `${formatDateDisplay(this.selectedEventRecord.Start_Date__c)} → ${formatDateDisplay(this.selectedEventRecord.End_Date__c)}`
            : '';
    }
    get venueAddressText() {
        return formatLocationAddress(this.venueLocation || this.selectedEventRecord?.Event_Location__r);
    }
    get isBookingStep1() {
        return this.bookingStep === 'step1';
    }
    get isBookingStep2() {
        return this.bookingStep === 'step2';
    }
    get isBookingPaymentStep() {
        return this.bookingStep === 'payment';
    }
    get isBookingSuccessStep() {
        return this.bookingStep === 'success';
    }
    get step1Class() {
        return `step${this.isBookingStep1 ? ' active' : ' done'}`;
    }
    get step2Class() {
        return this.isBookingStep2 ? 'step active' : this.isBookingPaymentStep || this.isBookingSuccessStep ? 'step done' : 'step';
    }
    get step3Class() {
        return this.isBookingPaymentStep ? 'step active' : this.isBookingSuccessStep ? 'step done' : 'step';
    }

    get zoneLocationOptions() {
        const map = new Map();
        (this.scheduleSlots || []).forEach((s) => {
            if (s.locationId && s.locationName && !map.has(s.locationId)) {
                map.set(s.locationId, { value: s.locationId, label: s.locationName, selected: s.locationId === this.selectedZoneLocationId });
            }
        });
        return [...map.values()];
    }
    get hasMultipleLocationOptions() {
        return this.zoneLocationOptions.length > 1;
    }
    get filteredScheduleSlots() {
        return !this.selectedZoneLocationId
            ? this.scheduleSlots
            : this.scheduleSlots.filter((s) => s.locationId === this.selectedZoneLocationId);
    }
    get hasFilteredScheduleSlots() {
        return this.filteredScheduleSlots.length > 0;
    }
    get selectedSlots() {
        return this.scheduleSlots.filter((s) => s.selected);
    }
    get selectedSlotsCount() {
        return this.selectedSlots.length;
    }
    get disableStep1Next() {
        return this.selectedSlotsCount === 0 || this.isLoading;
    }

    get isDetailAgenda() {
        return this.detailSubTab === 'agenda';
    }
    get isDetailSpeakers() {
        return this.detailSubTab === 'speakers';
    }
    get isDetailSponsors() {
        return this.detailSubTab === 'sponsors';
    }
    get isDetailFaqs() {
        return this.detailSubTab === 'faqs';
    }
    get detailAgendaTabClass() {
        return `dtab${this.isDetailAgenda ? ' active' : ''}`;
    }
    get detailSpeakersTabClass() {
        return `dtab${this.isDetailSpeakers ? ' active' : ''}`;
    }
    get detailSponsorsTabClass() {
        return `dtab${this.isDetailSponsors ? ' active' : ''}`;
    }
    get detailFaqsTabClass() {
        return `dtab${this.isDetailFaqs ? ' active' : ''}`;
    }
    get hasAgendaList() {
        return this.agendaList.length > 0;
    }
    get hasSpeakerList() {
        return this.speakerList.length > 0;
    }
    get hasSponsorList() {
        return this.sponsorList.length > 0;
    }
    get hasFaqList() {
        return this.faqList.length > 0;
    }

    get parsedSeating() {
        return parseSeatingLayout(this.seatingLayoutJson, this.bookedSeats, this.selectedSeats);
    }
    get seatingRows() {
        return this.parsedSeating.rows;
    }
    get seatingOpenCount() {
        return this.parsedSeating.openSeats;
    }
    get selectedSeatsLabel() {
        return this.selectedSeats.length > 0 ? this.selectedSeats.join(', ') : '';
    }
    get hasSelectedContactList() {
        return this.selectedContactList.length > 0;
    }
    get checkedFamilyContacts() {
        return this.selectedContactList.filter((c) => c.isSelected);
    }
    get noContactsSelected() {
        return this.checkedFamilyContacts.length === 0;
    }
    get allowGuestRegistrations() {
        return this.selectedEventRecord?.Allow_Guest_Registrations__c !== false;
    }
    get showManualGuestSection() {
        return !this.noContactsSelected || this.allowGuestRegistrations;
    }

    get maxQuantityAllowed() {
        const maxSelect = Number(this.selectedEventRecord?.Maximum_Quantity_Select__c || 5);
        const minSlotAvail = this.selectedSlots.reduce((min, s) => (s.availableQty > 0 ? (min === null ? s.availableQty : Math.min(min, s.availableQty)) : min), null);
        return minSlotAvail !== null && minSlotAvail > 0 ? Math.max(1, Math.min(maxSelect, minSlotAvail)) : Math.max(1, maxSelect);
    }

    get quantityOptions() {
        const opts = [];
        for (let i = 1; i <= this.maxQuantityAllowed; i += 1) {
            opts.push({ value: i, label: `${i} Attendee${i > 1 ? 's' : ''}`, selected: i === Number(this.regQuantity) });
        }
        return opts;
    }
    get showQuantityCombo() {
        return !this.isSeatingEnabled && this.quantityOptions.length > 0;
    }
    get hasAdditionalAttendees() {
        return this.additionalAttendees.length > 0;
    }
    get effectiveAttendeeCount() {
        if (this.isSeatingEnabled) {
            return Math.max(this.selectedSeats.length, this.checkedFamilyContacts.length || 1);
        }
        return this.checkedFamilyContacts.length > 0 ? this.checkedFamilyContacts.length : Number(this.regQuantity || 1);
    }
    get estimatedBookingTotalLabel() {
        return formatCurrency(Number(this.selectedEventRecord?.Entry_Fee__c || 0) * this.selectedSlotsCount * this.effectiveAttendeeCount);
    }
    get confirmBookingCtaLabel() {
        return Number(this.selectedEventRecord?.Entry_Fee__c || 0) > 0 ? 'Reserve & Proceed to Payment →' : 'Confirm Booking →';
    }
    get formattedResultRegs() {
        return (this.resultRegs || []).map((r) => ({
            ...r,
            eventName: r.Event__r?.Name || this.selectedEventRecord?.Name || '',
            startTimeFormatted: formatDateTimeDisplay(r.Registration_Time__c),
            zoneName: r.Event_Zone__r?.Name || 'Main Zone',
            locationName: r.Expert_Location__r?.Name || this.activeEventLocationLabel
        }));
    }
    get confirmedPassQrUrl() {
        return buildQrSvgDataUri(`${this.primaryResultRegId}|${this.primaryResultRegName}`);
    }

    /* ================= DESK CHECK-IN / OUT GETTERS & HANDLERS ================= */

    get hasDeskSelectedEvent() {
        return Boolean(this.deskSelectedEventId && this.deskSelectedEvent?.Id);
    }
    get deskEventInitials() {
        return this.hasDeskSelectedEvent ? getEventInitials(this.deskSelectedEvent.Name) : 'DK';
    }
    get deskEventBadgeStyle() {
        return getEventBadgeStyle(this.hasDeskSelectedEvent ? this.deskSelectedEvent.Name : 'Desk');
    }
    get deskEventTitle() {
        return this.hasDeskSelectedEvent ? this.deskSelectedEvent.Name : 'Select an Active Event';
    }
    get deskEventSubtitle() {
        if (!this.hasDeskSelectedEvent) {
            return 'Pick a scheduled event to view registrations, scan QR passes, or check attendees in/out.';
        }
        return `${this.deskSelectedEvent.Event_Location__r?.Name || 'Location TBD'} · ${this.deskAllWraps.length} total registrations`;
    }
    get deskEventOptions() {
        return (this.deskActiveEvents || []).map((e) => ({
            Id: e.Id,
            label: `${getEventInitials(e.Name)} · ${e.Name}`,
            selected: e.Id === this.deskSelectedEventId
        }));
    }
    get deskActiveEventCards() {
        return (this.deskActiveEvents || []).map((e) => ({
            ...e,
            initials: getEventInitials(e.Name),
            badgeStyle: getEventBadgeStyle(e.Name),
            locationName: e.Event_Location__r?.Name || 'Venue TBD'
        }));
    }
    get noDeskActiveEvents() {
        return this.deskActiveEvents.length === 0;
    }

    get deskStatusFilterChips() {
        const defs = [
            { id: 'all', label: 'All', count: this.deskAllWraps.length },
            { id: 'Booked', label: 'Booked', count: this.deskBookedCount },
            { id: 'Checked In', label: 'Checked In', count: this.deskCheckedInCount },
            { id: 'Checked Out', label: 'Checked Out', count: this.deskCheckedOutCount }
        ];
        return defs.map((d) => ({ ...d, cssClass: `chip${this.deskStatusFilter === d.id ? ' active' : ''}` }));
    }

    get deskVisibleRows() {
        const q = (this.deskSearchText || '').trim().toLowerCase();
        const selectedSet = new Set(this.deskSelectedIds);
        return (this.deskAllWraps || [])
            .filter((w) => {
                const r = w.regn || {};
                if (this.deskStatusFilter !== 'all' && r.Status__c !== this.deskStatusFilter) {
                    return false;
                }
                if (q) {
                    const hay = `${r.Name || ''} ${r.Customer_Name__c || ''} ${r.Customer_Lastname__c || ''} ${r.Customer_Email__c || ''}`.toLowerCase();
                    if (!hay.includes(q)) {
                        return false;
                    }
                }
                return true;
            })
            .map((w) => {
                const r = w.regn || {};
                const fullName = `${r.Customer_Name__c || ''} ${r.Customer_Lastname__c || ''}`.trim() || 'Guest Attendee';
                const status = r.Status__c || 'Booked';
                const pillCls =
                    status === 'Checked In'
                        ? 'pill pill-ok'
                        : status === 'Checked Out'
                          ? 'pill pill-info'
                          : status === 'Booked'
                            ? 'pill pill-warn'
                            : 'pill pill-bad';
                const selected = selectedSet.has(r.Id);
                return {
                    id: r.Id,
                    regNumber: r.Name || '-',
                    fullName,
                    initials: getEventInitials(fullName),
                    email: r.Customer_Email__c || '',
                    phone: r.Customer_Contact__c || '',
                    dateDisplay: formatDateDisplay(r.Appointment_DateDt__c || r.Registration_Time__c),
                    timeDisplay: formatTimeDisplay(r.Registration_Time__c),
                    status,
                    statusPillClass: pillCls,
                    selected,
                    selectAriaLabel: `Select ${fullName}`,
                    rowClass: selected ? 'row-selected' : '',
                    canCheckIn: status !== 'Checked In' && status !== 'Checked Out' && status !== 'Cancelled',
                    canCheckOut: status === 'Checked In',
                    canCancel: status === 'Booked' || status === 'Reserved',
                    rawWrap: w
                };
            });
    }
    get hasDeskVisibleRows() {
        return this.deskVisibleRows.length > 0;
    }
    get deskAllSelected() {
        const rows = this.deskVisibleRows;
        return rows.length > 0 && rows.every((r) => r.selected);
    }
    get deskEligibleCheckInCount() {
        const set = new Set(this.deskSelectedIds);
        return this.deskVisibleRows.filter((r) => set.has(r.id) && r.canCheckIn).length;
    }
    get deskEligibleCheckOutCount() {
        const set = new Set(this.deskSelectedIds);
        return this.deskVisibleRows.filter((r) => set.has(r.id) && r.canCheckOut).length;
    }
    get disableDeskBulkCheckIn() {
        return this.isLoading || this.deskEligibleCheckInCount === 0;
    }
    get disableDeskBulkCheckOut() {
        return this.isLoading || this.deskEligibleCheckOutCount === 0;
    }
    get deskPassQrUrl() {
        return this.deskPassPreviewRow
            ? buildQrSvgDataUri(`${this.deskPassPreviewRow.id}|${this.deskPassPreviewRow.regNumber}`)
            : '';
    }

    async loadDeskData() {
        this.isLoading = true;
        try {
            if (!this._deskLoaded) {
                const evts = await fetchActiveEvents({ eventName: '' });
                this.deskActiveEvents = evts || [];
                this._deskLoaded = true;
                if (!this.deskSelectedEventId && this.deskActiveEvents.length > 0) {
                    this.deskSelectedEventId = this.activeBookingEventId || this.deskActiveEvents[0].Id;
                }
            }
            if (this.deskSelectedEventId) {
                const res = await fetchEventandRegs({ evtId: this.deskSelectedEventId });
                this.deskSelectedEvent = res?.evt || {};
                this.deskAllWraps = res?.Regs || [];
                this.deskSelectedIds = [];
            }
        } catch (err) {
            this.bannerError = extractErrorMessage(err);
        } finally {
            this.isLoading = false;
        }
    }

    handleDeskEventPick(event) {
        this.deskSelectedEventId = event.target.value;
        this.deskStatusFilter = 'all';
        this.loadDeskData();
    }
    handleDeskCardPick(event) {
        this.deskSelectedEventId = event.currentTarget.dataset.id;
        this.deskStatusFilter = 'all';
        this.loadDeskData();
    }
    handleDeskStatusFilter(event) {
        this.deskStatusFilter = event.currentTarget.dataset.status;
        this.deskSelectedIds = [];
    }
    handleDeskSearchInput(event) {
        const val = event.target.value;
        this.deskSearchText = val;
        clearTimeout(this._deskSearchTimer);
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        this._deskSearchTimer = setTimeout(async () => {
            if (!this.deskSelectedEventId) {
                return;
            }
            if (val.trim().length >= 2) {
                try {
                    this.deskAllWraps = (await fetchSearchRegs({ regName: val.trim(), evtId: this.deskSelectedEventId })) || [];
                } catch (e) {
                    this.deskAllWraps = [];
                }
            } else if (!val.trim()) {
                this.loadDeskData();
            }
        }, 300);
    }
    handleDeskSelectAll(event) {
        this.deskSelectedIds = event.target.checked ? this.deskVisibleRows.map((r) => r.id) : [];
    }
    handleDeskRowSelect(event) {
        const id = event.currentTarget.dataset.id;
        this.deskSelectedIds = event.target.checked
            ? [...new Set([...this.deskSelectedIds, id])]
            : this.deskSelectedIds.filter((x) => x !== id);
    }
    async runDeskCheckIn(rows) {
        if (!rows.length) {
            return;
        }
        this.isLoading = true;
        try {
            const res = await saveCheckInRegs({ regsList: JSON.stringify(rows.map((r) => ({ ...r.rawWrap, checked: true }))) });
            this.deskAllWraps = res?.Regs || this.deskAllWraps;
            this.deskSelectedIds = [];
            this.toast('Checked In', `${rows.length} attendee(s) checked in.`, 'success');
        } catch (err) {
            this.toast('Check-In Error', extractErrorMessage(err), 'error');
        } finally {
            this.isLoading = false;
        }
    }
    async runDeskCheckOut(rows) {
        if (!rows.length) {
            return;
        }
        this.isLoading = true;
        try {
            const res = await saveCheckOutRegs({ regsList: JSON.stringify(rows.map((r) => ({ ...r.rawWrap, checked: true }))) });
            this.deskAllWraps = res?.Regs || this.deskAllWraps;
            this.deskSelectedIds = [];
            this.toast('Checked Out', `${rows.length} attendee(s) checked out.`, 'success');
        } catch (err) {
            this.toast('Check-Out Error', extractErrorMessage(err), 'error');
        } finally {
            this.isLoading = false;
        }
    }
    handleDeskBulkCheckIn() {
        const set = new Set(this.deskSelectedIds);
        this.runDeskCheckIn(this.deskVisibleRows.filter((r) => set.has(r.id) && r.canCheckIn));
    }
    handleDeskBulkCheckOut() {
        const set = new Set(this.deskSelectedIds);
        this.runDeskCheckOut(this.deskVisibleRows.filter((r) => set.has(r.id) && r.canCheckOut));
    }
    handleDeskSingleCheckIn(event) {
        const row = this.deskVisibleRows.find((r) => r.id === event.currentTarget.dataset.id);
        if (row) {
            this.runDeskCheckIn([row]);
        }
    }
    handleDeskSingleCheckOut(event) {
        const row = this.deskVisibleRows.find((r) => r.id === event.currentTarget.dataset.id);
        if (row) {
            this.runDeskCheckOut([row]);
        }
    }
    handleDeskPreviewPass(event) {
        this.deskPassPreviewRow = this.deskVisibleRows.find((r) => r.id === event.currentTarget.dataset.id) || null;
    }
    closeDeskPassPreview() {
        this.deskPassPreviewRow = null;
    }
    handleDeskPromptCancel(event) {
        this.deskCancelRow = this.deskVisibleRows.find((r) => r.id === event.currentTarget.dataset.id) || null;
    }
    closeDeskCancelModal() {
        this.deskCancelRow = null;
    }
    async confirmDeskCancel() {
        if (!this.deskCancelRow) {
            return;
        }
        this.isLoading = true;
        try {
            await getUpdateReg({ RegId: this.deskCancelRow.id });
            this.deskCancelRow = null;
            await this.loadDeskData();
            this.toast('Cancelled', 'Registration status updated to Cancelled.', 'info');
        } catch (err) {
            this.toast('Error', extractErrorMessage(err), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= ATTENDANCE & QR GETTERS & HANDLERS ================= */

    get attEventObj() {
        return (this.attEvents || []).find((e) => e.Id === this.attSelectedEventId) || null;
    }
    get attEventName() {
        return this.attEventObj?.Name || 'Attendance & Analytics';
    }
    get attEventInitials() {
        return this.attEventObj ? getEventInitials(this.attEventObj.Name) : 'AT';
    }
    get attEventBadgeStyle() {
        return getEventBadgeStyle(this.attEventObj?.Name || 'Attendance');
    }
    get attEventOptions() {
        return (this.attEvents || []).map((e) => ({
            value: e.Id,
            label: `${getEventInitials(e.Name)} · ${e.Name}`,
            selected: e.Id === this.attSelectedEventId
        }));
    }
    get isAttRosterView() {
        return this.attSubTab === 'roster';
    }
    get isAttWeeklyView() {
        return this.attSubTab === 'weekly';
    }
    get isAttQrView() {
        return this.attSubTab === 'qr';
    }
    get attRosterTabClass() {
        return this.isAttRosterView ? 'active' : '';
    }
    get attWeeklyTabClass() {
        return this.isAttWeeklyView ? 'active' : '';
    }
    get attQrTabClass() {
        return this.isAttQrView ? 'active' : '';
    }
    get attFilteredRows() {
        const q = (this.attSearchTerm || '').trim().toLowerCase();
        return !q
            ? this.attRows
            : this.attRows.filter(
                  (r) => r.fullName.toLowerCase().includes(q) || r.email.toLowerCase().includes(q) || r.regNumber.toLowerCase().includes(q)
              );
    }
    get hasAttFilteredRows() {
        return this.attFilteredRows.length > 0;
    }
    get disableAttActions() {
        return this.isLoading || this.attRows.length === 0;
    }
    get disableAttExport() {
        return this.isLoading || !this.attSelectedEventId;
    }
    get attWeekLabel() {
        if (!this.attDashWeekStart) {
            return '';
        }
        const end = new Date(this.attDashWeekStart);
        end.setDate(end.getDate() + 6);
        return `${toIsoDate(this.attDashWeekStart)} to ${toIsoDate(end)}`;
    }
    get attWeeklyDetail() {
        const attended = this.attWeekTotals.present + this.attWeekTotals.late;
        const total = attended + this.attWeekTotals.absent + this.attWeekTotals.unmarked;
        return total > 0 ? `${attended} of ${total} marked attended this week` : 'No weekly attendance recorded yet';
    }
    get attCheckinUrl() {
        if (!this.attCheckinToken) {
            return '';
        }
        const origin = typeof window !== 'undefined' && window.location ? window.location.origin : '';
        return `${origin}/lightning/n/SelfCheckIn?c__token=${encodeURIComponent(this.attCheckinToken)}`;
    }
    get attCheckinQrImg() {
        return buildQrSvgDataUri(this.attCheckinUrl || this.attCheckinToken);
    }

    decorateAttendanceRow(r) {
        const s = r.status;
        return {
            ...r,
            initials: getEventInitials(r.fullName),
            statusAriaLabel: `Attendance for ${r.fullName}`,
            presentBtnClass: `att-btn${s === 'Present' ? ' act-p' : ''}`,
            lateBtnClass: `att-btn${s === 'Late' ? ' act-l' : ''}`,
            absentBtnClass: `att-btn${s === 'Absent' ? ' act-a' : ''}`
        };
    }

    async loadAttendanceData() {
        if (!this.attSelectedEventId || !this.attSelectedDate) {
            return;
        }
        this.isLoading = true;
        this.attIsDirty = false;
        try {
            const [regs, att] = await Promise.all([
                getRegistrations({ eventId: this.attSelectedEventId, attendanceDate: this.attSelectedDate }),
                getAttendanceForDate({ eventId: this.attSelectedEventId, attendanceDate: this.attSelectedDate })
            ]);
            const map = {};
            (att || []).forEach((a) => {
                map[a.Registration__c] = a.Status__c;
            });
            this.attRows = (regs || []).map((r) =>
                this.decorateAttendanceRow({
                    regId: r.Id,
                    regNumber: r.Name || '',
                    fullName: `${r.Customer_Name__c || ''} ${r.Customer_Lastname__c || ''}`.trim() || r.Name || 'Attendee',
                    email: r.Customer_Email__c || '',
                    status: map[r.Id] || null,
                    isDirty: false
                })
            );
            this.attSnapshot = JSON.parse(JSON.stringify(this.attRows));
            await this.loadAttWeeklySummary();
        } catch (err) {
            this.bannerError = extractErrorMessage(err);
        } finally {
            this.isLoading = false;
        }
    }

    async loadAttWeeklySummary() {
        if (!this.attSelectedEventId || !this.attDashWeekStart) {
            return;
        }
        try {
            const summary = await getWeeklyAttendanceSummary({
                eventId: this.attSelectedEventId,
                weekStart: toIsoDate(this.attDashWeekStart)
            });
            const totals = { present: 0, late: 0, absent: 0, unmarked: 0 };
            const todayIso = toIsoDate(new Date());
            this.attDashboardDays = DAY_NAMES.map((name, i) => {
                const d = new Date(this.attDashWeekStart);
                d.setDate(d.getDate() + i);
                const key = toIsoDate(d);
                const c = (summary && summary[key]) || { Present: 0, Late: 0, Absent: 0, Unmarked: 0 };
                const p = c.Present || 0;
                const l = c.Late || 0;
                const a = c.Absent || 0;
                totals.present += p;
                totals.late += l;
                totals.absent += a;
                totals.unmarked += c.Unmarked || 0;
                const sum = Math.max(1, p + l + a + (c.Unmarked || 0));
                return {
                    key,
                    dayName: name,
                    shortDate: key.slice(5),
                    present: p,
                    late: l,
                    absent: a,
                    presentStyle: `width:${Math.round((p / sum) * 100)}%`,
                    lateStyle: `width:${Math.round((l / sum) * 100)}%`,
                    absentStyle: `width:${Math.round((a / sum) * 100)}%`,
                    cardClass: `dash-day${key === todayIso ? ' today' : ''}`
                };
            });
            this.attWeekTotals = totals;
        } catch (err) {
            // Optional weekly breakdown
        }
    }

    getMondayOf(d) {
        const date = new Date(d);
        date.setHours(0, 0, 0, 0);
        const day = date.getDay();
        date.setDate(date.getDate() - day + (day === 0 ? -6 : 1));
        return date;
    }

    handleAttEventChange(event) {
        this.attSelectedEventId = event.target.value;
        this.attCheckinToken = '';
        this.loadAttendanceData();
    }
    handleAttDateChange(event) {
        this.attSelectedDate = event.target.value;
        this.loadAttendanceData();
    }
    handleAttSubTab(event) {
        this.attSubTab = event.currentTarget.dataset.subtab;
    }
    handleAttSearch(event) {
        this.attSearchTerm = event.target.value;
    }
    handleAttStatusClick(event) {
        const regId = event.currentTarget.dataset.regid;
        const status = event.currentTarget.dataset.status;
        this.attRows = this.attRows.map((r) =>
            r.regId === regId ? this.decorateAttendanceRow({ ...r, status: r.status === status ? null : status, isDirty: true }) : r
        );
        this.attIsDirty = true;
    }
    handleAttMarkAllPresent() {
        this.attRows = this.attRows.map((r) => this.decorateAttendanceRow({ ...r, status: 'Present', isDirty: true }));
        this.attIsDirty = true;
    }
    handleAttMarkAllAbsent() {
        this.attRows = this.attRows.map((r) => this.decorateAttendanceRow({ ...r, status: 'Absent', isDirty: true }));
        this.attIsDirty = true;
    }
    handleAttDiscard() {
        this.attRows = JSON.parse(JSON.stringify(this.attSnapshot));
        this.attIsDirty = false;
    }
    async handleAttSave() {
        this.isLoading = true;
        try {
            const records = this.attRows.map((r) => ({
                Registration__c: r.regId,
                Event__c: this.attSelectedEventId,
                Attendance_Date__c: this.attSelectedDate,
                Status__c: r.status || 'Absent',
                Unique_Key__c: `${r.regId}_${this.attSelectedDate}`,
                Name: `${r.regNumber}_${this.attSelectedDate}`
            }));
            await saveAttendance({ records });
            this.attRows = this.attRows.map((r) => ({ ...r, isDirty: false }));
            this.attSnapshot = JSON.parse(JSON.stringify(this.attRows));
            this.attIsDirty = false;
            await this.loadAttWeeklySummary();
            this.toast('Saved', 'Attendance records updated.', 'success');
        } catch (err) {
            this.toast('Save Error', extractErrorMessage(err), 'error');
        } finally {
            this.isLoading = false;
        }
    }
    handleAttPrevWeek() {
        const d = new Date(this.attDashWeekStart);
        d.setDate(d.getDate() - 7);
        this.attDashWeekStart = d;
        this.loadAttWeeklySummary();
    }
    handleAttNextWeek() {
        const d = new Date(this.attDashWeekStart);
        d.setDate(d.getDate() + 7);
        this.attDashWeekStart = d;
        this.loadAttWeeklySummary();
    }
    async handleAttExportRangeCsv() {
        if (!this.attSelectedEventId || !this.attDashWeekStart) {
            return;
        }
        const start = toIsoDate(this.attDashWeekStart);
        const endDt = new Date(this.attDashWeekStart);
        endDt.setDate(endDt.getDate() + 6);
        try {
            const logs = await getAttendanceForDateRange({
                eventId: this.attSelectedEventId,
                startDate: start,
                endDate: toIsoDate(endDt)
            });
            const csv = buildCsvContent(
                ['Date', 'Registration #', 'Attendee', 'Email', 'Status', 'Notes'],
                (logs || []).map((rec) => [
                    rec.Attendance_Date__c,
                    rec.Registration__r?.Name || '',
                    `${rec.Registration__r?.Customer_Name__c || ''} ${rec.Registration__r?.Customer_Lastname__c || ''}`.trim(),
                    rec.Registration__r?.Customer_Email__c || '',
                    rec.Status__c || '',
                    rec.Notes__c || ''
                ])
            );
            triggerTextDownload(`attendance-${this.attEventName}-${start}.csv`, csv, 'text/csv;charset=utf-8;');
        } catch (err) {
            this.toast('Export Error', extractErrorMessage(err), 'error');
        }
    }
    async handleAttGenerateToken() {
        if (!this.attSelectedEventId) {
            return;
        }
        this.isLoading = true;
        try {
            this.attCheckinToken = await generateCheckinToken({ eventId: this.attSelectedEventId });
            this.toast('Token Ready', 'Self check-in QR generated.', 'success');
        } catch (err) {
            this.toast('Error', extractErrorMessage(err), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= CLIENT INTAKE GETTERS & HANDLERS ================= */

    async loadIntakeInit() {
        if (this._intakeInitLoaded) {
            return;
        }
        try {
            const [initRes, consentRes] = await Promise.all([getAllInitDetails(), getConsentSettings()]);
            this.intakeRelOptions = (initRes?.Relationships || []).map((o) => ({ label: o.label, value: o.value }));
            this.intakeDayOptions = (initRes?.Days || []).map((o) => ({ label: o.label, value: o.value }));
            this.intakeMonthOptions = (initRes?.Months || []).map((o) => ({ label: o.label, value: o.value }));
            this.intakeYearOptions = (initRes?.Years || []).map((o) => ({ label: o.label, value: o.value }));
            this.intakeRequireConsent = Boolean(consentRes?.requireConsent);
            this.intakeConsentMessage = consentRes?.consentMessage || 'Standard participation & waiver agreement.';
            this._intakeInitLoaded = true;
        } catch (err) {
            this.bannerError = extractErrorMessage(err);
        }
    }

    get intakeParentInitials() {
        const full = `${this.intakeParent.Contact?.FirstName || ''} ${this.intakeParent.Contact?.LastName || ''}`.trim();
        return getEventInitials(full || 'CL');
    }
    get intakeHasChildren() {
        return this.intakeChildren.length > 0;
    }
    get intakeDobDays() {
        return this.intakeDayOptions.map((o) => ({ ...o, selected: o.value === this.intakeParent.Day }));
    }
    get intakeDobMonths() {
        return this.intakeMonthOptions.map((o) => ({ ...o, selected: o.value === this.intakeParent.Month }));
    }
    get intakeDobYears() {
        return this.intakeYearOptions.map((o) => ({ ...o, selected: o.value === this.intakeParent.Year }));
    }
    get intakeChildrenForDisplay() {
        return this.intakeChildren.map((c, i) => {
            const label = `${c.data.Contact?.FirstName || ''} ${c.data.Contact?.LastName || ''}`.trim() || `Family Member ${i + 1}`;
            const relVal = c.data.Contact?.Relationship__c || '';
            return {
                ...c,
                displayLabel: label,
                relationshipList: this.intakeRelOptions.map((r) => ({ ...r, selected: r.value === relVal }))
            };
        });
    }
    get intakeSaveDisabled() {
        const needsConsent =
            this.intakeRequireConsent &&
            (!this.intakeParent.hasSignedConsent || this.intakeChildren.some((c) => c.data.Contact.Is_Adult__c && !c.data.hasSignedConsent));
        return this.isLoading || (needsConsent && !this.intakeConsentAccepted);
    }

    async handleIntakeParentSearch(event) {
        const val = event.target.value;
        this.intakeSearchStr = val;
        if (!val || val.trim().length < 2) {
            this.intakeShowSearch = false;
            return;
        }
        try {
            const res = await getSearchRecordEO({ searchString: val.trim(), IsChild: false, Family: '' });
            this.intakeSearchResults = (res || []).map((r, i) => ({
                ...r,
                initials: getEventInitials(r.Name),
                rowKey: r.recId || `${r.Id}-${i}`
            }));
            this.intakeShowSearch = this.intakeSearchResults.length > 0;
        } catch (err) {
            this.bannerError = extractErrorMessage(err);
        }
    }
    closeIntakeSearch() {
        this.intakeShowSearch = false;
    }
    async handleIntakeSelectParent(event) {
        const rec = this.intakeSearchResults[Number(event.currentTarget.dataset.index)];
        if (!rec) {
            return;
        }
        this.intakeShowSearch = false;
        this.intakeSearchStr = rec.Name;
        this.intakeParentId = rec.Id;
        this.isLoading = true;
        try {
            const res = await getAllContactDetailsEO({ ConId: rec.Id });
            this.intakeParent = {
                ...emptyClient(),
                ...(res?.ParentClient || {}),
                Account: { Name: '', ...(res?.ParentClient?.Account || {}) },
                Contact: { ...emptyClient().Contact, ...(res?.ParentClient?.Contact || {}) }
            };
            this.intakeConsentAccepted = Boolean(res?.ParentClient?.hasSignedConsent);
            this.intakeChildren = (res?.ChildContacts || []).map((con) => {
                const w = newIntakeChild();
                w.contactId = con.Id;
                w.data = { ...emptyClient(), Contact: { ...emptyClient().Contact, ...con }, isNew: false };
                return w;
            });
        } catch (err) {
            this.bannerError = extractErrorMessage(err);
        } finally {
            this.isLoading = false;
        }
    }
    handleIntakeOrgToggle(event) {
        this.intakeParent = { ...this.intakeParent, isOrganization: event.target.checked };
    }
    handleIntakeParentField(event) {
        const path = event.currentTarget.dataset.ifield;
        const val = event.target.value;
        if (path.startsWith('Contact.')) {
            this.intakeParent = { ...this.intakeParent, Contact: { ...this.intakeParent.Contact, [path.split('.')[1]]: val } };
        } else if (path.startsWith('Account.')) {
            this.intakeParent = { ...this.intakeParent, Account: { ...this.intakeParent.Account, [path.split('.')[1]]: val } };
        } else {
            this.intakeParent = { ...this.intakeParent, [path]: val };
        }
    }
    handleIntakeAddChild() {
        this.intakeChildren = [...this.intakeChildren, newIntakeChild()];
    }
    handleIntakeRemoveChild(event) {
        const idx = Number(event.currentTarget.dataset.index);
        this.intakeChildren = this.intakeChildren.filter((_, i) => i !== idx);
    }
    handleIntakeChildField(event) {
        const idx = Number(event.currentTarget.dataset.index);
        const field = event.currentTarget.dataset.cfield;
        const val = event.target.value;
        this.intakeChildren = this.intakeChildren.map((c, i) =>
            i === idx ? { ...c, data: { ...c.data, Contact: { ...c.data.Contact, [field]: val } } } : c
        );
    }
    handleIntakeConsentToggle(event) {
        this.intakeConsentAccepted = event.target.checked;
    }
    handleIntakeReset() {
        this.intakeParentId = '';
        this.intakeSearchStr = '';
        this.intakeParent = emptyClient();
        this.intakeChildren = [];
        this.intakeSearchResults = [];
        this.intakeShowSearch = false;
        this.intakeConsentAccepted = false;
    }
    handleIntakeSaveOnly() {
        return this.saveIntakeClient({ resetAfter: false, selectForBooking: false });
    }
    handleIntakeSaveAndReset() {
        return this.saveIntakeClient({ resetAfter: true, selectForBooking: false });
    }
    handleQuickSaveClient() {
        return this.saveIntakeClient({ resetAfter: false, selectForBooking: true });
    }
    async saveIntakeClient({ resetAfter, selectForBooking }) {
        const p = this.intakeParent.Contact;
        if (!p?.FirstName?.trim() || !p?.LastName?.trim() || !p?.Email?.trim()) {
            this.bannerError = 'Primary client First Name, Last Name, and Email are required.';
            return;
        }
        this.isLoading = true;
        this.bannerError = '';
        try {
            const res = await SaveRecordsEO({
                ParentClient: JSON.stringify(this.intakeParent),
                ChildClientsJson: this.intakeChildren.map((c) => JSON.stringify(c.data)),
                ConsentGiven: this.intakeRequireConsent ? this.intakeConsentAccepted : false,
                ConsentMessage: this.intakeConsentMessage
            });
            if (res?.errMsg) {
                this.bannerError = res.errMsg;
                return;
            }
            const saved = res?.ParentClient?.Contact || this.intakeParent.Contact;
            const fullName = `${saved.FirstName || ''} ${saved.LastName || ''}`.trim();
            this.toast('Client Saved', `${fullName} saved to Salesforce.`, 'success');

            if (selectForBooking) {
                this.showQuickClientModal = false;
                if (saved.Id) {
                    this.selectedContactList = [
                        { Id: saved.Id, Name: fullName, Email: saved.Email, Phone: saved.MobilePhone || saved.Phone || '', Family: 'Parent Contact', isSelected: true }
                    ];
                    this.searchClientString = fullName;
                    this.syncAdditionalAttendeeRows();
                }
            }
            if (resetAfter) {
                this.handleIntakeReset();
            } else if (res?.ParentClient) {
                this.intakeParent = { ...emptyClient(), ...res.ParentClient };
                this.intakeParentId = saved.Id || '';
            }
        } catch (err) {
            this.bannerError = extractErrorMessage(err);
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= SHARED TAB / BOOKING ACTION HANDLERS ================= */

    activateTab(tab) {
        this.activeTab = tab;
        if (tab === 'desk') {
            this.loadDeskData();
        } else if (tab === 'attendance') {
            this.loadAttendanceData();
        } else if (tab === 'clients') {
            this.loadIntakeInit();
        }
    }

    handleKpiClick(event) {
        const key = event.currentTarget.dataset.kpi;
        this.activeKpiFilter = this.activeKpiFilter === key ? '' : key;
        if (key === 'events') {
            this.activeBookingEventId = '';
            this.discoverPeriod = 'today';
            this.activateTab('discover');
        } else if (key === 'capacity') {
            this.activeBookingEventId = '';
            this.quickFilter = 'open';
            this.activateTab('discover');
        } else if (key === 'desk') {
            this.activateTab('desk');
        } else if (key === 'attendance') {
            this.activateTab('attendance');
        }
    }

    handleTabSwitch(event) {
        this.activateTab(event.currentTarget.dataset.tab);
    }

    handleRefreshWorkspace() {
        if (this.isDiscoverTab) {
            if (this.isCatalogView) {
                this.fetchCatalog();
            } else {
                this.openEventBookingFlow(this.activeBookingEventId);
            }
        } else if (this.isDeskTab) {
            this.loadDeskData();
        } else if (this.isAttendanceTab) {
            this.loadAttendanceData();
        }
    }

    handleExportActiveCsv() {
        if (this.isDeskTab) {
            const csv = buildCsvContent(
                ['Reg #', 'Attendee', 'Email', 'Date', 'Time', 'Status'],
                this.deskVisibleRows.map((r) => [r.regNumber, r.fullName, r.email, r.dateDisplay, r.timeDisplay, r.status])
            );
            triggerTextDownload(`desk-${this.deskEventTitle}.csv`, csv, 'text/csv;charset=utf-8;');
        } else if (this.isAttendanceTab) {
            this.handleAttExportRangeCsv();
        } else {
            const csv = buildCsvContent(
                ['Initials', 'Event Name', 'Type', 'Venue', 'Dates', 'Capacity', 'Fee'],
                this.decoratedEvents.map((e) => [e.initials, e.name, e.eventType, e.locationName, e.dateRangeLabel, e.capacitySummary, e.feeLabel])
            );
            triggerTextDownload('event-catalog-nextgen.csv', csv, 'text/csv;charset=utf-8;');
        }
    }

    handleSearchEvents(event) {
        this.filterName = event.target.value;
    }
    toggleScopeFilters() {
        this.showFilterDrawer = !this.showFilterDrawer;
    }
    handleLocationFilterChange(event) {
        this.filterLocation = event.target.value;
        this.fetchCatalog();
    }
    handleTypeFilterChange(event) {
        this.filterType = event.target.value;
        this.fetchCatalog();
    }
    handleClearAllFilters() {
        this.filterName = '';
        this.filterLocation = '';
        this.filterType = '';
        this.discoverPeriod = 'all';
        this.quickFilter = 'all';
        this.fetchCatalog();
    }
    handleViewChange(event) {
        this.viewMode = event.currentTarget.dataset.view;
    }
    handlePeriodClick(event) {
        this.discoverPeriod = event.currentTarget.dataset.period;
    }
    handleQuickFilterClick(event) {
        this.quickFilter = event.currentTarget.dataset.qf;
    }
    handleToggleSaveEvent(event) {
        const id = event.currentTarget.dataset.id;
        this.savedEventIds = this.savedEventIds.includes(id)
            ? this.savedEventIds.filter((x) => x !== id)
            : [...this.savedEventIds, id];
        this.persistSavedIds();
    }
    handleCalPrevMonth() {
        if (this.calMonth === 0) {
            this.calMonth = 11;
            this.calYear -= 1;
        } else {
            this.calMonth -= 1;
        }
    }
    handleCalNextMonth() {
        if (this.calMonth === 11) {
            this.calMonth = 0;
            this.calYear += 1;
        } else {
            this.calMonth += 1;
        }
    }
    handleCalToday() {
        const now = new Date();
        this.calYear = now.getFullYear();
        this.calMonth = now.getMonth();
    }
    clearBannerError() {
        this.bannerError = '';
    }

    handleStartBooking(event) {
        this.openEventBookingFlow(event.currentTarget.dataset.id);
    }
    handleBackToCatalog() {
        this.activeBookingEventId = '';
        this.selectedEventRecord = {};
        this.bookingStep = 'step1';
        this.fetchCatalog();
    }
    handleZoneLocationFilter(event) {
        this.selectedZoneLocationId = event.target.value;
    }
    handleToggleSlot(event) {
        const key = event.currentTarget.dataset.key;
        this.scheduleSlots = this.scheduleSlots.map((s) =>
            s.key === key ? { ...s, selected: !s.selected, cardClass: `slot-row${!s.selected ? ' selected' : ''}` } : s
        );
    }
    handleDetailTab(event) {
        this.detailSubTab = event.currentTarget.dataset.dtab;
    }
    async handleProceedToStep2() {
        if (this.selectedSlotsCount === 0) {
            return;
        }
        this.isLoading = true;
        try {
            const seatRes = await getEventSeatingDetails({
                eventId: this.activeBookingEventId,
                eventZoneId: this.selectedSlots[0]?.zoneId || null
            });
            const parsed = parseSeatingLayout(seatRes?.layoutJson, seatRes?.bookedSeats || [], []);
            this.seatingLayoutJson = seatRes?.layoutJson || '';
            this.bookedSeats = seatRes?.bookedSeats || [];
            this.isSeatingEnabled = parsed.hasSeats;
            this.selectedSeats = [];
            this.bookingStep = 'step2';
        } catch (err) {
            this.isSeatingEnabled = false;
            this.bookingStep = 'step2';
            this.bannerError = extractErrorMessage(err);
        } finally {
            this.isLoading = false;
        }
    }
    handleBackToStep1() {
        this.bookingStep = 'step1';
    }
    handleToggleSeat(event) {
        const seatId = event.currentTarget.dataset.seatid;
        if (this.selectedSeats.includes(seatId)) {
            this.selectedSeats = this.selectedSeats.filter((id) => id !== seatId);
        } else if (this.selectedSeats.length >= this.maxQuantityAllowed) {
            this.toast('Seat Limit', `Max ${this.maxQuantityAllowed} seat(s) per booking.`, 'warning');
            return;
        } else {
            this.selectedSeats = [...this.selectedSeats, seatId];
        }
        this.syncAdditionalAttendeeRows();
    }
    handleAutoPickSeats() {
        const desired = this.checkedFamilyContacts.length > 0 ? this.checkedFamilyContacts.length : Number(this.regQuantity || 1);
        const picked = autoPickSeats(this.seatingRows, Math.min(desired, this.maxQuantityAllowed));
        if (!picked.length) {
            this.toast('No Open Seats', 'No available seats remain.', 'warning');
            return;
        }
        this.selectedSeats = picked;
        this.syncAdditionalAttendeeRows();
    }
    handleClientSearch(event) {
        const val = event.target.value;
        this.searchClientString = val;
        clearTimeout(this._searchDebounce);
        if (!val || val.trim().length < 2) {
            this.clientSearchResults = [];
            this.showSearchDropdown = false;
            return;
        }
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        this._searchDebounce = setTimeout(async () => {
            try {
                const list = await getSearchRecords({ searchString: val.trim() });
                this.clientSearchResults = (list || []).map((w) => ({ ...w, initials: getEventInitials(w.Name) }));
                this.showSearchDropdown = this.clientSearchResults.length > 0;
            } catch (err) {
                this.toast('Search Error', extractErrorMessage(err), 'error');
            }
        }, 250);
    }
    closeClientDropdown() {
        this.showSearchDropdown = false;
    }
    async handlePickSearchContact(event) {
        const picked = this.clientSearchResults[Number(event.currentTarget.dataset.index)];
        if (!picked) {
            return;
        }
        this.showSearchDropdown = false;
        this.searchClientString = picked.Name;
        this.isLoading = true;
        try {
            const family = await getParentAndChildContacts({ parentContactId: picked.Id });
            const list = family && family.length > 0 ? family : [picked];
            this.selectedContactList = list.map((c, i) => ({ ...c, isSelected: i === 0 }));
            this.syncAdditionalAttendeeRows();
        } catch (err) {
            this.selectedContactList = [{ ...picked, isSelected: true }];
        } finally {
            this.isLoading = false;
        }
    }
    handleToggleFamilyMember(event) {
        const idx = Number(event.currentTarget.dataset.index);
        this.selectedContactList = this.selectedContactList.map((c, i) =>
            i === idx ? { ...c, isSelected: event.target.checked } : c
        );
        this.syncAdditionalAttendeeRows();
    }
    handleRegQtyChange(event) {
        this.regQuantity = Number(event.target.value || 1);
        this.syncAdditionalAttendeeRows();
    }
    handleGuestFieldChange(event) {
        const field = event.currentTarget.dataset.gfield;
        const val = event.target.value;
        if (field === 'firstName') {
            this.guestFirstName = val;
        } else if (field === 'lastName') {
            this.guestLastName = val;
        } else if (field === 'email') {
            this.guestEmail = val;
        } else if (field === 'phone') {
            this.guestPhone = val;
        }
    }
    handleExtraAttendeeInput(event) {
        const idx = Number(event.currentTarget.dataset.eidx);
        const field = event.currentTarget.dataset.efield;
        this.additionalAttendees = this.additionalAttendees.map((a, i) =>
            i === idx ? { ...a, [field]: event.target.value } : a
        );
    }
    syncAdditionalAttendeeRows() {
        const totalDesired = this.isSeatingEnabled ? Math.max(1, this.selectedSeats.length) : Number(this.regQuantity || 1);
        const primaryCount = Math.max(1, this.checkedFamilyContacts.length);
        const extrasNeeded = Math.max(0, totalDesired - primaryCount);
        const next = [];
        for (let i = 0; i < extrasNeeded; i += 1) {
            const existing = this.additionalAttendees[i] || {};
            next.push({
                key: `extra-${i}`,
                displayNum: i + 1,
                Customer_Name__c: existing.Customer_Name__c || '',
                Customer_Lastname__c: existing.Customer_Lastname__c || '',
                Customer_Email__c: existing.Customer_Email__c || '',
                Customer_Contact__c: existing.Customer_Contact__c || ''
            });
        }
        this.additionalAttendees = next;
    }
    openQuickClientModal() {
        this.handleIntakeReset();
        this.showQuickClientModal = true;
    }
    closeQuickClientModal() {
        this.showQuickClientModal = false;
    }

    async handleSubmitBookings() {
        if (this.isSeatingEnabled && this.selectedSeats.length === 0) {
            this.toast('Select Seats', 'Pick at least one open seat.', 'warning');
            return;
        }
        const primaryContacts = this.checkedFamilyContacts;
        if (primaryContacts.length === 0) {
            if (!this.allowGuestRegistrations) {
                this.toast('Contact Required', 'Select or register a Salesforce Contact.', 'error');
                return;
            }
            if (!this.guestFirstName.trim() || !this.guestLastName.trim() || !this.guestEmail.trim()) {
                this.toast('Attendee Details Required', 'Enter First Name, Last Name, and Email.', 'error');
                return;
            }
        }
        for (const extra of this.additionalAttendees) {
            if (!extra.Customer_Name__c.trim() || !extra.Customer_Lastname__c.trim() || !extra.Customer_Email__c.trim()) {
                this.toast('Additional Attendee', `Complete details for Attendee #${extra.displayNum}.`, 'error');
                return;
            }
        }

        const fee = Number(this.selectedEventRecord?.Entry_Fee__c || 0);
        const bookingGroups = this.buildBookingGroupsPayload(fee > 0 ? 'Reserved' : 'Booked', primaryContacts);

        this.isLoading = true;
        this.bannerError = '';
        try {
            const res = await createEventBookings({ bookingGroupsJson: JSON.stringify(bookingGroups) });
            const created = res?.resultRegs || res?.parentRegs || [];
            this.resultRegs = created;
            this.primaryResultRegId = created[0]?.Id || '';
            this.primaryResultRegName = created[0]?.Name || '';
            this.bookingStep = fee > 0 && this.primaryResultRegId ? 'payment' : 'success';
            if (this.bookingStep === 'success') {
                this.toast('Booking Confirmed', `${created.length} registration(s) booked.`, 'success');
            }
        } catch (err) {
            this.bannerError = extractErrorMessage(err);
            this.toast('Booking Failed', this.bannerError, 'error');
        } finally {
            this.isLoading = false;
        }
    }

    buildBookingGroupsPayload(regStatus, primaryContacts) {
        const groups = [];
        const seatIds = [...this.selectedSeats];
        const baseFields = (slot) => ({
            Event__c: this.activeBookingEventId,
            Event_Zone__c: slot.zoneId || null,
            Expert_Location__c: slot.locationId || this.selectedEventRecord?.Event_Location__c || null,
            Registration_Time__c: slot.raw.AvailableDate1 || null,
            End_Time__c: slot.raw.AvailableDate3 || null,
            Registration_DateD__c: slot.raw.availableDate || null,
            Status__c: regStatus,
            Customer_Status__c: 'Registered'
        });

        for (const slot of this.selectedSlots) {
            let cursor = 0;
            const takeSeat = () => {
                const s = seatIds[cursor] || '';
                cursor += 1;
                return s;
            };
            const childRegs = this.additionalAttendees.map((ex) => ({
                ...baseFields(slot),
                Customer_Name__c: ex.Customer_Name__c.trim(),
                Customer_Lastname__c: ex.Customer_Lastname__c.trim(),
                Customer_Email__c: ex.Customer_Email__c.trim(),
                Customer_Contact__c: ex.Customer_Contact__c.trim(),
                Booked_Seats__c: takeSeat()
            }));

            if (primaryContacts.length > 0) {
                primaryContacts.forEach((con, idx) => {
                    const parts = String(con.Name || 'Attendee').trim().split(/\s+/);
                    const fn = parts[0] || 'Attendee';
                    const ln = parts.slice(1).join(' ') || fn;
                    groups.push({
                        parent: {
                            ...baseFields(slot),
                            Contact__c: con.Id,
                            Customer_Name__c: fn,
                            Customer_Lastname__c: ln,
                            Customer_Email__c: con.Email || '',
                            Customer_Contact__c: con.Phone || '',
                            Number_of_other_persons__c: idx === 0 ? childRegs.length : 0,
                            Booked_Seats__c:
                                idx === 0 && !childRegs.length && seatIds.length > 1 && primaryContacts.length === 1
                                    ? seatIds.join(',')
                                    : takeSeat()
                        },
                        children: idx === 0 ? childRegs : []
                    });
                });
            } else {
                groups.push({
                    parent: {
                        ...baseFields(slot),
                        Customer_Name__c: this.guestFirstName.trim(),
                        Customer_Lastname__c: this.guestLastName.trim(),
                        Customer_Email__c: this.guestEmail.trim(),
                        Customer_Contact__c: this.guestPhone.trim(),
                        Number_of_other_persons__c: childRegs.length,
                        Booked_Seats__c: !childRegs.length && seatIds.length > 1 ? seatIds.join(',') : takeSeat()
                    },
                    children: childRegs
                });
            }
        }
        return groups;
    }

    handlePaymentSuccess() {
        this.bookingStep = 'success';
        this.toast('Payment Complete', 'Registration payment confirmed!', 'success');
    }
    handlePaymentCancel() {
        this.bookingStep = 'step2';
        this.toast('Payment Cancelled', 'Adjust details or retry checkout.', 'info');
    }
    handleDownloadIcs() {
        const ics = buildBookingIcsContent(this.resultRegs, this.selectedEventRecord?.Name);
        triggerTextDownload(`${this.primaryResultRegName || 'event-booking'}.ics`, ics, 'text/calendar;charset=utf-8;');
    }
    handleOpenDeskForEvent() {
        this.deskSelectedEventId = this.activeBookingEventId;
        this.activateTab('desk');
    }

    toast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
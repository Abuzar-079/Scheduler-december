import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import loadEvent from '@salesforce/apex/EventBuilder.loadEvent';
import saveEvent from '@salesforce/apex/EventBuilder.saveEvent';
import saveZones from '@salesforce/apex/EventBuilder.saveZones';
import deleteZone from '@salesforce/apex/EventBuilder.deleteZone';
import saveSpeakers from '@salesforce/apex/EventBuilder.saveSpeakers';
import deleteSpeaker from '@salesforce/apex/EventBuilder.deleteSpeaker';
import saveAgendas from '@salesforce/apex/EventBuilder.saveAgendas';
import deleteAgenda from '@salesforce/apex/EventBuilder.deleteAgenda';
import getSpeakerImages from '@salesforce/apex/EventBuilder.getSpeakerImages';
import deleteSpeakerImage from '@salesforce/apex/EventBuilder.deleteSpeakerImage';
import cloneEventApex from '@salesforce/apex/EventBuilder.cloneEvent';
import getEventRegistrations from '@salesforce/apex/EventBuilder.getEventRegistrations';
import saveFAQs from '@salesforce/apex/EventBuilder.saveFAQs';
import deleteFAQ from '@salesforce/apex/EventBuilder.deleteFAQ';
import saveSessionExceptions from '@salesforce/apex/EventBuilder.saveSessionExceptions';
import deleteSessionException from '@salesforce/apex/EventBuilder.deleteSessionException';
import getSeatingLayout from '@salesforce/apex/EventBuilder.getSeatingLayout';
import saveSeatingPlan from '@salesforce/apex/EventBuilder.saveSeatingPlan';
import getSeatingPlanDetails from '@salesforce/apex/EventBuilder.getSeatingPlanDetails';
import getMaxRegistrations from '@salesforce/apex/EventBuilder.getMaxRegistrations';
import generateSeatingLayoutFromPrompt from '@salesforce/apex/EventBuilder.generateSeatingLayoutFromPrompt';
import getRecentEvents from '@salesforce/apex/EventBuilder.getRecentEvents';
import searchBuilderRecords from '@salesforce/apex/EventBuilder.searchBuilderRecords';
import createQuickLocation from '@salesforce/apex/EventBuilder.createQuickLocation';

import {
    WEEKDAY_LIST,
    getEventInitials,
    startTimer,
    extractErrorMessage,
    isoToLocalInput,
    splitIsoToDateAndTime,
    combineDateAndTime,
    formatDateTimeDisplay,
    formatDateDisplay,
    msToTimeString,
    normalizeWeekDays,
    extractJsonArray,
    createSeatMatrix,
    processSeatingMatrix,
    renumberSeatMatrix,
    countMatrixSeats,
    computeReadinessChecklist,
    buildCleanEventPayload,
    buildCleanZonePayload,
    buildCleanSpeakerPayload,
    buildCleanAgendaPayload,
    buildCleanFaqPayload,
    buildCleanSessionExceptionPayload
} from './eventBuilderUtils';
import {
    createEventBuilderAxo,
    isSpeechRecognitionSupported,
    createSpeechRecognition,
    speakText,
    stopSpeaking
} from './eventBuilderAxo';

const DEFAULT_EVENT = () => ({
    Name: '',
    Event_Type__c: 'Event',
    Event_Status__c: 'Active',
    User__c: null,
    UserName: '',
    Event_Location__c: null,
    LocationName: '',
    Week_Days__c: '',
    Maximum_Registrations__c: null,
    Minimum_Registrations__c: null,
    Entry_Fee__c: null,
    Start_Date__c: '',
    End_Date__c: '',
    Registration_Start_Date__c: '',
    Registration_End_Date__c: '',
    Description__c: '',
    Has_Seating__c: false,
    Create_Calendar_Events__c: false
});

const DEFAULT_ZONE = () => ({
    Name: '',
    Status__c: 'Active',
    Start_Date__c: '',
    End_Date__c: '',
    Registration_Start_Date__c: '',
    Registration_End_Date__c: '',
    Maximum_Registrations__c: null,
    Minimum_Registrations__c: null,
    Event_Zone_Location__c: null,
    LocationName: '',
    Description__c: '',
    Has_Seating__c: false
});

const DEFAULT_SPEAKER = () => ({
    Name: '',
    Email__c: '',
    Phone__c: '',
    Contact__c: null,
    ContactName: '',
    Event_Zone__c: '',
    Active__c: true,
    Description__c: ''
});

const DEFAULT_AGENDA = () => ({
    Name: '',
    Speaker__c: '',
    Event_Date__c: '',
    Start_Time__c: '',
    End_Time__c: '',
    Event_Zone__c: '',
    Description__c: ''
});

const DEFAULT_FAQ = () => ({
    Category__c: 'General',
    Sort_Order__c: null,
    Is_Active__c: true,
    Question__c: '',
    Answer__c: ''
});

const DEFAULT_SESS = () => ({
    Original_Date__c: '',
    New_Date__c: '',
    Exception_Type__c: 'Rescheduled',
    Reason__c: ''
});

export default class EventBuilderNextGen extends NavigationMixin(LightningElement) {
    _recordId;
    @api
    get recordId() {
        return this._recordId;
    }
    set recordId(value) {
        this._recordId = value;
    }

    @track isLoading = false;
    @track bannerError = '';
    @track activeTab = 'event'; // event | zones | seating | agenda | speakers | faq | sess

    @track eventRecord = DEFAULT_EVENT();
    @track zones = [];
    @track speakers = [];
    @track agenda = [];
    @track faqs = [];
    @track sess = [];
    @track registrations = [];

    @track zoneRecord = DEFAULT_ZONE();
    @track isEditingZone = false;

    @track speakerRecord = DEFAULT_SPEAKER();
    @track isEditingSpeaker = false;
    @track speakerImages = [];

    @track agendaRecord = DEFAULT_AGENDA();
    @track isEditingAgenda = false;
    @track agendaViewMode = 'table';

    @track faqRecord = DEFAULT_FAQ();
    @track isEditingFAQ = false;

    @track sessRecord = DEFAULT_SESS();
    @track isEditingSess = false;

    // Seating Plan State
    @track layoutData = [];
    @track showLayout = false;
    @track columnIndexes = [];
    @track seatingTargetType = 'Event';
    @track selectedSeatingZoneId = null;
    @track isPrimarySeatingPlan = false;
    @track isOverriddenByPrimary = false;
    @track primaryPlanName = '';
    @track showPromptModal = false;
    @track aiPromptText = '';

    // Modals
    @track showRegModal = false;
    @track showNewLocationModal = false;
    @track newLocationTarget = 'event';
    @track newLocationDraft = { name: '', address: '', city: '', stateProvince: '', country: '', zipCode: '' };

    // Self-Contained Lookups State
    @track recentEvents = [];
    @track eventSearchTerm = '';
    @track eventLookupResults = [];
    @track showEventDropdown = false;

    @track userSearchTerm = '';
    @track userLookupResults = [];
    @track showUserDropdown = false;

    @track eventLocSearchTerm = '';
    @track eventLocLookupResults = [];
    @track showEventLocDropdown = false;

    @track zoneLocSearchTerm = '';
    @track zoneLocLookupResults = [];
    @track showZoneLocDropdown = false;

    @track contactSearchTerm = '';
    @track contactLookupResults = [];
    @track showContactDropdown = false;

    // Self-Contained AI Chat & Voice State
    @track showAssistantDrawer = false;
    @track assistantPrompt = '';
    @track assistantMessages = [];
    @track speakReplies = false;
    @track isChatDictating = false;

    @track showVoicePanel = false;
    @track voiceState = 'ready'; // ready | listening | thinking | speaking | paused
    @track voiceMuted = false;
    @track voiceTranscript = '';
    @track voiceStatusNote = '';
    @track voiceLastReply = null;

    _lookupTimers = {};
    _blurTimers = {};
    _axoEngineInstance = null;
    _voiceRecognition = null;
    _chatRecognition = null;
    imageFormats = ['.jpg', '.jpeg', '.png', '.gif', '.webp'];

    quickPrompts = [
        { label: 'Auditorium with Center Aisles', prompt: 'Create an 8x12 auditorium with 2 aisle gaps in the middle and 2 VIP front rows' },
        { label: '10x10 Balcony Seating', prompt: 'Create a 10x10 balcony seating plan with 4 VIP front seats and 2 corner exits' },
        { label: '12x14 Banquet Hall', prompt: 'Create a 12x14 banquet hall layout with 6 main seat sections' },
        { label: 'Conference Room (U-shaped)', prompt: 'Design a conference room seating layout with a U-shaped table arrangement, presentation screen at the front, speaker podium, and space for attendees' }
    ];

    connectedCallback() {
        this.loadRecentEventsList();
        this.loadInitialData();
    }

    disconnectedCallback() {
        Object.values(this._lookupTimers).forEach((t) => clearTimeout(t));
        Object.values(this._blurTimers).forEach((t) => clearTimeout(t));
        this.stopVoiceRecognition();
        this.stopChatDictation();
        stopSpeaking();
    }

    /* ================= INITIAL LOAD & RECENT EVENTS ================= */

    async loadRecentEventsList() {
        try {
            const list = await getRecentEvents();
            this.recentEvents = (list || []).map((e) => ({
                Id: e.Id,
                Name: e.Name,
                subtitle: [e.Event_Status__c, e.Event_Location__r?.Name].filter(Boolean).join(' · ')
            }));
        } catch {
            this.recentEvents = [];
        }
    }

    async handleRefresh() {
        await Promise.all([this.loadRecentEventsList(), this.loadInitialData()]);
        this.showToast('Refreshed', 'Event builder data refreshed.', 'success');
    }

    async loadInitialData() {
        this.isLoading = true;
        this.bannerError = '';
        try {
            const result = await loadEvent({ eventId: this.recordId || null });
            const rawEvt = result?.eventRecord || {};
            this.eventRecord = {
                ...DEFAULT_EVENT(),
                ...rawEvt,
                UserName: rawEvt.User__r?.Name || '',
                LocationName: rawEvt.Event_Location__r?.Name || '',
                Start_Date__c: isoToLocalInput(rawEvt.Start_Date__c),
                End_Date__c: isoToLocalInput(rawEvt.End_Date__c),
                Registration_Start_Date__c: isoToLocalInput(rawEvt.Registration_Start_Date__c),
                Registration_End_Date__c: isoToLocalInput(rawEvt.Registration_End_Date__c)
            };

            this.zones = (result?.zones || []).map((z) => this.formatZone(z));
            this.speakers = (result?.speakers || []).map((s) => this.formatSpeaker(s));
            this.agenda = (result?.agenda || []).map((a) => this.formatAgenda(a));
            this.faqs = (result?.faqs || []).map((f) => this.formatFaq(f));
            this.sess = (result?.sessionExceptions || []).map((sx) => this.formatSessionException(sx));

            if (this.zones.length > 0) {
                this.selectedSeatingZoneId = this.zones[0].Id;
            } else {
                this.seatingTargetType = 'Event';
                this.selectedSeatingZoneId = null;
            }

            if (this.recordId) {
                await Promise.all([this.loadSeatingLayout(false), this.loadRegistrationsCount()]);
            } else {
                this.registrations = [];
                this.layoutData = [];
                this.showLayout = false;
                this.columnIndexes = [];
                this.isPrimarySeatingPlan = false;
                this.isOverriddenByPrimary = false;
            }
            this.syncTextareaValues({ Description__c: this.eventRecord.Description__c || '' });
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    async loadRegistrationsCount() {
        if (!this.recordId) {
            this.registrations = [];
            return;
        }
        try {
            const regs = await getEventRegistrations({ eventId: this.recordId });
            this.registrations = (regs || []).map((r) => ({
                ...r,
                CreatedFormatted: formatDateTimeDisplay(r.CreatedDate)
            }));
        } catch {
            this.registrations = [];
        }
    }

    /* ================= RECORD FORMATTERS ================= */

    formatZone(zone) {
        const status = zone.Status__c || 'Active';
        return {
            ...zone,
            LocationName: zone.Event_Zone_Location__r?.Name || zone.LocationName || '',
            StartFormatted: formatDateTimeDisplay(zone.Start_Date__c),
            EndFormatted: formatDateTimeDisplay(zone.End_Date__c),
            StartInput: isoToLocalInput(zone.Start_Date__c),
            EndInput: isoToLocalInput(zone.End_Date__c),
            RegStartInput: isoToLocalInput(zone.Registration_Start_Date__c),
            RegEndInput: isoToLocalInput(zone.Registration_End_Date__c),
            statusPillClass: status === 'Active' ? 'pill pill-ok' : 'pill pill-neutral'
        };
    }

    formatSpeaker(spk) {
        const active = spk.Active__c !== false;
        const zoneName =
            spk.Event_Zone__r?.Name ||
            this.zones.find((z) => z.Id === spk.Event_Zone__c)?.Name ||
            'All Zones';
        return {
            ...spk,
            ContactName: spk.Contact__r?.Name || spk.ContactName || '',
            Initials: getEventInitials(spk.Name),
            ZoneDisplay: zoneName,
            ActiveLabel: active ? 'Active' : 'Inactive',
            activePillClass: active ? 'pill pill-ok' : 'pill pill-neutral'
        };
    }

    formatAgenda(ag) {
        const spkName =
            ag.Speaker__r?.Name ||
            this.speakers.find((s) => s.Id === ag.Speaker__c)?.Name ||
            '—';
        const znName =
            ag.Event_Zone__r?.Name ||
            this.zones.find((z) => z.Id === ag.Event_Zone__c)?.Name ||
            'General';
        return {
            ...ag,
            Start_Time__c: msToTimeString(ag.Start_Time__c),
            End_Time__c: msToTimeString(ag.End_Time__c),
            SpeakerDisplay: spkName,
            ZoneDisplay: znName
        };
    }

    formatFaq(faq) {
        const active = faq.Is_Active__c !== false;
        return {
            ...faq,
            ActiveLabel: active ? 'Yes' : 'No',
            activePillClass: active ? 'pill pill-ok' : 'pill pill-neutral'
        };
    }

    formatSessionException(sx) {
        return {
            ...sx,
            OriginalFormatted: formatDateDisplay(sx.Original_Date__c),
            NewFormatted: formatDateDisplay(sx.New_Date__c)
        };
    }

    /* ================= HEADER, KPI & HORIZONTAL TABS ================= */

    get headerTitle() {
        return this.eventRecord?.Name?.trim() || 'New Event';
    }

    get eventDisplayTitle() {
        return this.eventRecord?.Name?.trim() || 'New Event';
    }

    get headerTypeValue() {
        return this.eventRecord?.Event_Type__c || 'Event';
    }

    get kpiStatusValue() {
        return this.eventRecord?.Event_Status__c || 'Draft';
    }

    get headerStatusPillClass() {
        const status = this.kpiStatusValue;
        return status === 'Active' || status === 'Approved' ? 'status-pill-dot' : 'status-pill-dot draft';
    }

    get disableEventActions() {
        return !this.recordId || this.isLoading;
    }

    get registrationsCount() {
        return this.registrations.length;
    }

    get maxCapacityDisplay() {
        return this.eventRecord?.Maximum_Registrations__c || 0;
    }

    get kpiRegistrationsSub() {
        const max = Number(this.eventRecord?.Maximum_Registrations__c || 0);
        const remaining = max > 0 ? Math.max(0, max - this.registrations.length) : 0;
        return `${remaining} seats remaining`;
    }

    get kpiSeatingScheduleSub() {
        return `${this.agenda.length} sessions • ${this.speakers.length} speakers`;
    }

    get needsSavedEventWarning() {
        return !this.eventRecord?.Id;
    }

    get eventUserLabel() {
        return this.eventRecord?.UserName || this.eventRecord?.User__c || 'Selected User';
    }

    get eventLocationLabel() {
        return this.eventRecord?.LocationName || this.eventRecord?.Event_Location__c || 'Selected Location';
    }

    get zoneLocationLabel() {
        return this.zoneRecord?.LocationName || this.zoneRecord?.Event_Zone_Location__c || 'Selected Location';
    }

    get speakerContactLabel() {
        return this.speakerRecord?.ContactName || this.speakerRecord?.Contact__c || 'Selected Contact';
    }

    /* Split Date / Time Getters for Side-by-Side Date & Time Inputs */
    get startDatePart() {
        return splitIsoToDateAndTime(this.eventRecord?.Start_Date__c).date;
    }
    get startTimePart() {
        return splitIsoToDateAndTime(this.eventRecord?.Start_Date__c).time;
    }
    get endDatePart() {
        return splitIsoToDateAndTime(this.eventRecord?.End_Date__c).date;
    }
    get endTimePart() {
        return splitIsoToDateAndTime(this.eventRecord?.End_Date__c).time;
    }
    get regStartDatePart() {
        return splitIsoToDateAndTime(this.eventRecord?.Registration_Start_Date__c).date;
    }
    get regStartTimePart() {
        return splitIsoToDateAndTime(this.eventRecord?.Registration_Start_Date__c).time;
    }
    get regEndDatePart() {
        return splitIsoToDateAndTime(this.eventRecord?.Registration_End_Date__c).date;
    }
    get regEndTimePart() {
        return splitIsoToDateAndTime(this.eventRecord?.Registration_End_Date__c).time;
    }

    get selectedWeekDays() {
        return normalizeWeekDays(this.eventRecord?.Week_Days__c);
    }

    get weekDayChips() {
        const selected = new Set(this.selectedWeekDays);
        return WEEKDAY_LIST.map((d) => ({
            label: d,
            value: d,
            cssClass: selected.has(d) ? 'day-chip active' : 'day-chip'
        }));
    }

    get eventTypeOptions() {
        const current = this.eventRecord?.Event_Type__c || 'Event';
        return ['Event', 'Expert Event'].map((val) => ({
            label: val,
            value: val,
            selected: val === current
        }));
    }

    get eventStatusOptions() {
        const current = this.eventRecord?.Event_Status__c || 'Active';
        const vals = ['Active', 'Draft', 'Approved', 'Planned', 'Completed'];
        if (current && !vals.includes(current)) {
            vals.unshift(current);
        }
        return vals.map((val) => ({ label: val, value: val, selected: val === current }));
    }

    get zoneStatusOptions() {
        const current = this.zoneRecord?.Status__c || 'Active';
        return ['Active', 'Planned'].map((val) => ({
            label: val,
            value: val,
            selected: val === current
        }));
    }

    get faqCategorySelectOptions() {
        const current = this.faqRecord?.Category__c || 'General';
        return ['General', 'Registration', 'Venue', 'Schedule', 'Pricing'].map((val) => ({
            label: val,
            value: val,
            selected: val === current
        }));
    }

    get agendaSpeakerOptions() {
        const current = this.agendaRecord?.Speaker__c || '';
        return this.speakers.map((s) => ({
            label: s.Name,
            value: s.Id,
            selected: s.Id === current
        }));
    }

    get agendaZoneOptions() {
        const current = this.agendaRecord?.Event_Zone__c || '';
        return this.zones.map((z) => ({
            label: z.Name,
            value: z.Id,
            selected: z.Id === current
        }));
    }

    get speakerZoneOptions() {
        const current = this.speakerRecord?.Event_Zone__c || '';
        return this.zones.map((z) => ({
            label: z.Name,
            value: z.Id,
            selected: z.Id === current
        }));
    }

    get totalSeatsCount() {
        return countMatrixSeats(this.layoutData);
    }

    get hasZoneSeatingInfo() {
        return this.zones.some((z) => z.Has_Seating__c);
    }

    get zoneSeatingInfoText() {
        const seatingZones = this.zones.filter((z) => z.Has_Seating__c);
        if (seatingZones.length === 1) {
            return `Zone "${seatingZones[0].Name}" has a seating plan configured. Switch target to 'Zone Level' to view or edit it.`;
        }
        return `This event has ${seatingZones.length} zones with seating plans configured. Switch target to 'Zone Level' to view or edit them.`;
    }

    get readinessSummary() {
        return computeReadinessChecklist(this.eventRecord, this.zones, this.layoutData);
    }

    get readinessPct() {
        return this.readinessSummary.pct;
    }

    get readinessBadgeClass() {
        return this.readinessPct === 100 ? 'pill pill-ok tabular' : 'pill pill-neutral tabular';
    }

    get tabs() {
        return [
            { label: 'Event Details', value: 'event', icon: 'utility:date_input', showCount: false, count: null, hasNotification: false },
            { label: 'Zones', value: 'zones', icon: 'utility:groups', showCount: true, count: this.zones.length, hasNotification: false },
            { label: 'Seating Plan', value: 'seating', icon: 'utility:table', showCount: this.totalSeatsCount > 0, count: this.totalSeatsCount, hasNotification: this.hasZoneSeatingInfo },
            { label: 'Agenda', value: 'agenda', icon: 'utility:clock', showCount: true, count: this.agenda.length, hasNotification: false },
            { label: 'Speakers', value: 'speakers', icon: 'utility:user', showCount: true, count: this.speakers.length, hasNotification: false },
            { label: 'FAQs', value: 'faq', icon: 'utility:help', showCount: true, count: this.faqs.length, hasNotification: false },
            { label: 'Session Exceptions', value: 'sess', icon: 'utility:warning', showCount: true, count: this.sess.length, hasNotification: false }
        ].map((tab) => ({
            ...tab,
            ariaSelected: String(tab.value === this.activeTab),
            className: tab.value === this.activeTab ? 'eb-tab active' : 'eb-tab'
        }));
    }

    get isEventTab() { return this.activeTab === 'event'; }
    get isZonesTab() { return this.activeTab === 'zones'; }
    get isSeatingTab() { return this.activeTab === 'seating'; }
    get isAgendaTab() { return this.activeTab === 'agenda'; }
    get isSpeakersTab() { return this.activeTab === 'speakers'; }
    get isFaqTab() { return this.activeTab === 'faq'; }
    get isSessTab() { return this.activeTab === 'sess'; }

    get zoneFormTitle() { return this.isEditingZone ? 'Edit Zone' : 'New Zone'; }
    get zoneSaveLabel() { return this.isEditingZone ? 'Update Zone' : 'Add Zone'; }
    get speakerFormTitle() { return this.isEditingSpeaker ? 'Edit Speaker' : 'New Speaker'; }
    get speakerSaveLabel() { return this.isEditingSpeaker ? 'Update Speaker' : 'Add Speaker'; }
    get agendaFormTitle() { return this.isEditingAgenda ? 'Edit Agenda' : 'New Agenda'; }
    get agendaSaveLabel() { return this.isEditingAgenda ? 'Update Agenda' : 'Add Agenda'; }
    get faqFormTitle() { return this.isEditingFAQ ? 'Edit FAQ' : 'New FAQ'; }
    get faqSaveLabel() { return this.isEditingFAQ ? 'Update FAQ' : 'Add FAQ'; }
    get sessFormTitle() { return this.isEditingSess ? 'Edit Session Exception' : 'New Session Exception'; }
    get sessSaveLabel() { return this.isEditingSess ? 'Update Exception' : 'Add Exception'; }

    /* ================= SELF-CONTAINED LOOKUPS ================= */

    handleLookupFocus(event) {
        const type = event.target.dataset.lookup;
        clearTimeout(this._blurTimers[type]);
        this.runLookup(type, event.target.value || '');
    }

    handleLookupInput(event) {
        const type = event.target.dataset.lookup;
        const val = event.target.value || '';
        this.setLookupSearchTerm(type, val);
        clearTimeout(this._lookupTimers[type]);
        this._lookupTimers[type] = startTimer(() => {
            this.runLookup(type, val);
        }, 220);
    }

    handleLookupBlur(event) {
        const type = event.target.dataset.lookup;
        clearTimeout(this._blurTimers[type]);
        this._blurTimers[type] = startTimer(() => {
            this.setDropdownVisible(type, false);
        }, 180);
    }

    setLookupSearchTerm(type, val) {
        if (type === 'event') this.eventSearchTerm = val;
        else if (type === 'user') this.userSearchTerm = val;
        else if (type === 'eventLocation') this.eventLocSearchTerm = val;
        else if (type === 'zoneLocation') this.zoneLocSearchTerm = val;
        else if (type === 'speakerContact') this.contactSearchTerm = val;
    }

    setDropdownVisible(type, visible) {
        if (type === 'event') this.showEventDropdown = visible;
        else if (type === 'user') this.showUserDropdown = visible;
        else if (type === 'eventLocation') this.showEventLocDropdown = visible;
        else if (type === 'zoneLocation') this.showZoneLocDropdown = visible;
        else if (type === 'speakerContact') this.showContactDropdown = visible;
    }

    async runLookup(type, term) {
        const objectMap = {
            event: 'Event__c',
            user: 'User',
            eventLocation: 'Expert_Location__c',
            zoneLocation: 'Expert_Location__c',
            speakerContact: 'Contact'
        };
        const objName = objectMap[type];
        if (!objName) return;
        try {
            let rows;
            if (type === 'event' && !term.trim() && this.recentEvents.length > 0) {
                rows = this.recentEvents;
            } else {
                const res = await searchBuilderRecords({
                    objectName: objName,
                    searchTerm: term,
                    eventId: this.recordId || null
                });
                rows = (res || []).map((r) => ({ Id: r.Id, Name: r.Name, subtitle: '' }));
            }
            if (type === 'event') this.eventLookupResults = rows;
            else if (type === 'user') this.userLookupResults = rows;
            else if (type === 'eventLocation') this.eventLocLookupResults = rows;
            else if (type === 'zoneLocation') this.zoneLocLookupResults = rows;
            else if (type === 'speakerContact') this.contactLookupResults = rows;
            this.setDropdownVisible(type, true);
        } catch {
            this.setDropdownVisible(type, false);
        }
    }

    handleLookupSelect(event) {
        event.preventDefault();
        const type = event.currentTarget.dataset.lookup;
        const id = event.currentTarget.dataset.id;
        const name = event.currentTarget.dataset.name;
        this.setDropdownVisible(type, false);
        this.setLookupSearchTerm(type, '');

        if (type === 'event') {
            this._recordId = id;
            this.clearSubForms();
            this.loadInitialData();
        } else if (type === 'user') {
            this.eventRecord = { ...this.eventRecord, User__c: id, UserName: name };
        } else if (type === 'eventLocation') {
            this.eventRecord = { ...this.eventRecord, Event_Location__c: id, LocationName: name };
        } else if (type === 'zoneLocation') {
            this.zoneRecord = { ...this.zoneRecord, Event_Zone_Location__c: id, LocationName: name };
        } else if (type === 'speakerContact') {
            this.speakerRecord = { ...this.speakerRecord, Contact__c: id, ContactName: name };
        }
    }

    handleEventLookupRemove() {
        this.handleNewBlankEvent();
    }

    handleNewBlankEvent() {
        this._recordId = null;
        this.eventSearchTerm = '';
        this.eventRecord = DEFAULT_EVENT();
        this.zones = [];
        this.speakers = [];
        this.agenda = [];
        this.faqs = [];
        this.sess = [];
        this.registrations = [];
        this.layoutData = [];
        this.showLayout = false;
        this.columnIndexes = [];
        this.seatingTargetType = 'Event';
        this.selectedSeatingZoneId = null;
        this.isPrimarySeatingPlan = false;
        this.isOverriddenByPrimary = false;
        this.clearSubForms();
        this.syncTextareaValues({ Description__c: '' });
        this.activeTab = 'event';
    }

    clearSubForms() {
        this.clearZoneForm();
        this.clearSpeakerForm();
        this.clearAgendaForm();
        this.clearFAQForm();
        this.clearSessForm();
    }

    /* ================= TAB 1: EVENT DETAILS ================= */

    handleTabChange(event) {
        const nextTab = event.currentTarget.dataset.name;
        if (!nextTab) return;
        this.activeTab = nextTab;
        if (nextTab === 'seating' && (!this.layoutData || !this.layoutData.length) && this.recordId) {
            this.loadSeatingLayout(false);
        }
    }

    handleKpiRegistrationsClick() {
        if (this.recordId) {
            this.eventRegList();
        }
    }

    handleEventInput(event) {
        const field = event.target.dataset.field;
        this.eventRecord = { ...this.eventRecord, [field]: event.target.value };
    }

    handleEventDateTimePart(event) {
        const field = event.target.dataset.field;
        const part = event.target.dataset.part;
        const val = event.target.value;
        const current = splitIsoToDateAndTime(this.eventRecord[field]);
        const nextDate = part === 'date' ? val : current.date;
        const fallback = field.includes('End_') ? '17:00' : '09:00';
        const nextTime = part === 'time' ? val : current.time || fallback;
        this.eventRecord = {
            ...this.eventRecord,
            [field]: combineDateAndTime(nextDate, nextTime, fallback)
        };
    }

    handleEventCheckbox(event) {
        const field = event.target.dataset.field;
        this.eventRecord = { ...this.eventRecord, [field]: event.target.checked };
    }

    handleUserRemove() {
        this.eventRecord = { ...this.eventRecord, User__c: null, UserName: '' };
    }

    handleLocRemove() {
        this.eventRecord = { ...this.eventRecord, Event_Location__c: null, LocationName: '' };
    }

    handleToggleWeekDay(event) {
        const day = event.currentTarget.dataset.day;
        const current = this.selectedWeekDays;
        const updated = current.includes(day)
            ? current.filter((d) => d !== day)
            : WEEKDAY_LIST.filter((d) => current.includes(d) || d === day);
        this.eventRecord = { ...this.eventRecord, Week_Days__c: updated.join(';') };
    }

    validateEvent() {
        if (!this.eventRecord.Name?.trim()) throw new Error('Event Name is required.');
        if (!this.eventRecord.User__c) throw new Error('Organizer User is required.');
        if (!this.eventRecord.Start_Date__c) throw new Error('Start Date / Time is required.');
        if (!this.eventRecord.End_Date__c) throw new Error('End Date / Time is required.');
        if (!this.eventRecord.Registration_Start_Date__c) throw new Error('Registration Start Date is required.');
        if (!this.eventRecord.Registration_End_Date__c) throw new Error('Registration End Date is required.');
        if (!this.eventRecord.Event_Location__c) throw new Error('Event Location is required.');
        if (!this.eventRecord.Week_Days__c) throw new Error('Select at least one Week Day.');
        if (!this.eventRecord.Maximum_Registrations__c || Number(this.eventRecord.Maximum_Registrations__c) < 1) {
            throw new Error('Maximum Registrations must be at least 1.');
        }
    }

    async saveEvent() {
        try {
            this.validateEvent();
            this.isLoading = true;
            const payload = buildCleanEventPayload(this.eventRecord);
            const savedId = await saveEvent({ eventRecord: payload });
            this.eventRecord = { ...this.eventRecord, Id: savedId };
            this._recordId = savedId;
            this.showToast('Success', 'Event saved successfully!', 'success');
            this.loadRecentEventsList();
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= TAB 2: ZONES ================= */

    handleZoneInput(event) {
        const field = event.target.dataset.field;
        this.zoneRecord = { ...this.zoneRecord, [field]: event.target.value };
    }

    handleZoneCheckbox(event) {
        const field = event.target.dataset.field;
        this.zoneRecord = { ...this.zoneRecord, [field]: event.target.checked };
    }

    handleZoneLocRemove() {
        this.zoneRecord = { ...this.zoneRecord, Event_Zone_Location__c: null, LocationName: '' };
    }

    clearZoneForm() {
        this.zoneRecord = DEFAULT_ZONE();
        this.isEditingZone = false;
    }

    async saveZone() {
        try {
            if (!this.eventRecord?.Id) throw new Error('Save the Event first before adding zones.');
            if (!this.zoneRecord.Name?.trim()) throw new Error('Zone Name is required.');
            this.isLoading = true;
            const payload = buildCleanZonePayload(this.zoneRecord, this.eventRecord.Id);
            const result = await saveZones({ zones: [payload] });
            const formatted = this.formatZone(result[0]);
            if (this.isEditingZone) {
                this.zones = this.zones.map((z) => (z.Id === formatted.Id ? formatted : z));
                this.showToast('Success', 'Zone updated', 'success');
            } else {
                this.zones = [formatted, ...this.zones];
                if (!this.selectedSeatingZoneId) {
                    this.selectedSeatingZoneId = formatted.Id;
                }
                this.showToast('Success', 'Zone added', 'success');
            }
            this.clearZoneForm();
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    handleEditZone(event) {
        const id = event.currentTarget.dataset.id;
        const row = this.zones.find((z) => z.Id === id);
        if (!row) return;
        this.zoneRecord = {
            ...row,
            Start_Date__c: row.StartInput || isoToLocalInput(row.Start_Date__c),
            End_Date__c: row.EndInput || isoToLocalInput(row.End_Date__c),
            Registration_Start_Date__c: row.RegStartInput || isoToLocalInput(row.Registration_Start_Date__c),
            Registration_End_Date__c: row.RegEndInput || isoToLocalInput(row.Registration_End_Date__c)
        };
        this.isEditingZone = true;
    }

    async handleDeleteZone(event) {
        const id = event.currentTarget.dataset.id;
        try {
            this.isLoading = true;
            await deleteZone({ zoneId: id });
            this.zones = this.zones.filter((z) => z.Id !== id);
            if (this.selectedSeatingZoneId === id) {
                this.selectedSeatingZoneId = this.zones[0]?.Id || null;
            }
            this.showToast('Deleted', 'Zone deleted', 'success');
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= TAB 3: SEATING PLAN ================= */

    get seatingTargetOptions() {
        const opts = [{ label: 'Event Level', value: 'Event', selected: this.seatingTargetType === 'Event' }];
        if (this.zones.length > 0) {
            opts.push({ label: 'Zone Level', value: 'Zone', selected: this.seatingTargetType === 'Zone' });
        }
        return opts;
    }

    get isZoneSeatingTarget() {
        return this.seatingTargetType === 'Zone';
    }

    get seatingZoneOptions() {
        return this.zones.map((z) => ({
            label: `${z.Name}${z.Has_Seating__c ? ' ✓ (Seating Configured)' : ' (No Seating)'}`,
            value: z.Id,
            selected: z.Id === this.selectedSeatingZoneId
        }));
    }

    get activeSeatingMaxCap() {
        if (this.isZoneSeatingTarget) {
            const z = this.zones.find((item) => item.Id === this.selectedSeatingZoneId);
            return Number(z?.Maximum_Registrations__c || this.eventRecord?.Maximum_Registrations__c || 0);
        }
        return Number(this.eventRecord?.Maximum_Registrations__c || 0);
    }

    get seatingCapacityLabel() {
        const max = this.activeSeatingMaxCap;
        return `${this.totalSeatsCount} seats / max ${max || '∞'}`;
    }

    get seatingCapacityPillClass() {
        const max = this.activeSeatingMaxCap;
        if (max > 0 && this.totalSeatsCount > max) {
            return 'pill pill-bad tabular';
        }
        return 'pill pill-ok tabular';
    }

    handleSeatingTargetChange(event) {
        this.seatingTargetType = event.target.value;
        this.showLayout = false;
        this.layoutData = [];
        if (this.seatingTargetType === 'Zone' && this.zones.length > 0) {
            this.selectedSeatingZoneId = this.selectedSeatingZoneId || this.zones[0].Id;
        } else {
            this.selectedSeatingZoneId = null;
        }
        this.loadSeatingLayout(true);
    }

    handleSeatingZoneChange(event) {
        this.selectedSeatingZoneId = event.target.value;
        this.loadSeatingLayout(true);
    }

    handlePrimaryCheckboxChange(event) {
        this.isPrimarySeatingPlan = event.target.checked;
    }

    updateColumnIndexes() {
        if (this.layoutData.length > 0 && this.layoutData[0]?.cells) {
            this.columnIndexes = Array.from({ length: this.layoutData[0].cells.length }, (_, i) => i);
        } else {
            this.columnIndexes = [];
        }
    }

    async loadSeatingLayout(userInitiated = false) {
        if (!this.eventRecord?.Id) {
            this.layoutData = [];
            this.showLayout = false;
            this.columnIndexes = [];
            return;
        }
        const zoneId = this.isZoneSeatingTarget ? this.selectedSeatingZoneId : null;
        if (this.isZoneSeatingTarget && !zoneId) {
            this.layoutData = [];
            this.showLayout = false;
            this.columnIndexes = [];
            return;
        }
        try {
            this.isLoading = true;
            const details = await getSeatingPlanDetails({ eventId: this.eventRecord.Id, eventZoneId: zoneId });
            this.isPrimarySeatingPlan = Boolean(details?.isPrimary);
            this.isOverriddenByPrimary = Boolean(details?.isOverriddenByPrimary);
            this.primaryPlanName = details?.primaryPlanName || '';
            const layoutStr = details?.layoutJson || '[]';
            const extracted = extractJsonArray(layoutStr);
            if (extracted && extracted !== '[]') {
                const parsed = JSON.parse(extracted);
                this.layoutData = processSeatingMatrix(parsed);
                this.showLayout = this.layoutData.length > 0;
                this.updateColumnIndexes();
                if (userInitiated) {
                    const targetName = this.isZoneSeatingTarget
                        ? this.zones.find((z) => z.Id === zoneId)?.Name || 'Zone'
                        : 'Event';
                    this.showToast('Info', `Loaded seating plan for ${targetName}.`, 'info');
                }
            } else {
                this.layoutData = [];
                this.showLayout = false;
                this.columnIndexes = [];
                if (userInitiated) {
                    const targetName = this.isZoneSeatingTarget
                        ? this.zones.find((z) => z.Id === zoneId)?.Name || 'Zone'
                        : 'Event';
                    this.showToast('Info', `No seating plan found for ${targetName} — create or upload one.`, 'info');
                }
            }
        } catch {
            this.layoutData = [];
            this.showLayout = false;
            this.columnIndexes = [];
        } finally {
            this.isLoading = false;
        }
    }

    handleCreateManualLayout() {
        this.layoutData = createSeatMatrix(10, 10, 'full');
        this.showLayout = true;
        this.updateColumnIndexes();
    }

    handleResetLayout() {
        this.layoutData = createSeatMatrix(10, 10, 'empty');
        this.showLayout = true;
        this.updateColumnIndexes();
        this.showToast('Info', 'Reset layout to 10x10 blank grid.', 'info');
    }

    openPromptModal() {
        this.showPromptModal = true;
    }

    closePromptModal() {
        this.showPromptModal = false;
    }

    handlePromptChange(event) {
        this.aiPromptText = event.target.value;
    }

    handleSelectQuickPrompt(event) {
        this.aiPromptText = event.currentTarget.dataset.prompt;
        const ta = this.template.querySelector('textarea[data-promptinput="true"]');
        if (ta) {
            ta.value = this.aiPromptText;
        }
    }

    async handleGenerateFromPrompt() {
        if (!this.aiPromptText?.trim()) {
            this.showToast('Warning', 'Please enter a prompt describing the seating plan.', 'warning');
            return;
        }
        try {
            this.isLoading = true;
            const result = await generateSeatingLayoutFromPrompt({ promptText: this.aiPromptText });
            if (!result || result.startsWith('Error:')) {
                throw new Error(result || 'Failed to generate layout from prompt.');
            }
            const json = extractJsonArray(result);
            if (!json) {
                throw new Error('Could not parse AI matrix JSON output.');
            }
            this.layoutData = processSeatingMatrix(JSON.parse(json));
            this.showLayout = this.layoutData.length > 0;
            this.updateColumnIndexes();
            this.showPromptModal = false;
            this.aiPromptText = '';
            this.showToast('Success', 'AI generated seating layout successfully!', 'success');
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    openFileUpload() {
        const el = this.template.querySelector('.fileInput');
        if (!el) return;
        el.value = null;
        el.click();
    }

    handleFileChange(event) {
        const files = event?.target?.files;
        if (!files || files.length === 0) return;
        const uploadedFile = files[0];
        this.showToast('Info', 'Analyzing layout image via AI...', 'info');
        this.isLoading = true;
        const reader = new FileReader();
        reader.onloadend = async () => {
            const raw = reader.result || '';
            const base64 = raw.includes(',') ? raw.split(',')[1] : '';
            try {
                if (!base64) throw new Error('Could not read image file data.');
                const resp = await getSeatingLayout({ base64Image: base64 });
                let matrix;
                if (Array.isArray(resp)) {
                    matrix = resp;
                } else if (typeof resp === 'string') {
                    if (resp.startsWith('Error:')) throw new Error(resp);
                    const json = extractJsonArray(resp);
                    if (!json) throw new Error('Failed to extract JSON matrix from AI response.');
                    matrix = JSON.parse(json);
                } else if (resp?.matrix) {
                    matrix = resp.matrix;
                } else {
                    throw new Error('Unexpected AI layout response format.');
                }
                this.layoutData = processSeatingMatrix(matrix);
                this.showLayout = this.layoutData.length > 0;
                this.updateColumnIndexes();
                this.showToast('Success', 'Seating layout analyzed successfully!', 'success');
            } catch (err) {
                this.showError(err);
            } finally {
                this.isLoading = false;
            }
        };
        reader.readAsDataURL(uploadedFile);
    }

    handleCellClick(event) {
        const r = parseInt(event.currentTarget.dataset.rowId, 10);
        const c = parseInt(event.currentTarget.dataset.seatId, 10);
        const next = JSON.parse(JSON.stringify(this.layoutData));
        const cell = next[r].cells[c];
        if (!cell.isSeat) {
            cell.isSeat = true;
            cell.class = 'seat';
            this.layoutData = renumberSeatMatrix(next);
            return;
        }
        next.forEach((row) => row.cells.forEach((x) => { if (x.class === 'selected') x.class = 'seat'; }));
        cell.class = cell.class === 'selected' ? 'seat' : 'selected';
        this.layoutData = next;
    }

    handleCellDoubleClick(event) {
        const r = parseInt(event.currentTarget.dataset.rowId, 10);
        const c = parseInt(event.currentTarget.dataset.seatId, 10);
        const next = JSON.parse(JSON.stringify(this.layoutData));
        const cell = next[r].cells[c];
        if (cell.isSeat) {
            cell.isSeat = false;
            cell.class = 'aisle';
            cell.text = '';
            this.layoutData = renumberSeatMatrix(next);
        }
    }

    handleAddRowAt(event) {
        const rowIndex = parseInt(event.currentTarget.dataset.row, 10);
        const cols = this.layoutData[0].cells.length;
        const newRow = {
            id: `row-${Date.now()}`,
            cells: Array.from({ length: cols }, (_, c) => ({
                id: `seat-${rowIndex + 1}-${c + 1}-${Date.now()}`,
                isSeat: true,
                class: 'seat',
                text: ''
            }))
        };
        const updated = [...this.layoutData];
        updated.splice(rowIndex + 1, 0, newRow);
        this.layoutData = renumberSeatMatrix(updated);
        this.updateColumnIndexes();
    }

    handleRemoveRowAt(event) {
        const rowIndex = parseInt(event.currentTarget.dataset.row, 10);
        if (this.layoutData.length <= 1) {
            this.showToast('Warning', 'Cannot remove all rows.', 'warning');
            return;
        }
        const updated = [...this.layoutData];
        updated.splice(rowIndex, 1);
        this.layoutData = renumberSeatMatrix(updated);
        this.updateColumnIndexes();
    }

    handleAddColumnAt(event) {
        const colIndex = parseInt(event.currentTarget.dataset.col, 10);
        const updated = this.layoutData.map((row, rIdx) => {
            const newCells = [...row.cells];
            newCells.splice(colIndex + 1, 0, {
                id: `seat-${rIdx + 1}-${colIndex + 2}-${Date.now()}`,
                isSeat: true,
                class: 'seat',
                text: ''
            });
            return { ...row, cells: newCells };
        });
        this.layoutData = renumberSeatMatrix(updated);
        this.updateColumnIndexes();
    }

    handleRemoveColumnAt(event) {
        const colIndex = parseInt(event.currentTarget.dataset.col, 10);
        if (this.layoutData[0].cells.length <= 1) {
            this.showToast('Warning', 'Cannot remove all columns.', 'warning');
            return;
        }
        const updated = this.layoutData.map((row) => {
            const newCells = [...row.cells];
            newCells.splice(colIndex, 1);
            return { ...row, cells: newCells };
        });
        this.layoutData = renumberSeatMatrix(updated);
        this.updateColumnIndexes();
    }

    async handleSaveLayout() {
        if (!this.eventRecord?.Id) {
            this.showToast('Warning', 'Please save or select an Event first.', 'warning');
            return;
        }
        if (!this.layoutData.length) {
            this.showToast('Warning', 'Create or upload a seating layout first.', 'warning');
            return;
        }
        const isZone = this.isZoneSeatingTarget;
        const targetZoneId = isZone ? this.selectedSeatingZoneId : null;
        if (isZone && !targetZoneId) {
            this.showToast('Warning', 'Please select an Event Zone to save the layout.', 'warning');
            return;
        }
        const totalSeats = this.totalSeatsCount;
        try {
            this.isLoading = true;
            const maxRegs = await getMaxRegistrations({
                eventId: isZone ? null : this.eventRecord.Id,
                eventZoneId: targetZoneId
            });
            if (maxRegs && totalSeats > maxRegs) {
                this.showToast(
                    'Error',
                    `Your layout has ${totalSeats} seats, but maximum allowed registrations is ${maxRegs}.`,
                    'error'
                );
                return;
            }
            const layoutJson = JSON.stringify(this.layoutData);
            const targetName = isZone ? 'Zone Seating Plan' : 'Event Seating Plan';
            await saveSeatingPlan({
                layoutJson,
                eventId: this.eventRecord.Id,
                eventZoneId: targetZoneId,
                layoutName: targetName,
                isPrimary: this.isPrimarySeatingPlan
            });
            if (isZone) {
                const zoneObj = this.zones.find((z) => z.Id === targetZoneId);
                if (zoneObj && !zoneObj.Has_Seating__c) {
                    await saveZones({ zones: [{ Id: targetZoneId, Has_Seating__c: true }] });
                    this.zones = this.zones.map((z) => (z.Id === targetZoneId ? { ...z, Has_Seating__c: true } : z));
                }
            } else if (!this.eventRecord.Has_Seating__c) {
                this.eventRecord = { ...this.eventRecord, Has_Seating__c: true };
                await saveEvent({ eventRecord: buildCleanEventPayload(this.eventRecord) });
            }
            this.showToast('Success', 'Seating layout saved successfully!', 'success');
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= TAB 4: AGENDA ================= */

    get isAgendaTableView() {
        return this.agendaViewMode === 'table';
    }

    get agendaTableViewClass() {
        return this.agendaViewMode === 'table' ? 'active' : '';
    }

    get agendaTimelineViewClass() {
        return this.agendaViewMode === 'timeline' ? 'active' : '';
    }

    get agendaByDate() {
        const grouped = {};
        this.agenda.forEach((a) => {
            const key = a.Event_Date__c || 'Unscheduled';
            if (!grouped[key]) {
                grouped[key] = {
                    date: key,
                    dateLabel: key === 'Unscheduled' ? 'Unscheduled' : formatDateDisplay(key),
                    items: []
                };
            }
            grouped[key].items.push(a);
        });
        return Object.values(grouped).sort((a, b) => (a.date > b.date ? 1 : -1));
    }

    handleAgendaViewChange(event) {
        this.agendaViewMode = event.currentTarget.dataset.view;
    }

    handleAgendaInput(event) {
        const field = event.target.dataset.field;
        this.agendaRecord = { ...this.agendaRecord, [field]: event.target.value };
    }

    clearAgendaForm() {
        this.agendaRecord = DEFAULT_AGENDA();
        this.isEditingAgenda = false;
        this.syncTextareaValues({ Description__c: '' });
    }

    async saveAgenda() {
        try {
            if (!this.eventRecord?.Id) throw new Error('Save the Event first before adding agenda sessions.');
            if (!this.agendaRecord.Name?.trim()) throw new Error('Agenda Name is required.');
            if (!this.agendaRecord.Description__c?.trim()) throw new Error('Description is required.');
            this.isLoading = true;
            const payload = buildCleanAgendaPayload(this.agendaRecord, this.eventRecord.Id);
            const result = await saveAgendas({ agendas: [payload] });
            const formatted = this.formatAgenda(result[0]);
            if (this.isEditingAgenda) {
                this.agenda = this.agenda.map((a) => (a.Id === formatted.Id ? formatted : a));
                this.showToast('Success', 'Agenda updated', 'success');
            } else {
                this.agenda = [...this.agenda, formatted];
                this.showToast('Success', 'Agenda added', 'success');
            }
            this.clearAgendaForm();
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    handleEditAgenda(event) {
        const id = event.currentTarget.dataset.id;
        const row = this.agenda.find((a) => a.Id === id);
        if (!row) return;
        this.agendaRecord = { ...row };
        this.isEditingAgenda = true;
        this.syncTextareaValues({ Description__c: row.Description__c || '' });
    }

    async handleDeleteAgenda(event) {
        const id = event.currentTarget.dataset.id;
        try {
            this.isLoading = true;
            await deleteAgenda({ agendaId: id });
            this.agenda = this.agenda.filter((a) => a.Id !== id);
            this.showToast('Deleted', 'Agenda deleted', 'success');
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= TAB 5: SPEAKERS ================= */

    handleSpeakerInput(event) {
        const field = event.target.dataset.field;
        this.speakerRecord = { ...this.speakerRecord, [field]: event.target.value };
    }

    handleSpeakerCheckbox(event) {
        const field = event.target.dataset.field;
        this.speakerRecord = { ...this.speakerRecord, [field]: event.target.checked };
    }

    handleSpeakerContactRemove() {
        this.speakerRecord = { ...this.speakerRecord, Contact__c: null, ContactName: '' };
    }

    clearSpeakerForm() {
        this.speakerRecord = DEFAULT_SPEAKER();
        this.isEditingSpeaker = false;
        this.speakerImages = [];
        this.syncTextareaValues({ Description__c: '' });
    }

    async loadSpeakerImages(speakerId) {
        if (!speakerId) {
            this.speakerImages = [];
            return;
        }
        try {
            const imgs = await getSpeakerImages({ speakerId });
            this.speakerImages = imgs || [];
        } catch {
            this.speakerImages = [];
        }
    }

    handleSpeakerUpload(event) {
        const uploadedFiles = event.detail?.files || [];
        if (uploadedFiles.length > 0) {
            const added = uploadedFiles.map((f) => ({
                contentVersionId: f.contentVersionId,
                contentDocumentId: f.documentId,
                title: f.name,
                url: `/sfc/servlet.shepherd/version/download/${f.contentVersionId}`
            }));
            this.speakerImages = [...this.speakerImages, ...added];
            this.showToast('Success', `${uploadedFiles.length} image(s) uploaded`, 'success');
        }
    }

    async handleDeleteSpeakerImage(event) {
        const contentDocumentId = event.currentTarget.dataset.docid;
        try {
            this.isLoading = true;
            await deleteSpeakerImage({ contentDocumentId });
            this.speakerImages = this.speakerImages.filter((img) => img.contentDocumentId !== contentDocumentId);
            this.showToast('Deleted', 'Image deleted', 'success');
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    async saveSpeaker() {
        try {
            if (!this.eventRecord?.Id) throw new Error('Save the Event first before adding speakers.');
            if (!this.speakerRecord.Name?.trim()) throw new Error('Speaker Name is required.');
            this.isLoading = true;
            const payload = buildCleanSpeakerPayload(this.speakerRecord, this.eventRecord.Id);
            const result = await saveSpeakers({ speakers: [payload] });
            const formatted = this.formatSpeaker(result[0]);
            if (this.isEditingSpeaker) {
                this.speakers = this.speakers.map((s) => (s.Id === formatted.Id ? formatted : s));
                this.showToast('Success', 'Speaker updated', 'success');
                this.clearSpeakerForm();
            } else {
                this.speakers = [...this.speakers, formatted];
                this.showToast('Success', 'Speaker added', 'success');
                this.speakerRecord = { ...formatted };
                this.isEditingSpeaker = true;
                await this.loadSpeakerImages(formatted.Id);
            }
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    async handleEditSpeaker(event) {
        const id = event.currentTarget.dataset.id;
        const row = this.speakers.find((s) => s.Id === id);
        if (!row) return;
        this.speakerRecord = { ...row };
        this.isEditingSpeaker = true;
        this.syncTextareaValues({ Description__c: row.Description__c || '' });
        await this.loadSpeakerImages(row.Id);
    }

    async handleDeleteSpeaker(event) {
        const id = event.currentTarget.dataset.id;
        try {
            this.isLoading = true;
            await deleteSpeaker({ speakerId: id });
            this.speakers = this.speakers.filter((s) => s.Id !== id);
            this.showToast('Deleted', 'Speaker deleted', 'success');
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= TAB 6: FAQs ================= */

    handleFAQInput(event) {
        const field = event.target.dataset.field;
        this.faqRecord = { ...this.faqRecord, [field]: event.target.value };
    }

    handleFAQCheckbox(event) {
        const field = event.target.dataset.field;
        this.faqRecord = { ...this.faqRecord, [field]: event.target.checked };
    }

    clearFAQForm() {
        this.faqRecord = DEFAULT_FAQ();
        this.isEditingFAQ = false;
        this.syncTextareaValues({ Question__c: '', Answer__c: '' });
    }

    async saveFAQ() {
        try {
            if (!this.eventRecord?.Id) throw new Error('Save the Event first before adding FAQs.');
            if (!this.faqRecord.Question__c?.trim()) throw new Error('Question is required.');
            if (!this.faqRecord.Answer__c?.trim()) throw new Error('Answer is required.');
            this.isLoading = true;
            const payload = buildCleanFaqPayload(this.faqRecord, this.eventRecord.Id);
            const result = await saveFAQs({ faqs: [payload] });
            const formatted = this.formatFaq(result[0]);
            if (this.isEditingFAQ) {
                this.faqs = this.faqs.map((f) => (f.Id === formatted.Id ? formatted : f));
                this.showToast('Success', 'FAQ updated', 'success');
            } else {
                this.faqs = [...this.faqs, formatted];
                this.showToast('Success', 'FAQ added', 'success');
            }
            this.clearFAQForm();
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    handleEditFAQ(event) {
        const id = event.currentTarget.dataset.id;
        const row = this.faqs.find((f) => f.Id === id);
        if (!row) return;
        this.faqRecord = { ...row };
        this.isEditingFAQ = true;
        this.syncTextareaValues({ Question__c: row.Question__c || '', Answer__c: row.Answer__c || '' });
    }

    async handleDeleteFAQ(event) {
        const id = event.currentTarget.dataset.id;
        try {
            this.isLoading = true;
            await deleteFAQ({ faqId: id });
            this.faqs = this.faqs.filter((f) => f.Id !== id);
            this.showToast('Deleted', 'FAQ deleted', 'success');
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= TAB 7: SESSION EXCEPTIONS ================= */

    handleSessInput(event) {
        const field = event.target.dataset.field;
        this.sessRecord = { ...this.sessRecord, [field]: event.target.value };
    }

    clearSessForm() {
        this.sessRecord = DEFAULT_SESS();
        this.isEditingSess = false;
        this.syncTextareaValues({ Reason__c: '' });
    }

    syncTextareaValues(fieldMap) {
        Object.entries(fieldMap || {}).forEach(([field, val]) => {
            const ta = this.template.querySelector(`textarea[data-field="${field}"]`);
            if (ta) {
                ta.value = val ?? '';
            }
        });
    }

    async saveSess() {
        try {
            if (!this.eventRecord?.Id) throw new Error('Save the Event first before adding session exceptions.');
            if (!this.sessRecord.Original_Date__c) throw new Error('Original Date is required.');
            if (!this.sessRecord.New_Date__c) throw new Error('New Date is required.');
            this.isLoading = true;
            const payload = buildCleanSessionExceptionPayload(this.sessRecord, this.eventRecord.Id);
            const result = await saveSessionExceptions({ exceptions: [payload] });
            const formatted = this.formatSessionException(result[0]);
            if (this.isEditingSess) {
                this.sess = this.sess.map((s) => (s.Id === formatted.Id ? formatted : s));
                this.showToast('Success', 'Session exception updated', 'success');
            } else {
                this.sess = [...this.sess, formatted];
                this.showToast('Success', 'Session exception added', 'success');
            }
            this.clearSessForm();
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    handleEditSess(event) {
        const id = event.currentTarget.dataset.id;
        const row = this.sess.find((s) => s.Id === id);
        if (!row) return;
        this.sessRecord = { ...row };
        this.isEditingSess = true;
        this.syncTextareaValues({ Reason__c: row.Reason__c || '' });
    }

    async handleDeleteSess(event) {
        const id = event.currentTarget.dataset.id;
        try {
            this.isLoading = true;
            await deleteSessionException({ sessionExceptionId: id });
            this.sess = this.sess.filter((s) => s.Id !== id);
            this.showToast('Deleted', 'Session exception deleted', 'success');
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= CLONE, REGISTRATIONS & NEW LOCATION MODALS ================= */

    async cloneEvent() {
        if (!this.recordId) {
            this.showToast('Error', 'Please save or select an event first.', 'error');
            return;
        }
        try {
            this.isLoading = true;
            const newEventId = await cloneEventApex({ eventId: this.recordId });
            this.showToast('Success', 'Event cloned successfully!', 'success');
            this._recordId = newEventId;
            await this.loadInitialData();
            this.loadRecentEventsList();
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    async eventRegList() {
        if (!this.recordId) {
            this.showToast('Error', 'No event selected.', 'error');
            return;
        }
        await this.loadRegistrationsCount();
        this.showRegModal = true;
    }

    closeRegModal() {
        this.showRegModal = false;
    }

    openNewLocationModal(event) {
        this.newLocationTarget = event.currentTarget.dataset.target || 'event';
        this.newLocationDraft = { name: '', address: '', city: '', stateProvince: '', country: '', zipCode: '' };
        this.showNewLocationModal = true;
    }

    closeNewLocationModal() {
        this.showNewLocationModal = false;
    }

    handleNewLocationInput(event) {
        const field = event.target.dataset.locfield;
        this.newLocationDraft = { ...this.newLocationDraft, [field]: event.target.value };
    }

    async handleSaveNewLocation() {
        try {
            if (!this.newLocationDraft.name?.trim()) {
                throw new Error('Location Name is required.');
            }
            this.isLoading = true;
            const created = await createQuickLocation({ request: this.newLocationDraft });
            if (this.newLocationTarget === 'zone') {
                this.zoneRecord = { ...this.zoneRecord, Event_Zone_Location__c: created.Id, LocationName: created.Name };
            } else {
                this.eventRecord = { ...this.eventRecord, Event_Location__c: created.Id, LocationName: created.Name };
            }
            this.showNewLocationModal = false;
            this.showToast('Success', `Created location "${created.Name}"`, 'success');
        } catch (err) {
            this.showError(err);
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= SELF-CONTAINED AI CHAT & VOICE ASSISTANT ================= */

    get showAssistantFabs() {
        return !this.showAssistantDrawer && !this.showVoicePanel;
    }

    get speakToggleLabel() {
        return this.speakReplies ? 'Speak: On' : 'Speak: Off';
    }

    get chatDictateLabel() {
        return this.isChatDictating ? 'Listening…' : 'Mic';
    }

    get voiceStateLabel() {
        const map = {
            ready: 'Ready',
            listening: 'Listening…',
            thinking: 'Thinking…',
            speaking: 'Speaking…',
            paused: 'Paused'
        };
        return map[this.voiceState] || 'Ready';
    }

    get voiceOrbClass() {
        return this.voiceState === 'listening' ? 'voice-orb-btn listening' : 'voice-orb-btn';
    }

    get voiceTranscriptDisplay() {
        if (this.voiceTranscript) {
            return `"${this.voiceTranscript}"`;
        }
        return this.voiceState === 'listening'
            ? 'Speak a command like "Audit event readiness" or "Generate auditorium layout"...'
            : 'Tap the mic or a quick prompt below.';
    }

    get voiceMuteLabel() {
        return this.voiceMuted ? 'Unmute Voice' : 'Mute Voice';
    }

    get voiceMicActionLabel() {
        return this.voiceState === 'listening' ? 'Pause Mic' : 'Listen';
    }

    get axoSuggestions() {
        return [
            { label: 'Audit readiness', prompt: 'Audit event readiness' },
            { label: 'Validate seating', prompt: 'Validate seating capacity' },
            { label: 'Auditorium preset', prompt: 'Generate auditorium grid' },
            { label: 'Program summary', prompt: 'Summarize program schedule' }
        ];
    }

    getAxoEngine() {
        if (!this._axoEngineInstance) {
            this._axoEngineInstance = createEventBuilderAxo({
                getContext: () => ({
                    eventRecord: this.eventRecord,
                    zones: this.zones,
                    layoutData: this.layoutData,
                    agenda: this.agenda,
                    speakers: this.speakers,
                    faqs: this.faqs,
                    sess: this.sess,
                    seatingTargetType: this.seatingTargetType,
                    selectedSeatingZoneId: this.selectedSeatingZoneId,
                    isPrimarySeatingPlan: this.isPrimarySeatingPlan
                }),
                onAction: (actionId) => this.runAssistantAction(actionId)
            });
        }
        return this._axoEngineInstance;
    }

    handleOpenAssistant() {
        this.showVoicePanel = false;
        this.stopVoiceRecognition();
        this.showAssistantDrawer = true;
        if (this.assistantMessages.length === 0) {
            this.sendAssistantPrompt('Audit event readiness', true);
        }
    }

    handleCloseAssistant() {
        this.showAssistantDrawer = false;
        this.stopChatDictation();
        stopSpeaking();
    }

    handleSwitchChatToVoice() {
        this.handleCloseAssistant();
        this.handleOpenVoice();
    }

    handleToggleSpeakReplies() {
        this.speakReplies = !this.speakReplies;
        if (!this.speakReplies) {
            stopSpeaking();
        }
    }

    handleToggleChatDictation() {
        if (this.isChatDictating) {
            this.stopChatDictation();
            return;
        }
        if (!isSpeechRecognitionSupported()) {
            this.showToast('Info', 'Browser speech recognition is unavailable; type your prompt instead.', 'info');
            return;
        }
        this.isChatDictating = true;
        this._chatRecognition = createSpeechRecognition({
            onInterim: (text) => {
                this.assistantPrompt = text;
            },
            onFinal: (text) => {
                this.assistantPrompt = text;
                this.isChatDictating = false;
            },
            onError: () => {
                this.isChatDictating = false;
            },
            onEnd: () => {
                this.isChatDictating = false;
            }
        });
        try {
            this._chatRecognition?.start();
        } catch {
            this.isChatDictating = false;
        }
    }

    stopChatDictation() {
        this.isChatDictating = false;
        if (this._chatRecognition) {
            try {
                this._chatRecognition.stop();
            } catch {
                // Ignored cleanly
            }
            this._chatRecognition = null;
        }
    }

    handleAssistantChip(event) {
        const prompt = event.currentTarget.dataset.prompt;
        if (prompt) {
            this.sendAssistantPrompt(prompt);
        }
    }

    handleAssistantInput(event) {
        this.assistantPrompt = event.target.value;
    }

    handleAssistantKeydown(event) {
        if (event.key === 'Enter' && !event.shiftKey) {
            event.preventDefault();
            this.handleAssistantSend();
        }
    }

    handleAssistantSend() {
        const text = (this.assistantPrompt || '').trim();
        if (!text) return;
        this.assistantPrompt = '';
        this.sendAssistantPrompt(text);
    }

    async sendAssistantPrompt(text, skipUserBubble = false) {
        const engine = this.getAxoEngine();
        if (!skipUserBubble) {
            this.assistantMessages = [
                ...this.assistantMessages,
                { id: `u-${Date.now()}`, isUser: true, cssClass: 'copilot-msg msg-user', text }
            ];
        }
        const replies = await engine.respond({ text });
        const formatted = (replies || []).map((reply, idx) => ({
            id: `b-${Date.now()}-${idx}`,
            isUser: false,
            cssClass: 'copilot-msg msg-bot',
            blocks: (reply.blocks || []).map((blk, bIdx) => ({
                ...blk,
                key: `blk-${idx}-${bIdx}`,
                isHero: blk.kind === 'hero',
                isNote: blk.kind === 'note',
                isList: blk.kind === 'list'
            })),
            hasActions: Array.isArray(reply.actions) && reply.actions.length > 0,
            actions: (reply.actions || []).map((act) => ({
                ...act,
                btnClass: act.primary ? 'btn btn-xs btn-primary' : 'btn btn-xs'
            }))
        }));
        this.assistantMessages = [...this.assistantMessages, ...formatted];
        if (this.speakReplies && replies?.[0]?.speech) {
            speakText(replies[0].speech);
        }
    }

    /* Voice Assistant Panel */
    handleOpenVoice() {
        this.showAssistantDrawer = false;
        this.stopChatDictation();
        this.showVoicePanel = true;
        this.voiceTranscript = '';
        this.voiceStatusNote = isSpeechRecognitionSupported()
            ? ''
            : 'Microphone speech API unavailable in this browser; tap a quick command below.';
        this.startVoiceListening();
    }

    handleCloseVoice() {
        this.showVoicePanel = false;
        this.stopVoiceRecognition();
        stopSpeaking();
        this.voiceState = 'ready';
    }

    handleSwitchVoiceToChat() {
        this.handleCloseVoice();
        this.handleOpenAssistant();
    }

    handleToggleVoiceMute() {
        this.voiceMuted = !this.voiceMuted;
        if (this.voiceMuted) {
            stopSpeaking();
        }
    }

    handleToggleVoiceListen() {
        if (this.voiceState === 'listening') {
            this.stopVoiceRecognition();
            this.voiceState = 'paused';
        } else {
            this.startVoiceListening();
        }
    }

    handleStopVoiceAll() {
        this.stopVoiceRecognition();
        stopSpeaking();
        this.voiceState = 'paused';
    }

    startVoiceListening() {
        if (!isSpeechRecognitionSupported()) {
            this.voiceState = 'ready';
            return;
        }
        this.stopVoiceRecognition();
        this.voiceState = 'listening';
        this.voiceStatusNote = '';
        this._voiceRecognition = createSpeechRecognition({
            onInterim: (text) => {
                this.voiceTranscript = text;
            },
            onFinal: (text) => {
                this.voiceTranscript = text;
                this.processVoiceCommand(text);
            },
            onError: (code) => {
                this.voiceState = 'paused';
                this.voiceStatusNote =
                    code === 'not-allowed'
                        ? 'Microphone access blocked. Allow mic permission or tap a quick command.'
                        : 'Could not hear clearly. Tap Listen or choose a quick command.';
            },
            onEnd: () => {
                if (this.voiceState === 'listening') {
                    this.voiceState = 'ready';
                }
            }
        });
        try {
            this._voiceRecognition?.start();
        } catch {
            this.voiceState = 'ready';
        }
    }

    stopVoiceRecognition() {
        if (this._voiceRecognition) {
            try {
                this._voiceRecognition.stop();
            } catch {
                // Ignored cleanly
            }
            this._voiceRecognition = null;
        }
    }

    handleVoiceChip(event) {
        const prompt = event.currentTarget.dataset.prompt;
        if (prompt) {
            this.voiceTranscript = prompt;
            this.processVoiceCommand(prompt);
        }
    }

    async processVoiceCommand(text) {
        this.stopVoiceRecognition();
        this.voiceState = 'thinking';
        const replies = await this.getAxoEngine().respond({ text });
        const first = replies?.[0];
        if (!first) {
            this.voiceState = 'ready';
            return;
        }
        const hero = (first.blocks || []).find((b) => b.kind === 'hero') || {};
        this.voiceLastReply = {
            title: hero.title || 'Event Architect',
            badge: hero.badge || '',
            speech: first.speech || '',
            actions: (first.actions || []).map((act) => ({
                ...act,
                btnClass: act.primary ? 'btn btn-xs btn-primary' : 'btn btn-xs'
            }))
        };
        if (!this.voiceMuted && first.speech) {
            this.voiceState = 'speaking';
            speakText(first.speech, {
                onEnd: () => {
                    if (this.showVoicePanel && this.voiceState === 'speaking') {
                        this.voiceState = 'ready';
                    }
                }
            });
        } else {
            this.voiceState = 'ready';
        }
    }

    handleAssistantAction(event) {
        const actionId = event.currentTarget.dataset.actionid;
        this.getAxoEngine().act(actionId);
    }

    runAssistantAction(actionId) {
        if (actionId.startsWith('tab:')) {
            this.activeTab = actionId.slice(4);
            this.showAssistantDrawer = false;
            this.showVoicePanel = false;
        } else if (actionId.startsWith('apply-seating:')) {
            const mode = actionId.slice('apply-seating:'.length);
            const dims = mode === 'banquet' ? [10, 12] : mode === 'balcony' ? [10, 10] : mode === 'ushape' ? [8, 10] : [8, 12];
            this.layoutData = createSeatMatrix(dims[0], dims[1], mode);
            this.showLayout = true;
            this.updateColumnIndexes();
            this.activeTab = 'seating';
            this.showAssistantDrawer = false;
            this.showVoicePanel = false;
            this.showToast('Success', `Applied ${mode} layout (${this.totalSeatsCount} seats). Click Save Layout to persist.`, 'success');
        }
    }

    /* ================= TOAST & ERROR ================= */

    clearBannerError() {
        this.bannerError = '';
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    showError(error) {
        const message = extractErrorMessage(error);
        this.bannerError = message;
        this.showToast('Error', message, 'error');
    }
}
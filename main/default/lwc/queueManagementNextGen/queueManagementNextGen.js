import { LightningElement, api, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import TIME_ZONE from '@salesforce/i18n/timeZone';

import getRegLocationqueueRecords from '@salesforce/apex/Queue_Sch_QueryHelper.getRegLocationqueueRecords';
import updateExistRecords from '@salesforce/apex/Queue_Sch_RecordHelper.updateExistRecords';
import getQueueRecords from '@salesforce/apex/Queue_Sch_Support.getQueueRecords';
import getTodayQueueSummary from '@salesforce/apex/Queue_Sch_Support.getTodayQueueSummary';
import addQueueRecord from '@salesforce/apex/Queue_Sch_RecordHelper.insertRecords';
import getBookedRegsList from '@salesforce/apex/Queue_Sch_QueryHelper.getBookedRegsList';
import updateReg from '@salesforce/apex/Queue_Sch_Support.updateReg';
import setLocations from '@salesforce/apex/Queue_Sch_Support.setLocations';
import getCancellationReasons from '@salesforce/apex/Queue_Sch_Support.getCancellationReasons';
import updateCancelReg from '@salesforce/apex/Queue_Sch_Support.updateCancelReg';
import fetchLookUpValues from '@salesforce/apex/InputLookUp_Sch.fetchLookUpValues';
import fetchLookUpValueById from '@salesforce/apex/InputLookUp_Sch.fetchLookUpValueById';
import findLookupRecords from '@salesforce/apex/InputLookUp_Sch.findRecords';
import searchContacts from '@salesforce/apex/InputLookUp_Sch.searchContacts';

import {
    DATE_FILTER_OPTIONS,
    extractErrorMessage,
    splitIsoToDateAndTime,
    combineDateAndTime,
    validateQueueRegistration,
    buildQueueFormState,
    decorateWaitingList,
    decorateBookedRegistrations,
    buildQueueCsvContent
} from './queueManagementUtils';

const LOOKUP_CONFIG = {
    filterLocation: { objectName: 'Expert_Location__c', searchField: 'Name' },
    filterService: { objectName: 'Product2', searchField: 'Name' },
    filterUser: { objectName: 'User', searchField: 'Name' },
    formContact: { objectName: 'Contact', searchField: 'Name' },
    formService: { objectName: 'Product2', searchField: 'Name' },
    formUser: { objectName: 'User', searchField: 'Name' }
};

const LOOKUP_DEBOUNCE_MS = 220;
const LOOKUP_BLUR_DELAY_MS = 150;

export default class QueueManagementNextGen extends NavigationMixin(LightningElement) {
    @api recordId;

    @track activeTab = 'desk'; // desk | workbench
    @track showFilters = false;
    @track isLoading = false;
    @track isDisabled = false;
    @track userTimeZone = TIME_ZONE;

    // Location & Queue context
    @track locId = '';
    @track initLocation = '';
    @track selectedQueue = '';
    @track locationName = '';
    @track serviceFilter = '';

    // Filter bar selections & lookups
    @track filterLocationLabel = '';
    @track filterLocationSearch = '';
    @track filterLocationResults = [];

    @track filterServiceId = '';
    @track filterServiceLabel = '';
    @track filterServiceSearch = '';
    @track filterServiceResults = [];

    @track filterExpertId = '';
    @track filterExpertLabel = '';
    @track filterExpertSearch = '';
    @track filterExpertResults = [];

    // Form selections & lookups
    @track selectedContactId = '';
    @track formContactLabel = '';
    @track formContactSearch = '';
    @track formContactResults = [];

    @track setServiceID = '';
    @track formServiceLabel = '';
    @track formServiceSearch = '';
    @track formServiceResults = [];

    @track setExpert = '';
    @track formExpertLabel = '';
    @track formExpertSearch = '';
    @track formExpertResults = [];

    @track activeDropdown = '';
    @track isLookupLoading = false;
    _lookupSeq = 0;
    _lookupTimer = null;
    _blurTimer = null;
    _lookupCache = new Map();
    _inflightLookups = new Map();

    // Live Today Queue Summary (for 4th KPI card)
    @track checkedInQueueRecords = [];
    @track nowServingTokenReg = null;
    @track nextTokenNumber = '';

    // Registration Form State
    @track queueRecord = {
        Id: null,
        refName: '',
        firstName: '',
        lastName: '',
        email: '',
        phone: '',
        startTime: ''
    };
    @track selectedRecordId = '';
    @track rescheduleValue = '';

    // Lists
    @track orginalMap = {};
    @track waitingSearchTerm = '';
    @track allBookedAppointments = [];
    @track ExistReg = [];
    @track searchFilterBy = '';
    @track dateFilterBy = 'All';

    // Cancellation modal
    @track showCancelModal = false;
    @track cancelRecordId = '';
    @track cancellationReason = '';
    @track cancellationReasons = [];

    connectedCallback() {
        this.loadInitialWorkspace();
    }

    disconnectedCallback() {
        clearTimeout(this._lookupTimer);
        clearTimeout(this._blurTimer);
    }

    async loadInitialWorkspace() {
        this.isLoading = true;
        try {
            await Promise.all([
                this.fetchCancellationReasons(),
                this.fetchLocationData()
            ]);
            if (this.locId) {
                await this.refreshQueueSummary();
            }
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    async fetchCancellationReasons() {
        try {
            const result = await getCancellationReasons();
            this.cancellationReasons = (result || []).map((opt) => ({
                label: opt.label,
                value: opt.value
            }));
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        }
    }

    async refreshQueueSummary() {
        if (!this.locId) {
            this.checkedInQueueRecords = [];
            this.nowServingTokenReg = null;
            this.nextTokenNumber = '';
            return;
        }
        try {
            let summary = null;
            if (typeof getTodayQueueSummary === 'function') {
                summary = await getTodayQueueSummary({ location: this.locId });
            }
            if (!summary) {
                summary = await getQueueRecords({ location: this.locId });
            }
            this.checkedInQueueRecords = summary?.records || [];
            this.nowServingTokenReg = summary?.tokenReg || null;
            this.nextTokenNumber = summary?.nextTokenNumber || '';
        } catch {
            // Non-blocking summary call
        }
    }

    async fetchLocationData() {
        this.isLoading = true;
        try {
            const response = await setLocations({ location: this.locId || null });
            if (!response) {
                return;
            }
            this.selectedQueue = response.getLocation?.[0]?.Id || '';
            this.locationName = response.getLocation?.[0]?.Location__r?.Name || response.locationName || '';
            this.initLocation = response.floc || '';
            this.locId = response.floc || '';
            if (this.locId && !this.locationName) {
                this.resolveLookupDisplay('Expert_Location__c', this.locId, 'filterLocationLabel');
            } else {
                this.filterLocationLabel = this.locationName;
            }
            this.applyQueueResponseState(response);
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    async getRecords() {
        this.isLoading = true;
        try {
            const response = await getRegLocationqueueRecords({
                location: this.locId || null,
                service: this.filterServiceId || null,
                eventid: this.filterExpertId || null
            });
            if (response) {
                if (response.locationName) {
                    this.locationName = response.locationName;
                    this.filterLocationLabel = response.locationName;
                }
                this.applyQueueResponseState(response);
            }
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    applyQueueResponseState(response) {
        this.selectedQueue = response.getLocation?.[0]?.Id || this.selectedQueue || '';
        if (response.getLocation?.[0]?.Location__r?.Name) {
            this.locationName = response.getLocation[0].Location__r.Name;
            this.filterLocationLabel = this.locationName;
        }
        this.orginalMap = response.mapOfRecords || {};
        this.allBookedAppointments = response.bookedAppointment || [];
        this.ExistReg = [...this.allBookedAppointments];
    }

    async handleFind() {
        const locationId = this.initLocation || this.locId;
        if (!locationId) {
            this.allBookedAppointments = [];
            this.ExistReg = [];
            return;
        }
        this.isLoading = true;
        const dateFilterParam = this.dateFilterBy === 'All' ? '' : (this.dateFilterBy || '');
        try {
            const result = await getBookedRegsList({
                request: {
                    location: locationId,
                    service: this.filterServiceId || null,
                    datefilterby: dateFilterParam,
                    searchfilterby: this.searchFilterBy || ''
                }
            });
            this.allBookedAppointments = result || [];
            this.ExistReg = [...this.allBookedAppointments];
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    async resolveLookupDisplay(objectName, recordId, targetProp) {
        if (!recordId) {
            this[targetProp] = '';
            return;
        }
        try {
            const rec = await fetchLookUpValueById({
                objectName,
                searchField: 'Name',
                recordId
            });
            this[targetProp] = rec?.Name || recordId;
        } catch {
            this[targetProp] = recordId;
        }
    }

    /* ================= GETTERS ================= */

    get isDeskTab() {
        return this.activeTab === 'desk';
    }

    get isWorkbenchTab() {
        return this.activeTab === 'workbench';
    }

    get deskTabClass() {
        return this.isDeskTab ? 'qm-tab active' : 'qm-tab';
    }

    get workbenchTabClass() {
        return this.isWorkbenchTab ? 'qm-tab active' : 'qm-tab';
    }

    get filterToggleLabel() {
        return this.showFilters ? 'Hide Filters' : 'Filters';
    }

    get activeFilterCount() {
        let count = 0;
        if (this.filterServiceId) count += 1;
        if (this.filterExpertId) count += 1;
        return count;
    }

    get locationDisplayName() {
        return this.locationName || this.filterLocationLabel || 'No Location Selected';
    }

    get locationKpiSub() {
        return this.selectedQueue ? 'Active queue configured' : 'Select location in filters';
    }

    get noLocationSelected() {
        return !this.initLocation && !this.locId;
    }

    get decoratedWaitingItems() {
        return decorateWaitingList(
            this.orginalMap,
            this.selectedRecordId,
            this.waitingSearchTerm,
            Date.now()
        );
    }

    get waitingCount() {
        return this.decoratedWaitingItems.length;
    }

    get hasWaitingItems() {
        return this.waitingCount > 0;
    }

    get waitingKpiSub() {
        return this.noLocationSelected ? 'Select a location' : 'Walk-ins & pending check-ins';
    }

    get decoratedBookedItems() {
        return decorateBookedRegistrations(this.ExistReg, this.selectedRecordId);
    }

    get bookedCount() {
        return this.decoratedBookedItems.length;
    }

    get hasRegistrations() {
        return this.bookedCount > 0;
    }

    get totalDeskRecords() {
        return this.waitingCount + this.bookedCount;
    }

    get disableExport() {
        return this.totalDeskRecords === 0;
    }

    get activeDateFilterLabel() {
        const match = DATE_FILTER_OPTIONS.find((o) => o.value === this.dateFilterBy);
        return match ? match.label : 'All Appointments';
    }

    get dateFilterChips() {
        return DATE_FILTER_OPTIONS.map((opt) => ({
            ...opt,
            cssClass: opt.value === this.dateFilterBy ? 'chip active' : 'chip'
        }));
    }

    get checkInLabel() {
        return this.queueRecord?.Id ? 'Update' : 'Check In';
    }

    get combinedTodayCheckInRecords() {
        const byId = new Map();
        (this.checkedInQueueRecords || []).forEach((rec) => {
            if (rec?.Id) {
                byId.set(rec.Id, rec);
            }
        });
        (this.decoratedWaitingItems || []).forEach((item) => {
            const rec = item?.value;
            if (rec?.Id && !byId.has(rec.Id)) {
                byId.set(rec.Id, rec);
            }
        });
        return Array.from(byId.values());
    }

    get checkedInTodayCount() {
        return this.combinedTodayCheckInRecords.length;
    }

    get servingNowCount() {
        return this.combinedTodayCheckInRecords.filter(
            (r) => r?.Booked_Current_Status__c === 'InProgress'
        ).length;
    }

    get nextTokenDisplay() {
        let maxToken = 0;
        this.combinedTodayCheckInRecords.forEach((rec) => {
            const parsed = parseInt(String(rec?.Token_Number__c || '').replace(/\D/g, ''), 10);
            if (!Number.isNaN(parsed) && parsed > maxToken) {
                maxToken = parsed;
            }
        });
        const serverNext = parseInt(String(this.nextTokenNumber || '').replace(/\D/g, ''), 10);
        const computedNext = Math.max(
            maxToken + 1,
            this.checkedInTodayCount + 1,
            Number.isNaN(serverNext) ? 1 : serverNext
        );
        return computedNext <= 9 ? `0${computedNext}` : String(computedNext);
    }

    get checkedInKpiSub() {
        if (this.noLocationSelected) {
            return 'Select a location';
        }
        const total = this.checkedInTodayCount;
        const serving = this.servingNowCount;
        const tokenReg = this.nowServingTokenReg;
        const tokenLabel = tokenReg?.Token_Number__c
            ? `#${tokenReg.Token_Number__c}`
            : [tokenReg?.Customer_Name__c, tokenReg?.Customer_Lastname__c].filter(Boolean).join(' ').trim();
        const nextToken = `#${this.nextTokenDisplay}`;

        if (serving > 0) {
            return tokenLabel
                ? `Serving ${tokenLabel} · Next token ${nextToken}`
                : `${serving} serving · Next token ${nextToken}`;
        }
        if (total > 0) {
            return `Next token ${nextToken}`;
        }
        return `No check-ins · Next ${nextToken}`;
    }

    get formModeSub() {
        return this.queueRecord?.Id
            ? `Editing ${this.queueRecord.refName || 'record'}`
            : 'Ready for walk-in check-in';
    }

    get formBadgeLabel() {
        return this.queueRecord?.Id ? `Editing ${this.queueRecord.refName || ''}` : 'New Check-In';
    }

    get formBadgeClass() {
        return this.queueRecord?.Id ? 'pill pill-warn' : 'pill pill-success';
    }

    get isCheckInDisabled() {
        return this.isDisabled || this.isLoading;
    }

    get startDatePart() {
        return splitIsoToDateAndTime(this.queueRecord.startTime).date;
    }

    get startTimePart() {
        return splitIsoToDateAndTime(this.queueRecord.startTime).time;
    }

    get cancellationReasonOptions() {
        return (this.cancellationReasons || []).map((opt) => ({
            ...opt,
            selected: opt.value === this.cancellationReason
        }));
    }

    get showFilterLocationDropdown() {
        return this.activeDropdown === 'filterLocation';
    }

    get showFilterServiceDropdown() {
        return this.activeDropdown === 'filterService';
    }

    get showFilterUserDropdown() {
        return this.activeDropdown === 'filterUser';
    }

    get showFormContactDropdown() {
        return this.activeDropdown === 'formContact';
    }

    get showFormServiceDropdown() {
        return this.activeDropdown === 'formService';
    }

    get showFormUserDropdown() {
        return this.activeDropdown === 'formUser';
    }

    /* ================= NAVIGATION & HEADER ACTIONS ================= */

    handleTabSwitch(event) {
        const tab = event.currentTarget.dataset.tab;
        if (tab) {
            this.activeTab = tab;
        }
    }

    toggleFilters() {
        this.showFilters = !this.showFilters;
    }

    async handleRefreshAll() {
        this._lookupCache.clear();
        if (this.locId) {
            await this.getRecords();
            await this.refreshQueueSummary();
        } else {
            await this.fetchLocationData();
        }
    }

    handleExportCsv() {
        if (this.disableExport) {
            this.showNotification('Nothing to Export', 'No waiting or booked registrations available.', 'warning');
            return;
        }
        const csv = buildQueueCsvContent(
            this.decoratedWaitingItems,
            this.decoratedBookedItems,
            this.locationName || this.filterLocationLabel
        );
        const anchor = document.createElement('a');
        anchor.href = `data:text/csv;charset=utf-8,${encodeURIComponent(`\uFEFF${csv}`)}`;
        anchor.download = `queue-registrations-${new Date().toISOString().slice(0, 10)}.csv`;
        anchor.style.display = 'none';
        document.body.appendChild(anchor);
        anchor.click();
        document.body.removeChild(anchor);
        this.showNotification('Export Complete', 'Queue registrations exported to CSV.', 'success');
    }

    /* ================= SELF-CONTAINED LOOKUPS ================= */

    handleLookupFocus(event) {
        const key = event.currentTarget.dataset.lookup;
        clearTimeout(this._blurTimer);
        clearTimeout(this._lookupTimer);
        this.activeDropdown = key;
        this.runLookupSearch(key, this.getLookupSearchTerm(key));
    }

    handleLookupInput(event) {
        const key = event.currentTarget.dataset.lookup;
        const val = event.target.value;
        clearTimeout(this._blurTimer);
        clearTimeout(this._lookupTimer);
        this.setLookupSearchTerm(key, val);
        this.activeDropdown = key;

        const cached = this.getCachedLookupResults(key, val);
        if (cached !== null) {
            this._lookupSeq += 1;
            this.setLookupResults(key, cached);
            this.isLookupLoading = false;
            return;
        }

        this._lookupSeq += 1;
        this.isLookupLoading = true;
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        this._lookupTimer = setTimeout(() => {
            this.runLookupSearch(key, val);
        }, LOOKUP_DEBOUNCE_MS);
    }

    handleLookupBlur() {
        clearTimeout(this._lookupTimer);
        clearTimeout(this._blurTimer);
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        this._blurTimer = setTimeout(() => {
            this.activeDropdown = '';
        }, LOOKUP_BLUR_DELAY_MS);
    }

    async handleLookupSelect(event) {
        event.preventDefault();
        clearTimeout(this._lookupTimer);
        clearTimeout(this._blurTimer);
        const key = event.currentTarget.dataset.lookup;
        const recordId = event.currentTarget.dataset.id;
        const recordName = event.currentTarget.dataset.name;
        this.activeDropdown = '';

        if (key === 'filterLocation') {
            this.locId = recordId;
            this.initLocation = recordId;
            this.locationName = recordName;
            this.filterLocationLabel = recordName;
            this.filterLocationSearch = '';
            await this.fetchLocationData();
            await this.refreshQueueSummary();
        } else if (key === 'filterService') {
            this.filterServiceId = recordId;
            this.filterServiceLabel = recordName;
            this.filterServiceSearch = '';
            this.setServiceID = recordId;
            this.formServiceLabel = recordName;
            this.showSerErr = false;
            await this.getRecords();
        } else if (key === 'filterUser') {
            this.filterExpertId = recordId;
            this.filterExpertLabel = recordName;
            this.filterExpertSearch = '';
            this.setExpert = recordId;
            this.formExpertLabel = recordName;
            await this.getRecords();
        } else if (key === 'formContact') {
            const match = (this.formContactResults || []).find((c) => c.Id === recordId) || {};
            const hasStructuredName = match.FirstName !== undefined || match.LastName !== undefined;
            const nameParts = String(recordName || match.Name || '').trim().split(/\s+/).filter(Boolean);
            const fallbackFirst = nameParts.length > 1 ? nameParts.slice(0, -1).join(' ') : (nameParts[0] || '');
            const fallbackLast = nameParts.length > 1 ? nameParts[nameParts.length - 1] : (nameParts[0] || '');
            this.selectedContactId = recordId;
            this.formContactLabel = recordName || match.Name || '';
            this.formContactSearch = '';
            this.queueRecord = {
                ...this.queueRecord,
                firstName: hasStructuredName ? (match.FirstName || '') : fallbackFirst,
                lastName: hasStructuredName ? (match.LastName || '') : fallbackLast,
                email: match.Email || '',
                phone: match.MobilePhone || match.Phone || ''
            };
        } else if (key === 'formService') {
            this.setServiceID = recordId;
            this.formServiceLabel = recordName;
            this.formServiceSearch = '';
            this.showSerErr = false;
        } else if (key === 'formUser') {
            this.setExpert = recordId;
            this.formExpertLabel = recordName;
            this.formExpertSearch = '';
        }
    }

    async handleClearLookup(event) {
        const key = event.currentTarget.dataset.lookup;
        if (key === 'filterLocation') {
            this.locId = '';
            this.initLocation = '';
            this.locationName = '';
            this.selectedQueue = '';
            this.filterLocationLabel = '';
            this.orginalMap = {};
            this.allBookedAppointments = [];
            this.ExistReg = [];
            this.checkedInQueueRecords = [];
            this.nowServingTokenReg = null;
            this.nextTokenNumber = '';
            this.filterLocationSearch = '';
        } else if (key === 'filterService') {
            this.filterServiceId = '';
            this.filterServiceLabel = '';
            this.filterServiceSearch = '';
            if (this.locId) {
                await this.getRecords();
            }
        } else if (key === 'filterUser') {
            this.filterExpertId = '';
            this.filterExpertLabel = '';
            this.filterExpertSearch = '';
            if (this.locId) {
                await this.getRecords();
            }
        } else if (key === 'formContact') {
            this.selectedContactId = '';
            this.formContactLabel = '';
            this.formContactSearch = '';
        } else if (key === 'formService') {
            this.setServiceID = '';
            this.formServiceLabel = '';
            this.formServiceSearch = '';
        } else if (key === 'formUser') {
            this.setExpert = '';
            this.formExpertLabel = '';
            this.formExpertSearch = '';
        }
    }

    async resetScopeFilters() {
        this.filterServiceId = '';
        this.filterServiceLabel = '';
        this.filterExpertId = '';
        this.filterExpertLabel = '';
        if (this.locId) {
            await this.getRecords();
        }
    }

    getLookupSearchTerm(key) {
        if (key === 'filterLocation') return this.filterLocationSearch;
        if (key === 'filterService') return this.filterServiceSearch;
        if (key === 'filterUser') return this.filterExpertSearch;
        if (key === 'formContact') return this.formContactSearch;
        if (key === 'formService') return this.formServiceSearch;
        if (key === 'formUser') return this.formExpertSearch;
        return '';
    }

    setLookupSearchTerm(key, value) {
        if (key === 'filterLocation') this.filterLocationSearch = value;
        else if (key === 'filterService') this.filterServiceSearch = value;
        else if (key === 'filterUser') this.filterExpertSearch = value;
        else if (key === 'formContact') this.formContactSearch = value;
        else if (key === 'formService') this.formServiceSearch = value;
        else if (key === 'formUser') this.formExpertSearch = value;
    }

    setLookupResults(key, list) {
        if (key === 'filterLocation') this.filterLocationResults = list;
        else if (key === 'filterService') this.filterServiceResults = list;
        else if (key === 'filterUser') this.filterExpertResults = list;
        else if (key === 'formContact') this.formContactResults = list;
        else if (key === 'formService') this.formServiceResults = list;
        else if (key === 'formUser') this.formExpertResults = list;
    }

    getLookupBucketKey(key) {
        const queryFilter = (key === 'filterService' || key === 'formService') ? (this.serviceFilter || '') : '';
        return `${key}|${queryFilter}`;
    }

    getCachedLookupResults(key, searchKeyWord) {
        const normalizedTerm = String(searchKeyWord || '').trim().toLowerCase();
        const cacheKey = `${this.getLookupBucketKey(key)}|${normalizedTerm}`;
        return this._lookupCache.has(cacheKey) ? this._lookupCache.get(cacheKey) : null;
    }

    decorateLookupResults(key, list) {
        if (key !== 'formContact') {
            return list;
        }
        return (list || []).map((c) => {
            const phone = c.MobilePhone || c.Phone || '';
            const meta = [c.Email, phone].filter(Boolean).join(' · ');
            return { ...c, meta };
        });
    }

    async fetchAndCacheLookup(key, searchKeyWord) {
        const cfg = LOOKUP_CONFIG[key];
        if (!cfg) {
            return [];
        }
        const normalizedTerm = String(searchKeyWord || '').trim().toLowerCase();
        const cacheKey = `${this.getLookupBucketKey(key)}|${normalizedTerm}`;

        if (this._lookupCache.has(cacheKey)) {
            return this._lookupCache.get(cacheKey);
        }
        if (this._inflightLookups.has(cacheKey)) {
            return this._inflightLookups.get(cacheKey);
        }

        const queryFilter = (key === 'filterService' || key === 'formService') ? (this.serviceFilter || '') : '';
        const requestPromise = (async () => {
            let rawResults = [];
            if (key === 'formContact') {
                try {
                    rawResults = await searchContacts({ searchKey: searchKeyWord || '' });
                } catch {
                    rawResults = await this.executeLookupQuery(searchKeyWord, cfg.objectName, queryFilter, cfg.searchField);
                }
            } else {
                rawResults = await this.executeLookupQuery(
                    searchKeyWord,
                    cfg.objectName,
                    queryFilter,
                    cfg.searchField
                );
            }
            const list = this.decorateLookupResults(key, rawResults || []);
            if (list.length > 0) {
                this._lookupCache.set(cacheKey, list);
            }
            return list;
        })();

        this._inflightLookups.set(cacheKey, requestPromise);
        try {
            return await requestPromise;
        } finally {
            this._inflightLookups.delete(cacheKey);
        }
    }

    async executeLookupQuery(searchKeyWord, objectName, queryFilter, searchField) {
        const keyword = searchKeyWord || '';
        const filter = queryFilter || '';
        const field = searchField || 'Name';
        try {
            return await fetchLookUpValues({
                request: {
                    searchKeyWord: keyword,
                    objectName,
                    queryFilter: filter,
                    searchField: field
                }
            });
        } catch {
            try {
                return await fetchLookUpValues({
                    searchKeyWord: keyword,
                    objectName,
                    queryFilter: filter,
                    searchField: field
                });
            } catch {
                return await findLookupRecords({
                    searchKey: keyword,
                    objectName
                });
            }
        }
    }

    async runLookupSearch(key, searchKeyWord) {
        if (!LOOKUP_CONFIG[key]) {
            return;
        }
        const cached = this.getCachedLookupResults(key, searchKeyWord);
        if (cached !== null) {
            this.setLookupResults(key, cached);
            this.isLookupLoading = false;
            return;
        }

        const seq = ++this._lookupSeq;
        this.isLookupLoading = true;
        try {
            const list = await this.fetchAndCacheLookup(key, searchKeyWord);
            if (seq !== this._lookupSeq) {
                return;
            }
            this.setLookupResults(key, list);
        } catch (error) {
            if (seq === this._lookupSeq) {
                this.showErrorToast(extractErrorMessage(error));
            }
        } finally {
            if (seq === this._lookupSeq) {
                this.isLookupLoading = false;
            }
        }
    }

    /* ================= REGISTRATION FORM & CHECK-IN ================= */

    handleInputChange(event) {
        const field = event.target.name;
        this.queueRecord = { ...this.queueRecord, [field]: event.target.value };
    }

    handleStartDateTimePart(event) {
        const part = event.target.dataset.part;
        const val = event.target.value;
        const current = splitIsoToDateAndTime(this.queueRecord.startTime);
        const nextDate = part === 'date' ? val : (current.date || new Date().toISOString().slice(0, 10));
        const nextTime = part === 'time' ? val : (current.time || '09:00');
        const combined = nextDate ? combineDateAndTime(nextDate, nextTime) : '';
        this.queueRecord = { ...this.queueRecord, startTime: combined };
    }

    handleSetStartNow() {
        const now = new Date();
        now.setMinutes(now.getMinutes() + 1);
        this.queueRecord = { ...this.queueRecord, startTime: now.toISOString() };
    }

    handleClearStartTime() {
        this.queueRecord = { ...this.queueRecord, startTime: '' };
    }

    async handleCheckIn() {
        const validationError = validateQueueRegistration(
            this.queueRecord,
            this.setServiceID,
            this.setExpert
        );
        if (validationError) {
            this.showErrorToast(validationError);
            return;
        }

        if (this.queueRecord.Id) {
            await this.handleUpdateRecord();
            return;
        }

        const { firstName, lastName, email, phone, startTime } = this.queueRecord;
        const endTime = startTime
            ? new Date(new Date(startTime).getTime() + 30 * 60 * 1000).toISOString()
            : null;

        this.isLoading = true;
        this.isDisabled = true;
        try {
            const result = await addQueueRecord({
                request: {
                    fname: firstName,
                    lname: lastName,
                    email,
                    phone,
                    location: this.locId || this.initLocation,
                    service: this.setServiceID,
                    existMap: {},
                    event: '',
                    queueId: this.selectedQueue || '',
                    selSlotST: startTime || null,
                    selSlotET: endTime,
                    serviceId: this.setServiceID,
                    res: this.setExpert,
                    contactId: this.selectedContactId || null
                }
            });
            if (result?.errMsg) {
                this.showErrorToast(result.errMsg);
                return;
            }
            this.showNotification('Check-In Complete', 'Registration added successfully.', 'success');
            this.handleClear();
            await this.getRecords();
            await this.refreshQueueSummary();
        } catch (error) {
            this.showErrorToast(`Error saving registration: ${extractErrorMessage(error)}`);
        } finally {
            this.isLoading = false;
            this.isDisabled = false;
        }
    }

    async handleUpdateRecord() {
        if (!this.queueRecord?.Id) {
            return;
        }
        const { startTime } = this.queueRecord;
        if (!startTime) {
            this.showErrorToast('Select a Start Time to schedule or update this registration.');
            return;
        }
        const endTime = new Date(new Date(startTime).getTime() + 30 * 60 * 1000).toISOString();

        this.isLoading = true;
        this.isDisabled = true;
        try {
            const result = await updateExistRecords({
                request: {
                    qId: this.queueRecord.Id,
                    fname: this.queueRecord.firstName,
                    lname: this.queueRecord.lastName,
                    email: this.queueRecord.email,
                    phone: this.queueRecord.phone,
                    location: this.initLocation || this.locId,
                    expert: this.setExpert || null,
                    service: this.setServiceID || null,
                    existMap: {},
                    event: '',
                    queueId: this.selectedQueue || '',
                    selSlotST: startTime,
                    selSlotET: endTime,
                    reschedule: this.rescheduleValue || '',
                    contactId: this.selectedContactId || null
                }
            });
            if (result?.errMsg) {
                this.showErrorToast(result.errMsg);
                return;
            }
            this.showNotification('Updated', 'Registration updated successfully.', 'success');
            this.handleClear();
            await this.handleFind();
            await this.fetchLocationData();
            await this.refreshQueueSummary();
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
            this.isDisabled = false;
        }
    }

    handleClear() {
        this.queueRecord = {
            Id: null,
            refName: '',
            firstName: '',
            lastName: '',
            email: '',
            phone: '',
            startTime: ''
        };
        this.selectedRecordId = '';
        this.selectedContactId = '';
        this.formContactLabel = '';
        this.formContactSearch = '';
        this.setServiceID = '';
        this.formServiceLabel = '';
        this.formServiceSearch = '';
        this.setExpert = '';
        this.formExpertLabel = '';
        this.formExpertSearch = '';
    }

    /* ================= CARD SELECTION & LIST ACTIONS ================= */

    handleWaitingSearchChange(event) {
        this.waitingSearchTerm = event.target.value;
    }

    handleSearchChange(event) {
        this.searchFilterBy = event.target.value;
    }

    handleSearchKeyup(event) {
        if (event.key === 'Enter') {
            this.handleFind();
        }
    }

    handleDateChipClick(event) {
        this.dateFilterBy = event.currentTarget.dataset.value || 'All';
        this.handleFind();
    }

    async handleOpenRecord(event) {
        event.preventDefault();
        event.stopPropagation();
        const recordId = event.currentTarget.dataset.id;
        if (!recordId) {
            return;
        }
        try {
            const url = await this[NavigationMixin.GenerateUrl]({
                type: 'standard__recordPage',
                attributes: {
                    recordId,
                    objectApiName: 'Registration_SCH__c',
                    actionName: 'view'
                }
            });
            window.open(url || `/${recordId}`, '_blank', 'noopener,noreferrer');
        } catch {
            window.open(`/${recordId}`, '_blank', 'noopener,noreferrer');
        }
    }

    async handleRecordSelect(event) {
        const recordId = event.currentTarget.dataset.id;
        const match = Object.values(this.orginalMap || {}).find((r) => r?.Id === recordId);
        if (match) {
            await this.populateFormFromRecord(match);
        }
    }

    async handleEditRecordSelect(event) {
        const recordId = event.currentTarget.dataset.id;
        const match = (this.ExistReg || []).find((r) => r?.Id === recordId);
        if (match) {
            await this.populateFormFromRecord(match);
        }
    }

    async populateFormFromRecord(selected) {
        this.queueRecord = buildQueueFormState(selected);
        this.selectedRecordId = selected.Id;
        this.selectedContactId = selected.Contact__c || '';
        this.formContactLabel = selected.Contact__r?.Name || '';
        this.setServiceID = selected.Product2__c || '';
        this.formServiceLabel = selected.Product2__r?.Name || '';
        this.setExpert = selected.User__c || '';
        this.formExpertLabel = selected.User__r?.Name || '';

        if (this.selectedContactId && !this.formContactLabel) {
            await this.resolveLookupDisplay('Contact', this.selectedContactId, 'formContactLabel');
        }
        if (this.setServiceID && !this.formServiceLabel) {
            await this.resolveLookupDisplay('Product2', this.setServiceID, 'formServiceLabel');
        }
        if (this.setExpert && !this.formExpertLabel) {
            await this.resolveLookupDisplay('User', this.setExpert, 'formExpertLabel');
        }
    }

    async handleStatusActionClick(event) {
        event.stopPropagation();
        const recordId = event.currentTarget.dataset.id;
        const status = event.currentTarget.dataset.status;
        if (!recordId || !status) {
            return;
        }
        if (status === 'Cancelled') {
            this.cancelRecordId = recordId;
            this.cancellationReason = '';
            this.showCancelModal = true;
            return;
        }

        this.isLoading = true;
        try {
            const result = await updateReg({ rId: String(recordId), status });
            if (result?.errMsg) {
                this.showErrorToast(result.errMsg);
                return;
            }
            this.showNotification('Updated', `Registration marked as ${status} successfully.`, 'success');
            await this.handleFind();
            await this.refreshQueueSummary();
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    handleCancellationReasonChange(event) {
        this.cancellationReason = event.target.value;
    }

    handleCloseModal() {
        this.showCancelModal = false;
        this.cancelRecordId = '';
        this.cancellationReason = '';
    }

    async handleConfirmCancel() {
        if (!this.cancelRecordId) {
            return;
        }
        this.isLoading = true;
        try {
            const result = await updateCancelReg({
                reg: String(this.cancelRecordId),
                cancelReason: this.cancellationReason
            });
            if (result?.errMsg) {
                this.showErrorToast(result.errMsg);
                return;
            }
            this.showNotification('Cancelled', 'Registration cancelled successfully.', 'success');
            this.handleCloseModal();
            await this.handleFind();
            await this.refreshQueueSummary();
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    handleWorkbenchReschedule(event) {
        const regId = event.detail?.RId;
        if (!regId) {
            return;
        }
        const match = (this.ExistReg || []).find((r) => r?.Id === regId)
            || Object.values(this.orginalMap || {}).find((r) => r?.Id === regId);
        this.activeTab = 'desk';
        if (match) {
            this.populateFormFromRecord(match);
            this.showNotification('Reschedule', 'Loaded registration into Queue Desk form.', 'info');
        }
        this.dispatchEvent(new CustomEvent('reschedule', { detail: { RId: regId } }));
    }

    /* ================= TOAST & ERROR HELPERS ================= */

    showErrorToast(message) {
        this.showNotification('Error', message || 'An unexpected error occurred.', 'error');
    }

    showNotification(title, message, variant = 'info') {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
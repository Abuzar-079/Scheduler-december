import { LightningElement, api, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import TIME_ZONE from '@salesforce/i18n/timeZone';

import initSetUp from '@salesforce/apex/Queue_Expert_Sch.initSetUp';
import getRecordsOfLocations from '@salesforce/apex/Queue_Expert_Sch.getRecordsOfLocationsonLoad';
import getRegDetails from '@salesforce/apex/Queue_Expert_Sch.getRegDetails';
import setStatus from '@salesforce/apex/Queue_Expert_Sch.setStatus';
import uploadFile from '@salesforce/apex/Queue_Expert_Sch.uploadFile';
import saveNotes from '@salesforce/apex/Queue_Expert_Sch.saveNotes';
import deleteAT from '@salesforce/apex/Queue_Expert_Sch.deleteAT';
import updateRecordValues from '@salesforce/apex/Queue_Expert_Sch.updateRecordValues';
import popUpRecordsOfId from '@salesforce/apex/Queue_Expert_Sch.popUpRecordsOfId';
import updateWTExceed from '@salesforce/apex/Queue_Sch_Support.updateWTExceed';
import fetchLookUpValues from '@salesforce/apex/InputLookUp_Sch.fetchLookUpValues';
import fetchLookUpValueById from '@salesforce/apex/InputLookUp_Sch.fetchLookUpValueById';
import findLookupRecords from '@salesforce/apex/InputLookUp_Sch.findRecords';

import {
    extractErrorMessage,
    computeElapsedWait,
    decorateExpertQueueItems,
    decorateNotes,
    decorateAttachments,
    buildUpdateRecordValuesPayload
} from './queueExpertUtils';

const LOOKUP_CONFIG = {
    filterLocation: { objectName: 'Expert_Location__c', searchField: 'Name' },
    filterService: { objectName: 'Product2', searchField: 'Name' },
    filterUser: { objectName: 'User', searchField: 'Name' }
};

export default class QueueExpertNextGen extends NavigationMixin(LightningElement) {
    @api recordId;
    @api embedded = false;

    @track isLoading = false;

    @track timezone = TIME_ZONE;
    @track showFilter = false;
    @track selectedCategory = 'Todays Appointments';
    @track categoryList = [];
    @track selectedUserName = '';
    currentUserName = '';
    @track inprogress = false;
    @track flag = false;

    // Filter selections & lookups
    @track initLocation = '';
    @track filterLocationLabel = '';
    @track filterLocationSearch = '';
    @track filterLocationResults = [];

    @track service = '';
    @track filterServiceLabel = '';
    @track filterServiceSearch = '';
    @track filterServiceResults = [];

    @track populatedExpID = '';
    @track filterUserLabel = '';
    @track filterUserSearch = '';
    @track filterUserResults = [];

    @track activeDropdown = '';
    @track isLookupLoading = false;
    _lookupSeq = 0;

    // Queue & selected record
    @track originalMap = {};
    @track queueItems = [];
    @track recordValues = [];
    @track appFields = [];
    @track customerFields = [];
    @track meetingFields = [];
    @track selectedNotes = [];
    @track selectedAttachments = [];
    @track userName = [];
    @track recordTypeName = {};

    // Selected info labels
    @track firstRecordRegName = '—';
    @track firstRecordContactName = '—';
    @track firstRecordLocationName = '—';
    @track firstRecordUserName = '—';

    // Refresh & wait timer
    @track wbRefresh = 0;
    @track refreshPulseEnabled = false;
    @track refreshPulseStyle = '';
    @track nowMs = Date.now();
    _exceededNotifiedIds = new Set();

    // Modals
    @track showServeModal = false;
    _pendingServeId = '';
    _pendingServeCheckIn = '';

    @track showCancelModal = false;
    @track cancelTargetId = '';
    @track purpose = '';

    @track showNoteModal = false;
    @track newNote = { Title: '', IsPrivate: false, Body: '' };

    @track showDeleteModal = false;
    @track deleteTargetId = '';
    @track deleteTargetType = '';

    connectedCallback() {
        this.loadInitialSetup();
    }

    disconnectedCallback() {
        this.refreshPulseEnabled = false;
        this.refreshPulseStyle = '';
    }

    /* ================= INITIALIZATION & DATA LOADING ================= */

    async loadInitialSetup() {
        this.isLoading = true;
        try {
            const result = await initSetUp();
            if (!result) {
                return;
            }
            this.selectedCategory = result.appointmentFiler || 'Todays Appointments';
            this.selectedUserName = result.selectedUserName || result.SelectedUserName || '';
            this.currentUserName = this.selectedUserName;
            this.wbRefresh = result.wbRefresh || 0;
            this.categoryList = result.allCategory || [];
            this.appFields = result.appointmentFields || [];
            this.customerFields = result.customerFields || [];
            this.meetingFields = result.meetingFields || [];
            this.inprogress = Boolean(result.inProgress);
            this.selectedNotes = result.notes || result.Notes || [];
            this.selectedAttachments = result.attachments || result.Attachments || [];

            if (!this.initLocation && result.floc) {
                this.initLocation = result.floc;
                this.resolveLookupDisplay('Expert_Location__c', result.floc, 'filterLocationLabel');
            }

            this.originalMap = result.mapOfRecords || {};
            this.recordValues = result.objectValues || result.ObjectValues || [];
            this.userName = result.userName || [];
            this.recordTypeName = (result.recordTypeName && result.recordTypeName[0]) || {};

            this.syncQueueItems();
            this.syncSelectedRecordLabels();
            this.configureRefreshPulse();
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    async refreshQueueRecords(preserveSelection = true) {
        if (!this.initLocation && !this.service && !this.populatedExpID && !this.selectedCategory) {
            this.originalMap = {};
            this.queueItems = [];
            return;
        }
        this.isLoading = true;
        try {
            const result = await getRecordsOfLocations({
                location: this.initLocation || null,
                resource: this.populatedExpID || null,
                service: this.service || null,
                program: null,
                catValue: this.selectedCategory || null
            });
            this.originalMap = result?.mapOfRecords || {};
            this.inprogress = Boolean(result?.inProgress);
            if (this.filterUserLabel) {
                this.selectedUserName = this.filterUserLabel;
            } else if (result?.selectedUserName || result?.SelectedUserName) {
                this.selectedUserName = result.selectedUserName || result.SelectedUserName;
            } else if (this.currentUserName) {
                this.selectedUserName = this.currentUserName;
            }

            const returnedObjects = result?.objectValues || result?.ObjectValues || [];
            if (!preserveSelection || !this.recordValues.length) {
                this.recordValues = returnedObjects;
                this.selectedNotes = result?.notes || result?.Notes || [];
                this.selectedAttachments = result?.attachments || result?.Attachments || [];
                this.userName = result?.userName || [];
                this.recordTypeName = (result?.recordTypeName && result.recordTypeName[0]) || {};
                this.syncSelectedRecordLabels();
            }

            this.syncQueueItems();
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    syncQueueItems() {
        this.nowMs = Date.now();
        this.queueItems = decorateExpertQueueItems(
            this.originalMap,
            this.selectedRecordId,
            this.nowMs
        );
    }

    syncSelectedRecordLabels() {
        const rec = this.recordValues && this.recordValues[0];
        if (!rec) {
            this.flag = false;
            this.firstRecordRegName = '—';
            this.firstRecordContactName = '—';
            this.firstRecordLocationName = '—';
            this.firstRecordUserName = '—';
            return;
        }
        this.flag = Boolean(rec.Account__r?.Flagged__c || rec.Contact__r?.Flagged__c);
        this.firstRecordRegName = rec.Name || '—';
        this.firstRecordContactName = rec.Contact__r?.Name || [rec.Customer_Name__c, rec.Customer_Lastname__c].filter(Boolean).join(' ') || '—';
        this.firstRecordLocationName = rec.Expert_Location__r?.Name || '—';
        this.firstRecordUserName = rec.User__r?.Name || this.selectedUserName || '—';

        if (rec.Contact__c && !rec.Contact__r?.Name) {
            this.resolveLookupDisplay('Contact', rec.Contact__c, 'firstRecordContactName');
        }
        if (rec.Expert_Location__c && !rec.Expert_Location__r?.Name) {
            this.resolveLookupDisplay('Expert_Location__c', rec.Expert_Location__c, 'firstRecordLocationName');
        }
        if (rec.User__c && !rec.User__r?.Name) {
            this.resolveLookupDisplay('User', rec.User__c, 'firstRecordUserName');
        }
    }

    async resolveLookupDisplay(objectName, recordId, targetProp) {
        if (!recordId) {
            return;
        }
        try {
            const rec = await fetchLookUpValueById({
                objectName,
                searchField: 'Name',
                recordId
            });
            if (rec && rec.Name) {
                this[targetProp] = rec.Name;
            }
        } catch {
            // Non-critical display enrichment
        }
    }

    /* ================= AUTO-REFRESH & WAIT TIMER ================= */

    configureRefreshPulse() {
        const refreshMs = (Number(this.wbRefresh) || 0) * 60000;
        this.refreshPulseEnabled = refreshMs > 0;
        this.refreshPulseStyle = this.refreshPulseEnabled ? `animation-duration:${refreshMs}ms;` : '';
    }

    handleRefreshPulse() {
        this.refreshQueueRecords(true);
    }

    handleWaitTimerTick() {
        this.nowMs = Date.now();
        this.queueItems = decorateExpertQueueItems(
            this.originalMap,
            this.selectedRecordId,
            this.nowMs
        );
        this.checkExceededThresholds();
    }

    checkExceededThresholds() {
        this.queueItems.forEach((item) => {
            if (
                item.isWaitTimerActive &&
                item.checkInTime &&
                item.thresholdMinutes > 0 &&
                item.waitExceeded &&
                !item.value.Wait_Time_Exceeded__c &&
                !this._exceededNotifiedIds.has(item.id)
            ) {
                this._exceededNotifiedIds.add(item.id);
                updateWTExceed({ regId: item.id }).catch(() => {
                    this._exceededNotifiedIds.delete(item.id);
                });
            }
        });
    }

    /* ================= GETTERS ================= */

    get containerClass() {
        return this.embedded ? 'nx-page nx-page-embedded' : 'nx-page';
    }

    get workbenchTitle() {
        return this.selectedUserName || '';
    }

    get selectedUserNameDisplay() {
        return this.selectedUserName || 'Assigned Queue';
    }

    get filterToggleLabel() {
        return this.showFilter ? 'Hide Filters' : 'Filters';
    }

    get categoryOptions() {
        const options = this.categoryList && this.categoryList.length
            ? this.categoryList
            : [
                { label: 'Todays Appointments', value: 'Todays Appointments' },
                { label: 'Check In Appointments', value: 'Check In Appointments' },
                { label: 'Future Appointments', value: 'Future Appointments' },
                { label: 'Past Appointments', value: 'Past Appointments' },
                { label: 'Completed Appointments', value: 'Completed Appointments' }
            ];
        return options.map((opt) => ({
            label: opt.label,
            value: opt.value,
            selected: opt.value === this.selectedCategory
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

    get decoratedQueueItems() {
        return this.queueItems;
    }

    get hasQueueItems() {
        return this.queueItems.length > 0;
    }

    get queueCount() {
        return this.queueItems.length;
    }

    get inProgressCount() {
        return this.queueItems.filter((item) => item.isInProgress).length;
    }

    get hasWaitTimers() {
        return this.queueItems.some((item) => item.isWaitTimerActive);
    }

    get isFutureAppointments() {
        return this.selectedCategory === 'Future Appointments';
    }

    get isCompletedOrPastAppointments() {
        return this.selectedCategory === 'Completed Appointments' || this.selectedCategory === 'Past Appointments';
    }

    get isActionDisabled() {
        return this.isLoading;
    }

    get selectedRecordId() {
        return this.recordValues && this.recordValues.length > 0 ? this.recordValues[0].Id : null;
    }

    get selectedRecordUrl() {
        return this.selectedRecordId ? `/${this.selectedRecordId}` : '';
    }

    get hasSelectedRecord() {
        return Boolean(this.selectedRecordId);
    }

    get isRecordValuesEmpty() {
        return !this.hasSelectedRecord;
    }

    get isSaveDisabled() {
        return this.isLoading || this.isRecordValuesEmpty || this.isCompletedOrPastAppointments;
    }

    get selectedCustomerSummary() {
        const rec = this.recordValues && this.recordValues[0];
        if (!rec) {
            return 'None';
        }
        return [rec.Customer_Name__c, rec.Customer_Lastname__c].filter(Boolean).join(' ').trim() || rec.Name || 'Selected';
    }

    get selectedRefSummary() {
        const rec = this.recordValues && this.recordValues[0];
        return rec ? `${rec.Name || ''} · ${rec.Status__c || 'Active'}` : 'Click a queue card to open';
    }

    get processedNotes() {
        return decorateNotes(this.selectedNotes);
    }

    get processedAttachments() {
        return decorateAttachments(this.selectedAttachments);
    }

    get notesCount() {
        return (this.selectedNotes || []).length;
    }

    get attachmentsCount() {
        return (this.selectedAttachments || []).length;
    }

    get notesAndAttachmentsCount() {
        return this.notesCount + this.attachmentsCount;
    }

    get hasNotes() {
        return this.notesCount > 0;
    }

    get hasAttachments() {
        return this.attachmentsCount > 0;
    }

    get noNotesOrAttachments() {
        return !this.hasNotes && !this.hasAttachments;
    }

    get uploadLabelClass() {
        return this.isRecordValuesEmpty ? 'file-drop-label disabled' : 'file-drop-label';
    }

    /* ================= FILTER & LOOKUP HANDLERS ================= */

    handleToggleFilters() {
        this.showFilter = !this.showFilter;
    }

    handleManualRefresh() {
        this.refreshQueueRecords(true);
    }

    handleCategoryChange(event) {
        this.selectedCategory = event.target.value;
        this.refreshQueueRecords(false);
    }

    handleLookupFocus(event) {
        const key = event.currentTarget.dataset.lookup;
        this.activeDropdown = key;
        const term = this.getSearchTermForLookup(key);
        this.runLookupSearch(key, term);
    }

    handleLookupInput(event) {
        const key = event.currentTarget.dataset.lookup;
        const val = event.target.value;
        this.setSearchTermForLookup(key, val);
        this.activeDropdown = key;
        this.runLookupSearch(key, val);
    }

    handleLookupBlur() {
        this.activeDropdown = '';
    }

    handleLookupSelect(event) {
        event.preventDefault();
        const key = event.currentTarget.dataset.lookup;
        const recordId = event.currentTarget.dataset.id;
        const recordName = event.currentTarget.dataset.name;
        this.activeDropdown = '';

        if (key === 'filterLocation') {
            this.initLocation = recordId;
            this.filterLocationLabel = recordName;
            this.filterLocationSearch = '';
        } else if (key === 'filterService') {
            this.service = recordId;
            this.filterServiceLabel = recordName;
            this.filterServiceSearch = '';
        } else if (key === 'filterUser') {
            this.populatedExpID = recordId;
            this.filterUserLabel = recordName;
            this.filterUserSearch = '';
            this.selectedUserName = recordName || this.currentUserName || '';
        }
        this.refreshQueueRecords(false);
    }

    handleClearLookup(event) {
        const key = event.currentTarget.dataset.lookup;
        if (key === 'filterLocation') {
            this.initLocation = '';
            this.filterLocationLabel = '';
            this.filterLocationSearch = '';
        } else if (key === 'filterService') {
            this.service = '';
            this.filterServiceLabel = '';
            this.filterServiceSearch = '';
        } else if (key === 'filterUser') {
            this.populatedExpID = '';
            this.filterUserLabel = '';
            this.filterUserSearch = '';
            this.selectedUserName = this.currentUserName || '';
        }
        this.refreshQueueRecords(false);
    }

    getSearchTermForLookup(key) {
        if (key === 'filterLocation') return this.filterLocationSearch;
        if (key === 'filterService') return this.filterServiceSearch;
        if (key === 'filterUser') return this.filterUserSearch;
        return '';
    }

    setSearchTermForLookup(key, value) {
        if (key === 'filterLocation') this.filterLocationSearch = value;
        else if (key === 'filterService') this.filterServiceSearch = value;
        else if (key === 'filterUser') this.filterUserSearch = value;
    }

    async executeLookupQuery(searchKeyWord, objectName, searchField) {
        const keyword = searchKeyWord || '';
        const field = searchField || 'Name';
        try {
            return await fetchLookUpValues({
                request: {
                    searchKeyWord: keyword,
                    objectName,
                    queryFilter: '',
                    searchField: field
                }
            });
        } catch {
            try {
                return await fetchLookUpValues({
                    searchKeyWord: keyword,
                    objectName,
                    queryFilter: '',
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
        const cfg = LOOKUP_CONFIG[key];
        if (!cfg) {
            return;
        }
        const seq = ++this._lookupSeq;
        this.isLookupLoading = true;
        try {
            const results = await this.executeLookupQuery(
                searchKeyWord,
                cfg.objectName,
                cfg.searchField
            );
            if (seq !== this._lookupSeq) {
                return;
            }
            const list = results || [];
            if (key === 'filterLocation') this.filterLocationResults = list;
            else if (key === 'filterService') this.filterServiceResults = list;
            else if (key === 'filterUser') this.filterUserResults = list;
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

    /* ================= QUEUE RECORD ACTIONS ================= */

    async handleSelectRegistration(event) {
        const selId = event.currentTarget.dataset.value;
        if (!selId) {
            return;
        }
        this.isLoading = true;
        try {
            const result = await getRegDetails({ id: selId });
            this.selectedNotes = result?.notes || result?.Notes || [];
            this.selectedAttachments = result?.attachments || result?.Attachments || [];
            this.recordValues = result?.objectValues || result?.ObjectValues || [];
            this.userName = result?.userName || [];
            this.recordTypeName = (result?.recordTypeName && result.recordTypeName[0]) || {};
            this.syncSelectedRecordLabels();
            this.syncQueueItems();
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    handleServeOrFinish(event) {
        const selId = event.currentTarget.dataset.id;
        const checkInTime = event.currentTarget.dataset.checkin;
        const row = this.queueItems.find((item) => item.id === selId);
        if (!row) {
            return;
        }
        if (row.isInProgress) {
            this.finishServingRegistration(selId);
            return;
        }
        this._pendingServeId = selId;
        this._pendingServeCheckIn = checkInTime || '';
        this.showServeModal = true;
    }

    handleCloseServeModal() {
        this.showServeModal = false;
        this._pendingServeId = '';
        this._pendingServeCheckIn = '';
    }

    async handleConfirmServe() {
        const selId = this._pendingServeId;
        const checkIn = this._pendingServeCheckIn;
        this.showServeModal = false;
        if (!selId) {
            return;
        }
        const waitInfo = computeElapsedWait(checkIn, 0, Date.now());
        this.isLoading = true;
        try {
            const result = await popUpRecordsOfId({
                id: selId,
                location: this.initLocation || null,
                waitingTime: waitInfo.label
            });
            if (!result) {
                this.showNotification('Error', 'Failed to start serving appointment.', 'error');
                return;
            }
            const returnedObjects = result.objectValues || result.ObjectValues || [];
            this.selectedNotes = result.notes || result.Notes || [];
            this.selectedAttachments = result.attachments || result.Attachments || [];
            this.userName = result.userName || [];
            this.recordTypeName = (result.recordTypeName && result.recordTypeName[0]) || {};
            if (returnedObjects.length > 0) {
                this.recordValues = [{ ...returnedObjects[0], Booked_Current_Status__c: 'InProgress' }];
            }
            const matchKey = Object.keys(this.originalMap).find((k) => this.originalMap[k]?.Id === selId);
            const targetKey = matchKey || selId;
            const updatedRec = (result.mapOfRecords && result.mapOfRecords[selId]) || this.originalMap[targetKey] || returnedObjects[0];
            if (updatedRec) {
                this.originalMap = {
                    ...this.originalMap,
                    [targetKey]: {
                        ...updatedRec,
                        Booked_Current_Status__c: 'InProgress',
                        waiting_Time__c: updatedRec.waiting_Time__c || waitInfo.label
                    }
                };
            }
            this.inprogress = true;
            this.syncSelectedRecordLabels();
            this.syncQueueItems();
            this.showNotification('Serving Started', 'Registration is now in progress.', 'success');
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    async finishServingRegistration(selId) {
        this.isLoading = true;
        try {
            await setStatus({
                passedId: selId,
                location: this.initLocation || null,
                status: 'Completed',
                purpose: ''
            });
            this.inprogress = false;
            this.recordValues = [];
            this.selectedNotes = [];
            this.selectedAttachments = [];
            this.syncSelectedRecordLabels();
            await this.refreshQueueRecords(false);
            this.showNotification('Completed', 'Registration marked as Completed.', 'success');
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    handleWorkbenchOperation(event) {
        const operation = event.currentTarget.dataset.value;
        const regId = event.currentTarget.dataset.id;
        const status = event.currentTarget.dataset.status;
        if (status === 'Booked') {
            if (operation === 'Reschedule') {
                this.dispatchEvent(new CustomEvent('reschedule', { detail: { RId: regId } }));
            }
        } else {
            this.showNotification('Info', `Current Registration Status is: ${status || 'Unknown'}`, 'info');
        }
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

    /* ================= CANCEL MODAL ================= */

    handleOpenCancelModal(event) {
        this.cancelTargetId = event.currentTarget.dataset.id;
        this.purpose = '';
        this.showCancelModal = true;
    }

    handleCloseCancelModal() {
        this.showCancelModal = false;
        this.cancelTargetId = '';
        this.purpose = '';
    }

    handlePurposeChange(event) {
        this.purpose = event.target.value;
    }

    async handleConfirmCancel() {
        if (!this.cancelTargetId) {
            return;
        }
        this.isLoading = true;
        try {
            await setStatus({
                passedId: this.cancelTargetId,
                location: this.initLocation || null,
                status: 'Cancelled',
                purpose: this.purpose || ''
            });
            this.showCancelModal = false;
            if (this.selectedRecordId === this.cancelTargetId) {
                this.recordValues = [];
                this.selectedNotes = [];
                this.selectedAttachments = [];
                this.syncSelectedRecordLabels();
            }
            this.cancelTargetId = '';
            this.purpose = '';
            await this.refreshQueueRecords(false);
            this.showNotification('Cancelled', 'Registration has been cancelled.', 'success');
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= SAVE RECORD ================= */

    async handleSaveRecord() {
        const rv = this.recordValues && this.recordValues[0];
        if (!rv) {
            return;
        }
        const fieldValues = {};
        this.template.querySelectorAll('lightning-input-field').forEach((field) => {
            fieldValues[field.fieldName] = field.value;
        });

        const listValues = buildUpdateRecordValuesPayload(rv, fieldValues, {
            startDate: fieldValues.Registration_Time__c || rv.Registration_Time__c || '',
            endDate: fieldValues.End_Time__c || rv.End_Time__c || ''
        });

        this.isLoading = true;
        try {
            const result = await updateRecordValues({
                regId: rv.Id,
                recValues: JSON.stringify(listValues),
                userID: this.userName[0]?.Id || null,
                recordType: this.recordTypeName?.Id || null,
                queueId: rv.Queue__r?.Id || null,
                accountId: rv.Account__r?.Id || null,
                event: rv.Event__r?.Id || rv.Event__r?.id || null,
                location: this.initLocation || rv.Expert_Location__c || null,
                sDate: fieldValues.Registration_Time__c || rv.Registration_Time__c || null,
                eDate: fieldValues.End_Time__c || rv.End_Time__c || null
            });
            if (result?.errmsg || result?.errorMsg) {
                this.showErrorToast(result.errmsg || result.errorMsg);
                return;
            }
            notifyRecordUpdateAvailable([{ recordId: rv.Id }]);
            this.recordValues = [{
                ...rv,
                ...fieldValues,
                Status__c: 'Completed'
            }];
            const matchKey = Object.keys(this.originalMap).find((k) => this.originalMap[k]?.Id === rv.Id);
            if (matchKey) {
                this.originalMap = {
                    ...this.originalMap,
                    [matchKey]: { ...this.originalMap[matchKey], ...fieldValues, Status__c: 'Completed', Booked_Current_Status__c: 'Completed' }
                };
            }
            this.syncQueueItems();
            this.syncSelectedRecordLabels();
            this.showNotification('Saved', 'Appointment saved successfully.', 'success');
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= NOTES & ATTACHMENTS ================= */

    handleFileUploaded(event) {
        const files = event.target.files;
        const parentId = this.selectedRecordId;
        if (!files || !files.length || !parentId) {
            return;
        }
        const file = files[0];
        const reader = new FileReader();
        this.isLoading = true;
        reader.onloadend = async () => {
            try {
                const base64Mark = 'base64,';
                const idx = reader.result.indexOf(base64Mark);
                const fileContents = idx >= 0 ? reader.result.substring(idx + base64Mark.length) : reader.result;
                const result = await uploadFile({
                    parent: parentId,
                    fileName: file.name,
                    base64Data: encodeURIComponent(fileContents),
                    contentType: file.type
                });
                this.selectedAttachments = result || [];
                this.showNotification('Uploaded', `${file.name} uploaded.`, 'success');
            } catch (error) {
                this.showErrorToast(extractErrorMessage(error));
            } finally {
                this.isLoading = false;
                event.target.value = '';
            }
        };
        reader.readAsDataURL(file);
    }

    handleOpenNoteModal() {
        this.newNote = { Title: '', IsPrivate: false, Body: '' };
        this.showNoteModal = true;
    }

    handleCloseNoteModal() {
        this.showNoteModal = false;
    }

    handleNoteTitleChange(event) {
        this.newNote = { ...this.newNote, Title: event.target.value };
    }

    handleNotePrivateChange(event) {
        this.newNote = { ...this.newNote, IsPrivate: event.target.checked };
    }

    handleNoteBodyChange(event) {
        this.newNote = { ...this.newNote, Body: event.target.value };
    }

    async handleSaveNote() {
        const parentId = this.selectedRecordId;
        if (!this.newNote.Title || !String(this.newNote.Title).trim()) {
            this.showNotification('Required Field', 'Note title is required.', 'warning');
            return;
        }
        if (!parentId) {
            return;
        }
        this.isLoading = true;
        try {
            const payload = {
                sObjectType: 'Note',
                Title: String(this.newNote.Title).trim(),
                IsPrivate: Boolean(this.newNote.IsPrivate),
                Body: this.newNote.Body || '',
                ParentId: parentId
            };
            const result = await saveNotes({
                nn: JSON.stringify(payload),
                regID: parentId
            });
            this.selectedNotes = result || [];
            this.showNoteModal = false;
            this.showNotification('Note Saved', 'Note added to registration.', 'success');
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    handleOpenDeleteConfirm(event) {
        this.deleteTargetId = event.currentTarget.dataset.id;
        this.deleteTargetType = event.currentTarget.dataset.type;
        this.showDeleteModal = true;
    }

    handleCloseDeleteModal() {
        this.showDeleteModal = false;
        this.deleteTargetId = '';
        this.deleteTargetType = '';
    }

    async handleConfirmDelete() {
        if (!this.deleteTargetId || !this.deleteTargetType) {
            return;
        }
        this.isLoading = true;
        try {
            await deleteAT({
                raId: this.deleteTargetId,
                objName: this.deleteTargetType
            });
            if (this.deleteTargetType === 'Attachment') {
                this.selectedAttachments = this.selectedAttachments.filter((a) => a.Id !== this.deleteTargetId);
            } else if (this.deleteTargetType === 'Note') {
                this.selectedNotes = this.selectedNotes.filter((n) => n.Id !== this.deleteTargetId);
            }
            this.showNotification('Deleted', `${this.deleteTargetType} deleted successfully.`, 'success');
            this.handleCloseDeleteModal();
        } catch (error) {
            this.showErrorToast(extractErrorMessage(error));
        } finally {
            this.isLoading = false;
        }
    }

    /* ================= TOAST & ERROR HELPERS ================= */

    showErrorToast(message) {
        this.showNotification('Error', message || 'An unexpected error occurred.', 'error');
    }

    showNotification(title, message, variant = 'info') {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
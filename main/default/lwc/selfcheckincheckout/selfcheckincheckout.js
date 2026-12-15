import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import fetchActiveEvents from '@salesforce/apex/SelfCheckInAndCheckOut.fetchActiveEvents';
import fetchEventandRegs from '@salesforce/apex/SelfCheckInAndCheckOut.fetchEventandRegs';
import fetchSearchRegs from '@salesforce/apex/SelfCheckInAndCheckOut.fetchSearchRegs';
import saveCheckInRegs from '@salesforce/apex/SelfCheckInAndCheckOut.saveCheckInRegs';
import saveCheckOutRegs from '@salesforce/apex/SelfCheckInAndCheckOut.saveCheckOutRegs';
import fetchObjTypes from '@salesforce/apex/SelfCheckInAndCheckOut.fetchObjTypes';
import { createQrDataUrl } from 'c/qrCodeSch';
import { SearchRunner } from 'c/schedulerUtilsSch';

// A scanner types a code far faster than a person, so a pause this long between two keys starts a new code.
const SCAN_PAUSE_MS = 250;
const MIN_CODE_LENGTH = 4;
const RECORD_ID_LENGTH = 18;

const STATUS_CLASS_MAP = { Booked: 'booked', 'Checked In': 'checked-in', 'Checked Out': 'checked-out' };

export default class SelfCheckInCheckOut extends LightningElement {
    @api recordId;
    @api fromEvtRecord = false;

    isLoading = false;

    showEventModal = false;
    activeEvents = [];
    unfilteredActiveEvents = [];
    evtSearchStr = '';

    event = {};
    eventId = '';
    allRegistrations = [];
    registrations = [];
    regSearchStr = '';
    regStatus = 'all';

    scanFamId = '';
    scanFamName = '';
    scanAnnouncement = '';
    flashRegId = '';

    totalRegs = 0;
    checkedInRegs = 0;
    bookedRegs = 0;
    checkedOutRegs = 0;

    selectedRowKeys = [];
    objectPrefixes = {};

    scanBuffer = '';
    isScanHandled = false;
    lastScanKeyTime = 0;
    _regSearch = new SearchRunner();

    // QR images by registration id, so that each code is drawn only once.
    _qrImages = new Map();

    connectedCallback() {
        this.loadObjectPrefixes();
        if (this.recordId) {
            this.eventId = this.recordId;
            this.loadEvent();
        } else {
            this.loadActiveEvents('');
        }
        window.addEventListener('keypress', this.handleScanKeypress);
    }

    disconnectedCallback() {
        window.removeEventListener('keypress', this.handleScanKeypress);
        this._regSearch.cancel();
    }

    // ---------- derived getters ----------

    get hasEvent() {
        return !!this.eventId;
    }

    get hasRegistrations() {
        return this.registrations && this.registrations.length > 0;
    }

    get hasActiveEvents() {
        return this.activeEvents && this.activeEvents.length > 0;
    }

    get eventOptions() {
        return (this.activeEvents || []).map((evt) => ({
            ...evt,
            locationName: evt.Event_Location__r ? evt.Event_Location__r.Name : ''
        }));
    }

    get eventResultLabel() {
        const count = this.activeEvents ? this.activeEvents.length : 0;
        return `${count} active event${count === 1 ? '' : 's'}`;
    }

    get listContainerClass() {
        return this.regStatus === 'family' ? 'reg-list reg-list-family' : 'reg-list';
    }

    get selectionLabel() {
        const n = this.selectedRowKeys.length;
        return n === 0 ? 'No guests selected' : `${n} guest${n > 1 ? 's' : ''} selected`;
    }

    get tableData() {
        const selected = new Set(this.selectedRowKeys);
        return (this.registrations || []).map((r) => {
            const isSelected = selected.has(r.regn.Id);
            const isFlashing = r.regn.Id === this.flashRegId;
            let rowClass = 'reg-row';
            if (isSelected) rowClass += ' selected';
            if (isFlashing) rowClass += ' scan-flash';
            return {
                key: r.regn.Id,
                regId: r.regn.Id,
                regUrl: '/' + r.regn.Id,
                regName: r.regn.Name,
                customerFullName: `${r.regn.Customer_Name__c || ''} ${r.regn.Customer_Lastname__c || ''}`.trim(),
                customerEmail: r.regn.Customer_Email__c,
                customerContact: r.regn.Customer_Contact__c,
                status: r.regn.Status__c,
                statusClass: `status-badge ${STATUS_CLASS_MAP[r.regn.Status__c] || ''}`,
                appointmentDate: r.regn.Appointment_DateDt__c,
                qrImage: this.getQrImage(r.regn.Id),
                isSelected,
                rowClass
            };
        });
    }

    getQrImage(regId) {
        if (!this._qrImages.has(regId)) {
            this._qrImages.set(regId, createQrDataUrl(regId));
        }
        return this._qrImages.get(regId);
    }

    get allCardClass() {
        return this.regStatus === 'all' ? 'stat-card stat-card--total active' : 'stat-card stat-card--total';
    }
    get bookedCardClass() {
        return this.regStatus === 'booked' ? 'stat-card stat-card--awaiting active' : 'stat-card stat-card--awaiting';
    }
    get attendedCardClass() {
        return this.regStatus === 'attended' ? 'stat-card stat-card--checked-in active' : 'stat-card stat-card--checked-in';
    }
    get checkoutCardClass() {
        return this.regStatus === 'checkout' ? 'stat-card stat-card--checked-out active' : 'stat-card stat-card--checked-out';
    }

   /* get disableCheckIn() {
        return this.selectedRowKeys.length === 0;
    }
    get disableCheckOut() {
        return this.selectedRowKeys.length === 0;
    }*/
    get selectedStatuses() {
    const selectedIds = new Set(this.selectedRowKeys);
    return this.registrations
        .filter((r) => selectedIds.has(r.regn.Id))
        .map((r) => r.regn.Status__c);
}

get disableCheckIn() {
    const statuses = this.selectedStatuses;
    if (statuses.length === 0) return true;
    // enable only if at least one selected row is actually eligible to check in
    //return !statuses.some((s) => s !== 'Checked In' && s !== 'Checked Out');
    // enable only if EVERY selected row is Booked
    return !statuses.every((s) => s === 'Booked');
}

get disableCheckOut() {
    const statuses = this.selectedStatuses;
    if (statuses.length === 0) return true;
    // enable only if at least one selected row is currently Checked In
    //return !statuses.some((s) => s === 'Checked In' && s !== 'Checked Out');
    // enable only if EVERY selected row is Checked In
    return !statuses.every((s) => s === 'Checked In');
}
    get showFamilyPill() {
        return !!this.scanFamId;
    }

    // ---------- data loading ----------

    loadObjectPrefixes() {
        fetchObjTypes()
            .then((result) => (this.objectPrefixes = result || {}))
            .catch(() => {});
    }

    loadActiveEvents(searchText) {
        this.isLoading = true;
        fetchActiveEvents({ eventName: searchText })
            .then((result) => {
                this.activeEvents = result || [];
                this.unfilteredActiveEvents = result || [];
                this.showEventModal = true;
            })
            .catch((error) => this.showError(error))
            .finally(() => (this.isLoading = false));
    }

    loadEvent() {
        this.isLoading = true;
        fetchEventandRegs({ evtId: this.eventId })
            .then((result) => {
                this.event = result.evt;
                this.eventId = result.evt.Id;
                this.allRegistrations = result.regs || [];
                this.applyCounts(this.allRegistrations);
                this.regStatus = 'all';
                this.registrations = this.allRegistrations;
                this.showEventModal = false;
                this.selectedRowKeys = [];
            })
            .catch((error) => this.showError(error))
            .finally(() => (this.isLoading = false));
    }

    refreshRegs() {
        return fetchEventandRegs({ evtId: this.eventId }).then((result) => {
            this.allRegistrations = result.regs || [];
            this.applyCounts(this.allRegistrations);
            this.applyStatusFilter();
        });
    }

    applyCounts(allRegs) {
        this.checkedInRegs = allRegs.filter((r) => r.regn.Status__c === 'Checked In').length;
        this.bookedRegs = allRegs.filter((r) => r.regn.Status__c === 'Booked').length;
        this.checkedOutRegs = allRegs.filter((r) => r.regn.Status__c === 'Checked Out').length;
        this.totalRegs = allRegs.length;
    }

    applyStatusFilter() {
        switch (this.regStatus) {
            case 'attended':
                this.registrations = this.allRegistrations.filter((r) => r.regn.Status__c === 'Checked In');
                break;
            case 'booked':
                this.registrations = this.allRegistrations.filter((r) => r.regn.Status__c === 'Booked');
                break;
            case 'checkout':
                this.registrations = this.allRegistrations.filter((r) => r.regn.Status__c === 'Checked Out');
                break;
            case 'family':
                break;
            default:
                this.registrations = this.allRegistrations;
        }
        this.selectedRowKeys = [];
    }

    // ---------- event switch modal ----------

    handleChangeEvent() {
        this.loadActiveEvents('');
    }

    handleCloseEventModal() {
        this.showEventModal = false;
    }

    handleEvtSearchChange(event) {
        const searchKey = event.target.value;
        this.evtSearchStr = searchKey;
        this.activeEvents = !searchKey
            ? this.unfilteredActiveEvents
            : this.unfilteredActiveEvents.filter((evt) => evt.Name.toLowerCase().includes(searchKey.toLowerCase()));
    }

    handleSelectEvent(event) {
        this.eventId = event.currentTarget.dataset.recordId;
        this.loadEvent();
    }

    // ---------- registration search / filter ----------

    handleRegSearchChange(event) {
        this.regSearchStr = event.target.value;
        this.isLoading = true;
        this._regSearch.run(
            () => fetchSearchRegs({ regName: this.regSearchStr, evtId: this.eventId }),
            (result) => {
                this.isLoading = false;
                this.allRegistrations = result || [];
                this.applyCounts(this.allRegistrations);
                this.applyStatusFilter();
            },
            (error) => {
                this.isLoading = false;
                this.showError(error);
            }
        );
    }

    handleChangeRegStatus(event) {
        this.regStatus = event.currentTarget.dataset.card;
        if (this.regSearchStr) {
            this.applyStatusFilter();
            return;
        }
        this.isLoading = true;
        this.refreshRegs()
            .catch((error) => this.showError(error))
            .finally(() => (this.isLoading = false));
    }

    handleRemoveFamily() {
        this.scanFamId = '';
        this.scanFamName = '';
        this.regStatus = 'all';
        this.registrations = this.allRegistrations;
        this.selectedRowKeys = [];
    }

    // ---------- row selection ----------

    handleRowClick(event) {
        const regId = event.currentTarget.dataset.regId;
        const idx = this.selectedRowKeys.indexOf(regId);
        if (idx === -1) {
            this.selectedRowKeys = [...this.selectedRowKeys, regId];
        } else {
            this.selectedRowKeys = this.selectedRowKeys.filter((id) => id !== regId);
        }
    }

    stopRowClick(event) {
        event.stopPropagation();
    }

    getSelectedRegWraps() {
        const selectedIds = new Set(this.selectedRowKeys);
        return this.registrations.filter((r) => selectedIds.has(r.regn.Id));
    }

    handleCheckIn() {
        const selected = this.getSelectedRegWraps();
        if (selected.length === 0) {
            this.showError('Please select the Registrations to check in');
            return;
        }
        this.isLoading = true;
        saveCheckInRegs({ regsList: JSON.stringify(selected) })
            .then(() => this.refreshRegs())
            .then(() => this.showSuccess('The Guest(s) have successfully Checked In'))
            .catch((error) => this.showError(error))
            .finally(() => (this.isLoading = false));
    }

    handleCheckOut() {
        const selected = this.getSelectedRegWraps();
        if (selected.length === 0) {
            this.showError('Please select the Registrations to check out');
            return;
        }
        this.isLoading = true;
        saveCheckOutRegs({ regsList: JSON.stringify(selected) })
            .then(() => this.refreshRegs())
            .then(() => this.showSuccess('The Guest(s) have successfully Checked Out'))
            .catch((error) => this.showError(error))
            .finally(() => (this.isLoading = false));
    }

    // ---------- QR / barcode scanning ----------

    handleScanKeypress = (event) => {
        const tag = event.target?.tagName?.toLowerCase();
        if (tag === 'input' || tag === 'textarea' || event.target?.isContentEditable) return;
        if (event.timeStamp - this.lastScanKeyTime > SCAN_PAUSE_MS) {
            this.startNewScan();
        }
        this.lastScanKeyTime = event.timeStamp;

        const character = String.fromCharCode(event.which);
        const isEndOfCode = character === '\r' || character === '\n';
        if (!isEndOfCode) {
            this.scanBuffer += character;
        }
        const code = this.scanBuffer.trim();
        if (!this.isScanHandled && code.length >= MIN_CODE_LENGTH && (isEndOfCode || this.isWholeCode(code))) {
            // The rest of the code, such as the registration name after the id, is not needed.
            this.isScanHandled = true;
            this.processScannedCode(code);
        }
        if (isEndOfCode) {
            this.startNewScan();
        }
    };

    startNewScan() {
        this.scanBuffer = '';
        this.isScanHandled = false;
    }

    /** An event or registration code is whole once its record id is; any other code is known to be foreign by its start. */
    isWholeCode(code) {
        const isRecordCode = Object.values(this.objectPrefixes).some((prefix) => prefix && code.startsWith(prefix));
        return !isRecordCode || code.includes('|') || code.length >= RECORD_ID_LENGTH;
    }

    flashRow(regId) {
        this.flashRegId = regId;
    }

    handleRowAnimationEnd(event) {
        if (event.target === event.currentTarget && event.currentTarget.dataset.regId === this.flashRegId) {
            this.flashRegId = '';
        }
    }

    processScannedCode(scannedText) {
        // Booking passes hold "registration id|registration name"; desk labels hold the id only.
        const code = scannedText.split('|')[0].trim();
        const eventPrefix = this.objectPrefixes.event__c;
        const regPrefix = this.objectPrefixes.registration_sch__c;

        if (eventPrefix && code.startsWith(eventPrefix) && this.activeEvents.length > 0) {
            const isValid = this.activeEvents.some((evt) => evt.Id === code);
            if (isValid) {
                this.eventId = code;
                this.loadEvent();
            } else {
                this.showError('The scanned Event is inactive.');
            }
            return;
        }

        if (regPrefix && code.startsWith(regPrefix)) {
            const match = this.allRegistrations.find((r) => r.regn.Id === code);
            if (!match) {
                this.showError('The scanned Registration is invalid');
                return;
            }
            if (match.regn.Status__c === 'Booked') {
                this.isLoading = true;
                saveCheckInRegs({ regsList: JSON.stringify([match]) })
                    .then(() => this.refreshRegs())
                    .then(() => {
                        this.scanAnnouncement = `Checked in ${match.regn.Customer_Name__c || ''}`;
                        this.flashRow(match.regn.Id);
                        this.showSuccess('The Guest has successfully Checked In');
                    })
                    .catch((error) => this.showError(error))
                    .finally(() => (this.isLoading = false));
            } else if (match.regn.Status__c === 'Checked In') {
                this.isLoading = true;
                saveCheckOutRegs({ regsList: JSON.stringify([match]) })
                    .then(() => this.refreshRegs())
                    .then(() => {
                        this.scanAnnouncement = `Checked out ${match.regn.Customer_Name__c || ''}`;
                        this.flashRow(match.regn.Id);
                        this.showSuccess('The Guest has successfully Checked Out');
                    })
                    .catch((error) => this.showError(error))
                    .finally(() => (this.isLoading = false));
            } else if (match.regn.Status__c === 'Checked Out') {
                this.showError('The scanned Guest has already Checked Out');
            }
            return;
        }

        if (code !== '' && !this.evtSearchStr && !this.regSearchStr) {
            this.showError('Invalid QR Code.');
        }
    }

    // ---------- print ----------

    handlePrint() {
        window.print();
    }

    // ---------- toasts ----------

    showSuccess(message) {
        this.dispatchEvent(new ShowToastEvent({ title: 'Success', message, variant: 'success' }));
    }

    showError(error) {
        this.dispatchEvent(
            new ShowToastEvent({ title: 'Error', message: this.getErrorMessage(error), variant: 'error' })
        );
    }

    getErrorMessage(error) {
        if (typeof error === 'string') return error;
        if (error && error.body && error.body.message) return error.body.message;
        return 'An unknown error occurred';
    }
}

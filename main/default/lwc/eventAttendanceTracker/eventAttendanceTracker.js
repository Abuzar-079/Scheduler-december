import { LightningElement, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getEvents from '@salesforce/apex/ClientRegistration.getEvents';
import getRegistrations from '@salesforce/apex/ClientRegistration.getRegistrations';
import getAttendanceForDate from '@salesforce/apex/ClientRegistration.getAttendanceForDate';
import saveAttendance from '@salesforce/apex/ClientRegistration.saveAttendance';
import getWeeklyAttendanceSummary from '@salesforce/apex/ClientRegistration.getWeeklyAttendanceSummary';
import getAttendanceForDateRange from '@salesforce/apex/ClientRegistration.getAttendanceForDateRange';
import generateCheckinToken from '@salesforce/apex/ClientRegistration.generateCheckinToken';
import rescheduleSession from '@salesforce/apex/ClientRegistration.rescheduleSession';
import getSessionException from '@salesforce/apex/ClientRegistration.getSessionException';
import checkDateAvailability from '@salesforce/apex/ClientRegistration.checkDateAvailability';
import { loadScript } from 'lightning/platformResourceLoader';
import QR_LIB from '@salesforce/resourceUrl/QRCodeJS';
import MeetingUrl from '@salesforce/label/c.Site_SCH';


export default class EventAttendanceTracker extends LightningElement {
    @track selectedEventId = '';
    @track selectedDate = new Date().toISOString().slice(0, 10);
    @track rows = [];
    @track searchTerm = '';
    @track isLoading = false;
    @track isSaving = false;
    @track isDirty = false;
    @track toast = { show: false, message: '', cssClass: '' };

    eventOptions = [];
    snapshot = [];
    @track eventWeekDaysMap = {}; 

    @wire(getEvents)
    wiredEvents({ data, error }) {
        if (data) {
            this.eventOptions = data.map(e => ({ label: e.Name, value: e.Id }));
            const map = {};
        data.forEach(e => {
            map[e.Id] = e.Week_Days__c
                ? e.Week_Days__c.split(';').map(d => d.trim())
                : [];
        });
        this.eventWeekDaysMap = map;
        }
    }
    qrLibLoaded = false;

connectedCallback() {
    if (this.qrLibLoaded) return;
    loadScript(this, QR_LIB)
        .then(() => { this.qrLibLoaded = true; })
        .catch(e => console.error('QR lib failed to load', e));
}

    handleEventChange(event) {
        this.selectedEventId = event.detail.value;
        this.loadAttendance();
    }

    handleDateChange(event) {
        console.log('in herehandledate chnage');
         this.selectedDate =  event.target.value;
       console.log(' event.target.value: '+ event.target.value);
       console.log('this.selectedDate: '+this.selectedDate);
        console.log('this.selectedEventId: '+this.selectedEventId);
        if (this.selectedEventId) this.loadAttendance();
    }

    handleSearch(event) {
        this.searchTerm = event.detail.value.toLowerCase();
    }

    handleStatusChange(event) {
        const regId = event.currentTarget.dataset.regid;
        const status = event.currentTarget.dataset.status;
        this.rows = this.rows.map(r => {
            if (r.regId !== regId) return r;
            const newStatus = r.status === status ? null : status;
            return this.enrichRow({ ...r, status: newStatus, isDirty: true });
        });
        this.isDirty = true;
    }

    markAllPresent() {
        this.rows = this.rows.map(r => this.enrichRow({ ...r, status: 'Present', isDirty: true }));
        this.isDirty = true;
    }

    markAllAbsent() {
        this.rows = this.rows.map(r => this.enrichRow({ ...r, status: 'Absent', isDirty: true }));
        this.isDirty = true;
    }
    markCancelled(){
        this.rows = this.rows.map(r => this.enrichRow({ ...r, status: 'Cancelled', isDirty: true }));
        this.isDirty = true;

    }

    handleCancel() {
        this.rows = JSON.parse(JSON.stringify(this.snapshot));
        this.isDirty = false;
    }

    async handleSave() {
        this.isSaving = true;
        const records = this.rows.map(r => ({
            Registration__c: r.regId,
            Event__c: this.selectedEventId,
            Attendance_Date__c: this.selectedDate,
            Status__c: r.status || 'Absent',
            Unique_Key__c: `${r.regId}_${this.selectedDate}`,
            Name: `${r.RegNumber}_${this.selectedDate}`
        }));
        try {
            await saveAttendance({ records });
            this.snapshot = JSON.parse(JSON.stringify(this.rows));
            this.isDirty = false;
            this._loadDashboard();
            this.showToast('Attendance saved successfully!', 'success');
            this._loadDashboard();
        } catch (e) {
            this.showToast('Error: ' + (e.body?.message || 'Unknown error'), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    /*async loadAttendance() {
        console.log('in here');
        this.isLoading = true;
        this.isDirty = false;
        this.rows = [];
        try {
            const [regs, attendance] = await Promise.all([
                getRegistrations({ eventId: this.selectedEventId, attendanceDate: this.selectedDate }),
                getAttendanceForDate({ eventId: this.selectedEventId, attendanceDate: this.selectedDate })
            ]);
            const attMap = {};
            console.log('regs:'+regs);
            console.log('regs:',regs);
            console.log('regs:'+JSON.stringify(regs));
            attendance.forEach(a => { attMap[a.Registration__c] = a.Status__c; });
            this.rows = regs.map(r => this.enrichRow({
                regId: r.Id,
                fullName: r.Customer_Name__c || r.Name || 'Unknown',
                email: r.Customer_Email__c || '',
                status: attMap[r.Id] || null,
                isDirty: false,
                RegNumber: r.Name
            }));
            this.snapshot = JSON.parse(JSON.stringify(this.rows));
        } catch (e) {
            this.showToast('Failed to load data', 'error');
        } finally {
            this.isLoading = false;
        }
    }*/

    @track sessionException = null;

async loadAttendance() {
    this.isLoading = true;
    this.isDirty = false;
    this.rows = [];
    this.sessionException = null;
    try {
        const [regs, attendance, exc] = await Promise.all([
            getRegistrations({ eventId: this.selectedEventId, attendanceDate: this.selectedDate }),
            getAttendanceForDate({ eventId: this.selectedEventId, attendanceDate: this.selectedDate }),
            getSessionException({ eventId: this.selectedEventId, attendanceDate: this.selectedDate })
        ]);
        this.sessionException = exc;
        console.log('exc:', JSON.stringify(exc), 'selectedDate:', this.selectedDate);
        /*const attMap = {};
        attendance.forEach(a => { attMap[a.Registration__c] = a.Status__c; });
        this.rows = regs.map(r => this.enrichRow({
            regId: r.Id,
            fullName: r.Customer_Name__c || r.Name || 'Unknown',
            email: r.Customer_Email__c || '',
            status: attMap[r.Id] || null,
            isDirty: false,
            RegNumber: r.Name
        }));*/
         const noClassToday =
    exc && (
        exc.ExceptionType === 'Cancelled' ||
        (exc.ExceptionType === 'Rescheduled' && this._datesMatch(exc.OriginalDate, this.selectedDate))
    );

        if (noClassToday) {
            this.rows = [];
        } else {
            const attMap = {};
            attendance.forEach(a => { attMap[a.Registration__c] = a.Status__c; });
            this.rows = regs.map(r => this.enrichRow({
                regId: r.Id,
                fullName: r.Customer_Name__c || r.Name || 'Unknown',
                email: r.Customer_Email__c || '',
                status: attMap[r.Id] || null,
                isDirty: false,
                RegNumber: r.Name
            }));
        }
        this.snapshot = JSON.parse(JSON.stringify(this.rows));
    } catch (e) {
        this.showToast('Failed to load data', 'error');
    } finally {
        this.isLoading = false;
    }
}

get sessionBannerText() {
    if (!this.sessionException) return '';
    const t = this.sessionException.ExceptionType;
    const orig = this._toDisplayDate(this.sessionException.OriginalDate);
    const moved = this._toDisplayDate(this.sessionException.NewDate);

    if (t === 'Cancelled') {
        return `This class is cancelled on ${orig}${this.sessionException.Reason ? ' — ' + this.sessionException.Reason : ''}.`;
    }
   if (t === 'Rescheduled' && this._datesMatch(this.sessionException.OriginalDate, this.selectedDate)) {
    return `This class was moved to ${moved}. No session on this date.`;
}
if (t === 'Rescheduled' && this._datesMatch(this.sessionException.NewDate, this.selectedDate)) {
    return `This session was moved here from ${orig}.`;
}
    if (t === 'Added') {
        return `Extra session added on ${moved}${this.sessionException.Reason ? ' — ' + this.sessionException.Reason : ''}.`;
    }
    return '';
}

get sessionBannerClass() {
    if (!this.sessionException) return '';
    const t = this.sessionException.ExceptionType;
    if (t === 'Cancelled') return 'session-banner sb-cancelled';
    if (t === 'Added') return 'session-banner sb-added';
    return 'session-banner sb-rescheduled';
}

    enrichRow(r) {
        const initials = (r.fullName || '?').split(' ').map(w => w[0]).join('').toUpperCase().slice(0, 2);
        const s = r.status;
        const statusLower = (s || 'unmarked').toLowerCase();
        return {
            ...r,
            initials,
            cardClass: `reg-card ${statusLower}`,
            avatarClass: `avatar avatar-${statusLower}`,
            badgeClass: `status-badge sb-${statusLower}`,
            badgeLabel: s || 'Unmarked',
            presentBtnClass: `act-btn ${s === 'Present' ? 'active-present' : ''}`,
            absentBtnClass:  `act-btn ${s === 'Absent'  ? 'active-absent'  : ''}`,
            lateBtnClass:    `act-btn ${s === 'Late'    ? 'active-late'    : ''}`
        };
    }

    /*showToast(message, type) {
        this.toast = { show: true, message, cssClass: `toast-notification toast-${type}` };
        setTimeout(() => { this.toast = { show: false }; }, 3000);
    }*/
      /*showToast(message, variant) {
        this.dispatchEvent(new ShowToastEvent({ variant, message, variant }));
    }*/

showToast(message, variant) {
    this.dispatchEvent(new ShowToastEvent({
        title: variant === 'error' ? 'Error' : 'Success',
        message,
        variant
    }));
}
    get hasRegistrations() { return this.rows.length > 0; }
    get presentCount()     { return this.rows.filter(r => r.status === 'Present').length; }
    get absentCount()      { return this.rows.filter(r => r.status === 'Absent').length; }
    get lateCount()      { return this.rows.filter(r => r.status === 'Late').length; }
    get unmarkedCount()    { return this.rows.filter(r => !r.status).length; }
    get unsavedCount()     { return this.rows.filter(r => r.isDirty).length; }

    get filteredRows() {
        if (!this.searchTerm) return this.rows;
        return this.rows.filter(r =>
            r.fullName.toLowerCase().includes(this.searchTerm) ||
            r.email.toLowerCase().includes(this.searchTerm) ||
            r.RegNumber.toLowerCase().includes(this.searchTerm)
        );
    }


    @track showDashboard = false;
@track isDashboardLoading = false;
@track dashboardDays = [];
@track weekTotals = { present: 0, late: 0, absent: 0, unmarked: 0 };

dashWeekStart = null; // Monday of the displayed week, plain Date object

// ── New getters ──────────────────────────────────────────────────────────────
get dashboardLabel() { return this.showDashboard ? 'Hide Dashboard' : 'Dashboard'; }

get attendanceRateDetail() {
    const attended = this.weekTotals.present + this.weekTotals.late;
    const total = attended + this.weekTotals.absent + this.weekTotals.unmarked;
    return total ? `${attended} of ${total} attended` : 'No attendance marked yet';
}

get weekLabel() {
    if (!this.dashWeekStart) return '';
    const end = new Date(this.dashWeekStart);
    end.setDate(end.getDate() + 6);
    return `${this._fmtDate(this.dashWeekStart)} – ${this._fmtDate(end)}`;
}

// ── New methods ──────────────────────────────────────────────────────────────
toggleDashboard() {
    this.showDashboard = !this.showDashboard;
    if (this.showDashboard) {
        if (!this.dashWeekStart) this.dashWeekStart = this._getMondayOf(new Date());
        this._loadDashboard();
    }
}

prevWeek() {
    const d = new Date(this.dashWeekStart);
    d.setDate(d.getDate() - 7);
    this.dashWeekStart = d;
    this._loadDashboard();
}

nextWeek() {
    const d = new Date(this.dashWeekStart);
    d.setDate(d.getDate() + 7);
    this.dashWeekStart = d;
    this._loadDashboard();
}

async _loadDashboard() {
    if (!this.selectedEventId || !this.dashWeekStart) return;
    console.log('in dashboard');
    this.isDashboardLoading = true;
    try {
        const weekStartStr = this._toISODate(this.dashWeekStart);
        const summary = await getWeeklyAttendanceSummary({
            eventId: this.selectedEventId,
            weekStart: weekStartStr
        });

        const DAY_NAMES = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
        const totals = { present: 0, late: 0, absent: 0, unmarked: 0 };
        const today = this._toISODate(new Date());

        this.dashboardDays = DAY_NAMES.map((name, i) => {
    // Use UTC methods to avoid timezone shift when building date strings
    const base = new Date(this.dashWeekStart);
    const d = new Date(Date.UTC(
        base.getFullYear(),
        base.getMonth(),
        base.getDate() + i
    ));
    const key = this._toISODate(d);
            const counts = summary[key] || null;

            if (counts) {
                totals.present  += counts.Present  || 0;
                totals.late     += counts.Late     || 0;
                totals.absent   += counts.Absent   || 0;
                totals.unmarked += counts.Unmarked || 0;
            }

            const total = counts
                ? (counts.Present + counts.Late + counts.Absent + counts.Unmarked)
                : 0;

            //const pct = (n) => total ? `${Math.round((n / total) * 100)}%` : '0%';
            // In the dashboardDays map inside _loadDashboard(), replace the pct lines:
const pct = (n) => total ? `width:${Math.round((n / total) * 100)}%` : 'width:0%';

            return {
                dateKey:      key,
                dayName:      name,
                dateLabel:    d.getDate() + ' ' + d.toLocaleString('default', { month: 'short' }),
                hasData:      !!counts && total > 0,
                present:      counts?.Present  || 0,
                late:         counts?.Late     || 0,
                absent:       counts?.Absent   || 0,
                unmarked:     counts?.Unmarked || 0,
                total,
                presentStyle: pct(counts?.Present  || 0),
                lateStyle:    pct(counts?.Late     || 0),
                absentStyle:  pct(counts?.Absent   || 0),
                unmarkedStyle:pct(counts?.Unmarked || 0),
                attendanceRate: total
                    ? Math.round((((counts?.Present || 0) + (counts?.Late || 0)) / total) * 100)
                    : 0,
                colClass: `dash-day${key === today ? ' dash-today' : ''}`
            };
        });

        const totalMarked = totals.present + totals.late + totals.absent + totals.unmarked;
this.weekTotals = {
    ...totals,
    attendanceRate: totalMarked
        ? Math.round(((totals.present + totals.late) / totalMarked) * 100)
        : 0
};
    } catch (e) {
        this.showToast('Failed to load dashboard', 'error');
    } finally {
        this.isDashboardLoading = false;
    }
}

// ── Utility helpers ──────────────────────────────────────────────────────────
// Replace existing _getMondayOf
_getMondayOf(date) {
    const day = date.getDay(); // local day
    const diff = (day === 0 ? -6 : 1 - day);
    const d = new Date(date);
    d.setDate(d.getDate() + diff);
    // Reconstruct as UTC midnight to avoid any offset drift
    return new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
}

_toISODate(date) {
    const y = date.getUTCFullYear();
    const m = String(date.getUTCMonth() + 1).padStart(2, '0');
    const d = String(date.getUTCDate()).padStart(2, '0');
    return `${y}-${m}-${d}`;
}

_fmtDate(date) {
    return date.toLocaleString('default', { day: 'numeric', month: 'short' });
}

@track isCopyingForward = false;

async copyToNextSession() {
    if (!this.selectedEventId || !this.selectedDate) return;

    this.isCopyingForward = true;
    try {
        const weekDays = this.eventWeekDaysMap[this.selectedEventId] || [];
        if (weekDays.length === 0) {
            this.showToast('No week days configured for this event.', 'error');
            return;
        }

        const nextDate = this._getNextClassDate(this.selectedDate, weekDays);
        if (!nextDate) {
            this.showToast('No upcoming session found in the next 14 days.', 'error');
            return;
        }

        // Snapshot current statuses before loadAttendance wipes rows
        const previousStatuses = {};
        this.rows.forEach(r => { previousStatuses[r.regId] = r.status; });

        // Update date — triggers native input to reflect new value
         console.log('fromDate bfr:', this.selectedDate);
        this.selectedDate = nextDate;
        console.log('weekDays:', this.eventWeekDaysMap[this.selectedEventId]);
        console.log('fromDate aftr:', this.selectedDate);
        this._syncDateInput(nextDate);

        // Load registrations for the new date
        await this.loadAttendance();

        // Overlay previous statuses
        this.rows = this.rows.map(r => {
            const prevStatus = previousStatuses[r.regId] ?? null;
            return this.enrichRow({ ...r, status: prevStatus, isDirty: prevStatus !== null });
        });

        this.isDirty = this.rows.some(r => r.isDirty);
        //this.showToast(`Carried to ${nextDate} — review and save.`, 'success');
        this.showToast(`Carried to ${this._toDisplayDate(nextDate)} — review and save.`, 'success');
    } catch (e) {
        this.showToast('Failed to copy: ' + (e.body?.message || e.message), 'error');
    } finally {
        this.isCopyingForward = false;
    }
}
_syncDateInput(dateStr) {
    const input = this.template.querySelector('input[type="date"]');
    if (input) input.value = dateStr;
}

_getNextClassDate(fromDateStr, weekDays) {
    const DAY_MAP = { Sun: 0, Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6 };
    const validDays = weekDays.map(d => DAY_MAP[d.trim()]).filter(d => d !== undefined);

    // Parse as UTC parts to avoid timezone shift
    const [y, m, d] = fromDateStr.split('-').map(Number);
    
    for (let i = 1; i <= 14; i++) {
        const candidate = new Date(Date.UTC(y, m - 1, d + i));
        const dow = candidate.getUTCDay();
        if (validDays.includes(dow)) {
            const cy = candidate.getUTCFullYear();
            const cm = String(candidate.getUTCMonth() + 1).padStart(2, '0');
            const cd = String(candidate.getUTCDate()).padStart(2, '0');
            return `${cy}-${cm}-${cd}`;
        }
    }
    return null;
}
@track showExport       = false;
@track exportStartDate  = '';
@track exportEndDate    = '';
@track exportGroupBy    = 'date';
@track isExportLoading  = false;
@track exportData       = [];   // raw Attendance__c records from Apex

// ── Export panel ─────────────────────────────────────────────────────────────

toggleExport() {
    this.showExport = !this.showExport;
    if (this.showExport && !this.exportStartDate) {
        // Default range: first day of current month → today
        const today = new Date();
        const firstOfMonth = new Date(today.getFullYear(), today.getMonth(), 1);
        this.exportEndDate   = this._toLocalISODate(today);
        this.exportStartDate = this._toLocalISODate(firstOfMonth);
        this._loadExportData();
    }
}

handleExportStartDate(event) {
    this.exportStartDate = event.target.value;
    if (this.exportStartDate && this.exportEndDate) this._loadExportData();
}

handleExportEndDate(event) {
    this.exportEndDate = event.target.value;
    if (this.exportStartDate && this.exportEndDate) this._loadExportData();
}

handleGroupByChange(event) {
    this.exportGroupBy = event.detail.value;
}

async _loadExportData() {
    if (!this.selectedEventId || !this.exportStartDate || !this.exportEndDate) return;
    this.isExportLoading = true;
    this.exportData = [];
    try {
        this.exportData = await getAttendanceForDateRange({
            eventId:   this.selectedEventId,
            startDate: this.exportStartDate,
            endDate:   this.exportEndDate
        });
    } catch (e) {
        this.showToast('Failed to load export data', 'error');
    } finally {
        this.isExportLoading = false;
    }
}

downloadCSV() {
    if (!this.exportData.length) return;

    const eventName = this.eventOptions.find(e => e.value === this.selectedEventId)?.label || 'Event';
    const fileName  = `${eventName}_Attendance_${this.exportStartDate}_to_${this.exportEndDate}.csv`;

    // 1. Collect all unique sorted dates
    const dateSet = new Set(this.exportData.map(r => r.Attendance_Date__c));
    const dates   = [...dateSet].sort();

    // 2. Build registrant map: regId → { name, email, regNumber, dateMap }
    const regMap = {};
    this.exportData.forEach(r => {
        const id = r.Registration__c || r.Id;
        if (!regMap[id]) {
            regMap[id] = {
                regNumber: r.Registration__r?.Name             || '',
                name:      r.Registration__r?.Customer_Name__c+' '+r.Registration__r?.Customer_Lastname__c  || '',
                email:     r.Registration__r?.Customer_Email__c || '',
                dateMap:   {}
            };
        }
        regMap[id].dateMap[r.Attendance_Date__c] = r.Status__c || 'Unmarked';
    });

    // 3. Sort registrants by reg number
    const regs = Object.values(regMap).sort((a, b) =>
        a.regNumber.localeCompare(b.regNumber)
    );

    // 4. Build CSV — header row + one row per registrant
    const headers = ['Reg Number', 'Name', 'Email', ...dates];
    const csvRows = [
        headers.map(h => this._csvCell(h)).join(','),
        ...regs.map(reg => [
            this._csvCell(reg.regNumber),
            this._csvCell(reg.name),
            this._csvCell(reg.email),
            ...dates.map(d => this._csvCell(reg.dateMap[d] || 'N/A'))
        ].join(','))
    ];

    const csvString = csvRows.join('\n');

    // 5. Locker-safe download via data: URI
    const encodedUri = 'data:text/csv;charset=utf-8,' + encodeURIComponent(csvString);
    const a          = document.createElement('a');
    a.setAttribute('href', encodedUri);
    a.setAttribute('download', fileName);
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);

    this.showToast(`Downloaded ${regs.length} registrants × ${dates.length} dates`, 'success');
}

_csvCell(value) {
    if (value == null) return '';
    const str = String(value);
    return (str.includes(',') || str.includes('"') || str.includes('\n'))
        ? `"${str.replace(/"/g, '""')}"`
        : str;
}

_toLocalISODate(date) {
    const y = date.getFullYear();
    const m = String(date.getMonth() + 1).padStart(2, '0');
    const d = String(date.getDate()).padStart(2, '0');
    return `${y}-${m}-${d}`;
}

// ── Export getters ────────────────────────────────────────────────────────────

get groupByOptions() {
    return [
        { label: 'Group by date',       value: 'date' },
        { label: 'Group by registrant', value: 'registrant' }
    ];
}

get hasExportPreview()  { return this.exportData.length > 0; }
get exportDisabled()    { return !this.hasExportPreview || this.isExportLoading; }
get exportRowCount()    { return this.exportData.length; }

get exportDateCount() {
    return new Set(this.exportData.map(r => r.Attendance_Date__c)).size;
}

get exportPresentRate() {
    if (!this.exportData.length) return 0;
    const present = this.exportData.filter(r =>
        r.Status__c === 'Present' || r.Status__c === 'Late'
    ).length;
    return Math.round((present / this.exportData.length) * 100);
}

get exportPreviewRows() {
    if (!this.exportData.length) return [];

    const dateSet = new Set(this.exportData.map(r => r.Attendance_Date__c));
    const dates   = [...dateSet].sort();

    const regMap = {};
    this.exportData.forEach(r => {
        const id = r.Registration__c || r.Id;
        if (!regMap[id]) {
            regMap[id] = {
                key:       id,
                regNumber: r.Registration__r?.Name              || '',
                name:       r.Registration__r?.Customer_Name__c+' '+r.Registration__r?.Customer_Lastname__c  || '',//r.Registration__r?.Customer_Name__c   || '',
                email:     r.Registration__r?.Customer_Email__c  || '',
                dateMap:   {}
            };
        }
        regMap[id].dateMap[r.Attendance_Date__c] = r.Status__c || 'Unmarked';
    });

    return Object.values(regMap)
        .sort((a, b) => a.regNumber.localeCompare(b.regNumber))
        .slice(0, 50)
        .map(reg => ({
            ...reg,
            dateCells: dates.map(d => ({
                key:         `${reg.key}_${d}`,
                value:       reg.dateMap[d] || 'N/A',
                statusClass: `preview-status ps-${(reg.dateMap[d] || 'na').toLowerCase()}`
            }))
        }));
}

get exportPreviewDates() {
    const dateSet = new Set(this.exportData.map(r => r.Attendance_Date__c));
    return [...dateSet].sort().map(d => ({ key: d, label: d }));
}

@track showQRModal   = false;
@track qrToken       = '';
@track qrUrl         = '';
@track isGenQR       = false;
async openQRModal() {
    this.showQRModal = true;
    this.isGenQR     = true;
    try {
        this.qrToken = await generateCheckinToken({ eventId: this.selectedEventId });
        // Replace with your actual Experience Site URL + page path
        const baseUrl = MeetingUrl;//'https://aqxolt-base-dev-ed.develop.my.site.com/portal';//https://orgfarm-789c96e320-dev-ed.develop.my.site.com/checkin
        this.qrUrl    = `${baseUrl}?token=${this.qrToken}`;
        this._renderQR();
    } catch (e) {
        this.showToast('Failed to generate QR code', 'error');
    } finally {
        this.isGenQR = false;
    }
}

closeQRModal() { this.showQRModal = false; }

_renderQR() {
    setTimeout(() => {
        if (!this.qrLibLoaded || !window.QRCode) {
            // Library not ready yet — retry once
            setTimeout(() => this._renderQR(), 300);
            return;
        }
        const container = this.template.querySelector('.qr-canvas-wrap');
        if (!container) return;
        container.innerHTML = '';
        new window.QRCode(container, {
            text:         this.qrUrl,
            width:        220,
            height:       220,
            colorDark:    '#1a1a2e',
            colorLight:   '#ffffff',
            correctLevel: window.QRCode.CorrectLevel.H
        });
    }, 100);
}
stopProp(event) { event.stopPropagation(); }

copyQRUrl() {
    const input = this.template.querySelector('.qr-url-input');
    input.select();
    document.execCommand('copy');
    this.showToast('Link copied!', 'success');
}

@track showRescheduleModal = false;
@track rescheduleNewDate   = '';
@track isRescheduling      = false;

openRescheduleModal() {
    if (!this.selectedEventId || !this.selectedDate) {
        this.showToast('Select an event and date first.', 'error');
        return;
    }
    this.rescheduleNewDate = '';
    this.rows = JSON.parse(JSON.stringify(this.snapshot));
    this.isDirty = false;
    this.showRescheduleModal = true;
}

closeRescheduleModal() {
    this.showRescheduleModal = false;
}

/*handleRescheduleDateChange(event) {
    this.rescheduleNewDate = event.target.value;
}*/
@track rescheduleDateConflict = false;
@track isCheckingDate = false;

async handleRescheduleDateChange(event) {
    this.rescheduleNewDate = event.target.value;
    this.rescheduleDateConflict = false;

    if (!this.rescheduleNewDate || !this.selectedEventId) return;

    this.isCheckingDate = true;
    try {
        const available = await checkDateAvailability({
            eventId: this.selectedEventId,
            onDate: this.rescheduleNewDate
        });
        this.rescheduleDateConflict = !available;
    } catch (e) {
        // fail open — server-side check in rescheduleSession is still authoritative
    } finally {
        this.isCheckingDate = false;
    }
}

get rescheduleDisabled() {
    return !this.rescheduleNewDate || this.isRescheduling || this.rescheduleDateConflict;
}

/*get rescheduleDisabled() {
    return !this.rescheduleNewDate || this.isRescheduling;
}*/

get selectedDateDisplay() {
    return this._toDisplayDate(this.selectedDate);
}

get rescheduleNewDateDisplay() {
    return this._toDisplayDate(this.rescheduleNewDate);
}

async confirmReschedule() {
    if (!this.rescheduleNewDate) return;
    this.isRescheduling = true;
    try {
        
        await rescheduleSession({
            eventId:  this.selectedEventId,
            fromDate: this.selectedDate,
            toDate:   this.rescheduleNewDate,
            reason:   'Rescheduled'
        });
        this.showToast(`Class moved from ${this._toDisplayDate(this.selectedDate)} to ${this._toDisplayDate(this.rescheduleNewDate)}.`, 'success');
        this.showRescheduleModal = false;
        this.loadAttendance();
        this._loadDashboard();
        //this.showToast(`(Preview) Would move class from ${this._toDisplayDate(this.selectedDate)} to ${this._toDisplayDate(this.rescheduleNewDate)}.`, 'success');
        this.showRescheduleModal = false;
    } catch (e) {
        this.showToast('Failed to reschedule: ' + (e.body?.message || e.message), 'error');
    } finally {
        this.isRescheduling = false;
    }
}
get selectedEventName() {
    const found = this.eventOptions.find(e => e.value === this.selectedEventId);
    return found ? found.label : '';
}
_toDisplayDate(isoDateStr) {
    if (!isoDateStr) return '';
    const [y, m, d] = String(isoDateStr).slice(0, 10).split('-');
    return `${d}-${m}-${y}`;
}

_datesMatch(a, b) {
    if (!a || !b) return false;
    return String(a).slice(0, 10) === String(b).slice(0, 10);
}

}
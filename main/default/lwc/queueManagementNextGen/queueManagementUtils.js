/**
 * Pure formatting, validation, date/time splitting, card decoration, and CSV helpers
 * scoped locally inside queueManagementNextGen.
 */

import { getBadgeStyle, getInitials } from 'c/schedulerUtilsSch';

export { extractErrorMessage, openRecordInNewTab, saveRecord, SearchRunner, splitIsoToDateAndTime } from 'c/schedulerUtilsSch';

const EMAIL_REGEX = /^(([^<>()[\]\\.,;:\s@"]+(\.[^<>()[\]\\.,;:\s@"]+)*)|(".+"))@((\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})|(([a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}))$/;
const PHONE_REGEX = /^((\+[1-9]{1,4}[ -]*)|(\([0-9]{2,3}\)[ -]*)|([0-9]{2,4}[ -]*))*[0-9]{3,4}[ -]*[0-9]{3,4}$/;

export const DATE_FILTER_OPTIONS = [
    { label: 'All', value: 'All' },
    { label: 'Today', value: 'Todays Appointments' },
    { label: 'Future', value: 'Future Appointments' },
    { label: 'Past', value: 'Past Appointments' }
];

export function combineDateAndTime(dateStr, timeStr, fallbackTime = '09:00') {
    if (!dateStr) {
        return '';
    }
    const cleanTime = (timeStr || fallbackTime || '09:00').slice(0, 5);
    const local = `${dateStr}T${cleanTime}`;
    const parsed = new Date(local);
    return Number.isNaN(parsed.getTime()) ? local : parsed.toISOString();
}

export function calculateWaitingDuration(regTime, nowMs = Date.now()) {
    if (!regTime) {
        return 'Waiting';
    }
    const parsed = new Date(regTime).getTime();
    if (Number.isNaN(parsed) || nowMs < parsed) {
        return '0 min';
    }
    const minutes = Math.floor((nowMs - parsed) / 60000);
    if (minutes < 60) {
        return `${minutes} min`;
    }
    const hrs = Math.floor(minutes / 60);
    const rem = minutes % 60;
    return `${hrs}h ${rem}m`;
}

export function validateQueueRegistration(queueRecord = {}, serviceId = '', expertId = '') {
    const { firstName, lastName, email, phone } = queueRecord || {};
    if (!firstName || !String(firstName).trim() || !lastName || !String(lastName).trim()) {
        return 'First Name and Last Name are required.';
    }
    if (!email || !String(email).trim().match(EMAIL_REGEX)) {
        return 'Enter a valid email address.';
    }
    if (!phone || !String(phone).trim().match(PHONE_REGEX)) {
        return 'Enter a valid phone number.';
    }
    if (!serviceId) {
        return 'Select a Service.';
    }
    if (!expertId) {
        return 'Select a User.';
    }
    return '';
}

export function buildQueueFormState(selected = {}) {
    return {
        Id: selected.Id || null,
        refName: selected.Name || '',
        firstName: selected.Customer_Name__c || '',
        lastName: selected.Customer_Lastname__c || '',
        email: selected.Customer_Email__c || '',
        phone: selected.Customer_Contact__c || '',
        startTime: selected.Registration_Time__c || '',
        expertId: selected.User__c || null
    };
}

export function decorateWaitingList(mapOfRecords = {}, selectedRecordId = '', searchTerm = '', nowMs = Date.now()) {
    const query = String(searchTerm || '').trim().toLowerCase();
    return Object.keys(mapOfRecords || {})
        .map((key) => {
            const rec = mapOfRecords[key] || {};
            const fullName = [rec.Customer_Name__c, rec.Customer_Lastname__c].filter(Boolean).join(' ').trim() || 'Guest';
            const token = rec.Queue_Number__c ? `#${rec.Queue_Number__c}` : getInitials(rec.Customer_Name__c, rec.Customer_Lastname__c, 'TK');
            const isSelected = Boolean(selectedRecordId && rec.Id === selectedRecordId);
            const waitSince = rec.Checked_in_Date_Time__c || rec.Booked_Date__c || rec.Registration_Time__c;
            return {
                key,
                value: rec,
                id: rec.Id,
                recordUrl: rec.Id ? `/${rec.Id}` : '',
                fullName,
                tokenLabel: token,
                tokenText: rec.Queue_Number__c || '',
                refDisplay: rec.Queue_Number__c ? `${rec.Name} (${rec.Queue_Number__c})` : (rec.Name || '—'),
                serviceName: rec.Product2__r?.Name || '',
                serviceDisplay: rec.Product2__r?.Name || '—',
                userName: rec.User__r?.Name || '',
                userDisplay: rec.User__r?.Name || 'Unassigned',
                phone: rec.Customer_Contact__c || '—',
                email: rec.Customer_Email__c || '—',
                waitDuration: calculateWaitingDuration(waitSince, nowMs),
                badgeStyle: getBadgeStyle(fullName || rec.Name),
                isSelected,
                cssClass: isSelected ? 'queue-card queue-card-active' : 'queue-card'
            };
        })
        .filter((item) => {
            if (!query) {
                return true;
            }
            const haystack = [
                item.fullName,
                item.value.Name,
                item.tokenText,
                item.phone,
                item.email,
                item.serviceName
            ]
                .filter(Boolean)
                .join(' ')
                .toLowerCase();
            return haystack.includes(query);
        });
}

export function decorateBookedRegistrations(records = [], selectedRecordId = '') {
    return (records || []).map((rec) => {
        const fullName = [rec.Customer_Name__c, rec.Customer_Lastname__c].filter(Boolean).join(' ').trim() || 'Guest';
        const isSelected = Boolean(selectedRecordId && rec.Id === selectedRecordId);
        return {
            ...rec,
            id: rec.Id,
            recordUrl: rec.Id ? `/${rec.Id}` : '',
            fullName,
            initials: getInitials(rec.Customer_Name__c, rec.Customer_Lastname__c, 'BK'),
            badgeStyle: getBadgeStyle(fullName || rec.Name),
            statusLabel: rec.Status__c || 'Booked',
            serviceName: rec.Product2__r?.Name || '',
            serviceDisplay: rec.Product2__r?.Name || '—',
            userName: rec.User__r?.Name || '',
            userDisplay: rec.User__r?.Name || 'Unassigned',
            memberName: rec.Member__c ? rec.Member__r?.Name || '' : '',
            hasMember: Boolean(rec.Member__c && rec.Member__r?.Name),
            isSelected,
            cssClass: isSelected ? 'queue-card queue-card-active' : 'queue-card'
        };
    });
}

export function buildQueueCsvContent(waitingItems = [], bookedItems = [], locationFallback = '') {
    const escapeCell = (val) => {
        const str = val === null || val === undefined ? '' : String(val);
        return `"${str.replace(/"/g, '""')}"`;
    };
    const headers = [
        'Queue Type',
        'Reference',
        'Token',
        'First Name',
        'Last Name',
        'Email',
        'Phone',
        'Location',
        'Service',
        'User',
        'Booked Date',
        'Checked-In Time',
        'Registration Time',
        'End Time',
        'Wait Duration',
        'Status',
        'Progress Status',
        'Member'
    ];
    const rows = [headers.map(escapeCell).join(',')];

    (waitingItems || []).forEach((item) => {
        const rec = item.value || item || {};
        rows.push([
            'Waiting List',
            rec.Name || '',
            rec.Queue_Number__c || '',
            rec.Customer_Name__c || '',
            rec.Customer_Lastname__c || '',
            rec.Customer_Email__c || '',
            rec.Customer_Contact__c || '',
            rec.Expert_Location__r?.Name || locationFallback || '',
            rec.Product2__r?.Name || item.serviceName || '',
            rec.User__r?.Name || item.userName || '',
            rec.Booked_Date__c || '',
            rec.Checked_in_Date_Time__c || '',
            rec.Registration_Time__c || '',
            rec.End_Time__c || '',
            item.waitDuration || rec.waiting_Time__c || '',
            rec.Status__c || 'Waiting',
            rec.Booked_Current_Status__c || '',
            rec.Member__r?.Name || ''
        ].map(escapeCell).join(','));
    });

    (bookedItems || []).forEach((rec) => {
        rows.push([
            'Booked Registration',
            rec.Name || '',
            rec.Queue_Number__c || '',
            rec.Customer_Name__c || '',
            rec.Customer_Lastname__c || '',
            rec.Customer_Email__c || '',
            rec.Customer_Contact__c || '',
            rec.Expert_Location__r?.Name || locationFallback || '',
            rec.Product2__r?.Name || rec.serviceName || '',
            rec.User__r?.Name || rec.userName || '',
            rec.Booked_Date__c || '',
            rec.Checked_in_Date_Time__c || '',
            rec.Registration_Time__c || '',
            rec.End_Time__c || '',
            rec.waiting_Time__c || '',
            rec.Status__c || 'Booked',
            rec.Booked_Current_Status__c || '',
            rec.Member__r?.Name || rec.memberName || ''
        ].map(escapeCell).join(','));
    });

    return rows.join('\r\n');
}
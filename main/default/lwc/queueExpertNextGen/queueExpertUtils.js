/**
 * Pure formatting, wait-time, badge, and payload utilities for queueExpertNextGen.
 */

import { getBadgeStyle, getInitials } from 'c/schedulerUtilsSch';

export { extractErrorMessage, openRecordInNewTab, saveRecord } from 'c/schedulerUtilsSch';

export function computeElapsedWait(startIso, thresholdMinutes = 0, nowMs = Date.now()) {
    if (!startIso) {
        return { label: '0h 0m 0s', totalMinutes: 0, exceeded: false };
    }
    const startMs = new Date(startIso).getTime();
    if (Number.isNaN(startMs) || nowMs < startMs) {
        return { label: '0h 0m 0s', totalMinutes: 0, exceeded: false };
    }
    const diff = nowMs - startMs;
    const totalSeconds = Math.floor(diff / 1000);
    const hours = Math.floor(totalSeconds / 3600);
    const minutes = Math.floor((totalSeconds % 3600) / 60);
    const seconds = totalSeconds % 60;
    const totalMinutes = hours * 60 + minutes;
    const threshold = Number(thresholdMinutes) || 0;
    return {
        label: `${hours}h ${minutes}m ${seconds}s`,
        totalMinutes,
        exceeded: threshold > 0 ? totalMinutes >= threshold : false
    };
}

export function decorateExpertQueueItems(mapOfRecords = {}, selectedRecordId = null, nowMs = Date.now()) {
    const seenIds = new Set();
    return Object.keys(mapOfRecords || {}).reduce((acc, key) => {
        const rec = mapOfRecords[key] || {};
        const itemId = rec.Id || key;
        if (seenIds.has(itemId)) {
            return acc;
        }
        seenIds.add(itemId);
        const isInProgress = rec.Booked_Current_Status__c === 'InProgress';
        const isBooked = rec.Status__c === 'Booked';
        const isCompleted = rec.Status__c === 'Completed' || rec.Booked_Current_Status__c === 'Completed';
        const isCancelled = rec.Status__c === 'Cancelled';
        const isWaitTimerStopped = isInProgress || isCompleted || isCancelled;
        const isSelected = Boolean(selectedRecordId && rec.Id === selectedRecordId);
        const threshold = rec.Product2__r?.SCH_Wait_Threshold__c ?? 0;

        let waitInfo;
        if (isWaitTimerStopped) {
            if (rec.waiting_Time__c) {
                waitInfo = { label: rec.waiting_Time__c, totalMinutes: 0, exceeded: Boolean(rec.Wait_Time_Exceeded__c) };
            } else if (rec.Checked_in_Date_Time__c && (rec.Serve_Start_Time__c || rec.Serve_Finished_Time__c)) {
                const stoppedAtMs = new Date(rec.Serve_Start_Time__c || rec.Serve_Finished_Time__c).getTime();
                waitInfo = computeElapsedWait(rec.Checked_in_Date_Time__c, threshold, stoppedAtMs);
            } else {
                waitInfo = { label: '--', totalMinutes: 0, exceeded: Boolean(rec.Wait_Time_Exceeded__c) };
            }
        } else if (rec.Checked_in_Date_Time__c) {
            waitInfo = computeElapsedWait(rec.Checked_in_Date_Time__c, threshold, nowMs);
        } else {
            waitInfo = { label: rec.waiting_Time__c || '--', totalMinutes: 0, exceeded: Boolean(rec.Wait_Time_Exceeded__c) };
        }

        const isWaitTimerActive = !isWaitTimerStopped && Boolean(rec.Checked_in_Date_Time__c);
        const exceeded = Boolean(rec.Wait_Time_Exceeded__c || waitInfo.exceeded);
        const fullName = [rec.Customer_Name__c, rec.Customer_Lastname__c].filter(Boolean).join(' ').trim() || rec.Contact__r?.Name || 'Walk-in Guest';

        acc.push({
            key,
            value: rec,
            id: itemId,
            recordUrl: rec.Id ? `/${rec.Id}` : '',
            fullName,
            initials: getInitials(rec.Customer_Name__c, rec.Customer_Lastname__c, 'EX'),
            badgeStyle: getBadgeStyle(fullName || rec.Name),
            refNumber: rec.Name || '—',
            registrationTime: rec.Registration_Time__c || null,
            statusLabel: isInProgress && !isCompleted ? 'In Progress' : (rec.Status__c || 'Queued'),
            statusPillClass: isInProgress && !isCompleted ? 'pill pill-progress' : (isBooked ? 'pill pill-info' : 'pill pill-neutral'),
            buttonLabel: isInProgress ? 'Finish' : 'Serve Now',
            isInProgress,
            isBooked,
            isCompleted,
            isCancelled,
            isWaitTimerActive,
            showCardActions: !isCompleted && !isCancelled,
            isSelected,
            cardClass: isSelected ? 'queue-card queue-card-active' : 'queue-card',
            waitLabel: waitInfo.label,
            waitExceeded: exceeded,
            waitBadgeClass: exceeded ? 'wait-pill wait-pill-exceeded' : 'wait-pill',
            hasWaitTimer: isWaitTimerActive || Boolean(rec.waiting_Time__c || (isWaitTimerStopped && waitInfo.label !== '--')),
            thresholdMinutes: Number(threshold) || 0,
            checkInTime: rec.Checked_in_Date_Time__c || null
        });
        return acc;
    }, []);
}

export function decorateNotes(notes = []) {
    return (notes || []).map((note) => ({
        ...note,
        noteUrl: `/${note.Id}`
    }));
}

export function decorateAttachments(attachments = []) {
    return (attachments || []).map((att) => ({
        ...att,
        attachmentUrl: `/servlet/servlet.FileDownload?file=${att.Id}`,
        isImage: typeof att.ContentType === 'string' && att.ContentType.startsWith('image/')
    }));
}

export function buildUpdateRecordValuesPayload(record = {}, fieldValues = {}, overrides = {}) {
    return [
        overrides.customerStatus || fieldValues.Customer_Status__c || record.Customer_Status__c || '',
        overrides.customerType || fieldValues.Customer_Type__c || record.Customer_Type__c || '',
        overrides.registrationType || fieldValues.Registration_Type__c || record.Registration_Type__c || '',
        overrides.meetingStatus || fieldValues.Meeting_Status__c || record.Meeting_Status__c || '',
        overrides.meetingOutcome || fieldValues.Meeting_outcome__c || record.Meeting_outcome__c || '',
        overrides.specificQuestion || fieldValues.Purpose__c || record.Purpose__c || '',
        overrides.cusfname || fieldValues.Customer_Name__c || record.Customer_Name__c || '',
        overrides.cuslname || fieldValues.Customer_Lastname__c || record.Customer_Lastname__c || '',
        overrides.cusEmail || fieldValues.Customer_Email__c || record.Customer_Email__c || '',
        overrides.cusphone || fieldValues.Customer_Contact__c || record.Customer_Contact__c || '',
        overrides.startDate || fieldValues.Registration_Time__c || record.Registration_Time__c || '',
        overrides.endDate || fieldValues.End_Time__c || record.End_Time__c || '',
        record.User__c || 'null',
        fieldValues.Expert_Location__c || record.Expert_Location__c || '',
        overrides.status || fieldValues.Status__c || record.Status__c || '',
        fieldValues.Contact__c || record.Contact__c || ''
    ];
}
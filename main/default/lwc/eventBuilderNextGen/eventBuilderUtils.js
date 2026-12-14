/**
 * Pure utility, formatting, seating matrix, readiness, and SObject payload helpers
 * scoped locally inside the standalone eventBuilderNextGen component bundle.
 */

import { getNameInitials, normalizeWeekDays } from 'c/schedulerUtilsSch';

export { extractErrorMessage, isoToLocalInput, normalizeWeekDays, saveRecord, splitIsoToDateAndTime, startTimer } from 'c/schedulerUtilsSch';

export function getEventInitials(name) {
    return getNameInitials(name, 'EB');
}

export const WEEKDAY_LIST = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

export function combineDateAndTime(dateStr, timeStr, fallbackTime = '09:00') {
    if (!dateStr) {
        return '';
    }
    const cleanTime = (timeStr || fallbackTime || '09:00').slice(0, 5);
    return `${dateStr}T${cleanTime}`;
}

export function localInputToIso(localValue) {
    if (!localValue) {
        return null;
    }
    const str = String(localValue).trim();
    if (/Z$|[+-]\d{2}:\d{2}$/.test(str)) {
        return str;
    }
    const parsed = new Date(str);
    if (Number.isNaN(parsed.getTime())) {
        return str;
    }
    return parsed.toISOString();
}

export function formatDateTimeDisplay(rawValue) {
    if (!rawValue) {
        return '—';
    }
    const parsed = new Date(rawValue);
    if (Number.isNaN(parsed.getTime())) {
        return String(rawValue);
    }
    return parsed.toLocaleString([], {
        month: 'short',
        day: 'numeric',
        year: 'numeric',
        hour: '2-digit',
        minute: '2-digit'
    });
}

export function formatDateDisplay(rawDate) {
    if (!rawDate) {
        return '—';
    }
    const parsed = new Date(`${String(rawDate).slice(0, 10)}T12:00:00`);
    if (Number.isNaN(parsed.getTime())) {
        return String(rawDate);
    }
    return parsed.toLocaleDateString([], { month: 'short', day: 'numeric', year: 'numeric' });
}

export function msToTimeString(ms) {
    if (ms === null || ms === undefined || ms === '') {
        return '';
    }
    if (typeof ms === 'string' && ms.includes(':')) {
        return ms.slice(0, 5);
    }
    const numeric = Number(ms);
    if (!Number.isFinite(numeric)) {
        return '';
    }
    const totalSeconds = Math.floor(numeric / 1000);
    const h = String(Math.floor(totalSeconds / 3600) % 24).padStart(2, '0');
    const m = String(Math.floor((totalSeconds % 3600) / 60)).padStart(2, '0');
    return `${h}:${m}`;
}

/** Converts a time input value (HH:mm) or milliseconds since midnight to the ISO time that record fields expect. */
export function toIsoTime(time) {
    const local = msToTimeString(time);
    return /^\d{2}:\d{2}$/.test(local) ? `${local}:00.000Z` : null;
}

export function extractJsonArray(text) {
    if (Array.isArray(text)) {
        return JSON.stringify(text);
    }
    if (typeof text !== 'string') {
        return null;
    }
    const start = text.indexOf('[');
    const end = text.lastIndexOf(']');
    if (start === -1 || end === -1 || end <= start) {
        return null;
    }
    return text.substring(start, end + 1);
}

export function createSeatMatrix(rows = 10, cols = 10, mode = 'full') {
    const out = [];
    const stamp = Date.now();
    for (let r = 0; r < rows; r += 1) {
        const cells = [];
        for (let c = 0; c < cols; c += 1) {
            let isSeat = mode === 'full';
            if (mode === 'auditorium') {
                isSeat = !(c === Math.floor(cols / 2) - 1 || c === Math.floor(cols / 2));
            } else if (mode === 'balcony') {
                isSeat = !(r >= rows - 1 && (c === 0 || c === cols - 1));
            } else if (mode === 'banquet') {
                isSeat = !(r % 3 === 2 || c % 4 === 3);
            } else if (mode === 'ushape') {
                isSeat = c <= 1 || c >= cols - 2 || r >= rows - 2;
            }
            cells.push({
                id: `seat-${r + 1}-${c + 1}-${stamp}-${Math.random().toString(36).slice(2, 6)}`,
                isSeat,
                class: isSeat ? 'seat' : 'aisle',
                text: ''
            });
        }
        out.push({
            id: `row-${r + 1}-${stamp}-${Math.random().toString(36).slice(2, 5)}`,
            cells
        });
    }
    return renumberSeatMatrix(out);
}

export function processSeatingMatrix(rawMatrix) {
    if (!Array.isArray(rawMatrix) || rawMatrix.length === 0) {
        return [];
    }
    if (rawMatrix[0] && Array.isArray(rawMatrix[0].cells)) {
        return renumberSeatMatrix(rawMatrix);
    }
    const rows = rawMatrix.map((rowArr, r) => ({
        id: `row-${r + 1}`,
        cells: (Array.isArray(rowArr) ? rowArr : []).map((val, c) => {
            const isSeat = Number(val) === 1;
            return {
                id: `${isSeat ? 'seat' : 'aisle'}-${r + 1}-${c + 1}`,
                isSeat,
                class: isSeat ? 'seat' : 'aisle',
                text: ''
            };
        })
    }));
    return renumberSeatMatrix(rows);
}

export function renumberSeatMatrix(matrix) {
    let seatNum = 1;
    return (matrix || []).map((row, rIdx) => ({
        ...row,
        id: row.id || `row-${rIdx + 1}`,
        cells: (row.cells || []).map((cell, cIdx) => {
            if (cell.isSeat) {
                return {
                    ...cell,
                    id: cell.id || `seat-${rIdx + 1}-${cIdx + 1}`,
                    class: cell.class === 'selected' ? 'selected' : 'seat',
                    text: String(seatNum++)
                };
            }
            return {
                ...cell,
                id: cell.id || `aisle-${rIdx + 1}-${cIdx + 1}`,
                class: 'aisle',
                text: ''
            };
        })
    }));
}

export function countMatrixSeats(matrix) {
    return (matrix || []).reduce(
        (sum, row) => sum + (row.cells ? row.cells.filter((cell) => cell.isSeat).length : 0),
        0
    );
}

export function computeReadinessChecklist(eventRecord = {}, zones = [], layoutData = []) {
    const evt = eventRecord || {};
    const weekDays = normalizeWeekDays(evt.Week_Days__c);
    const hasDates =
        Boolean(evt.Start_Date__c && evt.End_Date__c && evt.Registration_Start_Date__c && evt.Registration_End_Date__c) &&
        String(evt.End_Date__c) >= String(evt.Start_Date__c) &&
        String(evt.Registration_End_Date__c) >= String(evt.Registration_Start_Date__c);

    const checks = [
        { key: 'title', label: 'Event title & capacity set', ok: Boolean(evt.Name && String(evt.Name).trim() && Number(evt.Maximum_Registrations__c) > 0) },
        { key: 'dates', label: 'Schedule & registration dates', ok: hasDates },
        { key: 'host', label: 'Organiser & location set', ok: Boolean(evt.User__c && evt.Event_Location__c) },
        { key: 'days', label: 'Weekday schedule chosen', ok: weekDays.length > 0 },
        { key: 'structure', label: 'Zone or seating layout ready', ok: (zones && zones.length > 0) || countMatrixSeats(layoutData) > 0 }
    ];
    const passedCount = checks.filter((c) => c.ok).length;
    const pct = Math.round((passedCount / checks.length) * 100);
    return { checks, passedCount, totalCount: checks.length, pct };
}

export function buildCleanEventPayload(evt = {}) {
    const payload = {
        Name: evt.Name ? String(evt.Name).trim() : '',
        Event_Type__c: evt.Event_Type__c || 'Event',
        Event_Status__c: evt.Event_Status__c || 'Active',
        User__c: evt.User__c || null,
        Event_Location__c: evt.Event_Location__c || null,
        Week_Days__c: evt.Week_Days__c || '',
        Maximum_Registrations__c: evt.Maximum_Registrations__c !== '' && evt.Maximum_Registrations__c !== null && evt.Maximum_Registrations__c !== undefined
            ? Number(evt.Maximum_Registrations__c)
            : null,
        Minimum_Registrations__c: evt.Minimum_Registrations__c !== '' && evt.Minimum_Registrations__c !== null && evt.Minimum_Registrations__c !== undefined
            ? Number(evt.Minimum_Registrations__c)
            : null,
        Entry_Fee__c: evt.Entry_Fee__c !== '' && evt.Entry_Fee__c !== null && evt.Entry_Fee__c !== undefined
            ? Number(evt.Entry_Fee__c)
            : null,
        Start_Date__c: localInputToIso(evt.Start_Date__c),
        End_Date__c: localInputToIso(evt.End_Date__c),
        Registration_Start_Date__c: localInputToIso(evt.Registration_Start_Date__c),
        Registration_End_Date__c: localInputToIso(evt.Registration_End_Date__c),
        Description__c: evt.Description__c || '',
        Has_Seating__c: Boolean(evt.Has_Seating__c),
        Create_Calendar_Events__c: Boolean(evt.Create_Calendar_Events__c)
    };
    if (evt.Id) {
        payload.Id = evt.Id;
    }
    return payload;
}

export function buildCleanZonePayload(zone = {}, eventId) {
    const payload = {
        Name: zone.Name ? String(zone.Name).trim() : '',
        Status__c: zone.Status__c || 'Active',
        Start_Date__c: localInputToIso(zone.Start_Date__c),
        End_Date__c: localInputToIso(zone.End_Date__c),
        Registration_Start_Date__c: localInputToIso(zone.Registration_Start_Date__c),
        Registration_End_Date__c: localInputToIso(zone.Registration_End_Date__c),
        Maximum_Registrations__c: zone.Maximum_Registrations__c !== '' && zone.Maximum_Registrations__c !== null && zone.Maximum_Registrations__c !== undefined
            ? Number(zone.Maximum_Registrations__c)
            : null,
        Minimum_Registrations__c: zone.Minimum_Registrations__c !== '' && zone.Minimum_Registrations__c !== null && zone.Minimum_Registrations__c !== undefined
            ? Number(zone.Minimum_Registrations__c)
            : null,
        Event_Zone_Location__c: zone.Event_Zone_Location__c || null,
        Description__c: zone.Description__c || '',
        Has_Seating__c: Boolean(zone.Has_Seating__c)
    };
    // A zone belongs to its event for good, so the event is only set on a new zone.
    if (zone.Id) {
        payload.Id = zone.Id;
    } else {
        payload.Event__c = eventId;
    }
    return payload;
}

export function buildCleanSpeakerPayload(speaker = {}, eventId) {
    const payload = {
        Name: speaker.Name ? String(speaker.Name).trim() : '',
        Event__c: eventId,
        Email__c: speaker.Email__c || null,
        Phone__c: speaker.Phone__c || null,
        Contact__c: speaker.Contact__c || null,
        Event_Zone__c: speaker.Event_Zone__c || null,
        Active__c: speaker.Active__c !== false,
        Description__c: speaker.Description__c || ''
    };
    if (speaker.Id) {
        payload.Id = speaker.Id;
    }
    return payload;
}

export function buildCleanAgendaPayload(agenda = {}, eventId) {
    const payload = {
        Name: agenda.Name ? String(agenda.Name).trim() : '',
        Event__c: eventId,
        Speaker__c: agenda.Speaker__c || null,
        Event_Zone__c: agenda.Event_Zone__c || null,
        Event_Date__c: agenda.Event_Date__c || null,
        Start_Time__c: toIsoTime(agenda.Start_Time__c),
        End_Time__c: toIsoTime(agenda.End_Time__c),
        Description__c: agenda.Description__c || ''
    };
    if (agenda.Id) {
        payload.Id = agenda.Id;
    }
    return payload;
}

export function buildCleanFaqPayload(faq = {}, eventId) {
    const q = faq.Question__c ? String(faq.Question__c).trim() : '';
    const payload = {
        Name: q.slice(0, 80),
        Event__c: eventId,
        Category__c: faq.Category__c || 'General',
        Sort_Order__c: faq.Sort_Order__c !== '' && faq.Sort_Order__c !== null && faq.Sort_Order__c !== undefined
            ? Number(faq.Sort_Order__c)
            : null,
        Is_Active__c: faq.Is_Active__c !== false,
        Question__c: q,
        Answer__c: faq.Answer__c ? String(faq.Answer__c).trim() : ''
    };
    if (faq.Id) {
        payload.Id = faq.Id;
    }
    return payload;
}

const MAX_NAME_LENGTH = 80;

/** Names a moved session after its event and new date, for example "Summer Camp - 24-07-2026". */
function buildSessionExceptionName(eventName, newDate) {
    const dateSuffix = ` - ${String(newDate).slice(0, 10).split('-').reverse().join('-')}`;
    const maxLength = MAX_NAME_LENGTH - dateSuffix.length;
    const name = String(eventName || '').trim();
    return `${name.length > maxLength ? `${name.slice(0, maxLength - 3)}...` : name}${dateSuffix}`;
}

export function buildCleanSessionExceptionPayload(sess = {}, evt = {}) {
    const payload = {
        Name: buildSessionExceptionName(evt.Name, sess.New_Date__c),
        Event__c: evt.Id,
        Original_Date__c: sess.Original_Date__c || null,
        New_Date__c: sess.New_Date__c || null,
        Exception_Type__c: 'Rescheduled',
        Reason__c: sess.Reason__c || ''
    };
    if (sess.Id) {
        payload.Id = sess.Id;
    }
    return payload;
}
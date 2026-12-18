/**
 * Helpers shared by the scheduler Lightning web components.
 */
import { createRecord, updateRecord } from 'lightning/uiRecordApi';
import REGISTRATION_OBJECT from '@salesforce/schema/Registration_SCH__c';

// Lightning Data Service expects full API names. In an installed package those start with the package namespace,
// which the schema import contains. Names may be given with or without it: the namespace is added only when it is
// missing, so a name is never prefixed twice. In an org without a namespace, NAMESPACE is empty and names are unchanged.
const NAMESPACE = REGISTRATION_OBJECT.objectApiName.replace(/Registration_SCH__c$/, '');
const toFullApiName = (apiName) =>
    apiName.endsWith('__c') && !apiName.startsWith(NAMESPACE) ? `${NAMESPACE}${apiName}` : apiName;

const BADGE_COLORS = [
    { bg: '#1D4ED8', bgEnd: '#1E40AF', rgb: '29, 78, 216' },
    { bg: '#0F766E', bgEnd: '#115E59', rgb: '15, 118, 110' },
    { bg: '#6D28D9', bgEnd: '#5B21B6', rgb: '109, 40, 217' },
    { bg: '#B45309', bgEnd: '#92400E', rgb: '180, 83, 9' },
    { bg: '#BE123C', bgEnd: '#9F1239', rgb: '190, 18, 60' },
    { bg: '#1E3A8A', bgEnd: '#172554', rgb: '30, 58, 138' },
    { bg: '#047857', bgEnd: '#065F46', rgb: '4, 120, 87' }
];
const RED = '#BE123C';

const toPalette = (colors, alpha) => colors.map(({ bg, bgEnd, rgb }) => ({ bg, bgEnd, ring: `rgba(${rgb}, ${alpha})` }));
const EVENT_PALETTE = toPalette(BADGE_COLORS, 0.24);
// Red marks overdue clients on the queue screens, so queue badges never use it.
const QUEUE_PALETTE = toPalette(BADGE_COLORS.filter(({ bg }) => bg !== RED), 0.22);

const UNEXPECTED_ERROR = 'An unexpected error occurred.';

/**
 * Runs the searches of one input field, one at a time. A search requested while another is running waits for it, and
 * only the newest one is kept. Fast typing therefore does not send a request for every key, and the answer to an older
 * text never replaces the answer to a newer one.
 */
export class SearchRunner {
    current = null;
    waiting = null;

    /**
     * Runs a search, or keeps it as the next one while another is running.
     * @param {Function} search Starts the search and returns its promise.
     * @param {Function} [onResult] Receives the result, unless a newer search is waiting or the search was cancelled.
     * @param {Function} [onError] Receives the error under the same conditions.
     */
    run(search, onResult, onError) {
        this.waiting = { search, onResult, onError };
        if (!this.current) {
            this.startNext();
        }
    }

    /** Drops the waiting search and ignores the answer of the running one. */
    cancel() {
        this.waiting = null;
        this.current = null;
    }

    startNext() {
        const job = this.waiting;
        this.current = job;
        this.waiting = null;
        if (!job) {
            return;
        }
        const isNewest = () => this.current === job && !this.waiting;
        new Promise((resolve) => resolve(job.search()))
            .then(
                (result) => (isNewest() && job.onResult ? job.onResult(result) : undefined),
                (error) => (isNewest() && job.onError ? job.onError(error) : undefined)
            )
            .finally(() => {
                if (this.current === job) {
                    this.startNext();
                }
            });
    }
}

/**
 * Runs code that can throw, such as parsing text or calling a browser API, and passes any error to a handler.
 * @param {Function} action Code to run.
 * @param {Function} [onError] Receives the error and returns the value to use instead. Without it the error is
 *     ignored and the result is undefined.
 * @returns {*} The result of the action, or of the handler when the action throws.
 */
export function runOrRecover(action, onError) {
    try {
        return action();
    } catch (error) {
        return onError ? onError(error) : undefined;
    }
}

/**
 * Creates a record, or updates it when it has an Id, with Lightning Data Service. The platform checks object, field
 * and record access and runs the same triggers and validation rules as any other save.
 * @param {string} objectApiName API name of the object, with or without the namespace.
 * @param {object} record Field values by API name, with or without the namespace.
 * @returns {Promise<object>} The given record with its Id.
 */
export async function saveRecord(objectApiName, record) {
    const fields = Object.fromEntries(
        Object.entries(record)
            .filter(([, value]) => value !== undefined)
            .map(([name, value]) => [toFullApiName(name), value])
    );
    const saved = record.Id
        ? await updateRecord({ fields })
        : await createRecord({ apiName: toFullApiName(objectApiName), fields });
    return { ...record, Id: saved.id };
}

/** Reads a user-facing message from an Apex, LDS or JavaScript error. */
export function extractErrorMessage(error) {
    if (!error) {
        return UNEXPECTED_ERROR;
    }
    if (typeof error === 'string') {
        return error;
    }
    // Lightning Data Service lists what went wrong in output; its message is only a general text.
    const { errors = [], fieldErrors = {} } = error.body?.output || {};
    const details = [...errors, ...Object.values(fieldErrors).flat()].map((e) => e.message).filter(Boolean);
    if (details.length > 0) {
        return details.join('; ');
    }
    if (Array.isArray(error.body)) {
        return error.body.map((e) => e.message).filter(Boolean).join('; ');
    }
    if (error.body && typeof error.body.message === 'string') {
        return error.body.message;
    }
    if (typeof error.message === 'string') {
        return error.message;
    }
    return UNEXPECTED_ERROR;
}

/** Returns one or two initials for a name, or the fallback when the name has no letters or digits. */
export function getNameInitials(name, fallback) {
    if (!name || typeof name !== 'string') {
        return fallback;
    }
    const words = name.replace(/[^a-zA-Z0-9\s]/g, ' ').split(/\s+/).filter(Boolean);
    if (words.length === 0) {
        return fallback;
    }
    return words.length >= 2 ? `${words[0][0]}${words[1][0]}`.toUpperCase() : words[0].slice(0, 2).toUpperCase();
}

/** Returns initials for a first and last name. */
export function getInitials(firstName, lastName, fallback = 'Q') {
    return getNameInitials([firstName, lastName].filter(Boolean).join(' '), fallback);
}

function pickTheme(palette, text) {
    let hash = 0;
    for (let i = 0; i < text.length; i += 1) {
        hash = (hash * 31 + text.charCodeAt(i)) % 997;
    }
    return palette[hash % palette.length];
}

export function getEventBadgeTheme(seedText) {
    return pickTheme(EVENT_PALETTE, String(seedText || 'Event'));
}

export function getEventBadgeStyle(seedText) {
    const t = getEventBadgeTheme(seedText);
    return `background:linear-gradient(135deg, ${t.bg} 0%, ${t.bgEnd} 100%);color:#FFFFFF;box-shadow:0 4px 12px ${t.ring}, 0 0 0 2.5px #FFFFFF, 0 0 0 4px ${t.ring};`;
}

export function getBadgeStyle(seedText) {
    const theme = pickTheme(QUEUE_PALETTE, String(seedText || 'Queue'));
    return `background:linear-gradient(135deg, ${theme.bg} 0%, ${theme.bgEnd} 100%);color:#ffffff;box-shadow:0 3px 10px ${theme.ring};`;
}

/** Converts a date/time value to the yyyy-MM-ddTHH:mm format used by datetime-local inputs. */
export function isoToLocalInput(rawValue) {
    if (!rawValue) {
        return '';
    }
    const str = String(rawValue).trim();
    if (/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(str)) {
        return str;
    }
    const parsed = new Date(str);
    if (Number.isNaN(parsed.getTime())) {
        return str.length >= 16 ? str.slice(0, 16) : '';
    }
    const pad = (n) => String(n).padStart(2, '0');
    return `${parsed.getFullYear()}-${pad(parsed.getMonth() + 1)}-${pad(parsed.getDate())}T${pad(parsed.getHours())}:${pad(parsed.getMinutes())}`;
}

export function splitIsoToDateAndTime(rawValue) {
    const local = isoToLocalInput(rawValue);
    if (!local || !local.includes('T')) {
        return { date: local && /^\d{4}-\d{2}-\d{2}$/.test(local) ? local : '', time: '' };
    }
    const [date, time] = local.split('T');
    return { date: date || '', time: (time || '').slice(0, 5) };
}

export function normalizeWeekDays(weekDaysVal) {
    if (Array.isArray(weekDaysVal)) {
        return weekDaysVal.map((d) => String(d).trim()).filter(Boolean);
    }
    if (typeof weekDaysVal === 'string') {
        return weekDaysVal
            .split(';')
            .map((d) => d.trim())
            .filter(Boolean);
    }
    return [];
}

/**
 * Opens a record page in a new tab.
 * @param {Function} generateUrl Resolves a page reference to a URL (NavigationMixin.GenerateUrl).
 * @param {string} recordId Record to open.
 * @param {string} objectApiName Object of the record.
 */
export async function openRecordInNewTab(generateUrl, recordId, objectApiName) {
    if (!recordId) {
        return;
    }
    const pageReference = {
        type: 'standard__recordPage',
        attributes: { recordId, objectApiName, actionName: 'view' }
    };
    const url = await Promise.resolve()
        .then(() => generateUrl(pageReference))
        .catch(() => '');
    window.open(url || `/${recordId}`, '_blank', 'noopener,noreferrer');
}

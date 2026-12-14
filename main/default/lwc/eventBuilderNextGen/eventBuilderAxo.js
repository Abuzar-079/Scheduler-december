import { countMatrixSeats, computeReadinessChecklist, getEventInitials } from './eventBuilderUtils';

/**
 * Self-contained standalone Event Architect AI + Voice engine for eventBuilderNextGen.
 * Operates solely on live builder state and standard browser Web Speech APIs with zero Base dependencies.
 */
export function createEventBuilderAxo({ getContext, onAction }) {
    return {
        reset() {},

        async respond(request) {
            const text = String(request?.text || request?.intent || '').trim();
            if (!text) {
                return [];
            }
            const lower = text.toLowerCase();
            const ctx = getContext() || {};
            const evt = ctx.eventRecord || {};
            const zones = ctx.zones || [];
            const layoutData = ctx.layoutData || [];
            const agenda = ctx.agenda || [];
            const speakers = ctx.speakers || [];
            const faqs = ctx.faqs || [];
            const sess = ctx.sess || [];

            if (/generate|auditorium|banquet|balcony|u-?shape/i.test(lower)) {
                const mode = /banquet/i.test(lower)
                    ? 'banquet'
                    : /balcony/i.test(lower)
                      ? 'balcony'
                      : /u-?shape/i.test(lower)
                        ? 'ushape'
                        : 'auditorium';
                return [buildSeatingPresetReply(mode)];
            }

            if (/seat|capacity|grid|zone/i.test(lower)) {
                return [buildSeatingCapacityReply(evt, zones, layoutData, ctx)];
            }

            if (/agenda|session|speaker|faq|exception|schedule|program/i.test(lower)) {
                return [buildProgramSummaryReply(evt, agenda, speakers, faqs, sess)];
            }

            return [buildReadinessReply(evt, zones, layoutData, agenda, speakers, faqs, sess)];
        },

        act(actionId) {
            if (onAction && actionId) {
                onAction(actionId);
            }
        }
    };
}

function buildReadinessReply(evt, zones, layoutData, agenda, speakers, faqs, sess) {
    const title = evt.Name || 'New Event';
    const initials = getEventInitials(title);
    const readiness = computeReadinessChecklist(evt, zones, layoutData);
    const missing = readiness.checks.filter((c) => !c.ok);

    const items = [
        {
            k: 'score',
            text: `${readiness.passedCount}/${readiness.totalCount} readiness checks passing (${readiness.pct}%)`,
            sub: `${zones.length} zone(s) · ${agenda.length} session(s) · ${speakers.length} speaker(s) · ${faqs.length} FAQ(s) · ${sess.length} exception(s)`
        },
        ...missing.map((m) => ({
            k: m.key,
            text: `Missing: ${m.label}`,
            sub: 'Complete this in Event Details or Zones before publishing.'
        }))
    ];

    const speech =
        missing.length === 0
            ? `${title} is ${readiness.pct} percent ready with ${zones.length} zones and ${countMatrixSeats(layoutData)} seats.`
            : `${title} is ${readiness.pct} percent ready. Missing ${missing.map((m) => m.label).join(', ')}.`;

    return {
        speech,
        blocks: [
            {
                kind: 'hero',
                title: `[${initials}] Readiness Audit · ${title}`,
                sub: evt.Id ? `Status: ${evt.Event_Status__c || 'Draft'}` : 'Unsaved draft event',
                badge: `${readiness.pct}%`
            },
            missing.length === 0
                ? { kind: 'note', text: 'All core setup checks pass. Your event configuration is ready.' }
                : { kind: 'note', text: `${missing.length} item(s) need attention before publishing.` },
            { kind: 'list', items }
        ],
        actions: [
            { id: 'tab:event', label: 'Open Event Details', primary: missing.length > 0 },
            { id: 'tab:zones', label: 'Review Zones', primary: false },
            { id: 'tab:seating', label: 'Open Seating Plan', primary: missing.length === 0 }
        ]
    };
}

function buildSeatingCapacityReply(evt, zones, layoutData, ctx) {
    const seats = countMatrixSeats(layoutData);
    const maxAllowed =
        ctx.seatingTargetType === 'Zone'
            ? Number((zones.find((z) => z.Id === ctx.selectedSeatingZoneId) || {}).Maximum_Registrations__c || evt.Maximum_Registrations__c || 0)
            : Number(evt.Maximum_Registrations__c || 0);
    const overLimit = maxAllowed > 0 && seats > maxAllowed;

    return {
        speech: overLimit
            ? `Your seating grid has ${seats} seats, which exceeds the maximum registrations limit of ${maxAllowed}.`
            : `Your active seating grid has ${seats} seats with a maximum capacity of ${maxAllowed || 'unlimited'}.`,
        blocks: [
            {
                kind: 'hero',
                title: 'Seating Capacity Check',
                sub: `${seats} active seats configured vs max registrations ${maxAllowed || 'unlimited'}`,
                badge: overLimit ? 'Over Limit' : `${seats} seats`
            },
            {
                kind: 'note',
                text: overLimit
                    ? `Seat count (${seats}) exceeds maximum allowed registrations (${maxAllowed}). Remove ${seats - maxAllowed} seat(s) or raise capacity before saving.`
                    : ctx.isPrimarySeatingPlan
                      ? 'Primary Event Seating Plan is enabled and applies across all zones.'
                      : 'Zone-level seating overrides are permitted.'
            }
        ],
        actions: [
            { id: 'tab:seating', label: 'Edit Seating Grid', primary: true },
            { id: 'apply-seating:auditorium', label: 'Apply 8×12 Auditorium', primary: false }
        ]
    };
}

function buildSeatingPresetReply(mode) {
    const labelMap = {
        auditorium: '8×12 Auditorium (Center Aisle)',
        banquet: '10×12 Banquet Hall',
        balcony: '10×10 Balcony',
        ushape: '8×10 U-Shaped Conference'
    };
    return {
        speech: `Prepared the ${labelMap[mode] || 'Auditorium'} layout. Click Apply to load it onto the seating grid.`,
        blocks: [
            {
                kind: 'hero',
                title: 'Seating Layout Ready',
                sub: `Prepared ${labelMap[mode] || 'Auditorium'} matrix preset`,
                badge: mode.toUpperCase()
            },
            {
                kind: 'note',
                text: 'Click the action below to load this seating grid into the Seating Plan Builder, then Save Layout.'
            }
        ],
        actions: [
            { id: `apply-seating:${mode}`, label: `Apply ${labelMap[mode]}`, primary: true },
            { id: 'tab:seating', label: 'Open Seating Plan', primary: false }
        ]
    };
}

function buildProgramSummaryReply(evt, agenda, speakers, faqs, sess) {
    return {
        speech: `${evt.Name || 'Current event'} has ${agenda.length} agenda sessions, ${speakers.length} speakers, ${faqs.length} FAQs, and ${sess.length} session exceptions.`,
        blocks: [
            {
                kind: 'hero',
                title: 'Program & Schedule Summary',
                sub: evt.Name || 'Current Event',
                badge: `${agenda.length} sessions`
            },
            {
                kind: 'list',
                items: [
                    { k: 'ag', text: `${agenda.length} Agenda Session(s)`, sub: agenda.slice(0, 3).map((a) => a.Name).join(', ') || 'No sessions yet' },
                    { k: 'sp', text: `${speakers.length} Speaker(s)`, sub: speakers.slice(0, 3).map((s) => s.Name).join(', ') || 'No speakers yet' },
                    { k: 'fq', text: `${faqs.length} FAQ Item(s)`, sub: `${faqs.filter((f) => f.Is_Active__c).length} active` },
                    { k: 'ex', text: `${sess.length} Session Exception(s)`, sub: 'Rescheduled date overrides' }
                ]
            }
        ],
        actions: [
            { id: 'tab:agenda', label: 'Open Agenda', primary: true },
            { id: 'tab:speakers', label: 'Open Speakers', primary: false },
            { id: 'tab:faq', label: 'Open FAQs', primary: false }
        ]
    };
}

/**
 * Lightweight standalone browser SpeechRecognition + SpeechSynthesis helpers (zero Base dependencies).
 */
export function isSpeechRecognitionSupported() {
    if (typeof window === 'undefined') return false;
    return Boolean(window.SpeechRecognition || window.webkitSpeechRecognition);
}

export function createSpeechRecognition({ onInterim, onFinal, onError, onEnd }) {
    const RecognitionCtor =
        typeof window !== 'undefined' ? window.SpeechRecognition || window.webkitSpeechRecognition : null;
    if (!RecognitionCtor) {
        return null;
    }
    const rec = new RecognitionCtor();
    rec.lang = (typeof navigator !== 'undefined' && navigator.language) || 'en-US';
    rec.interimResults = true;
    rec.continuous = false;
    rec.maxAlternatives = 1;

    let latestTranscript = '';
    rec.onresult = (event) => {
        let interim = '';
        let finalText = '';
        for (let i = 0; i < event.results.length; i += 1) {
            const chunk = event.results[i][0]?.transcript || '';
            if (event.results[i].isFinal) {
                finalText += `${chunk} `;
            } else {
                interim += chunk;
            }
        }
        latestTranscript = `${finalText}${interim}`.replace(/\s+/g, ' ').trim();
        if (latestTranscript) {
            onInterim?.(latestTranscript);
        }
        if (finalText.trim()) {
            onFinal?.(finalText.trim());
            latestTranscript = '';
        }
    };
    rec.onerror = (event) => {
        onError?.(event.error || 'speech-error');
    };
    rec.onend = () => {
        if (latestTranscript) {
            onFinal?.(latestTranscript);
            latestTranscript = '';
        }
        onEnd?.();
    };
    return rec;
}

export function speakText(text, { onEnd } = {}) {
    if (typeof window === 'undefined' || !window.speechSynthesis || typeof window.SpeechSynthesisUtterance === 'undefined') {
        onEnd?.();
        return;
    }
    try {
        window.speechSynthesis.cancel();
        const utterance = new window.SpeechSynthesisUtterance(String(text || ''));
        utterance.rate = 1;
        utterance.onend = () => onEnd?.();
        utterance.onerror = () => onEnd?.();
        window.speechSynthesis.speak(utterance);
    } catch {
        onEnd?.();
    }
}

export function stopSpeaking() {
    if (typeof window === 'undefined' || !window.speechSynthesis) return;
    try {
        window.speechSynthesis.cancel();
    } catch {
        // Ignored cleanly
    }
}
import { getEventInitials, formatCurrency } from './eventBookingUtils';

/**
 * Self-contained standalone Event Assistant engine for eventBookingNextGen.
 * Computes real-time event catalog, capacity, booking readiness, desk check-in,
 * and attendance summaries from live Salesforce workspace state with zero Base dependencies.
 */
export function createEventBookingAxo({ getContext, onAction }) {
    return {
        reset() {},

        async respond(request) {
            const text = String(request?.text || request?.intent || '').trim();
            if (!text) {
                return [];
            }
            const lower = text.toLowerCase();
            const ctx = getContext() || {};
            const events = ctx.allEvents || [];
            const desk = ctx.deskStats || {};
            const att = ctx.attendanceStats || {};

            if (/capacity|spot|seat|open|full|availab/i.test(lower)) {
                return [buildCapacityReply(events)];
            }
            if (/today|this week|upcoming|recommend|suggest|event|free/i.test(lower)) {
                return [buildDiscoveryReply(events, lower)];
            }
            if (/attend|check[- ]?in|desk|pass|qr/i.test(lower)) {
                return [buildOperationsReply(desk, att)];
            }
            return [buildOverviewReply(events, ctx, desk, att)];
        },

        act(actionId) {
            if (onAction && actionId) {
                onAction(actionId);
            }
        }
    };
}

function buildDiscoveryReply(events, lower) {
    const wantFree = /free/i.test(lower);
    const list = (events || []).filter((item) => {
        const e = item.EVT || item;
        if (wantFree && Number(e.Entry_Fee__c || 0) > 0) {
            return false;
        }
        return true;
    });

    const top = list.slice(0, 4);
    const cards = top.map((item) => {
        const e = item.EVT || item;
        const avail = Number(e.Available_Registrations__c || 0);
        return {
            k: e.Id,
            title: `[${getEventInitials(e.Name)}] ${e.Name}`,
            sub: `${e.Event_Location__r?.Name || 'Location TBD'} · ${e.Event_Type__c || 'Event'}`,
            meta: `${avail} open spot(s) · ${formatCurrency(e.Entry_Fee__c)}`,
            badge: getEventInitials(e.Name)
        };
    });

    const actions = top.map((item, idx) => {
        const e = item.EVT || item;
        return {
            id: `book:${e.Id}`,
            label: `Book [${getEventInitials(e.Name)}] ${e.Name}`,
            primary: idx === 0
        };
    });

    return {
        blocks: [
            {
                kind: 'hero',
                title: wantFree ? 'Free Admission Events' : 'Recommended Active Events',
                sub: `${list.length} active event(s) available in catalog`,
                badge: `${top.length} shown`
            },
            cards.length
                ? { kind: 'cards', items: cards }
                : { kind: 'note', tone: 'warn', parts: [{ t: 'No matching active events found in the current catalog.' }] }
        ],
        actions,
        speech: `Found ${list.length} active event${list.length === 1 ? '' : 's'}.`,
        gist: `${list.length} active events found`
    };
}

function buildCapacityReply(events) {
    let totalAvail = 0;
    let seatingCount = 0;
    let waitlistCount = 0;
    (events || []).forEach((item) => {
        const e = item.EVT || item;
        totalAvail += Number(e.Available_Registrations__c || 0);
        if (e.Type_Of_Event__c && String(e.Type_Of_Event__c).toLowerCase().includes('seat')) {
            seatingCount += 1;
        }
        if (e.Allow_Waiting_List__c) {
            waitlistCount += 1;
        }
    });

    const topOpen = [...(events || [])]
        .sort((a, b) => Number((b.EVT || b).Available_Registrations__c || 0) - Number((a.EVT || a).Available_Registrations__c || 0))
        .slice(0, 3);

    return {
        blocks: [
            {
                kind: 'hero',
                title: 'Capacity & Seat Availability',
                sub: `${totalAvail} remaining spot(s) across ${events.length} event(s)`,
                badge: `${totalAvail} open`
            },
            {
                kind: 'note',
                tone: 'blue',
                parts: [{ t: `${waitlistCount} event(s) have Waitlist fallback enabled. Pick an event below to inspect live zone schedules & seat maps.` }]
            },
            topOpen.length
                ? {
                      kind: 'list',
                      items: topOpen.map((item) => {
                          const e = item.EVT || item;
                          return {
                              k: e.Id,
                              parts: [{ t: `[${getEventInitials(e.Name)}] ${e.Name}` }],
                              sub: `${Number(e.Available_Registrations__c || 0)} spots remaining · ${e.Event_Location__r?.Name || 'Venue TBD'}`
                          };
                      })
                  }
                : { kind: 'note', tone: 'warn', parts: [{ t: 'No active events loaded.' }] }
        ],
        actions: topOpen.slice(0, 2).map((item, idx) => {
            const e = item.EVT || item;
            return { id: `book:${e.Id}`, label: `Inspect ${getEventInitials(e.Name)} Schedules`, primary: idx === 0 };
        }),
        speech: `${totalAvail} open spots across ${events.length} events.`,
        gist: `${totalAvail} open spots`
    };
}

function buildOperationsReply(desk, att) {
    return {
        blocks: [
            {
                kind: 'hero',
                title: 'Check-In Desk & Attendance Status',
                sub: `Live event operations summary`,
                badge: `${att.rate || 0}% attendance`
            },
            {
                kind: 'list',
                items: [
                    {
                        k: 'desk',
                        parts: [{ t: 'Desk Check-Ins' }],
                        sub: `${desk.checkedIn || 0} Checked In · ${desk.booked || 0} Awaiting Arrival · ${desk.checkedOut || 0} Checked Out`
                    },
                    {
                        k: 'att',
                        parts: [{ t: 'Roster Attendance' }],
                        sub: `${att.present || 0} Present · ${att.late || 0} Late · ${att.absent || 0} Absent`
                    }
                ]
            }
        ],
        actions: [
            { id: 'tab:desk', label: 'Open Check-In Desk', primary: true },
            { id: 'tab:attendance', label: 'Open Attendance Roster', primary: false }
        ],
        speech: `${desk.checkedIn || 0} checked in and ${att.rate || 0}% attendance rate.`,
        gist: 'Desk & Attendance status'
    };
}

function buildOverviewReply(events, ctx, desk, att) {
    const todayCount = ctx.todaysCount || 0;
    const weekCount = ctx.thisWeeksCount || 0;
    return {
        blocks: [
            {
                kind: 'hero',
                title: 'Event Booking Assistant',
                sub: `${events.length} active events · ${todayCount} today · ${weekCount} this week`,
                badge: `${desk.checkedIn || 0} checked in`
            },
            {
                kind: 'note',
                tone: 'blue',
                parts: [{ t: `Attendance rate is currently ${att.rate || 0}%. Choose a quick shortcut below to jump to a workflow.` }]
            }
        ],
        actions: [
            { id: 'tab:discover', label: 'Browse Events', primary: true },
            { id: 'tab:desk', label: 'Registrations & Desk', primary: false },
            { id: 'tab:clients', label: 'New Client Intake', primary: false }
        ],
        speech: `Loaded ${events.length} events with ${todayCount} running today.`,
        gist: 'Workspace overview'
    };
}
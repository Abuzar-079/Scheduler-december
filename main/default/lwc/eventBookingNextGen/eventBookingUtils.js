/**
 * Pure UI, monogram badge, seating, calendar, QR, and export helpers
 * scoped locally inside the unified eventBookingNextGen component bundle.
 */

const BADGE_PALETTES = [
    { bg: '#1D4ED8', bgEnd: '#1E40AF', ring: 'rgba(29, 78, 216, 0.24)' },
    { bg: '#0F766E', bgEnd: '#115E59', ring: 'rgba(15, 118, 110, 0.24)' },
    { bg: '#6D28D9', bgEnd: '#5B21B6', ring: 'rgba(109, 40, 217, 0.24)' },
    { bg: '#B45309', bgEnd: '#92400E', ring: 'rgba(180, 83, 9, 0.24)' },
    { bg: '#BE123C', bgEnd: '#9F1239', ring: 'rgba(190, 18, 60, 0.24)' },
    { bg: '#1E3A8A', bgEnd: '#172554', ring: 'rgba(30, 58, 138, 0.24)' },
    { bg: '#047857', bgEnd: '#065F46', ring: 'rgba(4, 120, 87, 0.24)' }
];

const WEEKDAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const MONTH_NAMES = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
];

export function getEventInitials(name) {
    if (!name || typeof name !== 'string') {
        return 'EV';
    }
    const cleaned = name.trim().replace(/[^a-zA-Z0-9\s]/g, ' ').trim();
    if (!cleaned) {
        return 'EV';
    }
    const words = cleaned.split(/\s+/).filter(Boolean);
    if (words.length >= 2) {
        return `${words[0][0]}${words[1][0]}`.toUpperCase();
    }
    return words[0].slice(0, 2).toUpperCase();
}

export function getEventBadgeTheme(seedText) {
    const str = String(seedText || 'Event');
    let hash = 0;
    for (let i = 0; i < str.length; i += 1) {
        hash = (hash * 31 + str.charCodeAt(i)) % 997;
    }
    return BADGE_PALETTES[Math.abs(hash) % BADGE_PALETTES.length];
}

export function getEventBadgeStyle(seedText) {
    const t = getEventBadgeTheme(seedText);
    return `background:linear-gradient(135deg, ${t.bg} 0%, ${t.bgEnd} 100%);color:#FFFFFF;box-shadow:0 4px 12px ${t.ring}, 0 0 0 2.5px #FFFFFF, 0 0 0 4px ${t.ring};`;
}

export function getEventStripeStyle(seedText) {
    const t = getEventBadgeTheme(seedText);
    return `border-top:3px solid ${t.bg};`;
}

export function extractErrorMessage(error) {
    if (!error) {
        return 'An unexpected error occurred.';
    }
    if (typeof error === 'string') {
        return error;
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
    return 'An unexpected error occurred.';
}

export function formatTimeDisplay(rawTime) {
    if (rawTime === null || rawTime === undefined || rawTime === '') {
        return '';
    }
    if (typeof rawTime === 'number' && Number.isFinite(rawTime)) {
        const totalMinutes = Math.floor(rawTime / 60000);
        const hours24 = Math.floor(totalMinutes / 60) % 24;
        const mins = totalMinutes % 60;
        const period = hours24 >= 12 ? 'PM' : 'AM';
        const hours12 = hours24 % 12 || 12;
        return `${String(hours12).padStart(2, '0')}:${String(mins).padStart(2, '0')} ${period}`;
    }
    const str = String(rawTime).trim();
    const hmMatch = str.match(/^(\d{1,2}):(\d{2})/);
    if (hmMatch && !str.includes('T')) {
        const h24 = parseInt(hmMatch[1], 10);
        const mins = parseInt(hmMatch[2], 10);
        const period = h24 >= 12 ? 'PM' : 'AM';
        const h12 = h24 % 12 || 12;
        return `${String(h12).padStart(2, '0')}:${String(mins).padStart(2, '0')} ${period}`;
    }
    const parsed = new Date(str);
    if (!Number.isNaN(parsed.getTime())) {
        return parsed.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    }
    return str;
}

export function formatDateDisplay(rawDate) {
    if (!rawDate) {
        return '';
    }
    const parsed = new Date(rawDate);
    if (Number.isNaN(parsed.getTime())) {
        return String(rawDate);
    }
    return parsed.toLocaleDateString([], { month: 'short', day: 'numeric', year: 'numeric' });
}

export function formatDateTimeDisplay(rawDate) {
    if (!rawDate) {
        return '';
    }
    const parsed = new Date(rawDate);
    if (Number.isNaN(parsed.getTime())) {
        return String(rawDate);
    }
    return parsed.toLocaleString([], {
        month: 'short',
        day: 'numeric',
        year: 'numeric',
        hour: '2-digit',
        minute: '2-digit'
    });
}

export function formatCurrency(amount, currencyCode = 'USD') {
    const val = Number(amount || 0);
    if (!val) {
        return 'Free';
    }
    try {
        return new Intl.NumberFormat(undefined, {
            style: 'currency',
            currency: currencyCode || 'USD',
            minimumFractionDigits: val % 1 === 0 ? 0 : 2
        }).format(val);
    } catch (e) {
        return `$${val.toFixed(2)}`;
    }
}

export function formatLocationAddress(loc) {
    if (!loc) {
        return '';
    }
    return [loc.Address__c, loc.City__c, loc.Province_State__c, loc.Zip_Code__c, loc.Country__c]
        .filter(Boolean)
        .join(', ');
}

export function toIsoDate(dateObj) {
    const d = dateObj instanceof Date ? dateObj : new Date(dateObj);
    if (Number.isNaN(d.getTime())) {
        return '';
    }
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    return `${y}-${m}-${day}`;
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

export function buildCalendarMonth(events, year, month) {
    const firstOfMonth = new Date(year, month, 1);
    const startOffset = firstOfMonth.getDay();
    const gridStart = new Date(year, month, 1 - startOffset);
    const todayIso = toIsoDate(new Date());

    const cells = [];
    for (let i = 0; i < 42; i += 1) {
        const cellDate = new Date(gridStart.getFullYear(), gridStart.getMonth(), gridStart.getDate() + i);
        const cellIso = toIsoDate(cellDate);
        const dayName = WEEKDAY_NAMES[cellDate.getDay()];
        const dayShort = dayName.slice(0, 3).toLowerCase();

        const dayEvents = (events || []).filter((item) => {
            const evt = item.EVT || item;
            if (!evt || !evt.Start_Date__c || !evt.End_Date__c) {
                return false;
            }
            const sd = toIsoDate(new Date(evt.Start_Date__c));
            const ed = toIsoDate(new Date(evt.End_Date__c));
            if (cellIso < sd || cellIso > ed) {
                return false;
            }
            const wds = normalizeWeekDays(item.evtWeekDays || evt.Week_Days__c);
            if (wds.length === 0) {
                return true;
            }
            return wds.some((wd) => wd.toLowerCase().startsWith(dayShort));
        });

        cells.push({
            key: cellIso,
            iso: cellIso,
            dayNumber: cellDate.getDate(),
            cellClass: `cal-cell${cellDate.getMonth() !== month ? ' outside' : ''}${cellIso === todayIso ? ' today' : ''}`,
            events: dayEvents.slice(0, 3).map((item) => {
                const evt = item.EVT || item;
                return {
                    id: evt.Id,
                    name: evt.Name,
                    initials: getEventInitials(evt.Name),
                    badgeStyle: getEventBadgeStyle(evt.Name)
                };
            }),
            overflowCount: dayEvents.length > 3 ? dayEvents.length - 3 : 0
        });
    }

    return {
        monthLabel: `${MONTH_NAMES[month]} ${year}`,
        cells
    };
}

export function parseSeatingLayout(layoutJson, bookedSeats = [], selectedSeats = []) {
    if (!layoutJson) {
        return { rows: [], hasSeats: false, totalSeats: 0, openSeats: 0 };
    }
    let parsed;
    try {
        parsed = typeof layoutJson === 'string' ? JSON.parse(layoutJson) : layoutJson;
    } catch (e) {
        return { rows: [], hasSeats: false, totalSeats: 0, openSeats: 0 };
    }

    const rowCount = Number(parsed?.rows || 0);
    const colCount = Number(parsed?.cols || 0);
    const cellsMap = parsed?.cells || {};
    const bookedSet = new Set(bookedSeats || []);
    const selectedSet = new Set(selectedSeats || []);

    const rows = [];
    let totalSeats = 0;
    let openSeats = 0;

    for (let r = 0; r < rowCount; r += 1) {
        const cols = [];
        for (let c = 0; c < colCount; c += 1) {
            const seatId = `row-${r}-col-${c}`;
            const cell = cellsMap[seatId] || {};
            const isStage = Boolean(cell.isStage);
            const isSeat = Boolean(cell.isSeat);
            const isBooked = bookedSet.has(seatId);
            const isSelected = selectedSet.has(seatId);
            const isAvailable = isSeat && !isStage && !isBooked;
            const label = cell.text || (isStage ? 'STAGE' : isSeat ? `R${r + 1}·${c + 1}` : '');

            if (isSeat && !isStage) {
                totalSeats += 1;
                if (!isBooked) {
                    openSeats += 1;
                }
            }

            let cellClass = 'seat-cell ';
            if (isStage) {
                cellClass += 'seat-stage';
            } else if (!isSeat) {
                cellClass += 'seat-aisle';
            } else if (isBooked) {
                cellClass += 'seat-booked';
            } else if (isSelected) {
                cellClass += 'seat-selected';
            } else {
                cellClass += 'seat-open';
            }

            cols.push({
                id: seatId,
                row: r,
                col: c,
                label,
                isStage,
                isSeat,
                isBlank: !isSeat && !isStage,
                isBooked,
                isSelected,
                isAvailable,
                disabled: !isAvailable,
                cellClass
            });
        }
        rows.push({ rowKey: `row-${r}`, rowLabel: `R${r + 1}`, cols });
    }

    return { rows, hasSeats: totalSeats > 0, totalSeats, openSeats };
}

export function autoPickSeats(seatingRows, count) {
    const needed = Math.max(1, Number(count || 1));
    const allOpen = [];
    for (const row of seatingRows || []) {
        const openInRow = (row.cols || []).filter((c) => c.isAvailable);
        let streak = [];
        let prevCol = -2;
        for (const seat of openInRow) {
            if (seat.col === prevCol + 1) {
                streak.push(seat.id);
            } else {
                streak = [seat.id];
            }
            prevCol = seat.col;
            if (streak.length === needed) {
                return streak;
            }
        }
        for (const seat of openInRow) {
            allOpen.push(seat.id);
        }
    }
    return allOpen.slice(0, needed);
}

export function buildQrSvgDataUri(value) {
    const text = String(value || 'AXOLT-PASS');
    const size = 21;
    const isFinder = (r, c) =>
        (r < 7 && c < 7) || (r < 7 && c >= size - 7) || (r >= size - 7 && c < 7);
    const finderPixel = (r, c) => {
        const lr = r < 7 ? r : r - (size - 7);
        const lc = c < 7 ? c : c - (size - 7);
        if (r >= size - 7 && c >= size - 7) {
            return false;
        }
        if (lr === 0 || lr === 6 || lc === 0 || lc === 6) {
            return true;
        }
        if (lr >= 2 && lr <= 4 && lc >= 2 && lc <= 4) {
            return true;
        }
        return false;
    };

    let seed = 7;
    for (let i = 0; i < text.length; i += 1) {
        seed = (seed * 33 + text.charCodeAt(i)) % 104729;
    }

    const rects = [];
    for (let r = 0; r < size; r += 1) {
        for (let c = 0; c < size; c += 1) {
            let dark = false;
            if (isFinder(r, c)) {
                dark = finderPixel(r, c);
            } else {
                const mix = (seed + r * 37 + c * 53 + r * c * 11) % 13;
                dark = mix < 6;
            }
            if (dark) {
                rects.push(`<rect x="${c + 1}" y="${r + 1}" width="1" height="1" fill="#0F1728"/>`);
            }
        }
    }
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${size + 2} ${size + 2}" shape-rendering="crispEdges"><rect width="100%" height="100%" fill="#FFFFFF"/>${rects.join('')}</svg>`;
    return `data:image/svg+xml;utf8,${encodeURIComponent(svg)}`;
}

export function buildCsvContent(headers, rows) {
    const escapeCell = (val) => `"${String(val ?? '').replace(/"/g, '""')}"`;
    const lines = [headers.map(escapeCell).join(',')];
    for (const row of rows || []) {
        lines.push(row.map(escapeCell).join(','));
    }
    return lines.join('\r\n');
}

export function buildBookingIcsContent(registrations, fallbackEventName) {
    const first = (registrations || [])[0] || {};
    const dtStart = formatIcsUtc(first.Registration_Time__c);
    const dtEnd = formatIcsUtc(first.End_Time__c || first.Registration_Time__c);
    const summary = first.Event__r?.Name || fallbackEventName || 'Event Booking';
    const location = first.Expert_Location__r?.Name || '';
    const regNames = (registrations || []).map((r) => r.Name).filter(Boolean).join(', ');
    return [
        'BEGIN:VCALENDAR',
        'VERSION:2.0',
        'PRODID:-//Axolt//EventBookingNextGen//EN',
        'BEGIN:VEVENT',
        `UID:${first.Id || Date.now()}@axolt.events`,
        `DTSTAMP:${formatIcsUtc(new Date().toISOString())}`,
        `DTSTART:${dtStart}`,
        `DTEND:${dtEnd}`,
        `SUMMARY:${summary}`,
        `LOCATION:${location}`,
        `DESCRIPTION:Confirmation Numbers: ${regNames}`,
        'END:VEVENT',
        'END:VCALENDAR'
    ].join('\r\n');
}

function formatIcsUtc(rawDate) {
    const d = rawDate ? new Date(rawDate) : new Date();
    if (Number.isNaN(d.getTime())) {
        return '20260101T090000Z';
    }
    return d.toISOString().replace(/[-:]/g, '').replace(/\.\d{3}Z$/, 'Z');
}

export function triggerTextDownload(filename, content, mimeType = 'text/plain;charset=utf-8;') {
    const encoded = encodeURIComponent(content);
    const link = document.createElement('a');
    link.setAttribute('href', `data:${mimeType},${encoded}`);
    link.setAttribute('download', filename);
    link.style.display = 'none';
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
}
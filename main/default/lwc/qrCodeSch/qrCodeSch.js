/**
 * First-party QR code generator (ISO/IEC 18004, byte mode, versions 1-40).
 * Replaces the third-party QR and jQuery static resources.
 */

// Order used by the block tables below.
const LEVELS = ['L', 'M', 'Q', 'H'];
// Two-bit level indicators defined by the standard.
const LEVEL_BITS = { L: 1, M: 0, Q: 3, H: 2 };

// Error correction codewords per block, by level then version (index 0 is unused).
const EC_PER_BLOCK = [
    [0, 7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28, 28, 28, 30, 30, 26, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
    [0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26, 26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28],
    [0, 13, 22, 18, 26, 18, 24, 18, 22, 20, 24, 28, 26, 24, 20, 30, 24, 28, 28, 26, 30, 28, 30, 30, 30, 30, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
    [0, 17, 28, 22, 16, 22, 28, 26, 26, 24, 28, 24, 28, 22, 24, 24, 30, 28, 28, 26, 28, 30, 24, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30]
];

// Number of error correction blocks, by level then version (index 0 is unused).
const BLOCK_COUNT = [
    [0, 1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6, 6, 6, 7, 8, 8, 9, 9, 10, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 24, 25],
    [0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16, 17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49],
    [0, 1, 1, 2, 2, 4, 4, 6, 6, 8, 8, 8, 10, 12, 16, 12, 17, 16, 18, 21, 20, 23, 23, 25, 27, 29, 34, 34, 35, 38, 40, 43, 45, 48, 51, 53, 56, 59, 62, 65, 68],
    [0, 1, 1, 2, 4, 4, 4, 5, 6, 8, 8, 11, 11, 16, 16, 18, 16, 19, 21, 25, 25, 25, 34, 30, 32, 35, 37, 40, 42, 45, 48, 51, 54, 57, 60, 63, 66, 70, 74, 77, 81]
];

const MASKS = [
    (r, c) => (r + c) % 2 === 0,
    (r) => r % 2 === 0,
    (r, c) => c % 3 === 0,
    (r, c) => (r + c) % 3 === 0,
    (r, c) => (Math.floor(r / 2) + Math.floor(c / 3)) % 2 === 0,
    (r, c) => ((r * c) % 2) + ((r * c) % 3) === 0,
    (r, c) => (((r * c) % 2) + ((r * c) % 3)) % 2 === 0,
    (r, c) => (((r * c) % 3) + ((r + c) % 2)) % 2 === 0
];

// Module sequence that resembles a finder pattern and is penalised when choosing a mask.
const FINDER_LIKE = [true, false, true, true, true, false, true];

const { EXP, LOG } = buildGaloisTables();

function buildGaloisTables() {
    const exp = new Array(256).fill(0);
    const log = new Array(256).fill(0);
    let value = 1;
    for (let i = 0; i < 255; i += 1) {
        exp[i] = value;
        log[value] = i;
        value *= 2;
        if (value > 255) {
            value = (value % 256) ^ 0x1d;
        }
    }
    return { EXP: exp, LOG: log };
}

function multiply(a, b) {
    return a === 0 || b === 0 ? 0 : EXP[(LOG[a] + LOG[b]) % 255];
}

function getBit(value, index) {
    return ((value >>> index) & 1) === 1;
}

function getAlignmentPositions(version) {
    if (version === 1) {
        return [];
    }
    const count = Math.floor(version / 7) + 2;
    const step = version === 32 ? 26 : Math.ceil((version * 4 + 4) / (count * 2 - 2)) * 2;
    const positions = [6];
    for (let pos = version * 4 + 10; positions.length < count; pos -= step) {
        positions.splice(1, 0, pos);
    }
    return positions;
}

/** Total codewords (data and error correction) that fit in a version. */
function getTotalCodewords(version) {
    let modules = (16 * version + 128) * version + 64;
    if (version >= 2) {
        const align = Math.floor(version / 7) + 2;
        modules -= (25 * align - 10) * align - 55;
        if (version >= 7) {
            modules -= 36;
        }
    }
    return Math.floor(modules / 8);
}

function getDataCodewords(version, levelIndex) {
    return getTotalCodewords(version) - EC_PER_BLOCK[levelIndex][version] * BLOCK_COUNT[levelIndex][version];
}

function getLengthBits(version) {
    return version < 10 ? 8 : 16;
}

function pickVersion(byteCount, levelIndex) {
    for (let version = 1; version <= 40; version += 1) {
        const bitsNeeded = 4 + getLengthBits(version) + byteCount * 8;
        if (bitsNeeded <= getDataCodewords(version, levelIndex) * 8) {
            return version;
        }
    }
    throw new Error('The text is too long for a QR code.');
}

function buildDataCodewords(bytes, version, levelIndex) {
    const capacity = getDataCodewords(version, levelIndex) * 8;
    const bits = [];
    const append = (value, length) => {
        for (let i = length - 1; i >= 0; i -= 1) {
            bits.push(getBit(value, i) ? 1 : 0);
        }
    };
    append(4, 4);
    append(bytes.length, getLengthBits(version));
    bytes.forEach((byte) => append(byte, 8));
    append(0, bits.length + 4 <= capacity ? 4 : 0);
    append(0, (8 - (bits.length % 8)) % 8);
    for (let pad = 0xec; bits.length < capacity; pad = pad === 0xec ? 0x11 : 0xec) {
        append(pad, 8);
    }
    const codewords = [];
    for (let i = 0; i < bits.length; i += 8) {
        codewords.push(parseInt(bits.slice(i, i + 8).join(''), 2));
    }
    return codewords;
}

function buildGenerator(degree) {
    let generator = [1];
    for (let i = 0; i < degree; i += 1) {
        const next = new Array(generator.length + 1).fill(0);
        generator.forEach((coefficient, index) => {
            next[index] ^= coefficient;
            next[index + 1] ^= multiply(coefficient, EXP[i]);
        });
        generator = next;
    }
    return generator;
}

function getErrorCorrection(data, generator) {
    const degree = generator.length - 1;
    const remainder = [...data, ...new Array(degree).fill(0)];
    for (let i = 0; i < data.length; i += 1) {
        const factor = remainder[i];
        if (factor !== 0) {
            generator.forEach((coefficient, index) => {
                remainder[i + index] ^= multiply(coefficient, factor);
            });
        }
    }
    return remainder.slice(data.length);
}

function interleave(blocks) {
    const longest = Math.max(...blocks.map((block) => block.length));
    const output = [];
    for (let i = 0; i < longest; i += 1) {
        blocks.forEach((block) => {
            if (i < block.length) {
                output.push(block[i]);
            }
        });
    }
    return output;
}

function buildCodewords(bytes, version, levelIndex) {
    const data = buildDataCodewords(bytes, version, levelIndex);
    const blockCount = BLOCK_COUNT[levelIndex][version];
    const shortLength = Math.floor(data.length / blockCount);
    const shortBlocks = blockCount - (data.length % blockCount);
    const generator = buildGenerator(EC_PER_BLOCK[levelIndex][version]);
    const dataBlocks = [];
    let offset = 0;
    for (let i = 0; i < blockCount; i += 1) {
        const length = shortLength + (i < shortBlocks ? 0 : 1);
        dataBlocks.push(data.slice(offset, offset + length));
        offset += length;
    }
    const errorBlocks = dataBlocks.map((block) => getErrorCorrection(block, generator));
    return [...interleave(dataBlocks), ...interleave(errorBlocks)];
}

function placeFinder(modules, top, left) {
    const size = modules.length;
    for (let r = -1; r <= 7; r += 1) {
        for (let c = -1; c <= 7; c += 1) {
            const row = top + r;
            const col = left + c;
            if (row >= 0 && row < size && col >= 0 && col < size) {
                const ring = Math.max(Math.abs(r - 3), Math.abs(c - 3));
                modules[row][col] = ring !== 2 && ring !== 4;
            }
        }
    }
}

function placeAlignment(modules, version) {
    const positions = getAlignmentPositions(version);
    positions.forEach((row) => {
        positions.forEach((col) => {
            if (modules[row][col] === null) {
                for (let r = -2; r <= 2; r += 1) {
                    for (let c = -2; c <= 2; c += 1) {
                        modules[row + r][col + c] = Math.max(Math.abs(r), Math.abs(c)) !== 1;
                    }
                }
            }
        });
    });
}

function placeTiming(modules) {
    for (let i = 8; i < modules.length - 8; i += 1) {
        if (modules[i][6] === null) {
            modules[i][6] = i % 2 === 0;
        }
        if (modules[6][i] === null) {
            modules[6][i] = i % 2 === 0;
        }
    }
}

/** Writes both copies of the version information, which exist from version 7 up. */
function placeVersion(modules, version, reserveOnly) {
    if (version < 7) {
        return;
    }
    let remainder = version;
    for (let i = 0; i < 12; i += 1) {
        remainder = (remainder << 1) ^ ((remainder >>> 11) * 0x1f25);
    }
    const bits = reserveOnly ? 0 : (version << 12) | remainder;
    for (let i = 0; i < 18; i += 1) {
        const near = Math.floor(i / 3);
        const far = modules.length - 11 + (i % 3);
        modules[near][far] = getBit(bits, i);
        modules[far][near] = getBit(bits, i);
    }
}

/** Writes both copies of the format information; a null format only reserves the modules. */
function placeFormat(modules, format) {
    const size = modules.length;
    const isDark = (index) => format !== null && getBit(format, index);
    for (let i = 0; i < 15; i += 1) {
        let row = size - 15 + i;
        let col = 14 - i;
        if (i < 8) {
            row = i < 6 ? i : i + 1;
            col = size - i - 1;
        } else if (i === 8) {
            col = 7;
        }
        modules[row][8] = isDark(i);
        modules[8][col] = isDark(i);
    }
    modules[size - 8][8] = format !== null;
}

function getFormatBits(level, mask) {
    const data = (LEVEL_BITS[level] << 3) | mask;
    let remainder = data;
    for (let i = 0; i < 10; i += 1) {
        remainder = (remainder << 1) ^ ((remainder >>> 9) * 0x537);
    }
    return ((data << 10) | remainder) ^ 0x5412;
}

/** Lists the free modules in the zigzag order in which codeword bits are placed. */
function getDataPath(modules) {
    const size = modules.length;
    const path = [];
    let upwards = true;
    for (let right = size - 1; right > 0; right -= 2) {
        if (right === 6) {
            right -= 1;
        }
        for (let step = 0; step < size; step += 1) {
            const row = upwards ? size - 1 - step : step;
            [right, right - 1].forEach((col) => {
                if (modules[row][col] === null) {
                    path.push([row, col]);
                }
            });
        }
        upwards = !upwards;
    }
    return path;
}

function scoreNeighbours(modules, row, col) {
    let same = -1;
    for (let r = Math.max(row - 1, 0); r <= Math.min(row + 1, modules.length - 1); r += 1) {
        for (let c = Math.max(col - 1, 0); c <= Math.min(col + 1, modules.length - 1); c += 1) {
            if (modules[r][c] === modules[row][col]) {
                same += 1;
            }
        }
    }
    return same > 5 ? same - 2 : 0;
}

function scoreBlock(modules, row, col) {
    if (row + 1 >= modules.length || col + 1 >= modules.length) {
        return 0;
    }
    const dark = modules[row][col];
    return modules[row + 1][col] === dark && modules[row][col + 1] === dark && modules[row + 1][col + 1] === dark ? 3 : 0;
}

function scoreFinderLike(modules, row, col) {
    const size = modules.length;
    const acrossHit = col + 6 < size && FINDER_LIKE.every((dark, i) => modules[row][col + i] === dark);
    const downHit = row + 6 < size && FINDER_LIKE.every((dark, i) => modules[row + i][col] === dark);
    return (acrossHit ? 40 : 0) + (downHit ? 40 : 0);
}

function getPenalty(modules) {
    const size = modules.length;
    let score = 0;
    let darkCount = 0;
    for (let row = 0; row < size; row += 1) {
        for (let col = 0; col < size; col += 1) {
            score += scoreNeighbours(modules, row, col) + scoreBlock(modules, row, col) + scoreFinderLike(modules, row, col);
            darkCount += modules[row][col] ? 1 : 0;
        }
    }
    return score + (Math.abs((100 * darkCount) / size / size - 50) / 5) * 10;
}

/**
 * Encodes text as a QR symbol.
 * @param {string} text Text to encode.
 * @param {string} level Error correction level: L, M, Q or H.
 * @returns {boolean[][]} Rows of modules, where true is dark.
 */
export function createQrMatrix(text, level = 'H') {
    const bytes = Array.from(new TextEncoder().encode(String(text)));
    const levelIndex = LEVELS.indexOf(level);
    const version = pickVersion(bytes.length, levelIndex);
    const size = version * 4 + 17;
    const base = Array.from({ length: size }, () => new Array(size).fill(null));
    placeFinder(base, 0, 0);
    placeFinder(base, size - 7, 0);
    placeFinder(base, 0, size - 7);
    placeAlignment(base, version);
    placeTiming(base);
    placeFormat(base, null);
    placeVersion(base, version, true);

    const path = getDataPath(base);
    const codewords = buildCodewords(bytes, version, levelIndex);
    let best = null;
    MASKS.forEach((isMasked, mask) => {
        const modules = base.map((row) => [...row]);
        path.forEach(([row, col], index) => {
            const byteIndex = Math.floor(index / 8);
            const dark = byteIndex < codewords.length && getBit(codewords[byteIndex], 7 - (index % 8));
            modules[row][col] = dark !== isMasked(row, col);
        });
        const penalty = getPenalty(modules);
        if (best === null || penalty < best.penalty) {
            best = { modules, mask, penalty };
        }
    });
    placeFormat(best.modules, getFormatBits(level, best.mask));
    placeVersion(best.modules, version, false);
    return best.modules;
}

/**
 * Draws a QR code as an SVG data URL, ready to bind to the src of an img element.
 * @param {string} text Text to encode.
 * @param {{dark?: string, light?: string, level?: string, margin?: number}} options Drawing options; margin is in modules.
 * @returns {string} SVG data URL, or an empty string when there is nothing to encode.
 */
export function createQrDataUrl(text, options = {}) {
    if (!text) {
        return '';
    }
    const { dark = '#000000', light = '#ffffff', level = 'H', margin = 0 } = options;
    const matrix = createQrMatrix(text, level);
    const size = matrix.length + margin * 2;
    const path = matrix
        .map((modules, row) => modules.map((isDark, col) => (isDark ? `M${col + margin} ${row + margin}h1v1h-1z` : '')).join(''))
        .join('');
    const svg =
        `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${size} ${size}" shape-rendering="crispEdges">` +
        `<rect width="100%" height="100%" fill="${light}"/><path d="${path}" fill="${dark}"/></svg>`;
    return `data:image/svg+xml;utf8,${encodeURIComponent(svg)}`;
}

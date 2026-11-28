const { createHash } = require('node:crypto');
const { once } = require('node:events');
const { lstat, readFile, realpath, rename, rm, writeFile } = require('node:fs/promises');
const { createServer } = require('node:net');
const { basename, dirname, resolve } = require('node:path');
const { setTimeout: delay } = require('node:timers/promises');
const { parseArgs } = require('node:util');
const { dropTablesCredit, efficientCredit, fetchDropTables, nonnegativeInteger, positiveInteger } = require('./drop-tables.cjs');

const endpoint = new URL('https://everloot.app/api/rollups/drops');
const outputFile = resolve(__dirname, '..', 'src', 'MobLoot.lua');
const everlootCredit = 'Data from Everloot (https://everloot.app), CC BY-SA 4.0.';
const licence = 'https://creativecommons.org/licenses/by-sa/4.0/';
const minimumSample = 20;
const mobLootSchema = '2';
const refreshInterval = 60 * 60 * 1000;
const transientStatuses = new Set([408, 429, 500, 502, 503, 504]);

function retryAfter(response, fallback) {
    const hint = response.headers.get('retry-after');
    if (hint === null) return fallback;
    if (/^\d+$/.test(hint)) return Number(hint) * 1000;
    const time = Date.parse(hint);
    return Number.isFinite(time) ? Math.max(0, time - Date.now()) : fallback;
}

async function fetchPage(url, provider, apiKey, fetchImpl, wait) {
    const headers = { Accept: 'application/json' };
    if (apiKey) headers.Authorization = `Bearer ${apiKey}`;
    const request = () => fetchImpl(url, {
        headers,
        redirect: 'error',
        signal: AbortSignal.timeout(20000),
    });
    for (const backoff of [2000, 4000, 0]) {
        let response;
        try {
            response = await request();
            if (response.ok) return await response.json();
        } catch (error) {
            if (!backoff || (!(error instanceof TypeError) && error.name !== 'TimeoutError')) throw error;
            await wait(backoff);
            continue;
        }
        const pause = retryAfter(response, backoff);
        await response.body?.cancel();
        if (!backoff || !transientStatuses.has(response.status) || pause > 15000) {
            throw new Error(`${provider} returned HTTP ${response.status}.`);
        }
        await wait(Math.max(backoff, pause));
    }
}

function npcObservation(record) {
    if (record?.sourceNpcId === undefined && positiveInteger(record?.sourceObjectId)) return false;
    if (!positiveInteger(record?.sourceNpcId) || record.sourceObjectId !== undefined ||
        !positiveInteger(record.kills) || !nonnegativeInteger(record.reporters) || typeof record.public !== 'boolean') {
        throw new Error('The Everloot response contains an invalid NPC observation.');
    }
    return true;
}

function qualified(record) {
    return record.public && record.reporters >= 3 && record.kills >= minimumSample;
}

function collectRates(rates, lootByNpc) {
    for (const rate of rates) {
        if (!npcObservation(rate)) continue;
        if (!positiveInteger(rate.itemId) || !positiveInteger(rate.drops) || rate.drops > rate.kills ||
            !Number.isFinite(rate.rate) || Math.abs(rate.rate - rate.drops / rate.kills) > 1e-8) {
            throw new Error('The Everloot response contains an invalid NPC loot record.');
        }
        if (!qualified(rate)) continue;
        let items = lootByNpc.get(rate.sourceNpcId);
        if (!items) {
            items = new Map();
            lootByNpc.set(rate.sourceNpcId, items);
        }
        if (items.has(rate.itemId)) throw new Error('Everloot returned a duplicate NPC loot record.');
        items.set(rate.itemId, {
            id: rate.itemId,
            chance: `${rate.drops} / ${rate.kills}`,
            qty: '1',
            drops: rate.drops,
            sample: rate.kills,
            reporters: rate.reporters,
            source: 'everloot',
            perLootWindow: true,
        });
    }
}

function collectZeros(zeros, zeroByNpc) {
    for (const zero of zeros) {
        if (!npcObservation(zero)) continue;
        if (Object.hasOwn(zero, 'itemId') || Object.hasOwn(zero, 'drops')) {
            throw new Error('Everloot returned an unrecognized measured zero record.');
        }
        if (!qualified(zero)) continue;
        if (zeroByNpc.has(zero.sourceNpcId)) throw new Error('Everloot returned a duplicate measured zero record.');
        zeroByNpc.set(zero.sourceNpcId, {sample: zero.kills, reporters: zero.reporters, source: 'everloot'});
    }
}

async function fetchLoot({apiKey, fetchImpl = fetch, wait = delay} = {}) {
    const requestedLimit = apiKey ? 5000 : 500;
    let url = new URL(`?limit=${requestedLimit}&offset=0`, endpoint);
    let offset = 0;
    let total, totalRates, totalZeros, dataAsOf;
    let ratesSeen = 0;
    let zerosSeen = 0;
    const lootByNpc = new Map();
    const zeroByNpc = new Map();

    while (url) {
        const page = await fetchPage(url, 'Everloot', apiKey, fetchImpl, wait);
        if (page?.unreachable !== false || !Array.isArray(page.rates) || !Array.isArray(page.measuredZeros) ||
            typeof page.dataAsOf !== 'string' || !Number.isFinite(Date.parse(page.dataAsOf)) ||
            page.attribution?.licenceUrl !== licence || page.offset !== offset ||
            !nonnegativeInteger(page.totalRates) || !nonnegativeInteger(page.totalMeasuredZeros) ||
            page.total !== page.totalRates + page.totalMeasuredZeros || !positiveInteger(page.limit) ||
            page.limit > requestedLimit || !Object.hasOwn(page, 'next')) {
            throw new Error('Everloot returned an incomplete or unrecognized response.');
        }
        total ??= page.total;
        totalRates ??= page.totalRates;
        totalZeros ??= page.totalMeasuredZeros;
        dataAsOf ??= page.dataAsOf;
        if (page.total !== total || page.dataAsOf !== dataAsOf ||
            page.totalRates !== totalRates || page.totalMeasuredZeros !== totalZeros) {
            throw new Error('Everloot data changed during download. Run the sync again.');
        }
        const pageSize = page.rates.length + page.measuredZeros.length;
        if (pageSize !== Math.min(page.limit, total - offset)) {
            throw new Error('Everloot returned an incomplete page.');
        }
        collectRates(page.rates, lootByNpc);
        collectZeros(page.measuredZeros, zeroByNpc);
        ratesSeen += page.rates.length;
        zerosSeen += page.measuredZeros.length;
        offset += pageSize;
        if (page.next === null && offset === total) break;
        if (typeof page.next !== 'string' || offset >= total) {
            throw new Error('Everloot returned invalid pagination data.');
        }
        url = new URL(page.next, endpoint);
        if (url.origin !== endpoint.origin || url.pathname !== endpoint.pathname || url.username || url.password ||
            url.hash || [...url.searchParams].length !== 2 ||
            url.searchParams.get('offset') !== String(offset) || url.searchParams.get('limit') !== String(page.limit)) {
            throw new Error('Everloot returned an unexpected next-page URL.');
        }
    }
    if (ratesSeen !== totalRates || zerosSeen !== totalZeros) throw new Error('Everloot returned incomplete observation counts.');
    if (lootByNpc.size === 0) throw new Error('Everloot returned no NPC loot observations that met the minimum sample size.');
    return {dataAsOf: new Date(dataAsOf).toISOString(), lootByNpc, zeroByNpc};
}

// Compare proportions of opened corpses, using Wilson 95% intervals for both sources.
function interval(drops, windows) {
    const p = drops / windows;
    const z = 1.96;
    const denominator = 1 + z ** 2 / windows;
    const centre = (p + z ** 2 / (2 * windows)) / denominator;
    const halfWidth = z * Math.sqrt((p * (1 - p) + z ** 2 / (4 * windows)) / windows) / denominator;
    return [centre - halfWidth, centre + halfWidth];
}

function ratesConflict(solo, opened, window) {
    const [soloLow, soloHigh] = interval(solo.drops, opened);
    const [windowLow, windowHigh] = interval(window.drops, window.sample);
    return soloLow > windowHigh || windowLow > soloHigh;
}

function selectLoot(everloot, {efficient, shared, resets, questItems}) {
    const npcIds = new Set([
        ...efficient.lootByNpc.keys(), ...shared.lootByNpc.keys(), ...efficient.spotsByNpc.keys(),
        ...shared.spotsByNpc.keys(), ...everloot.lootByNpc.keys(), ...everloot.zeroByNpc.keys(),
    ]);
    const stats = {efficient: 0, native: 0, limited: 0, everloot: 0, conflicts: 0, coin: 0, efficientSpots: 0,
        sharedSpots: 0, measuredZeros: 0, soloNpcs: 0, repeatedItems: 0, excludedSpots: shared.excludedSpots};
    const lootByNpc = new Map();
    for (const npcId of [...npcIds].sort((left, right) => left - right)) {
        const since = resets.get(npcId);
        // Upstream excludes builds whose first collection predates the hotfix. A newly
        // announced reset can also be newer than the last published input to this snapshot.
        const eg = !since || efficient.importedAt.slice(0, 10) >= since ? efficient.lootByNpc.get(npcId) : undefined;
        const native = !since || shared.builtAt.slice(0, 10) >= since ? shared.lootByNpc.get(npcId) : undefined;
        const solo = eg ?? native;
        const windows = since ? undefined : everloot.lootByNpc.get(npcId);
        const windowZero = since ? undefined : everloot.zeroByNpc.get(npcId);
        const outputs = [];
        const limited = solo?.trials.opened < minimumSample;
        const coin = solo?.coin && {...solo.coin, limited};
        const conflicts = new Set();
        if (solo?.outputs.length) stats.soloNpcs++;
        for (const row of solo?.outputs ?? []) {
            const window = windows?.get(row.id);
            const conflict = window && ratesConflict(row, solo.trials.opened, window);
            if (conflict) conflicts.add(row.id);
            outputs.push({...row, limited, conflict});
            stats[row.source]++;
            if (!limited && !conflict && row.drops >= 3) stats.repeatedItems++;
            if (limited) stats.limited++;
        }
        for (const row of windows?.values() ?? []) {
            if (questItems.has(row.id)) continue;
            outputs.push({...row, conflict: conflicts.has(row.id)});
            stats.everloot++;
        }
        stats.conflicts += conflicts.size;
        // Shared cells may include native kills, EG Link mapped creatures and Everloot sightings.
        const sharedSpots = shared.spotsByNpc.get(npcId);
        const spots = sharedSpots ?? efficient.spotsByNpc.get(npcId);
        const spotSource = sharedSpots ? 'sharedSpots' : 'efficientSpots';
        if (spots) stats[spotSource]++;
        if (coin) stats.coin++;
        if (windowZero) stats.measuredZeros++;
        if (outputs.length || spots || solo || windowZero) {
            outputs.sort((left, right) => left.id - right.id || Number(!!left.perLootWindow) - Number(!!right.perLootWindow));
            lootByNpc.set(npcId, {outputs, trials: solo?.trials, coin, spots, spotSource, windowZero});
        }
    }
    return {lootByNpc, stats};
}

function renderRecord({id, chance, qty, drops, sample, reporters, source, perLootWindow, limited, conflict}) {
    const fields = [
        ['id', id], ['chance', chance], ['qty', qty], ['drops', drops], ['sample', sample], ['reporters', reporters],
        ['source', source], ['perLootWindow', perLootWindow], ['limited', limited], ['conflict', conflict],
    ];
    return `{ ${fields.filter(([, value]) => value !== undefined && value !== false).map(([key, value]) => `${key} = ${value}`).join(', ')} }`;
}

function renderLoot({everloot, dropTables, lootByNpc, dataAsOf}) {
    const {efficient, shared, sha, committedAt, resets, questItems, questBuild} = dropTables;
    const lines = [
        '-- Generated by node tools/sync-mob-loot.cjs.',
        `-- ${everlootCredit}`,
        `-- ${efficientCredit}`,
        `-- ${dropTablesCredit}`,
        `-- Data license: ${licence}`,
        '-- Solo and opened-window observations are kept separately. Mixed shared loot totals are excluded.',
        '-- Map cells are static location evidence. Counts do not measure kill rates or current activity.',
        'local _, A = ...',
        `A.mobLootUpdated = "${dataAsOf}"`,
        `A.mobLootEverlootUpdated = "${everloot.dataAsOf}"`,
        `A.mobLootEfficientImported = "${efficient.importedAt}"`,
        `A.mobLootDropTablesRevision = "${sha}"`,
        `A.mobLootDropTablesCommitted = "${committedAt}"`,
        `A.mobLootDropTablesBuilt = "${shared.builtAt}"`,
        `A.mobLootEfficientBuilds = "${efficient.builds}"`,
        `A.mobLootQuestBuild = "${questBuild}"`,
        `local everloot = "${everlootCredit} Data through ${everloot.dataAsOf.slice(0, 10)} UTC. Rates are based on opened loot windows and assume one item per drop."`,
        `local efficient = "${efficientCredit} Solo loot counts processed by ${dropTablesCredit} Imported on ${efficient.importedAt.slice(0, 10)} UTC. ${efficient.url}"`,
        `local native = "${dropTablesCredit} Native-only solo loot totals built on ${shared.builtAt.slice(0, 10)} UTC. Counts may be capped per contributor and rounded."`,
        `local sharedSpots = "${dropTablesCredit} Map cells from the live-server shared snapshot built on ${shared.builtAt.slice(0, 10)} UTC."`,
        `local efficientSpots = "${efficientCredit} Live-server EG Link mapped locations imported on ${efficient.importedAt.slice(0, 10)} UTC. ${efficient.url}"`,
        'A.mobLootResets = {',
    ];
    for (const [npcId, since] of [...resets].sort(([left], [right]) => left - right)) {
        lines.push(`    [${npcId}] = "${since}",`);
    }
    lines.push('}', 'A.mobQuestItems = {');
    const itemIds = [...questItems].sort((left, right) => left - right);
    for (let start = 0; start < itemIds.length; start += 8) {
        lines.push(`    ${itemIds.slice(start, start + 8).map(id => `[${id}] = true`).join(', ')},`);
    }
    lines.push('}', 'A.mobLoot = {}');
    let index = 0;
    for (const [npcId, {outputs, trials, coin, spots, spotSource, windowZero}] of lootByNpc) {
        // Lua 5.1 limits constants per function. Keep each part of the catalog below that limit.
        if (index % 100 === 0) lines.push('do', 'local function loadPart()', 'local loot = A.mobLoot');
        lines.push(`loot[${npcId}] = {`);
        if (trials) {
            lines.push(`    trials = { kills = ${trials.kills}, lootable = ${trials.lootable}, opened = ${trials.opened} },`);
        }
        if (coin) lines.push(`    coin = ${renderRecord(coin)},`);
        if (windowZero) lines.push(`    windowZero = ${renderRecord(windowZero)},`);
        if (spots) {
            lines.push(`    spotSource = ${spotSource},`, '    spots = {');
            for (const [mapId, cells] of spots) lines.push(`        [${mapId}] = "${cells}",`);
            lines.push('    },');
        }
        lines.push('    outputs = {', ...outputs.map(row => `        ${renderRecord(row)},`), '    },', '}');
        index++;
        if (index % 100 === 0 || index === lootByNpc.size) {
            lines.push('end', 'loadPart()', 'end');
        }
    }
    return [...lines, ''].join('\n');
}

async function snapshotLock(target, wait) {
    const windows = process.platform === 'win32';
    const key = createHash('sha256').update(windows ? target.toLowerCase() : target).digest('hex');
    // Use endpoints the OS releases on process exit, including forced termination.
    let address;
    if (windows) address = `\\\\.\\pipe\\goldtrail-mob-loot-${key}`;
    else if (process.platform === 'linux') address = `\0goldtrail-mob-loot-${key}`;
    else address = {host: '127.0.0.1', port: 49152 + parseInt(key.slice(0, 4), 16) % 16384, exclusive: true};

    for (const backoff of [100, 200, 400, 0]) {
        const lock = createServer(socket => socket.destroy());
        const listening = once(lock, 'listening');
        lock.listen(address);
        try {
            await listening;
            return lock;
        } catch (error) {
            if (error.code !== 'EADDRINUSE') throw error;
            if (!backoff) throw new Error(`${target} is locked by another sync or its lock endpoint is busy.`);
            await wait(backoff);
        }
    }
}

async function saveSnapshot(target, content, checkpoints, wait, verifyTarget) {
    target = resolve(await realpath(dirname(target)), basename(target));
    const lock = await snapshotLock(target, wait);
    const temporary = `${target}.goldtrail-sync.tmp`;
    try {
        // A previous process can leave a partially written staging file behind.
        await rm(temporary, {force: true});
        const previous = await readFile(target, 'utf8').catch(error => {
            if (error.code !== 'ENOENT') throw error;
            return '';
        });
        for (const [field, date] of Object.entries(checkpoints)) {
            const previousDate = previous.match(new RegExp(`^A\\.${field} = "([^"]+)"$`, 'm'))?.[1];
            if (Date.parse(previousDate) > Date.parse(date)) {
                throw new Error('Downloaded data is older than the existing snapshot.');
            }
        }
        if (previous === content) return;
        try {
            await writeFile(temporary, content, {encoding: 'utf8', flag: 'wx'});
            await verifyTarget?.(target);
            await rename(temporary, target);
        } finally {
            await rm(temporary, {force: true});
        }
    } finally {
        const closed = once(lock, 'close');
        lock.close();
        await closed;
    }
}

async function syncLoot({target = outputFile, verifyTarget, ...options} = {}) {
    const {fetchImpl = fetch, wait = delay} = options;
    const [everloot, dropTables] = await Promise.all([
        fetchLoot(options),
        fetchDropTables((url, provider) => fetchPage(url, provider, undefined, fetchImpl, wait)),
    ]);
    const {efficient, shared, committedAt} = dropTables;
    const dataAsOf = [everloot.dataAsOf, efficient.importedAt, shared.builtAt].sort().at(-1);
    const result = {everloot, efficient, dropTables, dataAsOf, ...selectLoot(everloot, dropTables)};
    await saveSnapshot(target, renderLoot(result), {
        mobLootEverlootUpdated: everloot.dataAsOf,
        mobLootEfficientImported: efficient.importedAt,
        mobLootDropTablesCommitted: committedAt,
        mobLootDropTablesBuilt: shared.builtAt,
    }, wait, verifyTarget);
    return result;
}

async function installedLootPath(addonDir) {
    const manifestPath = resolve(addonDir, 'GoldTrail.toc');
    const manifest = await readFile(manifestPath, 'utf8');
    const entry = manifest.split(/\r?\n/)
        .map(line => line.trim())
        .find(line => /^(?:src[\\/])?MobLoot\.lua$/i.test(line));
    if (!entry) {
        throw new Error(`${manifestPath} does not load MobLoot.lua.`);
    }
    const schemas = [...manifest.matchAll(/^[ \t\uFEFF]*##[ \t]+X-GoldTrail-MobLoot-Schema:[ \t]*(.*)$/gim)];
    if (schemas.length !== 1 || schemas[0][1].trim() !== mobLootSchema) {
        throw new Error(`${manifestPath} does not declare MobLoot schema ${mobLootSchema}. Update the full addon before syncing loot.`);
    }
    const target = resolve(addonDir, ...entry.split(/[\\/]/));
    if (!(await lstat(target)).isFile()) {
        throw new Error(`${target} must be a regular file.`);
    }
    return resolve(await realpath(dirname(target)), basename(target));
}

async function syncCommand(args) {
    const {values} = parseArgs({
        args,
        options: {watch: {type: 'boolean'}, 'addon-dir': {type: 'string'}},
    });
    const addonDir = values['addon-dir'];
    if (addonDir === '') throw new Error('Provide a path after --addon-dir.');
    const apiKey = process.env.EVERLOOT_API_KEY;
    const verifyTarget = addonDir === undefined ? undefined : async target => {
        if (await installedLootPath(addonDir) !== target) throw new Error('The installed loot path changed during sync.');
    };

    while (true) {
        const target = addonDir === undefined ? outputFile : await installedLootPath(addonDir);
        try {
            const {everloot, efficient, dropTables, lootByNpc, stats} = await syncLoot({target, apiKey, verifyTarget});
            console.log(`Everloot ${everloot.dataAsOf} · EG Link ${efficient.importedAt} · Drop Tables ${dropTables.sha}`);
            console.log(`${lootByNpc.size} NPCs · ${stats.efficient} EG Link and ${stats.native} native solo rows (${stats.limited} with fewer than ${minimumSample} openings) · ${stats.everloot} window rows · ${stats.conflicts} rate conflicts · ${stats.coin} coin records · ${stats.measuredZeros} measured zero records`);
            console.log(`${stats.soloNpcs} NPCs with solo item observations · ${stats.repeatedItems} item rates meet the sample and agreement checks before prices and pace`);
            console.log(`Locations for ${stats.sharedSpots} NPCs from shared data and ${stats.efficientSpots} from EG Link · ${stats.excludedSpots} shared records with unqualified provenance`);
            console.log(target);
        } catch (error) {
            if (!values.watch) throw error;
            console.error(`Sync failed. Retrying in one hour. ${error.message}`);
        }
        if (!values.watch) return;
        await delay(refreshInterval);
    }
}

if (require.main === module) {
    syncCommand(process.argv.slice(2)).catch(error => {
        console.error(`Sync failed. ${error.message}`);
        process.exitCode = 1;
    });
}

module.exports = { fetchLoot, syncLoot, installedLootPath };

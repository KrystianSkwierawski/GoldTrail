const { randomUUID } = require('node:crypto');
const { lstat, readFile, rename, rm, writeFile } = require('node:fs/promises');
const { resolve } = require('node:path');
const { setTimeout: delay } = require('node:timers/promises');
const { parseArgs } = require('node:util');

const endpoint = new URL('https://everloot.app/api/rollups/drops');
const efficientEndpoint = new URL('https://raw.githubusercontent.com/valcheffnet/DropTables/main/data/imports/eglink.json');
const outputFile = resolve(__dirname, '..', 'src', 'MobLoot.lua');
const everlootCredit = 'Data from Everloot (https://everloot.app), CC BY-SA 4.0.';
const efficientCredit = 'Data from Efficient Games (https://efficient.games), CC BY 4.0.';
const dropTablesCredit = 'Drop Tables contributors, https://github.com/valcheffnet/DropTables, CC BY-SA 4.0.';
const licence = 'https://creativecommons.org/licenses/by-sa/4.0/';
const minimumSample = 20;
const refreshInterval = 60 * 60 * 1000;
const nonnegativeInteger = value => Number.isSafeInteger(value) && value >= 0;
const positiveInteger = value => Number.isSafeInteger(value) && value > 0;

async function fetchPage(url, provider, apiKey, fetchImpl, wait) {
    const headers = { Accept: 'application/json' };
    if (apiKey) headers.Authorization = `Bearer ${apiKey}`;
    const request = () => fetchImpl(url, {
        headers,
        redirect: 'error',
        signal: AbortSignal.timeout(20000),
    });
    let response = await request();
    if (response.status === 429 || response.status === 503) {
        const hint = response.headers.get('retry-after');
        const seconds = hint === null && response.status === 503 ? 2 : Number(hint);
        if (seconds > 0 && seconds <= 10) {
            await response.body?.cancel();
            await wait(seconds * 1000);
            response = await request();
        }
    }
    if (!response.ok) {
        const retryAfter = response.headers.get('retry-after');
        const advice = retryAfter ? ` Retry after ${retryAfter} seconds.` : '';
        throw new Error(`${provider} returned HTTP ${response.status}.${advice}`);
    }
    return response.json();
}

function collectRates(rates, lootByNpc) {
    for (const rate of rates) {
        if (rate.sourceNpcId === undefined && positiveInteger(rate.sourceObjectId)) continue;
        if (!positiveInteger(rate.sourceNpcId) || rate.sourceObjectId !== undefined ||
            !positiveInteger(rate.itemId) || !positiveInteger(rate.kills) ||
            !positiveInteger(rate.drops) || rate.drops > rate.kills ||
            !Number.isFinite(rate.rate) || Math.abs(rate.rate - rate.drops / rate.kills) > 1e-8 ||
            !Number.isSafeInteger(rate.reporters) || rate.reporters < 0 || typeof rate.public !== 'boolean') {
            throw new Error('The Everloot response contains an invalid NPC loot record.');
        }
        if (!rate.public || rate.reporters < 3 || rate.kills < minimumSample) continue;
        let items = lootByNpc.get(rate.sourceNpcId);
        if (!items) {
            items = new Map();
            lootByNpc.set(rate.sourceNpcId, items);
        }
        if (items.has(rate.itemId)) throw new Error('Everloot returned a duplicate NPC loot record.');
        items.set(rate.itemId, {
            chance: `${rate.drops} / ${rate.kills}`,
            quantity: '1',
            sample: rate.kills,
            reporters: rate.reporters,
        });
    }
}

async function fetchLoot({apiKey, fetchImpl = fetch, wait = delay} = {}) {
    const requestedLimit = apiKey ? 5000 : 500;
    let url = new URL(`?limit=${requestedLimit}&offset=0`, endpoint);
    let offset = 0;
    let total, dataAsOf;
    const lootByNpc = new Map();

    while (url) {
        const page = await fetchPage(url, 'Everloot', apiKey, fetchImpl, wait);
        if (page.unreachable !== false || !Array.isArray(page.rates) || !Array.isArray(page.measuredZeros) ||
            typeof page.dataAsOf !== 'string' || !Number.isFinite(Date.parse(page.dataAsOf)) ||
            page.attribution?.licenceUrl !== licence || page.offset !== offset ||
            !Number.isSafeInteger(page.total) || page.total < 0 || !positiveInteger(page.limit) ||
            page.limit > requestedLimit || !Object.hasOwn(page, 'next')) {
            throw new Error('Everloot returned an incomplete or unrecognized response.');
        }
        total ??= page.total;
        dataAsOf ??= page.dataAsOf;
        if (page.total !== total || page.dataAsOf !== dataAsOf) {
            throw new Error('Everloot data changed during download. Run the sync again.');
        }
        const pageSize = page.rates.length + page.measuredZeros.length;
        if (pageSize !== Math.min(page.limit, total - offset)) {
            throw new Error('Everloot returned an incomplete page.');
        }
        collectRates(page.rates, lootByNpc);
        offset += pageSize;
        if (page.next === null && offset === total) break;
        if (typeof page.next !== 'string' || offset >= total) {
            throw new Error('Everloot returned invalid pagination data.');
        }
        url = new URL(page.next, endpoint);
        if (url.origin !== endpoint.origin || url.pathname !== endpoint.pathname || url.username || url.password ||
            url.searchParams.get('offset') !== String(offset) || url.searchParams.get('limit') !== String(page.limit)) {
            throw new Error('Everloot returned an unexpected next-page URL.');
        }
    }
    if (lootByNpc.size === 0) throw new Error('Everloot returned no NPC loot observations that met the minimum sample size.');
    return { dataAsOf: new Date(dataAsOf).toISOString(), lootByNpc };
}

function parseEfficientBucket(bucket) {
    if (bucket === undefined) return;
    const { kills, lootable, opened, items } = bucket;
    if (![kills, lootable, opened].every(nonnegativeInteger) || opened > lootable || lootable > kills ||
        !items || typeof items !== 'object') {
        throw new Error('Drop Tables returned invalid EG Link loot counts.');
    }
    if (opened < minimumSample) return;
    const output = new Map();
    const sample = opened === lootable ? kills : (lootable === kills ? opened : undefined);
    for (const [itemId, { drops, qty }] of Object.entries(items)) {
        if (!positiveInteger(Number(itemId)) || !positiveInteger(drops) || drops > opened ||
            !positiveInteger(qty) || qty < drops) {
            throw new Error('Drop Tables returned an invalid EG Link loot record.');
        }
        output.set(Number(itemId), {
            chance: sample === undefined ? `(${drops} / ${opened}) * (${lootable} / ${kills})` : `${drops} / ${sample}`,
            quantity: qty === drops ? '1' : `${qty} / ${drops}`,
            sample,
            sampleUnit: sample === kills && kills !== opened ? 'killed' : undefined,
        });
    }
    if (output.size > 0) return output;
}

async function fetchEfficientLoot({fetchImpl = fetch, wait = delay} = {}) {
    const feed = await fetchPage(efficientEndpoint, 'Drop Tables', undefined, fetchImpl, wait);
    const mobs = feed.result?.sources?.eglink?.mobs;
    if (!mobs || typeof mobs !== 'object' || Array.isArray(mobs) || feed.result.exporter !== 'eglink' ||
        feed.result.part !== 1 || feed.result.parts !== 1 || feed.partial !== false || feed.source?.license !== 'CC BY 4.0' ||
        !positiveInteger(feed.received) || !Number.isFinite(new Date(feed.received * 1000).valueOf())) {
        throw new Error('Drop Tables returned an incomplete or unrecognized EG Link export.');
    }
    const lootByNpc = new Map();
    for (const [npcId, mob] of Object.entries(mobs)) {
        if (!positiveInteger(Number(npcId))) throw new Error('Drop Tables returned an invalid NPC ID.');
        const result = parseEfficientBucket(mob.buckets?.['1']);
        if (result) lootByNpc.set(Number(npcId), result);
    }
    if (lootByNpc.size === 0) throw new Error('Drop Tables returned no EG Link observations that met the minimum sample size.');
    return { importedAt: new Date(feed.received * 1000).toISOString(), lootByNpc };
}

function selectLoot(everloot, efficient) {
    const lootByNpc = new Map();
    for (const [npcId, items] of everloot.lootByNpc) {
        lootByNpc.set(npcId, new Map(Array.from(items, ([id, rate]) => [id, {
            ...rate, source: 'everloot', perLootWindow: true,
        }])));
    }
    for (const [npcId, items] of efficient.lootByNpc) {
        let combined = lootByNpc.get(npcId);
        if (!combined) {
            combined = new Map();
            lootByNpc.set(npcId, combined);
        }
        // An estimate per kill can be valued directly. The Everloot denominator is opened loot windows.
        for (const [id, rate] of items) combined.set(id, {...rate, source: 'efficient'});
    }
    return lootByNpc;
}

function renderLoot({everloot, efficient, lootByNpc, dataAsOf}) {
    const lines = [
        '-- Generated by node tools/sync-mob-loot.cjs.',
        `-- ${everlootCredit}`,
        `-- ${efficientCredit}`,
        `-- ${dropTablesCredit}`,
        `-- Data license: ${licence}`,
        '-- Observations were merged by NPC and item, with priority given to per-kill rates.',
        '-- EG Link data from Drop Tables accounts for corpses with no loot and average stack sizes.',
        'local _, A = ...',
        `A.mobLootUpdated = "${dataAsOf}"`,
        `A.mobLootEverlootUpdated = "${everloot.dataAsOf}"`,
        `A.mobLootEfficientImported = "${efficient.importedAt}"`,
        `local everloot = "${everlootCredit} Data through ${everloot.dataAsOf.slice(0, 10)} UTC. Rates are based on opened loot windows and assume one item per drop."`,
        `local efficient = "${efficientCredit} ${dropTablesCredit} Imported on ${efficient.importedAt.slice(0, 10)} UTC. Per-kill drop rates account for opened loot windows and the share of corpses with loot."`,
        'A.mobLoot = {',
    ];
    for (const [npcId, items] of [...lootByNpc].sort(([left], [right]) => left - right)) {
        lines.push(`    [${npcId}] = { outputs = {`);
        for (const [id, rate] of [...items].sort(([left], [right]) => left - right)) {
            const sample = rate.sample ? `, sample = ${rate.sample}` : '';
            const sampleUnit = rate.sampleUnit ? `, sampleUnit = "${rate.sampleUnit}"` : '';
            const reporters = rate.reporters ? `, reporters = ${rate.reporters}` : '';
            const conditional = rate.perLootWindow ? ', perLootWindow = true' : '';
            lines.push(`        { id = ${id}, chance = ${rate.chance}, qty = ${rate.quantity}${sample}${sampleUnit}${reporters}, source = ${rate.source}${conditional} },`);
        }
        lines.push('    } },');
    }
    return [...lines, '}', ''].join('\n');
}

async function syncLoot({target = outputFile, ...options} = {}) {
    const [everloot, efficient] = await Promise.all([fetchLoot(options), fetchEfficientLoot(options)]);
    const dataAsOf = everloot.dataAsOf > efficient.importedAt ? everloot.dataAsOf : efficient.importedAt;
    const lootByNpc = selectLoot(everloot, efficient);
    const result = {everloot, efficient, dataAsOf, lootByNpc};
    const previous = await readFile(target, 'utf8').catch(error => {
        if (error.code !== 'ENOENT') throw error;
        return '';
    });
    const previousEverloot = previous.match(/^A\.mobLootEverlootUpdated = "([^"]+)"$/m)?.[1];
    const previousEfficient = previous.match(/^A\.mobLootEfficientImported = "([^"]+)"$/m)?.[1];
    if (Date.parse(previousEverloot) > Date.parse(everloot.dataAsOf) ||
        Date.parse(previousEfficient) > Date.parse(efficient.importedAt)) {
        throw new Error('Downloaded data is older than the existing snapshot.');
    }
    const content = renderLoot(result);
    if (previous !== content) {
        const temporary = `${target}.${randomUUID()}.tmp`;
        try {
            await writeFile(temporary, content, {encoding: 'utf8', flag: 'wx'});
            await rename(temporary, target);
        } finally {
            await rm(temporary, {force: true});
        }
    }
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
    const target = resolve(addonDir, ...entry.split(/[\\/]/));
    if (!(await lstat(target)).isFile()) {
        throw new Error(`${target} must be a regular file.`);
    }
    return target;
}

async function syncCommand(args) {
    const {values} = parseArgs({
        args,
        options: {watch: {type: 'boolean'}, 'addon-dir': {type: 'string'}},
    });
    const addonDir = values['addon-dir'];
    if (addonDir === '') throw new Error('Provide a path after --addon-dir.');
    const apiKey = process.env.EVERLOOT_API_KEY;

    while (true) {
        const target = addonDir === undefined ? outputFile : await installedLootPath(addonDir);
        try {
            const {everloot, efficient, lootByNpc} = await syncLoot({target, apiKey});
            console.log(`Everloot ${everloot.dataAsOf} · EG Link ${efficient.importedAt} · observations for ${lootByNpc.size} NPCs in ${target}`);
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

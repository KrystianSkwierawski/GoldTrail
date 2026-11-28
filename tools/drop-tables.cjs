const repository = 'https://github.com/valcheffnet/DropTables';
const commitEndpoint = new URL('https://api.github.com/repos/valcheffnet/DropTables/commits/main');
const rawEndpoint = 'https://raw.githubusercontent.com/valcheffnet/DropTables';
const dropTablesCredit = `Drop Tables contributors, ${repository}, CC BY-SA 4.0.`;
const sharedAttribution = `Drop Tables contributors, ${repository}`;
const efficientCredit = 'Data from Efficient Games (https://efficient.games), CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).';
const isRecord = value => value !== null && typeof value === 'object' && !Array.isArray(value);
const nonnegativeInteger = value => Number.isSafeInteger(value) && value >= 0;
const positiveInteger = value => Number.isSafeInteger(value) && value > 0;
const numericKey = key => /^(?:0|[1-9][0-9]*)$/.test(key) && nonnegativeInteger(Number(key));
const positiveKey = key => numericKey(key) && Number(key) > 0;
const nativeSource = id => /^[a-f0-9]{16}$/.test(id);
const everlootSource = id => /^everloot-[a-f0-9]{8}$/.test(id);
const knownImports = new Map([['eglink', 'CC BY 4.0'], ['everloot', 'CC BY-SA 4.0'], ['blackthornes-mit', 'MIT']]);

function validContribution(counts) {
    if (positiveInteger(counts)) return true;
    if (!isRecord(counts)) return false;
    const groups = Object.entries(counts);
    return groups.length > 0 && groups.every(([size, count]) => /^[1-6]$/.test(size) && positiveInteger(count));
}

function timestamp(seconds) {
    if (positiveInteger(seconds) && Number.isFinite(Date.parse(new Date(seconds * 1000)))) {
        return new Date(seconds * 1000).toISOString();
    }
}

function readCorrections(resetFeed, questFeed) {
    if (!isRecord(resetFeed?.mobs) || !isRecord(questFeed) ||
        typeof questFeed.build !== 'string' || !/^1\.60\.\d+\.\d+$/.test(questFeed.build) ||
        !Array.isArray(questFeed.items) || questFeed.items.length === 0 || !questFeed.items.every(positiveInteger)) {
        throw new Error('Drop Tables returned incomplete loot reset or quest-item metadata.');
    }
    const resets = new Map();
    for (const [npcId, reset] of Object.entries(resetFeed.mobs)) {
        const since = reset?.since;
        if (!positiveKey(npcId) || typeof since !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(since) ||
            !Number.isFinite(Date.parse(since)) || new Date(since).toISOString().slice(0, 10) !== since) {
            throw new Error('Drop Tables returned an invalid loot reset record.');
        }
        resets.set(Number(npcId), since);
    }
    return {resets, questItems: new Set(questFeed.items), questBuild: questFeed.build};
}

function perKill(drops, {kills, lootable, opened}) {
    if (opened === lootable) return `${drops} / ${kills}`;
    if (lootable === kills) return `${drops} / ${opened}`;
    return `(${drops} / ${opened}) * (${lootable} / ${kills})`;
}

function parseBucket(bucket, questItems, source) {
    if (bucket === undefined) return;
    const {kills, lootable, opened, items, money} = bucket ?? {};
    if (![kills, lootable, opened].every(nonnegativeInteger) || opened > lootable || lootable > kills || !isRecord(items)) {
        throw new Error(`Drop Tables returned invalid solo loot counts for ${source}.`);
    }
    const trials = {kills, lootable, opened};
    const outputs = [];
    for (const [itemId, item] of Object.entries(items)) {
        const {drops, qty} = item ?? {};
        if (!positiveKey(itemId) || !positiveInteger(drops) || drops > opened || !positiveInteger(qty) || qty < drops) {
            throw new Error(`Drop Tables returned an invalid solo item record for ${source}.`);
        }
        if (!questItems.has(Number(itemId))) {
            outputs.push({id: Number(itemId), chance: perKill(drops, trials), qty: qty === drops ? '1' : `${qty} / ${drops}`, drops, source});
        }
    }
    const {drops, copper} = money ?? {};
    let coin;
    if (positiveInteger(drops) && drops <= opened && positiveInteger(copper) && copper >= drops) {
        coin = {chance: perKill(drops, trials), qty: `${copper} / ${drops}`, drops, source};
    } else if (opened > 0 && drops === 0 && copper === 0) {
        coin = {chance: '0', qty: '0', drops: 0, source};
    }
    if (kills > 0) return {trials, outputs, coin};
}

function parseSpots(spots, maps) {
    if (spots === undefined) return;
    if (!isRecord(spots) || !isRecord(maps)) throw new Error('Drop Tables returned incomplete map counts.');
    const byMap = new Map();
    for (const [mapId, cells] of Object.entries(spots)) {
        if (!positiveKey(mapId) || !positiveInteger(maps[mapId]) || !isRecord(cells)) {
            throw new Error('Drop Tables returned an invalid map record.');
        }
        const locations = [];
        for (const [cell, count] of Object.entries(cells)) {
            if (!numericKey(cell) || Number(cell) >= 2500 || !nonnegativeInteger(count)) {
                throw new Error('Drop Tables returned an invalid map grid cell.');
            }
            if (count > 0) locations.push([Number(cell), count]);
        }
        locations.sort(([leftCell, leftCount], [rightCell, rightCount]) => rightCount - leftCount || leftCell - rightCell);
        const compact = locations.slice(0, 40).map(([cell, count]) => `${cell}/${count}`).join(' ');
        if (compact) byMap.set(Number(mapId), compact);
    }
    if (byMap.size > 0) return byMap;
}

function readEfficient(feed, questItems) {
    const result = feed?.result;
    const mobs = result?.sources?.eglink?.mobs;
    const importedAt = timestamp(feed?.received);
    const source = feed?.source;
    if (!isRecord(mobs) || Object.keys(result.sources).length !== 1 || result.exporter !== 'eglink' ||
        result.part !== 1 || result.parts !== 1 || feed.partial !== false || source?.license !== 'CC BY 4.0' ||
        !importedAt || typeof source.builds !== 'string' || !/^1\.60\.\d+\.\d+ to 1\.60\.\d+\.\d+$/.test(source.builds) ||
        typeof source.url !== 'string' || !/^https:\/\/github\.com\/JIVESCORP\/eg-link-output-wowf\/tree\/[a-f0-9]{40}\/data\/wowf$/.test(source.url)) {
        throw new Error('Drop Tables returned an incomplete or unrecognized EG Link export.');
    }
    const lootByNpc = new Map();
    const spotsByNpc = new Map();
    for (const [npcId, mob] of Object.entries(mobs)) {
        if (!positiveKey(npcId) || !isRecord(mob) || !isRecord(mob.buckets)) {
            throw new Error('Drop Tables returned an invalid EG Link NPC record.');
        }
        const id = Number(npcId);
        const loot = parseBucket(mob.buckets['1'], questItems, 'efficient');
        const spots = parseSpots(mob.cells, mob.maps);
        if (loot) lootByNpc.set(id, loot);
        if (spots) spotsByNpc.set(id, spots);
    }
    if (![...lootByNpc.values()].some(loot => loot.outputs.length > 0)) {
        throw new Error('Drop Tables returned no EG Link item observations.');
    }
    return {importedAt, builds: source.builds, url: source.url, lootByNpc, spotsByNpc};
}

function readShared(feed, efficient, questItems) {
    const builtAt = timestamp(feed?.built);
    if (!builtAt || !positiveInteger(feed.submissions) || !isRecord(feed.mobs) ||
        feed.license !== 'CC-BY-SA-4.0' || feed.attribution !== sharedAttribution || !Array.isArray(feed.imports)) {
        throw new Error('Drop Tables returned an incomplete or unrecognized shared export.');
    }
    const imports = new Map();
    for (const source of feed.imports) {
        if (typeof source?.id !== 'string' || imports.has(source.id) || typeof source.license !== 'string') {
            throw new Error('Drop Tables returned invalid shared source metadata.');
        }
        imports.set(source.id, source);
    }
    if ([...knownImports].some(([id, license]) => imports.get(id)?.license !== license) ||
        imports.get('eglink').url !== efficient.url || imports.get('eglink').builds !== efficient.builds) {
        throw new Error('Drop Tables shared source metadata does not match the pinned imports.');
    }
    const lootByNpc = new Map();
    const spotsByNpc = new Map();
    let excludedSpots = 0;
    for (const [npcId, mob] of Object.entries(feed.mobs)) {
        if (!positiveKey(npcId) || !isRecord(mob) || !isRecord(mob.buckets) || !isRecord(mob.from) ||
            !Object.values(mob.from).every(validContribution)) {
            throw new Error('Drop Tables returned an invalid shared NPC record.');
        }
        const id = Number(npcId);
        const contributors = Object.keys(mob.from);
        const safeSpots = contributors.length > 0 && contributors.every(source =>
            source === 'eglink' || source === 'everloot' || everlootSource(source) ||
            (!imports.has(source) && nativeSource(source)));
        if (mob.spots !== undefined) {
            if (safeSpots) {
                const spots = parseSpots(mob.spots, mob.maps);
                if (spots) spotsByNpc.set(id, spots);
            } else {
                excludedSpots++;
            }
        }
        // 'from' is per NPC, so a single partial contributor disqualifies the entire shared bucket.
        if (!efficient.lootByNpc.has(id) && contributors.length > 0 &&
            contributors.every(source => !imports.has(source) && nativeSource(source))) {
            const loot = parseBucket(mob.buckets['1'], questItems, 'native');
            if (loot) lootByNpc.set(id, loot);
        }
    }
    if (spotsByNpc.size === 0) throw new Error('Drop Tables returned no attributable Forever map spots.');
    return {builtAt, lootByNpc, spotsByNpc, excludedSpots};
}

async function fetchDropTables(fetchJson) {
    const revision = await fetchJson(commitEndpoint, 'Drop Tables revision');
    const revisionTime = revision?.commit?.committer?.date;
    if (typeof revision?.sha !== 'string' || !/^[a-f0-9]{40}$/.test(revision.sha) ||
        typeof revisionTime !== 'string' || !Number.isFinite(Date.parse(revisionTime))) {
        throw new Error('GitHub returned an invalid Drop Tables revision.');
    }
    const base = `${rawEndpoint}/${revision.sha}/data/`;
    const files = ['imports/eglink.json', 'shared.json', 'loot-resets.json', 'quest-items.json'];
    const [efficientFeed, sharedFeed, resetFeed, questFeed] = await Promise.all(files.map(name =>
        fetchJson(new URL(name, base), `Drop Tables ${name}`)));
    const corrections = readCorrections(resetFeed, questFeed);
    const efficient = readEfficient(efficientFeed, corrections.questItems);
    const shared = readShared(sharedFeed, efficient, corrections.questItems);
    return {sha: revision.sha, committedAt: new Date(revisionTime).toISOString(), efficient, shared, ...corrections};
}

module.exports = {dropTablesCredit, efficientCredit, fetchDropTables, nonnegativeInteger, positiveInteger};

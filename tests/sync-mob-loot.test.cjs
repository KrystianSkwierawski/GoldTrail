const assert = require('node:assert/strict');
const { spawn, spawnSync } = require('node:child_process');
const { once } = require('node:events');
const { mkdir, mkdtemp, readFile, realpath, rm, rmdir, writeFile } = require('node:fs/promises');
const { tmpdir } = require('node:os');
const { join } = require('node:path');
const test = require('node:test');
const { fetchLoot, syncLoot, installedLootPath } = require('../tools/sync-mob-loot.cjs');

const dataAsOf = '2026-11-25T19:41:00.732Z';
const next = 'https://everloot.app/api/rollups/drops?limit=2&offset=2';
const rate = {sourceNpcId: 687, itemId: 4461, kills: 85, drops: 30, rate: 30 / 85, reporters: 4, public: true};

function page(fields) {
    return {
        dataAsOf,
        unreachable: false,
        attribution: {licenceUrl: 'https://creativecommons.org/licenses/by-sa/4.0/'},
        offset: 0,
        limit: 2,
        total: 2,
        totalRates: fields.total ?? 2,
        totalMeasuredZeros: 0,
        rates: [rate, {...rate, itemId: 999, reporters: 1, public: false}],
        measuredZeros: [],
        next: null,
        ...fields,
    };
}

const sha = 'a'.repeat(40);
const egSource = {id: 'eglink', license: 'CC BY 4.0', builds: '1.60.1.70000 to 1.60.1.71139',
    url: `https://github.com/JIVESCORP/eg-link-output-wowf/tree/${sha}/data/wowf`};

function efficient(mobs) {
    return {
        received: Math.floor(Date.parse(dataAsOf) / 1000),
        partial: false,
        source: egSource,
        result: {exporter: 'eglink', part: 1, parts: 1, sources: {eglink: {mobs}}},
    };
}

function bucket(kills, lootable, opened) {
    return {buckets: {1: {kills, lootable, opened, items: {4462: {drops: 5, qty: 8}}}}};
}

function feeds(everloot, overrides = {}) {
    const snapshot = {
        'imports/eglink.json': efficient({
            687: bucket(120, 70, 70), 700: bucket(120, 90, 90), 800: bucket(120, 110, 90),
        }),
        'shared.json': {built: Math.floor(Date.parse(dataAsOf) / 1000), submissions: 2,
            license: 'CC-BY-SA-4.0', attribution: 'Drop Tables contributors, https://github.com/valcheffnet/DropTables',
            imports: [egSource, {id: 'everloot', license: 'CC BY-SA 4.0'}, {id: 'blackthornes-mit', license: 'MIT'}],
            mobs: {800: {...bucket(120, 110, 90), from: {eglink: 90}, maps: {1443: 50}, spots: {1443: {1500: 4}}}}},
        'loot-resets.json': {mobs: {}}, 'quest-items.json': {build: '1.60.1.71139', items: [999]},
        ...overrides,
    };
    return async (url, options) => {
        if (url.hostname === 'everloot.app') return Response.json(everloot(url));
        assert.equal(options.headers.Authorization, undefined);
        if (url.hostname === 'api.github.com') return Response.json({sha, commit: {committer: {date: dataAsOf}}});
        const prefix = `/valcheffnet/DropTables/${sha}/data/`;
        assert.equal(url.hostname, 'raw.githubusercontent.com');
        assert.ok(url.pathname.startsWith(prefix));
        const key = url.pathname.slice(prefix.length);
        assert.ok(Object.hasOwn(snapshot, key));
        return Response.json(snapshot[key]);
    };
}

test('follows pagination and imports corroborated NPC rates only', async () => {
    const first = page({total: 4, next});
    const {sourceNpcId, ...drop} = rate;
    const second = page({total: 4, offset: 2, rates: [
        {...drop, sourceObjectId: sourceNpcId},
        {...rate, sourceNpcId: 700, kills: 10, drops: 3, rate: 0.3},
    ]});
    const result = await fetchLoot({fetchImpl: async url => new Response(JSON.stringify(
        url.searchParams.get('offset') === '0' ? first : second,
    ))});
    assert.equal(result.dataAsOf, dataAsOf);
    assert.deepEqual([...result.lootByNpc.keys()], [687]);
    assert.deepEqual([...result.lootByNpc.get(687).keys()], [4461]);
});

test('honors a short rate limit and refuses redirects outside the endpoint', async () => {
    let requests = 0;
    await assert.rejects(fetchLoot({
        fetchImpl: async () => ++requests === 1
            ? new Response(null, {status: 429, headers: {'retry-after': '3'}})
            : new Response(JSON.stringify(page({total: 4, next: 'https://other.example/?offset=2&limit=2'}))),
        wait: async duration => assert.equal(duration, 3000),
    }), /unexpected next-page URL/);
    assert.equal(requests, 2);
});

test('requires an explicit addon path and a compatible installed loot module before accessing feeds', async () => {
    const directory = await mkdtemp(join(tmpdir(), 'goldtrail-addon-test-'));
    const manifest = join(directory, 'GoldTrail.toc');
    const srcDirectory = join(directory, 'src');
    const target = join(srcDirectory, 'MobLoot.lua');
    const legacyTarget = join(directory, 'MobLoot.lua');
    const guard = join(directory, 'guard-fetch.cjs');
    const script = require.resolve('../tools/sync-mob-loot.cjs');
    await mkdir(srcDirectory);
    try {
        const missingArgument = spawnSync(process.execPath, [script, '--addon-dir'], {encoding: 'utf8'});
        assert.equal(missingArgument.status, 1);
        assert.match(missingArgument.stderr, /--addon-dir/);

        await writeFile(manifest, '## Notes: MobLoot.lua\r\nRoutes.lua\r\n');
        const incompatible = spawnSync(process.execPath, [
            script, '--watch', '--addon-dir', directory,
        ], {encoding: 'utf8', timeout: 5000});
        assert.equal(incompatible.status, 1);
        assert.match(incompatible.stderr, /does not load MobLoot\.lua/);

        const currentManifest = await readFile(join(__dirname, '..', 'GoldTrail.toc'), 'utf8');
        await writeFile(manifest, currentManifest);
        await assert.rejects(installedLootPath(directory), {code: 'ENOENT'});
        await mkdir(target);
        try {
            await assert.rejects(installedLootPath(directory), /must be a regular file/);
        } finally {
            await rmdir(target);
        }
        await writeFile(target, '-- installed snapshot\n');
        assert.equal(await installedLootPath(directory), await realpath(target));
        assert.equal(await readFile(target, 'utf8'), '-- installed snapshot\n');

        await writeFile(legacyTarget, '-- previous layout\n');
        await writeFile(manifest, '## Interface: 16001\r\n## Version: 1.3.0\r\nMobLoot.lua\r\n');
        await writeFile(guard, 'global.fetch = () => { process.exit(99); };\n');
        const legacy = spawnSync(process.execPath, ['--require', guard, script, '--watch', '--addon-dir', directory], {
            encoding: 'utf8', timeout: 5000,
        });
        assert.equal(legacy.status, 1);
        assert.match(legacy.stderr, /Update the full addon/);
        assert.equal(await readFile(legacyTarget, 'utf8'), '-- previous layout\n');

        const incompatibleSchema = currentManifest.replace('MobLoot-Schema: 2', 'MobLoot-Schema: 3');
        await writeFile(manifest, incompatibleSchema);
        await assert.rejects(installedLootPath(directory), /does not declare MobLoot schema 2/);

        await writeFile(manifest, '## Interface: 16001\r\n## Version: 1.4.1\r\n## X-GoldTrail-MobLoot-Schema: 2\r\nMobLoot.lua\r\n');
        assert.equal(await installedLootPath(directory), await realpath(legacyTarget));
    } finally {
        await rm(legacyTarget, {force: true});
        await rm(target, {force: true});
        await rm(guard, {force: true});
        await rmdir(srcDirectory);
        await rm(manifest, {force: true});
        await rmdir(directory);
    }
});

test('an interrupted writer preserves the snapshot and releases its lock for the next sync', {timeout: 10000}, async t => {
    const directory = await mkdtemp(join(tmpdir(), 'goldtrail-interrupted-test-'));
    const target = join(directory, 'MobLoot.lua');
    const staging = `${target}.goldtrail-sync.tmp`;
    const responses = {};
    const fetchImpl = feeds(() => page({}));
    await syncLoot({target, fetchImpl: async (url, options) => {
        const response = await fetchImpl(url, options);
        responses[url.href] = await response.clone().json();
        return response;
    }});
    await writeFile(target, '-- previous\n');

    const child = spawn(process.execPath, ['-e', `
        require('node:fs/promises').rename = async () => {
            process.send('staged');
            await new Promise(() => {});
        };
        const {syncLoot} = require(process.argv[1]);
        process.once('message', ({target, responses}) => {
            syncLoot({target, fetchImpl: async url => Response.json(responses[url.href])})
                .catch(error => { console.error(error); process.exit(1); });
        });
    `, require.resolve('../tools/sync-mob-loot.cjs')], {stdio: ['ignore', 'ignore', 'inherit', 'ipc']});
    const exited = once(child, 'exit');
    t.after(async () => {
        if (child.exitCode === null && child.signalCode === null) child.kill('SIGKILL');
        await exited;
        await rm(staging, {force: true});
        await rm(target, {force: true});
        await rmdir(directory);
    });
    child.send({target, responses});
    await Promise.race([
        once(child, 'message').then(([message]) => assert.equal(message, 'staged')),
        exited.then(() => assert.fail('Writer exited before staging the snapshot.')),
    ]);

    await assert.rejects(syncLoot({target, fetchImpl, wait: async () => {}}), /is locked/);
    assert.equal(await readFile(target, 'utf8'), '-- previous\n');
    assert.match(await readFile(staging, 'utf8'), /Generated by node/);
    child.kill('SIGKILL');
    await exited;

    await syncLoot({target, fetchImpl});
    assert.match(await readFile(target, 'utf8'), /Generated by node/);
    await assert.rejects(readFile(staging), {code: 'ENOENT'});
});

test('a failed refresh preserves the existing file and a complete refresh updates it', async () => {
    const directory = await mkdtemp(join(tmpdir(), 'goldtrail-loot-test-'));
    const target = join(directory, 'MobLoot.lua');
    try {
        await writeFile(target, '-- previous\n');
        await assert.rejects(syncLoot({
            target,
            fetchImpl: feeds(url => url.searchParams.get('offset') === '0'
                    ? page({total: 3, next})
                    : page({total: 3, offset: 2, dataAsOf: '2026-11-25T20:00:00.000Z', rates: [rate]})),
        }), /data changed/);
        assert.equal(await readFile(target, 'utf8'), '-- previous\n');
        const options = {target, fetchImpl: feeds(() => page({rates: [
            rate, {...rate, sourceNpcId: 700, itemId: 4462, kills: 100, rate: 0.3},
        ]}))};
        await assert.rejects(syncLoot({...options, verifyTarget: () => installedLootPath(directory)}), {code: 'ENOENT'});
        assert.equal(await readFile(target, 'utf8'), '-- previous\n');
        await assert.rejects(readFile(`${target}.goldtrail-sync.tmp`), {code: 'ENOENT'});
        const result = await syncLoot(options);
        const mixed = result.lootByNpc.get(687).outputs;
        assert.deepEqual(mixed.map(row => [row.id, row.source, !!row.perLootWindow]),
            [[4461, 'everloot', true], [4462, 'efficient', false]]);
        const overlap = result.lootByNpc.get(700).outputs;
        assert.equal(overlap.length, 2);
        assert.equal(overlap[0].chance, '5 / 120');
        assert.ok(overlap[0].conflict && overlap[1].conflict && overlap[1].perLootWindow);
        assert.deepEqual(result.lootByNpc.get(800).trials, {kills: 120, lootable: 110, opened: 90});
        const output = await readFile(target, 'utf8');
        assert.ok(output.includes(dataAsOf));
        assert.match(output, /CC BY-SA 4.0/);
        assert.match(output, /id = 4461, chance = 30 \/ 85, qty = 1, drops = 30, sample = 85, reporters = 4, source = everloot, perLootWindow = true/);
        assert.match(output, /id = 4462, chance = \(5 \/ 90\) \* \(110 \/ 120\), qty = 8 \/ 5, drops = 5, source = efficient/);
        assert.doesNotMatch(output, /id = 999/);
        await syncLoot(options);
        assert.equal(await readFile(target, 'utf8'), output);
        await assert.rejects(syncLoot({target, fetchImpl: feeds(() => page({dataAsOf: '2026-11-20T00:00:00Z'}))}), /older/);
        assert.equal(await readFile(target, 'utf8'), output);
    } finally {
        await rm(target, {force: true});
        await rmdir(directory);
    }
});

test('research distinguishes native solo trials, group counts, beta locations, quest items, coins and hotfix cutoffs', async t => {
    const directory = await mkdtemp(join(tmpdir(), 'goldtrail-research-test-'));
    const target = join(directory, 'MobLoot.lua');
    t.after(async () => { await rm(target, {force: true}); await rmdir(directory); });
    const solo = bucket(24, 21, 20);
    solo.buckets[1].money = {drops: 4, copper: 80};
    solo.buckets[1].items[999] = {drops: 3, qty: 3};
    const small = bucket(8, 6, 5);
    small.buckets[1].money = {drops: 0, copper: 0};
    const native = '709d07dc05ee176a';
    const source = (from, tables) => ({...tables, from, maps: {1443: 5}, spots: {1443: {0: 3, 2499: 2}}});
    const overrides = {
        'imports/eglink.json': efficient({701: solo, 711: small,
            703: {...small, maps: {1443: 2}, cells: {1443: {1: 2}}}}),
        'shared.json': {built: Math.floor(Date.parse(dataAsOf) / 1000), submissions: 3,
            attribution: 'Drop Tables contributors, https://github.com/valcheffnet/DropTables', license: 'CC-BY-SA-4.0',
            imports: [egSource, {id: 'everloot', license: 'CC BY-SA 4.0'}, {id: 'blackthornes-mit', license: 'MIT'}],
            mobs: {
                700: source({[native]: {'1': 24, '2': 10}}, solo),
                702: source({[native]: 24, 'everloot-1234abcd': 3}, solo),
                703: source({[native]: 24, 'blackthornes-mit': 5}, solo),
                704: source({'new-import': 30}, solo),
                705: source({[native]: {'2': 24}}, {buckets: {'2': small.buckets[1]}}),
            }},
        'loot-resets.json': {mobs: {701: {since: '2026-11-24'}, 711: {since: '2026-11-26'}}},
    };
    const fetchImpl = feeds(() => page({rates: [rate, {...rate, sourceNpcId: 701}]}), overrides);
    const result = await syncLoot({target, fetchImpl});
    const rows = result.lootByNpc;
    assert.equal(rows.get(700).outputs[0].source, 'native');
    assert.equal(rows.get(700).coin.qty, '80 / 4');
    assert.equal(rows.get(700).spots.get(1443), '0/3 2499/2');
    assert.deepEqual(rows.get(701).outputs.map(row => row.id), [4462]);
    assert.equal(rows.get(702).trials, undefined);
    assert.equal(rows.get(703).spots.get(1443), '1/2');
    assert.equal(rows.get(703).outputs[0].limited, true);
    assert.equal(rows.get(703).coin.drops, 0);
    assert.equal(rows.get(704), undefined);
    assert.equal(rows.get(705).trials, undefined);
    assert.equal(rows.get(711), undefined);
    const content = await readFile(target, 'utf8');
    assert.match(content, /coin = \{ chance = 0, qty = 0, drops = 0, source = efficient/);
    overrides['shared.json'].mobs[700].from[native] = {'7': 10};
    await assert.rejects(syncLoot({target, fetchImpl: feeds(() => page({}), overrides)}), /invalid shared NPC/);
    assert.equal(await readFile(target, 'utf8'), content);
});

test('compares item frequencies on opened windows when the fraction of lootable kills differs', async t => {
    const directory = await mkdtemp(join(tmpdir(), 'goldtrail-denominator-test-'));
    const target = join(directory, 'MobLoot.lua');
    t.after(async () => { await rm(target, {force: true}); await rmdir(directory); });
    const sample = bucket(1000, 100, 100);
    sample.buckets[1].items = {4461: {drops: 50, qty: 65}};
    const fetchImpl = feeds(() => page({rates: [{...rate, kills: 100, drops: 50, rate: 0.5},
        {...rate, sourceNpcId: 800}]}), {'imports/eglink.json': efficient({687: sample})});
    const result = await syncLoot({target, fetchImpl});
    const [solo, window] = result.lootByNpc.get(687).outputs;
    assert.equal(solo.chance, '50 / 1000');
    assert.equal(window.chance, '50 / 100');
    assert.ok(!solo.conflict && !window.conflict);
});

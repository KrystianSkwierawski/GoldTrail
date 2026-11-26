const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { mkdir, mkdtemp, readFile, rm, rmdir, writeFile } = require('node:fs/promises');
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
        rates: [rate, {...rate, itemId: 999, reporters: 1, public: false}],
        measuredZeros: [],
        next: null,
        ...fields,
    };
}

function efficient(mobs) {
    return {
        received: Math.floor(Date.parse(dataAsOf) / 1000),
        partial: false,
        source: {license: 'CC BY 4.0'},
        result: {exporter: 'eglink', part: 1, parts: 1, sources: {eglink: {mobs}}},
    };
}

function bucket(kills, lootable, opened) {
    return {buckets: {1: {kills, lootable, opened, items: {4462: {drops: 5, qty: 8}}}}};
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

test('requires an explicit addon path and an installed loot module before accessing feeds', async () => {
    const directory = await mkdtemp(join(tmpdir(), 'goldtrail-addon-test-'));
    const manifest = join(directory, 'GoldTrail.toc');
    const srcDirectory = join(directory, 'src');
    const target = join(srcDirectory, 'MobLoot.lua');
    const legacyTarget = join(directory, 'MobLoot.lua');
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

        await writeFile(manifest, await readFile(join(__dirname, '..', 'GoldTrail.toc')));
        await assert.rejects(installedLootPath(directory), {code: 'ENOENT'});
        await mkdir(target);
        try {
            await assert.rejects(installedLootPath(directory), /must be a regular file/);
        } finally {
            await rmdir(target);
        }
        await writeFile(target, '-- installed snapshot\n');
        assert.equal(await installedLootPath(directory), target);
        assert.equal(await readFile(target, 'utf8'), '-- installed snapshot\n');

        await writeFile(manifest, '## Interface: 16001\r\nMobLoot.lua\r\n');
        await writeFile(legacyTarget, '-- previous layout\n');
        assert.equal(await installedLootPath(directory), legacyTarget);
    } finally {
        await rm(legacyTarget, {force: true});
        await rm(target, {force: true});
        await rmdir(srcDirectory);
        await rm(manifest, {force: true});
        await rmdir(directory);
    }
});

test('a failed refresh preserves the existing file and a complete refresh updates it', async () => {
    const directory = await mkdtemp(join(tmpdir(), 'goldtrail-loot-test-'));
    const target = join(directory, 'MobLoot.lua');
    try {
        await writeFile(target, '-- previous\n');
        await assert.rejects(syncLoot({
            target,
            fetchImpl: async url => new Response(JSON.stringify(url.hostname !== 'everloot.app'
                ? efficient({700: bucket(120, 90, 90)})
                : url.searchParams.get('offset') === '0'
                    ? page({total: 3, next})
                    : page({total: 3, offset: 2, dataAsOf: '2026-11-25T20:00:00.000Z', rates: [rate]}))),
        }), /data changed/);
        assert.equal(await readFile(target, 'utf8'), '-- previous\n');
        const options = {target, fetchImpl: async url => new Response(JSON.stringify(url.hostname === 'everloot.app'
            ? page({rates: [rate, {...rate, sourceNpcId: 700, itemId: 4462, kills: 100, rate: 0.3}]})
            : efficient({687: bucket(120, 70, 70), 700: bucket(120, 90, 90), 800: bucket(120, 110, 90)})))};
        const result = await syncLoot(options);
        const mixed = result.lootByNpc.get(687);
        assert.deepEqual([...mixed.keys()], [4461, 4462]);
        assert.equal(mixed.get(4461).source, 'everloot');
        assert.equal(mixed.get(4461).perLootWindow, true);
        assert.equal(mixed.get(4462).source, 'efficient');
        assert.equal(mixed.get(4462).perLootWindow, undefined);
        const overlap = result.lootByNpc.get(700);
        assert.equal(overlap.size, 1);
        assert.equal(overlap.get(4462).source, 'efficient');
        assert.equal(overlap.get(4462).chance, '5 / 120');
        const output = await readFile(target, 'utf8');
        assert.ok(output.includes(dataAsOf));
        assert.match(output, /CC BY-SA 4.0/);
        assert.match(output, /id = 4461, chance = 30 \/ 85, qty = 1, sample = 85, reporters = 4, source = everloot, perLootWindow = true/);
        assert.match(output, /\[700\] = \{ outputs = \{\s+\{ id = 4462, chance = 5 \/ 120, qty = 8 \/ 5, sample = 120, sampleUnit = "killed", source = efficient \}/);
        assert.match(output, /\[800\] = \{ outputs = \{\s+\{ id = 4462, chance = \(5 \/ 90\) \* \(110 \/ 120\), qty = 8 \/ 5, source = efficient \}/);
        assert.doesNotMatch(output, /id = 999/);
        await syncLoot(options);
        assert.equal(await readFile(target, 'utf8'), output);
    } finally {
        await rm(target, {force: true});
        await rmdir(directory);
    }
});

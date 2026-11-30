const assert = require('node:assert/strict');
const { spawn } = require('node:child_process');
const { once } = require('node:events');
const { mkdtemp, mkdir, readFile, readdir, realpath, rm, symlink, writeFile } = require('node:fs/promises');
const { tmpdir } = require('node:os');
const { join } = require('node:path');
const test = require('node:test');

const { parseMarket, render, syncMarket } = require('../tools/sync-auction-market.cjs');

const market = 'eu-2-111';
const timestamp = 1795940514000;
const compatibleManifest = '## X-GoldTrail-AuctionMarket-Schema: 1\r\nsrc\\AuctionMarketData.lua\r\n';

function payload() {
    return {
        house: {key: market, faction: 'alliance', grp: 2},
        t: timestamp,
        f: ['sure24', 'vol24', 'listings', 'listed', 'flowHours', 'added24'],
        items: [
            {id: 300, o: [0, 0, 4, 41, 17, 39]},
            {id: 100, o: [99, 105, 11, 87, 24, 150]},
            {id: 200, o: [null, null, 0, 0, 0, null]},
        ],
    };
}

test('loads reordered field names and distinguishes measured zero and missing data', () => {
    const snapshot = parseMarket(payload(), market);
    assert.deepEqual(snapshot.items.get(100), {auctions: 11, units: 87, coverage: 24, sales: 105, added: 150, confirmed: 99});
    assert.deepEqual(snapshot.items.get(200), {auctions: 0, units: 0, coverage: 0, sales: null, added: null, confirmed: null});
    assert.equal(snapshot.items.get(300).sales, 0);
    assert.equal(snapshot.asOf, timestamp / 1000);

    const content = render(snapshot);
    assert.match(content, /A\.auctionMarketKey = "eu-2-111"/);
    assert.match(content, /\[100\].*\n\s*\[200\] = \{auctions = 0, units = 0, coverage = 0\},\n\s*\[300\].*sales = 0/);
    assert.match(content, /auctionhouse\.tk\.gg\/data/);
});

test('rejects inconsistent house, times, duplicate items, missing columns and invalid counts', () => {
    const bad = [
        {...payload(), house: {key: 'eu-2-110'}},
        {...payload(), t: 0},
        {...payload(), items: [{id: 4, o: [13, 14, -1, 50, 20, 15]}]},
        {...payload(), items: [{id: 4, o: [15, 14, 1, 50, 20, 15]}]},
        {...payload(), items: [...payload().items, payload().items[0]]},
        {...payload(), f: ['vol24', 'listings', 'listed']},
    ];
    for (const response of bad) assert.throws(() => parseMarket(response, market));
});

async function installedMarket(t) {
    const directory = await mkdtemp(join(tmpdir(), 'goldtrail-market-test-'));
    const addonDir = join(directory, 'GoldTrail');
    const src = join(addonDir, 'src');
    const manifest = join(addonDir, 'GoldTrail.toc');
    const data = join(src, 'AuctionMarketData.lua');
    t.after(() => rm(directory, {recursive: true, force: true}));
    await mkdir(src, {recursive: true});
    await writeFile(manifest, compatibleManifest);
    await writeFile(data, '-- stub\n');
    return {directory, addonDir, src, manifest, data};
}

function marketResponse(body = payload()) {
    return {ok: true, json: async () => body};
}

test('sync validates the installed manifest, writes one snapshot and preserves it on failed or stale reads', async t => {
    const {addonDir, src, manifest, data} = await installedMarket(t);
    await writeFile(manifest, 'src\\AuctionMarketData.lua\r\n');
    const fetchImpl = async url => {
        assert.equal(url, `https://auctionhouse.tk.gg/api/m/${market}`);
        return marketResponse();
    };
    await assert.rejects(syncMarket({market, addonDir, fetchImpl}), /does not load auction market schema/);
    await writeFile(manifest, compatibleManifest);
    const result = await syncMarket({market, addonDir, fetchImpl});
    assert.equal(result.target, await realpath(data));
    const snapshot = await readFile(data, 'utf8');
    assert.match(snapshot, /A\.auctionMarketAsOf = 1795940514/);
    const failed = async () => ({ok: false, status: 503});
    await assert.rejects(syncMarket({market, addonDir, fetchImpl: failed}), /503/);
    const old = async () => marketResponse({...payload(), t: timestamp - 3600000});
    await assert.rejects(syncMarket({market, addonDir, fetchImpl: old}), /older than/);
    assert.equal(await readFile(data, 'utf8'), snapshot);
    assert.deepEqual(await readdir(src), ['AuctionMarketData.lua']);
});

test('sync aborts when the installation changes during download', async t => {
    const {addonDir, src, manifest, data} = await installedMarket(t);
    const replacement = join(addonDir, 'AuctionMarketData.lua');
    await writeFile(replacement, '-- another layout\n');
    await assert.rejects(syncMarket({market, addonDir, fetchImpl: async () => {
        await writeFile(manifest, compatibleManifest.replace('src\\', ''));
        return marketResponse();
    }}), /path changed during sync/);
    assert.equal(await readFile(data, 'utf8'), '-- stub\n');
    assert.equal(await readFile(replacement, 'utf8'), '-- another layout\n');
    assert.deepEqual(await readdir(src), ['AuctionMarketData.lua']);
});

function startWriter({market, addonDir, body, gate}) {
    const child = spawn(process.execPath, ['-e', `
        const {once} = require('node:events');
        const fs = require('node:fs/promises');
        const timers = require('node:timers/promises');
        async function pause(status) {
            const resumed = once(process, 'message');
            process.send(status);
            await resumed;
        }
        process.once('message', async ({market, addonDir, body, gate}) => {
            if (gate === 'rename') {
                const rename = fs.rename;
                fs.rename = async (...args) => {
                    await pause('staged');
                    return rename(...args);
                };
            } else {
                timers.setTimeout = () => pause('waiting for lock');
            }
            const {syncMarket} = require(process.argv[1]);
            let result = 'published';
            try {
                await syncMarket({market, addonDir, fetchImpl: async () => ({ok: true, json: async () => body})});
            } catch (error) {
                result = error.message;
            }
            process.send(result, () => process.disconnect());
        });
    `, require.resolve('../tools/sync-auction-market.cjs')], {stdio: ['ignore', 'ignore', 'inherit', 'ipc']});
    const exited = once(child, 'exit');
    const receive = () => Promise.race([
        once(child, 'message').then(([message]) => message),
        exited.then(() => assert.fail('Writer exited before sending its status.')),
    ]);
    const started = receive();
    child.send({market, addonDir, body, gate});
    return {started, receive, resume: () => child.send('resume'), stop: async () => {
        if (child.exitCode === null && child.signalCode === null) child.kill('SIGKILL');
        await exited;
    }};
}

test('an older writer waiting on the same canonical target rejects the newly published snapshot', {timeout: 10000}, async t => {
    const {directory, addonDir, src, data} = await installedMarket(t);
    const alias = join(directory, process.platform === 'win32' ? 'GOLDTRAIL' : 'GoldTrail alias');
    if (process.platform !== 'win32') await symlink(addonDir, alias, 'dir');
    const newer = startWriter({market, addonDir, body: payload(), gate: 'rename'});
    let older;
    try {
        assert.equal(await newer.started, 'staged');
        assert.equal(await readFile(data, 'utf8'), '-- stub\n');
        older = startWriter({market, addonDir: alias, body: {...payload(), t: timestamp - 3600000}, gate: 'lock'});
        assert.equal(await older.started, 'waiting for lock');

        const publication = newer.receive();
        newer.resume();
        assert.equal(await publication, 'published');
        const rejection = older.receive();
        older.resume();
        assert.match(await rejection, /older than the existing data/);
        assert.equal(await readFile(data, 'utf8'), render(parseMarket(payload(), market)));
        assert.deepEqual(await readdir(src), ['AuctionMarketData.lua']);
    } finally {
        await Promise.all([newer.stop(), older?.stop()]);
    }
});

test('killing a staged writer preserves the existing target and releases the lock', {timeout: 10000}, async t => {
    const {addonDir, src, data} = await installedMarket(t);
    const writer = startWriter({market, addonDir, body: payload(), gate: 'rename'});
    try {
        assert.equal(await writer.started, 'staged');
        await writer.stop();
        assert.equal(await readFile(data, 'utf8'), '-- stub\n');
        await syncMarket({market, addonDir, fetchImpl: async () => marketResponse()});
        assert.equal(await readFile(data, 'utf8'), render(parseMarket(payload(), market)));
        assert.deepEqual(await readdir(src), ['AuctionMarketData.lua']);
    } finally {
        await writer.stop();
    }
});

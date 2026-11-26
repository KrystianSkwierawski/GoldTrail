const { execFile } = require('node:child_process');
const { createWriteStream } = require('node:fs');
const { mkdtemp, rename, rm, rmdir, writeFile } = require('node:fs/promises');
const { tmpdir } = require('node:os');
const path = require('node:path');
const { Readable } = require('node:stream');
const { pipeline } = require('node:stream/promises');
const { promisify } = require('node:util');

const releaseURL = 'https://api.github.com/repos/vmangos/core/releases/tags/db_latest';
const outputFile = path.join(__dirname, '..', 'MobClassicLoot.lua');
const patch = 10;
const genericMinimum = 0.001;

function addDrop(drops, item, chance, units, { exclusive = false, direct = false } = {}) {
    const previous = drops.get(item);
    if (!previous) {
        drops.set(item, { chance, units, direct });
        return;
    }
    const overlap = exclusive ? 0 : previous.chance * chance;
    previous.chance = Math.min(1, previous.chance + chance - overlap);
    previous.units += units;
    previous.direct ||= direct;
}

function ordinaryItem(row) {
    return row.chance >= 0 && row.condition === 0 && row.item > 0 && row.minimum > 0 && row.maximum >= row.minimum;
}

function resolveLoot(creatureRows, referenceRows) {
    const memo = new Map();
    const resolving = new Set();
    function resolveReference(entry, group) {
        const key = `${entry}/${group}`;
        if (memo.has(key)) return memo.get(key);
        if (resolving.has(key)) throw new Error(`Cykliczne odwołanie w tabeli Classic: ${key}.`);
        resolving.add(key);
        const drops = resolve(referenceRows.get(entry) ?? [], group);
        resolving.delete(key);
        memo.set(key, drops);
        return drops;
    }
    function resolve(rows, onlyGroup = 0) {
        const drops = new Map();
        const groups = new Map();
        for (const row of rows) {
            if (row.minimum < 0) {
                if (onlyGroup || row.condition !== 0 || row.chance <= 0 || row.maximum <= 0) continue;
                const chance = Math.min(1, row.chance / 100);
                for (const [item, ref] of resolveReference(-row.minimum, row.group)) {
                    const atLeastOne = 1 - (1 - ref.chance) ** row.maximum;
                    addDrop(drops, item, chance * atLeastOne, chance * ref.units * row.maximum);
                }
            } else if (row.group && (!onlyGroup || row.group === onlyGroup)) {
                if (!groups.has(row.group)) groups.set(row.group, []);
                groups.get(row.group).push(row);
            } else if (!onlyGroup && row.group === 0 && ordinaryItem(row) && row.chance > 0) {
                const chance = Math.min(1, row.chance / 100);
                addDrop(drops, row.item, chance, chance * (row.minimum + row.maximum) / 2, { direct: true });
            }
        }
        for (const group of groups.values()) {
            const available = group.filter(row => row.chance >= 0);
            const total = available.reduce((sum, row) => sum + row.chance, 0);
            const equal = available.filter(row => row.chance === 0).length;
            const remaining = Math.max(0, 100 - total);
            const groupDrops = new Map();
            for (const row of available) {
                if (!ordinaryItem(row)) continue;
                const chance = (row.chance ? row.chance * Math.min(1, 100 / total) : remaining / equal) / 100;
                if (chance > 0) addDrop(groupDrops, row.item, chance, chance * (row.minimum + row.maximum) / 2, { exclusive: true });
            }
            for (const [item, drop] of groupDrops) addDrop(drops, item, drop.chance, drop.units, { direct: true });
        }
        return drops;
    }
    return new Map([...creatureRows].map(([entry, rows]) => [entry, resolve(rows)]));
}

function readDatabase(databasePath) {
    const { DatabaseSync } = require('node:sqlite');
    const db = new DatabaseSync(databasePath, { readOnly: true });
    try {
        function loot(table) {
            const grouped = new Map();
            const query = db.prepare(`
                SELECT entry, item, ChanceOrQuestChance AS chance, groupid AS "group",
                    mincountOrRef AS minimum, maxcount AS maximum, condition_id AS condition
                FROM ${table}
                WHERE patch_min <= ? AND patch_max >= ?
                    AND (mincountOrRef < 0 OR item NOT IN (
                        SELECT entry FROM forbidden_items
                        WHERE (after_or_before = 0 AND patch <= ?) OR (after_or_before = 1 AND patch >= ?)
                    ))
                ORDER BY entry, item
            `);
            for (const row of query.all(patch, patch, patch, patch)) {
                if (!grouped.has(row.entry)) grouped.set(row.entry, []);
                grouped.get(row.entry).push(row);
            }
            return grouped;
        }
        const templates = db.prepare(`
            SELECT entry AS npc, loot_id AS loot
            FROM creature_template AS t
            WHERE patch = (SELECT max(patch) FROM creature_template WHERE entry = t.entry AND patch <= ?)
                AND loot_id > 0
            ORDER BY entry
        `).all(patch);
        const drops = resolveLoot(loot('creature_loot_template'), loot('reference_loot_template'));
        return new Map(templates.flatMap(({ npc, loot: id }) => drops.get(id)?.size ? [[npc, drops.get(id)]] : []));
    } finally {
        db.close();
    }
}

function formatDecimal(number, precision) {
    return number.toFixed(precision).replace(/\.?0+$/, '');
}

function renderClassicLoot(drops, source) {
    const lines = [
        '-- Wygenerowano poleceniem node tools/sync-classic-loot.cjs.',
        '-- Dane referencyjne WoW Classic 1.12 z VMaNGOS, GPL-2.0.',
        `-- Źródłowa baza SQLite: ${source}`,
        '-- https://github.com/vmangos/core/blob/development/LICENSE',
        '-- Zmiany: przeliczono szanse i średnią wielkość stosu dla zwykłego łupu; pominięto łup zależny od zadań i warunków.',
        '-- Ze wspólnych tabel uwzględniono przedmioty o szansie od 0,10% na moba.',
        'local _, A = ...',
        'A.mobClassicLootSource = "Classic 1.12 / VMaNGOS (GPL-2.0, github.com/vmangos/core). Przybliżenie dla Forever. Wspólny łup uwzględniono od 0,10% na moba."',
        'A.mobClassicLoot = {',
    ];
    let pairCount = 0;
    for (const [npc, items] of drops) {
        const entries = [];
        for (const [item, { chance, units, direct }] of [...items].sort(([left], [right]) => left - right)) {
            if (!direct && chance < genericMinimum) continue;
            const percent = formatDecimal(chance * 100, 6);
            if (Number(percent) > 0) entries.push(`${item}/${percent}/${formatDecimal(units / chance, 4)}`);
        }
        if (entries.length) lines.push(`    [${npc}] = "${entries.join(' ')}",`);
        pairCount += entries.length;
    }
    return { text: [...lines, '}', ''].join('\n'), pairCount };
}

async function fetchDatabase(directory) {
    const response = await fetch(releaseURL, { signal: AbortSignal.timeout(30_000) });
    if (!response.ok) throw new Error(`Nie można pobrać metadanych VMaNGOS (HTTP ${response.status}).`);
    const release = await response.json();
    const source = release.assets?.map(asset => asset.browser_download_url).find(url =>
        /^https:\/\/github\.com\/vmangos\/core\/releases\/download\/db_latest\/db-sqlite-[0-9a-f]+\.zip$/.test(url));
    if (!source) throw new Error('Nie znaleziono archiwum SQLite w wydaniu VMaNGOS.');
    const archive = path.join(directory, 'db.zip');
    const databasePath = path.join(directory, 'mangos.sqlite');
    const download = await fetch(source, { signal: AbortSignal.timeout(120_000) });
    if (!download.ok) throw new Error(`Nie można pobrać bazy VMaNGOS (HTTP ${download.status}).`);
    await pipeline(Readable.fromWeb(download.body), createWriteStream(archive));
    const unzip = `
        $ErrorActionPreference = 'Stop'
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [IO.Compression.ZipFile]::OpenRead($env:SZLAK_CLASSIC_ZIP)
        try {
            $entry = $archive.Entries | Where-Object { $_.Name -ceq 'mangos.sqlite' }
            if (@($entry).Count -ne 1) { throw 'Brak pojedynczej bazy mangos.sqlite.' }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $env:SZLAK_CLASSIC_DB)
        } finally { $archive.Dispose() }
    `;
    await promisify(execFile)('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', unzip], {
        env: { ...process.env, SZLAK_CLASSIC_ZIP: archive, SZLAK_CLASSIC_DB: databasePath },
        windowsHide: true,
    });
    return { databasePath, source };
}

async function syncClassicLoot(databasePath) {
    const directory = await mkdtemp(path.join(tmpdir(), 'szlak-classic-'));
    const pending = `${outputFile}.${process.pid}.tmp`;
    try {
        const snapshot = databasePath
            ? { databasePath, source: 'https://github.com/vmangos/core/releases/tag/db_latest (lokalny import)' }
            : await fetchDatabase(directory);
        const drops = readDatabase(snapshot.databasePath);
        const { text, pairCount } = renderClassicLoot(drops, snapshot.source);
        if (drops.size === 0 || pairCount === 0) throw new Error('Nie znaleziono zwykłych łupów w bazie VMaNGOS.');
        await writeFile(pending, text, { flag: 'wx' });
        await rename(pending, outputFile);
        console.log(`Classic: ${drops.size} NPC, ${pairCount} par NPC–przedmiot.`);
    } finally {
        await rm(pending, { force: true });
        await rm(path.join(directory, 'db.zip'), { force: true });
        await rm(path.join(directory, 'mangos.sqlite'), { force: true });
        await rmdir(directory);
    }
}

if (require.main === module) {
    const args = process.argv.slice(2);
    if (args.length === 0 || (args.length === 2 && args[0] === '--sqlite')) {
        syncClassicLoot(args[1]).catch(error => {
            console.error(error.message);
            process.exitCode = 1;
        });
    } else {
        console.error('Użycie: node tools/sync-classic-loot.cjs [--sqlite plik.sqlite]');
        process.exitCode = 1;
    }
}

module.exports = { resolveLoot, renderClassicLoot };

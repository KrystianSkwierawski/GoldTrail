const assert = require('node:assert/strict');
const test = require('node:test');
const { DatabaseSync } = require('node:sqlite');
const { readPopulation, renderClassicLoot, resolveLoot } = require('../tools/sync-classic-loot.cjs');

function row(item, chance, group = 0, minimum = 1, maximum = 1, condition = 0) {
    return { item, chance, group, minimum, maximum, condition };
}

function close(actual, expected) {
    assert.ok(Math.abs(actual - expected) < 1e-9, `${actual} != ${expected}`);
}

test('ordinary drops use expected stack size and skip quest and conditional rewards', () => {
    const drops = resolveLoot(new Map([[10, [
        row(100, 25, 0, 1, 3),
        row(200, -80),
        row(300, 40, 0, 1, 1, 5),
    ]]]), new Map()).get(10);
    assert.equal(drops.size, 1);
    close(drops.get(100).chance, 0.25);
    close(drops.get(100).units / drops.get(100).chance, 2);
});

test('reference gate is rolled once and repeated draws are conditional on passing that gate', () => {
    const tables = new Map([[20, [row(101, 20, 2, 2, 2), row(102, 0, 2), row(103, 100, 3)]]]);
    const drops = resolveLoot(new Map([[10, [row(0, 50, 2, -20, 2)]]]), tables).get(10);
    close(drops.get(101).chance, 0.5 * (1 - 0.8 ** 2));
    close(drops.get(101).units, 0.4);
    close(drops.get(102).chance, 0.5 * (1 - 0.2 ** 2));
    assert.ok(!drops.has(103));
});

test('compact output preserves rare direct drops and filters tiny shared drops', () => {
    const tables = new Map([[20, [row(102, 0.02), row(103, 15)]]]);
    const drops = resolveLoot(new Map([[10, [row(101, 0.02), row(0, 100, 0, -20)]]]), tables);
    const { text, pairCount } = renderClassicLoot(drops, 'fixture');
    assert.equal(pairCount, 2);
    assert.match(text, /\[10\] = "101\/0\.02\/1 103\/15\/1"/);
    assert.match(text, /GPL-2\.0/);
});

test('outdoor population counts physical slots and detects alternatives, pools, events and patrols', t => {
    const db = new DatabaseSync(':memory:');
    t.after(() => db.close());
    db.exec(`
        CREATE TABLE creature(guid, id, id2 DEFAULT 0, id3 DEFAULT 0, id4 DEFAULT 0, id5 DEFAULT 0,
            map DEFAULT 1, spawntimesecsmin DEFAULT 240, spawntimesecsmax DEFAULT 300,
            movement_type DEFAULT 1, spawn_flags DEFAULT 0, patch_min DEFAULT 0, patch_max DEFAULT 10);
        CREATE TABLE pool_creature(guid, patch_min, patch_max);
        CREATE TABLE pool_creature_template(id, patch_min, patch_max);
        CREATE TABLE game_event_creature(guid);
        CREATE TABLE game_event_creature_data(guid, entry_id);
        CREATE TABLE creature_linking(guid);
        CREATE TABLE creature_linking_template(entry, map);
        INSERT INTO creature(guid, id) VALUES(1,100), (2,100), (6,103), (7,104), (8,105);
        INSERT INTO creature(guid, id, id2, id3) VALUES(3,101,102,102);
        INSERT INTO creature(guid, id, movement_type, spawntimesecsmax) VALUES(4,100,2,600);
        INSERT INTO creature(guid, id, map) VALUES(5,100,30);
        INSERT INTO creature(guid, id, patch_min) VALUES(9,200,11);
        INSERT INTO pool_creature VALUES(6,0,10), (1,0,4);
        INSERT INTO pool_creature_template VALUES(104,0,10);
        INSERT INTO game_event_creature VALUES(8);
    `);
    const data = readPopulation(db, 10);
    assert.deepEqual(data.get(100), {slots: 3, seconds: 600, restricted: false, patrol: true});
    for (const id of [101, 102, 103, 104, 105]) {
        assert.deepEqual(data.get(id), {slots: 1, seconds: 300, restricted: true, patrol: false});
    }
    assert.ok(!data.has(200));
});

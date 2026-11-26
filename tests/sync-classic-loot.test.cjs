const assert = require('node:assert/strict');
const test = require('node:test');
const { renderClassicLoot, resolveLoot } = require('../tools/sync-classic-loot.cjs');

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

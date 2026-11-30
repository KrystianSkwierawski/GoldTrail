const assert = require('node:assert/strict');
const test = require('node:test');
const { collectSnapshots, render } = require('../tools/sync-recipe-sources.cjs');

function trainer(name, services, mapID) {
    return { name, trainerType: 2, services, positions: mapID ? [{ uiMap: mapID }] : [] };
}

function recipe(spellId, skillRank, level = 0, overrides = {}) {
    return { spellId, skill: 'Tailoring', skillRank, level, category: 'Bags', ...overrides };
}

test('keeps observed offers by recipe and trainer, updates requirements and retains missing observations', () => {
    const data = collectSnapshots([
        {
            trainers: {
                12: trainer('First', { 123: recipe(123, 40, 12), 124: recipe(124, 60) }, 1429),
                13: trainer('Second', { 123: recipe(123, 40) }, 1454),
            },
            npcs: { 12: { side: 'Alliance' }, 13: { side: 'Horde' } },
        },
        {
            trainers: { 12: trainer('First', { 123: recipe(123, 45) }) },
            npcs: {},
        },
    ]);
    assert.deepEqual([...data.recipes.get(123)], [
        [12, { skill: 197, rank: 45, level: 12 }],
        [13, { skill: 197, rank: 40, level: undefined }],
    ]);
    assert.equal(data.recipes.get(124).get(12).rank, 60);
    assert.deepEqual(data.trainers.get(12), { name: 'First', mapID: 1429, side: 'Alliance' });
});

test('filters rank spells and class trainers and emits escaped, ordered Lua recipe sources', () => {
    const name = 'Ткач "Seam"\\\n';
    const data = collectSnapshots([
        {
            trainers: {
                9: trainer(name, {
                    125: recipe(125, 50, 0, { step: true }),
                    124: recipe(124, 50, 0, { profession: true }),
                    123: recipe(123, 50, 0, { category: undefined }),
                    122: recipe(122, 11, 0, { skill: '요리' }),
                }),
                4: { ...trainer('Class trainer', { 121: recipe(121, 55) }), trainerType: 0 },
            },
            npcs: { 9: { side: 'Horde' } },
        },
        {
            trainers: { 9: trainer(name, { 120: recipe(120, 10) }, 1454) },
            npcs: { 9: { side: 'Alliance' } },
        },
    ]);
    assert.deepEqual([...data.recipes.keys()], [122, 120]);
    const lua = render(data);
    assert.ok(lua.includes('name = "Ткач \\"Seam\\"\\\\\\n", mapID = 1454'));
    assert.ok(!lua.includes('side = "'));
    assert.ok(lua.includes('[122] = {offer(9, 185, 11)},'));
    assert.ok(lua.indexOf('[120] =') < lua.indexOf('[122] ='));
    assert.ok(!lua.includes('Class trainer'));
});

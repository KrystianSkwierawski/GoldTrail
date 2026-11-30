const { createHash } = require('node:crypto');
const { once } = require('node:events');
const { createServer } = require('node:net');
const { setTimeout: delay } = require('node:timers/promises');

async function snapshotLock(target, name, wait) {
    const windows = process.platform === 'win32';
    const key = createHash('sha256').update(windows ? target.toLowerCase() : target).digest('hex');
    // The OS releases these endpoints even if the writer is forcibly terminated.
    let address;
    if (windows) address = `\\\\.\\pipe\\goldtrail-${name}-${key}`;
    else if (process.platform === 'linux') address = `\0goldtrail-${name}-${key}`;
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

async function withSnapshotLock(target, name, publish, wait = delay) {
    const lock = await snapshotLock(target, name, wait);
    try {
        return await publish();
    } finally {
        const closed = once(lock, 'close');
        lock.close();
        await closed;
    }
}

module.exports = { withSnapshotLock };

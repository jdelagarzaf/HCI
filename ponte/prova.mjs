// node ponte/prova.mjs: what the bridge accepts, refuses and counts.
import assert from 'node:assert';
import ponte, { pulisci } from './_worker.js';
const u = c => [{ role: 'user', content: c }], foto = url => u([{ type: 'text', text: 'x' }, { type: 'image_url', image_url: { url } }]);
assert(pulisci(u('ciao')) && pulisci(foto('data:image/jpeg;base64,AAAA')));
for (const no of [null, [], u(''), u('x'.repeat(14000)), foto('https://example.com/a.jpg'), [...u('a'), ...u('b'), ...u('c')], [{ role: 'tool', content: 'x' }]]) assert.equal(pulisci(no), null);
const n = {}, env = { SALE: 's', AI: { run: async () => ({ choices: [{ message: { content: 'ok' } }] }) }, DB: { prepare: () => ({ bind: (g, c) => ({ first: async () => ({ n: n[c] = (n[c] || 0) + 1 }), run: async () => { } }) }) } };
const chiama = (ip, origin = 'https://jdelagarzaf.github.io', body = JSON.stringify({ messages: u('ciao') })) => ponte.fetch(new Request('https://x/v1/chat/completions', { method: 'POST', headers: { Origin: origin, 'CF-Connecting-IP': ip }, body }), env, { waitUntil() { } }).then(r => r.status);
assert.equal(await chiama('1', 'https://evil.example'), 403); assert.equal(await chiama('1', 'https://jdelagarzaf.github.io.evil.example'), 403); assert.equal(await chiama('1', undefined, '{'), 400);
for (let i = 0; i < 150; i++) assert.equal(await chiama('1'), 200);
assert.equal(await chiama('1'), 429); assert.equal(await chiama('2'), 200);
for (let i = 0; i < 400; i++) await chiama('ip' + i);
assert.equal(await chiama('nuovo'), 429);
console.log('ponte ok');

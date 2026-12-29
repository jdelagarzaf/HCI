// node ponte/prova.mjs: what the bridge accepts, refuses and counts.
import assert from 'node:assert';
import ponte, { modulo, pulisci } from './_worker.js';
const u = c => [{ role: 'user', content: c }], foto = url => u([{ type: 'text', text: 'x' }, { type: 'image_url', image_url: { url } }]);
assert(pulisci(u('ciao')) && pulisci(foto('data:image/jpeg;base64,AAAA')));
for (const no of [null, [], u(''), u('x'.repeat(14000)), foto('https://example.com/a.jpg'), [...u('a'), ...u('b'), ...u('c')], [{ role: 'tool', content: 'x' }]]) assert.equal(pulisci(no), null);
const n = {}, env = { SALE: 's', PASSWORD: 'prova', AI: { run: async () => ({ choices: [{ message: { content: 'ok' } }], usage: { prompt_tokens: 1000, completion_tokens: 100 } }) }, DB: { prepare: () => ({ bind: (g, c, q) => ({ first: async () => ({ n: n[c] = (n[c] || 0) + q }), run: async () => { }, all: async () => ({ results: Object.entries(n).map(([chi, n]) => ({ giorno: chi === 'ritagli' ? c : new Date().toISOString().slice(0, 10), chi, n })) }) }) }) }, ASSETS: { fetch: async () => new Response('pagina') } };
const chiama = (ip, origin = 'https://jdelagarzaf.github.io', body = JSON.stringify({ messages: u('ciao') })) => ponte.fetch(new Request('https://x/v1/chat/completions', { method: 'POST', headers: { Origin: origin, 'CF-Connecting-IP': ip }, body }), env, { waitUntil() { } }).then(r => r.status);
assert.equal(await chiama('1', 'https://evil.example'), 403); assert.equal(await chiama('1', 'https://jdelagarzaf.github.io.evil.example'), 403); assert.equal(await chiama('1', undefined, '{'), 400);
for (let i = 0; i < 150; i++) assert.equal(await chiama('1'), 200);
assert.equal(await chiama('1'), 429); assert.equal(await chiama('2'), 200);
for (let i = 0; i < 400; i++) await chiama('ip' + i);
assert.equal(await chiama('nuovo'), 429);
const jpg = new Uint8Array([0xff, 0xd8, 0xff, 0]);
assert(modulo('scarpe', jpg).get('prompt').includes('same side') && modulo('gonna', jpg).get('prompt').includes('a skirt') && modulo('pantaloni', jpg, true).get('prompt').includes('denim jeans') && modulo('gonna', jpg, true).get('prompt').includes('denim skirt'));
for (const [t, f] of [['drago', jpg], ['constructor', jpg], [null, jpg], ['gonna', new Uint8Array(9)], ['gonna', new Uint8Array(0)]]) assert.equal(modulo(t, f), null);
env.AI.run = async () => ({ image: btoa('ciao') });
const stira = (ip, tipo = 'gonna', origin = 'https://jdelagarzaf.github.io') => ponte.fetch(new Request('https://x/v1/stira?tipo=' + tipo, { method: 'POST', headers: { Origin: origin, 'CF-Connecting-IP': ip }, body: jpg }), env, { waitUntil() { } });
assert.equal((await stira('a', 'gonna', 'https://evil.example')).status, 403); assert.equal((await stira('a', 'drago')).status, 400);
const ok = await stira('a'); assert.equal(ok.status, 200); assert.equal(await ok.text(), 'ciao');
for (let i = 1; i < 25; i++) assert.equal((await stira('a')).status, 200);
assert.equal((await stira('a')).status, 429); for (let i = 0; i < 15; i++) assert.equal((await stira('b' + i)).status, 200);
assert.equal((await stira('c')).status, 429);
// 450 texts of 12 credits and 40 photos of 107; the page gets totals only, never a network's row.
n.ritagli = 28; assert.equal(n.neuroni, 450 * 12 + 40 * 107);
const get = (p, pw = 'prova') => ponte.fetch(new Request('https://x' + p, { headers: { Authorization: 'Bearer ' + pw } }), env, { waitUntil() { } }), t = await (await get('/uso')).json();
assert.deepEqual([t.crediti, t.richieste, t.ritagli], [{ usati: 9680, tetto: 10000 }, { usati: 450, tetto: 450 }, { usati: 28, tetto: 5000 }]); assert.deepEqual(t.foto, { usati: 40, tetto: 40, costo: 107 });
for (const no of ['', 'undefined', 'sbagliata']) assert.equal((await get('/uso', no)).status, 401);
const libero = await (await ponte.fetch(new Request('https://x/uso'), env, { waitUntil() { } })).json(); assert.deepEqual(libero, t); // the app reads it without a password
const pw = env.PASSWORD; delete env.PASSWORD; assert.equal((await get('/uso', 'undefined')).status, 401); env.PASSWORD = pw;
assert.equal(t.giorni.length, 7); assert.equal(t.giorni[6].crediti, 9680); assert.equal(await (await get('/')).text(), 'pagina'); assert.equal((await get('/v1/stira')).status, 403);
console.log('ponte ok');

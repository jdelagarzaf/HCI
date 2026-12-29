// node ritaglio/prova.mjs: what the cutout accepts and refuses. With an address it tries the real one:
// node ritaglio/prova.mjs https://relook-ritaglio.NOME.workers.dev foto.jpg   -> writes foto.jpg.webp
import assert from 'node:assert'; import fs from 'node:fs';
const [,, url, file] = process.argv, SITO = 'https://jdelagarzaf.github.io';
if (url) {
  const t = Date.now(), r = await fetch(url, { method: 'POST', headers: { Origin: SITO }, body: fs.readFileSync(file) });
  if (r.ok) fs.writeFileSync(file + '.webp', Buffer.from(await r.arrayBuffer()));
  console.log(r.status, r.ok ? `${file}.webp in ${Date.now() - t} ms` : 'non riuscito'); process.exit(r.ok ? 0 : 1);
}
const { default: w } = await import('./worker.js');
let liberi = 6, rotto = false; const visto = [];
let contati = 0;
const env = { DB: { prepare: () => ({ bind: () => ({ run: async () => { contati++; } }) }) }, LIMITE: { limit: async () => ({ success: liberi-- > 0 }) }, IMAGES: { input: () => ({ transform: t => (visto.push(t), { output: async () => { if (rotto) throw new Error('quota'); return { image: () => new Blob(['ok']).stream() }; } }) }) } };
const jpg = new Uint8Array([255, 216, 255, 224]), chiama = async (body = jpg, origin = SITO) => (await w.fetch(new Request('https://x/', { method: 'POST', headers: { Origin: origin }, body }), env, { waitUntil() { } })).status;
assert.equal(await chiama(jpg, 'https://evil.example'), 403); assert.equal(await chiama(jpg, SITO + '.evil.example'), 403);
assert.equal(await chiama(), 200); assert.deepEqual(visto, [{ segment: 'foreground' }]);
assert.equal(await chiama('<html>'), 400); assert.equal(await chiama(new Uint8Array(1500001)), 413);
rotto = true; assert.equal(await chiama(), 503); rotto = false;
liberi = 0; assert.equal(await chiama(), 429);
assert.equal(contati, 1); // only the successful one
console.log('ritaglio ok');

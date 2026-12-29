// Always-on AI bridge for Relook: Cloudflare Pages + Workers AI. No key exists, so none can leak.
// The Origin check only stops other sites' pages (a script can fake it): the daily limits in D1 are what protects the free quota.
const MODELLO = '@cf/google/gemma-4-26b-a4b-it'; // reads text and photos
const TETTO = 450, PERSONA = 150; // requests per day: everybody, one network address (a classroom shares one)
// Garment photos made tidy (straight, ironed, sharp). About 110 of the 10,000 free neurons each, shared with the model above: hence the low limits.
const PITTORE = '@cf/black-forest-labs/flux-2-klein-4b', STIRA = 40, STIRA_PERSONA = 25;
// Free neurons of the whole account, reset at 00:00 UTC. Cost of the text model per token (Cloudflare's price list) and of one photo (measured on 50).
const NEURONI = 10000, INGRESSO = 9091 / 1e6, USCITA = 27273 / 1e6, FOTO = 107;
const TOTALI = "('tutti', 'stira', 'neuroni', 'ritagli')"; // rows without any network address: kept, and shown on the usage page
const CAPI = { giacca: 'jacket', cappotto: 'coat', pantaloni: 'pair of trousers', jeans: 'pair of denim jeans, with visible denim weave, seams and rivets', gonna: 'skirt', 't-shirt': 'top', maglione: 'sweater', felpa: 'hoodie or sweatshirt', scarpe: 'shoe', borsa: 'bag', cappello: 'hat', abito: 'dress', camicia: 'shirt' };
const ORIGINI = /^(https:\/\/jdelagarzaf\.github\.io|http:\/\/(localhost|127\.0\.0\.1)(:\d+)?)$/;

/** Only what the app sends: 1-2 short messages, at most one small photo inside the request. Returns null for anything else. */
export function pulisci(messages) {
  if (!Array.isArray(messages) || !messages.length || messages.length > 2) return null;
  let testo = 0, foto = 0; const out = [];
  for (const m of messages) {
    if (m?.role !== 'system' && m?.role !== 'user') return null;
    if (typeof m.content === 'string') { testo += m.content.length; out.push({ role: m.role, content: m.content }); continue; }
    if (!Array.isArray(m.content) || m.content.length > 2) return null;
    const parti = [];
    for (const p of m.content) {
      const u = p?.image_url?.url;
      if (p?.type === 'text' && typeof p.text === 'string') { testo += p.text.length; parti.push({ type: 'text', text: p.text }); }
      else if (p?.type === 'image_url' && typeof u === 'string' && /^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/.test(u) && u.length < 400000) { foto++; parti.push({ type: 'image_url', image_url: { url: u } }); }
      else return null;
    }
    out.push({ role: m.role, content: parti });
  }
  return testo && testo < 14000 && foto < 2 ? out : null;
}

/** The request is written here, never by the caller: this must not become a free image generator. Null = not a known garment or not a small JPEG. */
export function modulo(tipo, foto, denim) {
  if (!Object.hasOwn(CAPI, tipo) || !foto?.length || foto.length > 300000 || foto[0] !== 0xff || foto[1] !== 0xd8) return null;
  const f = new FormData();
  f.append('prompt', `Edit this photo of a ${denim ? tipo === 'pantaloni' ? CAPI.jeans : 'denim ' + CAPI[tipo] : CAPI[tipo]}. Straighten it upright, smooth out the wrinkles and creases, and make it sharp, as a clean catalog product photo ${tipo === 'scarpe' ? 'seen from the same side as in the photo' : 'seen from the front'} on a pure white background, without shadows. Keep the fabric: denim stays denim, knit stays knit, leather stays leather. It must remain the very same item: same type, silhouette, length, pattern, material and details, and exactly the same color shade as in the photo. Do not add or remove anything.`);
  f.append('input_image_0', new Blob([foto], { type: 'image/jpeg' }), 'capo.jpg'); f.append('width', '1024'); f.append('height', '1024');
  return f;
}

async function conta(db, giorno, chi, quanti = 1) {
  return (await db.prepare('INSERT INTO usi (giorno, chi, n) VALUES (?1, ?2, ?3) ON CONFLICT (giorno, chi) DO UPDATE SET n = n + ?3 RETURNING n').bind(giorno, chi, quanti).first()).n;
}

/** Totals for the usage page (index.html): today, this month's cutouts, the last 7 days. */
async function uso(db) {
  const giorni = Array.from({ length: 7 }, (_, i) => new Date(Date.now() - (6 - i) * 864e5).toISOString().slice(0, 10)), oggi = giorni[6], mese = oggi.slice(0, 7);
  const { results } = await db.prepare(`SELECT giorno, chi, n FROM usi WHERE (giorno >= ?1 OR giorno = ?2) AND chi IN ${TOTALI}`).bind(giorni[0], mese).all();
  const n = (g, c) => results.find(r => r.giorno === g && r.chi === c)?.n ?? 0, riga = (usati, tetto) => ({ usati: Math.min(usati, tetto), tetto }); // refused requests are counted too
  return { crediti: riga(n(oggi, 'neuroni'), NEURONI), richieste: riga(n(oggi, 'tutti'), TETTO), foto: { ...riga(n(oggi, 'stira'), STIRA), costo: FOTO }, ritagli: riga(n(mese, 'ritagli'), 5000), giorni: giorni.map(g => ({ giorno: g, crediti: n(g, 'neuroni') })) };
}

export default {
  async fetch(req, env, ctx) {
    if (req.method === 'GET') { // totals only, open to all because the app shows them; a wrong password from the usage page is still refused
      const p = new URL(req.url).pathname;
      if (p === '/') return env.ASSETS.fetch(req);
      const pw = req.headers.get('Authorization');
      if (p === '/uso' && pw != null && (!env.PASSWORD || pw !== 'Bearer ' + env.PASSWORD)) return new Response(null, { status: 401 });
      if (p === '/uso') try { return Response.json(await uso(env.DB), { headers: { 'Cache-Control': 'no-store', 'Access-Control-Allow-Origin': '*' } }); } catch (e) { console.error(e); return new Response(null, { status: 503 }); }
    }
    const o = req.headers.get('Origin') || '';
    if (!ORIGINI.test(o)) return new Response(null, { status: 403 });
    const h = { 'Access-Control-Allow-Origin': o, 'Access-Control-Allow-Headers': 'authorization, content-type', 'Access-Control-Max-Age': '86400', Vary: 'Origin', 'Content-Type': 'application/json' };
    const manda = (status, corpo = null) => new Response(corpo && JSON.stringify(corpo), { status, headers: h });
    if (req.method === 'OPTIONS') return manda(204);
    const url = new URL(req.url), stira = url.pathname === '/v1/stira';
    if (req.method !== 'POST' || !(stira || url.pathname === '/v1/chat/completions')) return manda(404);
    if (+(req.headers.get('Content-Length') || 0) > 500000) return manda(413);
    let messages, form; try { if (stira) form = modulo(url.searchParams.get('tipo'), new Uint8Array(await req.arrayBuffer()), url.searchParams.has('denim')); else messages = pulisci(JSON.parse(await req.text()).messages); } catch { }
    if (!messages && !form) return manda(400);
    try {
      const giorno = new Date().toISOString().slice(0, 10);
      // The address is stored only as a hash that changes every day, and yesterday's are deleted.
      const chi = [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(giorno + env.SALE + req.headers.get('CF-Connecting-IP'))))].slice(0, 12).map(b => b.toString(16).padStart(2, '0')).join('');
      if (stira) {
        if (await conta(env.DB, giorno, 's' + chi) > STIRA_PERSONA || await conta(env.DB, giorno, 'stira') > STIRA) return manda(429);
        const c = new Response(form), x = await env.AI.run(PITTORE, { multipart: { body: c.body, contentType: c.headers.get('content-type') } });
        if (typeof x?.image === 'string') ctx.waitUntil(conta(env.DB, giorno, 'neuroni', FOTO));
        return typeof x?.image === 'string' ? new Response(Uint8Array.from(atob(x.image), c => c.charCodeAt(0)), { headers: { ...h, 'Content-Type': x.image.startsWith('iVBOR') ? 'image/png' : 'image/jpeg', 'Cache-Control': 'no-store' } }) : manda(502);
      }
      if (await conta(env.DB, giorno, chi) > PERSONA) return manda(429);
      const tot = await conta(env.DB, giorno, 'tutti'); if (tot > TETTO) return manda(429);
      if (tot === 1) ctx.waitUntil(env.DB.prepare(`DELETE FROM usi WHERE giorno < ? AND chi NOT IN ${TOTALI}`).bind(giorno).run());
      const r = await env.AI.run(MODELLO, { messages, max_tokens: 700, temperature: .3, chat_template_kwargs: { enable_thinking: false } });
      ctx.waitUntil(conta(env.DB, giorno, 'neuroni', Math.ceil((r?.usage?.prompt_tokens ?? 770) * INGRESSO + (r?.usage?.completion_tokens ?? 64) * USCITA)));
      const content = r?.choices?.[0]?.message?.content ?? r?.response;
      return typeof content === 'string' ? manda(200, { choices: [{ message: { role: 'assistant', content } }] }) : manda(502);
    } catch (e) { console.error(e); return manda(503); }
  },
};

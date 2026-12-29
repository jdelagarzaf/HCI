// Cuts a garment out of its photo: Cloudflare Images runs BiRefNet, far better than what a phone can hold. Free plan, no key.
// It lives apart from ponte/ because Pages has no Images binding. Any answer but 200 means "use the cutout on the device".
const ORIGINI = /^(https:\/\/jdelagarzaf\.github\.io|http:\/\/(localhost|127\.0\.0\.1)(:\d+)?)$/;
const MAX = 1500000; // the app sends JPEGs of 1024 px, well below this

export default {
  async fetch(req, env, ctx) {
    const o = req.headers.get('Origin') || '';
    if (!ORIGINI.test(o)) return new Response(null, { status: 403 });
    const h = { 'Access-Control-Allow-Origin': o, 'Access-Control-Allow-Headers': 'content-type', 'Access-Control-Max-Age': '86400', 'Cache-Control': 'no-store', Vary: 'Origin' };
    const no = status => new Response(null, { status, headers: h });
    if (req.method === 'OPTIONS') return no(204);
    if (req.method !== 'POST') return no(404);
    if (+(req.headers.get('Content-Length') || 0) > MAX) return no(413);
    try {
      if (!(await env.LIMITE.limit({ key: req.headers.get('CF-Connecting-IP') || '' })).success) return no(429);
      const foto = new Uint8Array(await req.arrayBuffer());
      if (foto.length > MAX) return no(413);
      if (foto[0] !== 0xff || foto[1] !== 0xd8 || foto[2] !== 0xff) return no(400); // JPEG only
      const r = await env.IMAGES.input(new Blob([foto]).stream()).transform({ segment: 'foreground' }).output({ format: 'image/webp' });
      // This month's total for the usage page of ponte/. It must never stop a cutout.
      if (env.DB) ctx.waitUntil(env.DB.prepare("INSERT INTO usi (giorno, chi, n) VALUES (?1, 'ritagli', 1) ON CONFLICT (giorno, chi) DO UPDATE SET n = n + 1").bind(new Date().toISOString().slice(0, 7)).run().catch(e => console.error(e)));
      return new Response(r.image(), { headers: { ...h, 'Content-Type': 'image/webp' } });
    } catch (e) { console.error(e); return no(503); } // monthly quota over, too
  },
};

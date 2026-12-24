// Browser side of the Relook app: camera, on-device vision, storage, sharing.
// Dart calls everything through relook(name, jsonArgs) -> Promise<string>.
(() => {
const q = new URLSearchParams(location.search), SIM = q.has('sim'), AI = new URL('ai/', document.baseURI).href;
const load = src => new Promise((ok, ko) => { const i = new Image(); i.onload = () => ok(i); i.onerror = ko; i.src = src; });
const cv = (w, h) => Object.assign(document.createElement('canvas'), { width: Math.round(w), height: Math.round(h) });
const fit = (img, max) => { const w = img.videoWidth || img.naturalWidth || img.width, h = img.videoHeight || img.naturalHeight || img.height, k = Math.min(1, max / Math.max(w, h)); const c = cv(w * k, h * k); c.getContext('2d', { willReadFrequently: true }).drawImage(img, 0, 0, c.width, c.height); return c; };
const timeout = (p, ms) => Promise.race([p, new Promise((_, ko) => setTimeout(() => ko(new Error('timeout')), ms))]);

// ---------- vision models (self-hosted, run on the device: photos never leave it)
let vis; const vision = () => vis ||= import(AI + 'vision_bundle.mjs').then(async m => ({ m, f: { wasmLoaderPath: AI + 'vision_wasm_internal.js', wasmBinaryPath: AI + 'vision_wasm_internal.wasm' } })).catch(e => { vis = null; throw e; });
const once = {}; const model = (k, mk) => once[k] ||= vision().then(mk).catch(e => { delete once[k]; throw e; });
const classifier = () => model('cls', ({ m, f }) => m.ImageClassifier.createFromOptions(f, { baseOptions: { modelAssetPath: AI + 'cls.tflite' }, maxResults: 12, runningMode: 'IMAGE' }));
const segmenter = () => model('seg', ({ m, f }) => m.InteractiveSegmenter.createFromOptions(f, { baseOptions: { modelAssetPath: AI + 'seg.tflite' }, outputCategoryMask: false, outputConfidenceMasks: true }));
const poser = () => model('pose', ({ m, f }) => m.PoseLandmarker.createFromOptions(f, { baseOptions: { modelAssetPath: AI + 'pose.task', delegate: 'GPU' }, runningMode: 'VIDEO', numPoses: 1 }));

// 0 Giacche 1 Pantaloni/Gonne 2 T-shirt/Top 3 Maglioni 4 Calzature 5 Borse/accessori 6 Vestiti 7 Camicie
const LAB = [[/trench|fur coat|suit|cloak|poncho|abaya|lab coat|bulletproof/i, 0], [/jean|miniskirt|hoopskirt|overskirt|sarong|trunks/i, 1], [/jersey|t-shirt|maillot|brassiere|bikini/i, 2], [/cardigan|sweatshirt|wool/i, 3], [/shoe|loafer|clog|sandal|boot|sock/i, 4], [/purse|backpack|mailbag|sunglass|hat|bonnet|sombrero|cap\b|wallet|umbrella|scarf|stole|buckle|bow tie|tie/i, 5], [/gown|dress|vestment|kimono/i, 6], [/pajama|shirt/i, 7]];

/** Background = everything reachable from the border with a smooth colour change. */
function flood(c, tol = 26) {
  const { width: w, height: h } = c, d = c.getContext('2d').getImageData(0, 0, w, h).data, bg = new Uint8Array(w * h), st = [];
  const near = (i, j, t) => { const r = d[i * 4] - d[j * 4], g = d[i * 4 + 1] - d[j * 4 + 1], b = d[i * 4 + 2] - d[j * 4 + 2]; return r * r + g * g + b * b < t * t; };
  let r = 0, g = 0, b = 0, n = 0; const ed = [];
  for (let x = 0; x < w; x += 2) ed.push(x, (h - 1) * w + x); for (let y = 0; y < h; y += 2) ed.push(y * w, y * w + w - 1);
  for (const i of ed) { r += d[i * 4]; g += d[i * 4 + 1]; b += d[i * 4 + 2]; n++; } r /= n; g /= n; b /= n;
  const isB = i => (d[i * 4] - r) ** 2 + (d[i * 4 + 1] - g) ** 2 + (d[i * 4 + 2] - b) ** 2 < 75 * 75;
  for (const i of ed) if (!bg[i] && isB(i)) { bg[i] = 1; st.push(i); }
  while (st.length) { const i = st.pop(), x = i % w; for (const j of [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]) if (j >= 0 && j < w * h && !bg[j] && near(i, j, tol) && isB(j)) { bg[j] = 1; st.push(j); } }
  return bg.map(v => v ? 0 : 255);
}
function parts(m, w, h) { // connected foreground blobs, biggest first
  const seen = new Uint8Array(w * h), out = [];
  for (let s = 0; s < w * h; s++) if (m[s] && !seen[s]) { const px = [s]; seen[s] = 1; let x0 = w, x1 = 0, y0 = h, y1 = 0;
    for (let k = 0; k < px.length; k++) { const i = px[k], x = i % w, y = i / w | 0; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; for (const j of [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]) if (j >= 0 && j < w * h && m[j] && !seen[j]) { seen[j] = 1; px.push(j); } }
    if (px.length > w * h * .008) out.push({ px, x0, x1, y0, y1 }); }
  return out.sort((a, b) => b.px.length - a.px.length);
}
function cut(c, alpha) { // apply alpha with a soft 1px edge, crop to content
  const { width: w, height: h } = c, o = cv(w, h), g = o.getContext('2d', { willReadFrequently: true }); g.drawImage(c, 0, 0); const im = g.getImageData(0, 0, w, h); let x0 = w, x1 = 0, y0 = h, y1 = 0, n = 0;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const i = y * w + x; let a = alpha[i]; if (a) { const e = Math.min(x ? alpha[i - 1] : 0, x < w - 1 ? alpha[i + 1] : 0, y ? alpha[i - w] : 0, y < h - 1 ? alpha[i + w] : 0); a = (a + e) / 2; } im.data[i * 4 + 3] = a; if (a > 60) { n++; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; } }
  if (x1 <= x0 || y1 <= y0) return null; g.putImageData(im, 0, 0); const r = cv(x1 - x0 + 1, y1 - y0 + 1); r.getContext('2d', { willReadFrequently: true }).drawImage(o, -x0, -y0); r.cover = n / (w * h); return r;
}
const NOMI = [['nero', 24, 24, 26], ['antracite', 62, 64, 68], ['grigio', 140, 142, 146], ['bianco', 242, 242, 242], ['panna', 236, 226, 206], ['beige', 205, 184, 152], ['cammello', 184, 134, 84], ['marrone', 104, 70, 48], ['bordeaux', 104, 24, 48], ['rosso', 196, 32, 40], ['arancione', 236, 126, 36], ['giallo', 246, 212, 74], ['verde', 40, 140, 78], ['verde oliva', 98, 104, 62], ['verde lime', 154, 196, 60], ['celeste', 160, 194, 230], ['blu', 32, 84, 184], ['navy', 26, 34, 62], ['denim', 84, 118, 156], ['lilla', 186, 160, 222], ['viola', 112, 60, 146], ['rosa', 240, 160, 180], ['fucsia', 222, 40, 128]];
const nomeCol = (r, g, b) => NOMI.map(([n, x, y, z]) => [n, (r - x) ** 2 * .9 + (g - y) ** 2 * 1.2 + (b - z) ** 2 * .9]).sort((a, b) => a[1] - b[1])[0][0];
function colore(c) { // most common colour bucket of the garment
  const s = fit(c, 96), d = s.getContext('2d').getImageData(0, 0, s.width, s.height).data, H = {};
  for (let i = 0; i < d.length; i += 4) if (d[i + 3] > 200) { const k = (d[i] >> 5) * 64 + (d[i + 1] >> 5) * 8 + (d[i + 2] >> 5), e = H[k] ||= [0, 0, 0, 0]; e[0]++; e[1] += d[i]; e[2] += d[i + 1]; e[3] += d[i + 2]; }
  const t = Object.values(H).sort((a, b) => b[0] - a[0])[0] || [1, 128, 128, 128], [r, g, b] = [t[1] / t[0], t[2] / t[0], t[3] / t[0]].map(Math.round);
  return { hex: [r, g, b].map(v => v.toString(16).padStart(2, '0')).join(''), col: nomeCol(r, g, b) };
}
function forma(c) { // silhouette fallback when the classifier is unsure
  const s = fit(c, 80), { width: w, height: h } = s, d = s.getContext('2d').getImageData(0, 0, w, h).data, on = (x, y) => d[(y * w + x) * 4 + 3] > 120, row = f => { const y = Math.min(h - 1, h * f | 0); let n = 0, gaps = 0, was = false; for (let x = 0; x < w; x++) { const o = on(x, y); if (o) { n++; if (!was) gaps++; } was = o; } return { n: n / w, seg: gaps }; };
  const ar = h / w, low = row(.85), top = row(.3), mid = row(.6);
  if (ar < .72) return 4; if (ar > 1.35 && low.seg >= 2 && top.seg === 1) return 1; if (ar > 1.75) return low.n > .55 ? 6 : 1; if (ar > 1.35 && low.n > top.n) return 6; return top.n > mid.n ? 2 : 3;
}
async function classify(c) {
  const flat = cv(224, 224), g = flat.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, 224, 224); const k = 200 / Math.max(c.width, c.height); g.drawImage(c, 112 - c.width * k / 2, 112 - c.height * k / 2, c.width * k, c.height * k);
  const sc = Array(8).fill(0); let label = '', ai = false;
  try { const r = (await timeout(classifier(), 25000)).classify(flat); ai = true; for (const { categoryName: n, score } of r.classifications[0].categories) { const l = LAB.find(([re]) => re.test(n)); if (l) { sc[l[1]] += score; label ||= n; } } } catch (e) { console.warn('classifier', e); }
  const f = forma(c); sc[f] += .12; const best = sc.indexOf(Math.max(...sc)); return { cat: best, conf: sc[best], label, ai };
}
async function analyze(src, multi) {
  const img = await load(src), c = fit(img, 640), { width: w, height: h } = c; let cuts = [];
  if (!multi) try { // tap-to-segment model, tapped at the centre of the frame
    const s = await timeout(segmenter(), 25000), r = s.segment(c, { keypoint: { x: .5, y: .5 } }), mk = r.confidenceMasks[r.confidenceMasks.length - 1], f = mk.getAsFloat32Array(), a = new Uint8Array(w * h);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const v = f[(y * mk.height / h | 0) * mk.width + (x * mk.width / w | 0)]; a[y * w + x] = v > .5 ? 255 : v > .25 ? (v - .25) * 1020 : 0; }
    r.close(); const k = cut(c, a); if (k && k.cover > .03 && k.cover < .93) { k.bg = true; cuts = [k]; }
  } catch (e) { console.warn('segmenter', e); }
  if (!cuts.length) { const m = flood(c), P = parts(m, w, h); for (const p of multi ? P.slice(0, 8) : P.slice(0, 1)) { const a = new Uint8Array(w * h); for (const i of p.px) a[i] = 255; const k = cut(c, a); if (k && k.cover < .93 && (!multi || k.cover > .012)) { k.bg = true; cuts.push(k); } } }
  if (!cuts.length) { c.bg = false; cuts = [c]; }
  const l = lum(c), out = []; for (const k of cuts) { const t = fit(k, 520); out.push({ img: t.toDataURL('image/webp', .86).startsWith('data:image/webp') ? t.toDataURL('image/webp', .86) : t.toDataURL('image/png'), ...colore(k), ...await classify(k), bg: !!k.bg }); }
  return JSON.stringify({ capi: out, buio: l.avg < 38, piatto: l.dev < 7 });
}
function lum(c) { const s = fit(c, 48), d = s.getContext('2d').getImageData(0, 0, s.width, s.height).data; let a = 0, b = 0, n = d.length / 4; for (let i = 0; i < d.length; i += 4) { const v = d[i] * .3 + d[i + 1] * .59 + d[i + 2] * .11; a += v; b += v * v; } a /= n; return { avg: a, dev: Math.sqrt(Math.max(0, b / n - a * a)) }; }
async function skin(src) { // mean skin tone inside the oval -> undertone and depth
  const c = fit(await load(src), 240), g = c.getContext('2d'), { width: w, height: h } = c, d = g.getImageData(0, 0, w, h).data; let r = 0, G = 0, b = 0, n = 0;
  for (let y = h * .28 | 0; y < h * .68; y++) for (let x = w * .32 | 0; x < w * .68; x++) { const i = (y * w + x) * 4, [R, Q, B] = [d[i], d[i + 1], d[i + 2]]; if (R > 60 && R > Q && Q > B * .8 && R - B > 12 && R - B < 130) { r += R; G += Q; b += B; n++; } }
  if (n < w * h * .02) return ''; r /= n; G /= n; b /= n;
  const warm = (r - b) / r > .36, light = r * .3 + G * .59 + b * .11 > 150; // ponytail: 2-axis rule on uncalibrated light; a colour card would be needed for a real analysis
  return JSON.stringify({ hex: [r, G, b].map(v => Math.round(v).toString(16).padStart(2, '0')).join(''), stagione: warm ? (light ? 'Primavera' : 'Autunno') : (light ? 'Estate' : 'Inverno') });
}

// ---------- camera
let stream = null; const stop = () => { stream?.getTracks().forEach(t => t.stop()); stream = null; ar.on = false; };
async function cam(id, facing) {
  stop(); const v = document.getElementById(id); if (!v) return 'novideo'; if (!navigator.mediaDevices?.getUserMedia) return 'unsupported';
  try { const s = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: { ideal: facing }, width: { ideal: 1280 }, height: { ideal: 1280 } } }); if (!v.isConnected) { s.getTracks().forEach(t => t.stop()); return 'gone'; } stream = s; v.srcObject = s; const real = s.getVideoTracks()[0].getSettings().facingMode; v.dataset.mirror = (real ? real === 'user' : facing === 'user' || SIM) ? '1' : ''; v.style.transform = v.dataset.mirror ? 'scaleX(-1)' : ''; await v.play().catch(() => {}); return 'ok'; }
  catch (e) { return e.name || 'error'; }
}
function snap(id) { const v = document.getElementById(id); if (!v?.videoWidth) return ''; const bw = v.clientWidth, bh = v.clientHeight, k = Math.max(bw / v.videoWidth, bh / v.videoHeight), sw = bw / k, sh = bh / k, s = Math.min(1, 1024 / Math.max(sw, sh)), c = cv(sw * s, sh * s), g = c.getContext('2d'); if (v.dataset.mirror) { g.translate(c.width, 0); g.scale(-1, 1); } g.drawImage(v, (v.videoWidth - sw) / 2, (v.videoHeight - sh) / 2, sw, sh, 0, 0, c.width, c.height); return c.toDataURL('image/jpeg', .9); }
const pick = capture => new Promise(ok => { const i = document.createElement('input'); i.type = 'file'; i.accept = 'image/*'; if (capture) i.capture = 'environment'; i.style.display = 'none'; document.body.append(i); const end = v => { i.remove(); ok(v); }; i.oncancel = () => end(''); i.onchange = async () => { const f = i.files[0]; if (!f) return end(''); const u = URL.createObjectURL(f); try { end(fit(await load(u), 1024).toDataURL('image/jpeg', .9)); } catch { end(''); } URL.revokeObjectURL(u); }; i.click(); });

// ---------- live try-on: garments follow shoulders and hips
const ar = { on: false, items: [] };
async function arStart(canvasId, videoId, items) {
  ar.items = await Promise.all(items.map(async i => ({ slot: i.slot, img: await load(i.src) }))); if (ar.on) return 'ok'; ar.on = true;
  let P = null, p = null, sm = null, lastT = -1; timeout(poser(), 40000).then(m => P = m).catch(e => console.warn('pose', e));
  const step = () => { if (!ar.on) return; const v = document.getElementById(videoId), c = document.getElementById(canvasId); if (!v || !c) { ar.on = false; return; }
    const W = c.clientWidth, H = c.clientHeight, dpr = Math.min(2, devicePixelRatio); if (c.width !== Math.round(W * dpr)) { c.width = Math.round(W * dpr); c.height = Math.round(H * dpr); }
    const g = c.getContext('2d'); g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, W, H);
    if (v.videoWidth) { const k = Math.max(W / v.videoWidth, H / v.videoHeight), ox = (W - v.videoWidth * k) / 2, oy = (H - v.videoHeight * k) / 2;
      if (P && v.currentTime !== lastT) { lastT = v.currentTime; try { p = P.detectForVideo(v, performance.now()).landmarks[0] || null; } catch {} }
      const at = i => ({ x: v.dataset.mirror ? W - (p[i].x * v.videoWidth * k + ox) : p[i].x * v.videoWidth * k + ox, y: p[i].y * v.videoHeight * k + oy }); let B;
      if (p) { const mid = (a, b) => ({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }), a = at(11), b = at(12), S = mid(a, b), hip = mid(at(23), at(24)), an = mid(at(27), at(28)), sw = Math.hypot(a.x - b.x, a.y - b.y), [l, r] = a.x < b.x ? [a, b] : [b, a]; B = [S.x, S.y, hip.x, hip.y, an.x, an.y, sw, Math.atan2(r.y - l.y, r.x - l.x), at(0).x, at(0).y]; }
      else { const sw = W * .3; B = [W / 2, H * .3, W / 2, H * .55, W / 2, H * .92, sw, 0, W / 2, H * .17]; }
      sm = sm ? sm.map((x, i) => x + (B[i] - x) * .38) : B; const [sx, sy, hx, hy, ax, ay, sw, rot, nx, ny] = sm, tor = Math.max(sw * 1.1, Math.hypot(hx - sx, hy - sy));
      const draw = (im, cx, top, w, h, r) => { g.save(); g.translate(cx, top); g.rotate(r); g.shadowColor = 'rgba(0,0,0,.25)'; g.shadowBlur = 14; g.shadowOffsetY = 5; g.drawImage(im, -w / 2, 0, w, h); g.restore(); };
      for (const s of ['sotto', 'abito', 'scarpe', 'sopra', 'fuori', 'testa', 'borsa']) for (const { slot, img } of ar.items) if (slot === s) { const q = img.height / img.width;
        if (s === 'sotto') { const w = sw * 1.5, h = q > 1.3 ? Math.max(w * q * .85, (ay - hy) * 1.02) : w * q; draw(img, hx, hy - sw * .16, w, h, 0); }
        else if (s === 'abito') { const w = sw * 1.75; draw(img, sx, sy - sw * .22, w, Math.max(w * q, tor * 1.75), rot); }
        else if (s === 'scarpe') { const w = sw * 1.25; draw(img, ax, ay - w * q * .35, w, w * q, 0); }
        else if (s === 'testa') { const w = sw * .72; draw(img, nx, ny - sw * .3 - w * q * .82, w, w * q, rot); }
        else if (s === 'borsa') { const w = sw * .75; draw(img, hx + sw * 1.05, hy - w * q * .2, w, w * q, 0); }
        else { const w = sw * (s === 'fuori' ? 2.15 : 1.95); draw(img, sx, sy - sw * .26, w, Math.max(w * q, q > 1.15 ? tor * 1.6 : tor * 1.22), rot); } } }
    requestAnimationFrame(step); }; step(); return 'ok';
}
async function arShot(canvasId, videoId) { const s = snap(videoId); if (!s) return ''; const c = fit(await load(s), 1024), o = document.getElementById(canvasId); c.getContext('2d').drawImage(o, 0, 0, c.width, c.height); return c.toDataURL('image/jpeg', .9); }

// ---------- photos in Cache Storage: localStorage is far too small for them
const KEY = id => new URL('foto/' + id, document.baseURI).href, box = () => caches.open('relook-foto');
const b64 = b => new Promise(ok => { const r = new FileReader(); r.onload = () => ok(r.result); r.readAsDataURL(b); });
const api = {
  cam, stop: () => (stop(), ''), snap, pick, analyze, skin, arStart, arShot,
  warm: () => { classifier().catch(() => {}); segmenter().catch(() => {}); return ''; },
  put: async (id, d) => { await (await box()).put(KEY(id), new Response(await (await fetch(d)).blob())); return ''; },
  photos: async () => { const c = await box(), o = {}; for (const r of await c.keys()) o[r.url.split('/foto/')[1]] = await b64(await (await c.match(r)).blob()); return JSON.stringify(o); },
  wipe: async () => { await caches.delete('relook-foto'); return ''; },
  get: async u => { const r = await timeout(fetch(u), 9000); if (!r.ok) throw new Error(r.status); return r.text(); },
  img: async u => { const r = await timeout(fetch(u), 12000); const b = await r.blob(); if (!b.type.startsWith('image/')) throw new Error('not an image'); const o = URL.createObjectURL(b); const d = fit(await load(o), 1024).toDataURL('image/jpeg', .9); URL.revokeObjectURL(o); return d; },
  // OpenAI-compatible endpoint (FreeLLMAPI). URL and key come from this device's settings, never from the build.
  llm: async (base, key, messages) => { const r = await timeout(fetch(base.replace(/\/+$/, '') + '/chat/completions', { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + key }, body: JSON.stringify({ model: 'auto', messages, temperature: .4 }) }), 45000); if (!r.ok) throw new Error('HTTP ' + r.status); return (await r.json()).choices[0].message.content; },
  small: async (d, max) => { const c = fit(await load(d), max), o = cv(c.width, c.height), g = o.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, o.width, o.height); g.drawImage(c, 0, 0); return o.toDataURL('image/jpeg', .8); },
  geo: () => new Promise(ok => navigator.geolocation ? navigator.geolocation.getCurrentPosition(p => ok(p.coords.latitude + ',' + p.coords.longitude), e => ok(e.code === 1 ? 'denied' : ''), { timeout: 9000 }) : ok('')),
  share: async (title, text, img) => { const d = { title, text }; if (img) try { const f = new File([await (await fetch(img)).blob()], 'relook.png', { type: 'image/png' }); if (navigator.canShare?.({ files: [f] })) d.files = [f]; } catch {} if (!navigator.share) return 'no'; try { await navigator.share(d); return 'ok'; } catch (e) { return e.name === 'AbortError' ? 'cancel' : 'no'; } },
  copy: async t => { try { await navigator.clipboard.writeText(t); return 'ok'; } catch { return ''; } },
  paste: async () => { try { return await navigator.clipboard.readText(); } catch { return ''; } },
  open: u => { if (/^(https:|mailto:)/.test(u)) window.open(u, '_blank', 'noopener'); return ''; },
  notifyAsk: async () => SIM ? 'granted' : 'Notification' in window ? await Notification.requestPermission() : 'unsupported',
  notify: async (title, body, where) => { if (SIM) { post({ type: 'notify', title, body, where }); return 'ok'; } if (!('Notification' in window) || Notification.permission !== 'granted') return 'no'; const r = await navigator.serviceWorker?.getRegistration(); if (!r) return 'no'; await r.showNotification(title, { body, icon: 'icons/Icon-192.png', badge: 'icons/Icon-192.png' }); return 'ok'; },
  env: () => { const p = document.getElementById('sa'), s = getComputedStyle(p); return JSON.stringify({ sim: SIM, standalone: matchMedia('(display-mode: standalone)').matches || !!navigator.standalone, ios: /iPhone|iPad|iPod/.test(navigator.userAgent), t: parseFloat(s.paddingTop), b: parseFloat(s.paddingBottom) }); },
  install: async () => { if (!window.relookPrompt) return ''; window.relookPrompt.prompt(); return (await window.relookPrompt.userChoice).outcome; },
  post: m => { post(JSON.parse(m)); return ''; },
};
const post = m => { if (parent !== window) parent.postMessage({ relook: 1, ...m }, location.origin); };
window.relook = async (fn, args) => { const r = await api[fn](...JSON.parse(args)); return r == null ? '' : String(r); };
addEventListener('message', e => { if (e.origin === location.origin && e.source === parent && parent !== window && e.data?.relook) window.relookOn?.(JSON.stringify(e.data)); });
addEventListener('beforeinstallprompt', e => { e.preventDefault(); window.relookPrompt = e; });
addEventListener('pagehide', stop);
if (q.has('test')) window.relookTest = { flood, parts, forma, nomeCol, fit, api };
})();

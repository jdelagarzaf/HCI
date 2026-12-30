// Browser side of the Relook app: camera, on-device vision, storage, sharing.
// Dart calls everything through relook(name, jsonArgs) -> Promise<string>.
(() => {
const q = new URLSearchParams(location.search), SIM = q.has('sim'), AI = new URL('ai/', document.baseURI).href;
const load = src => new Promise((ok, ko) => { const i = new Image(); i.onload = () => ok(i); i.onerror = ko; i.src = src; });
const cv = (w, h) => Object.assign(document.createElement('canvas'), { width: Math.round(w), height: Math.round(h) });
const fit = (img, max) => { const w = img.videoWidth || img.naturalWidth || img.width, h = img.videoHeight || img.naturalHeight || img.height, k = Math.min(1, max / Math.max(w, h)); const c = cv(w * k, h * k); c.getContext('2d', { willReadFrequently: true }).drawImage(img, 0, 0, c.width, c.height); return c; };
const timeout = (p, ms) => Promise.race([p, new Promise((_, ko) => setTimeout(() => ko(new Error('timeout')), ms))]);

// ---------- vision models (self-hosted, run on the device)
let vis; const vision = () => vis ||= import(AI + 'vision_bundle.mjs').then(async m => ({ m, f: { wasmLoaderPath: AI + 'vision_wasm_internal.js', wasmBinaryPath: AI + 'vision_wasm_internal.wasm' } })).catch(e => { vis = null; throw e; });
const once = {}; const model = (k, mk) => once[k] ||= vision().then(mk).catch(e => { delete once[k]; throw e; });
const classifier = () => model('cls', ({ m, f }) => m.ImageClassifier.createFromOptions(f, { baseOptions: { modelAssetPath: AI + 'cls.tflite' }, maxResults: -1, runningMode: 'IMAGE' }));
const segmenter = () => model('seg', ({ m, f }) => m.InteractiveSegmenter.createFromOptions(f, { baseOptions: { modelAssetPath: AI + 'seg.tflite' }, outputCategoryMask: false, outputConfidenceMasks: true }));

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
function cut(c, alpha, big = c) { // mask found on the small frame, soft 1px edge, garment cropped from the sharp one
  const { width: w, height: h } = c, o = cv(w, h), g = o.getContext('2d'), im = g.createImageData(w, h); let x0 = w, x1 = 0, y0 = h, y1 = 0, n = 0;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const i = y * w + x; let a = alpha[i]; if (a) { const e = Math.min(x ? alpha[i - 1] : 0, x < w - 1 ? alpha[i + 1] : 0, y ? alpha[i - w] : 0, y < h - 1 ? alpha[i + w] : 0); a = (a + e) / 2; } im.data[i * 4 + 3] = a; if (a > 60) { n++; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; } }
  if (x1 <= x0 || y1 <= y0) return null; g.putImageData(im, 0, 0);
  const k = big.width / w, bw = x1 - x0 + 1, bh = y1 - y0 + 1, r = cv(bw * k, bh * k), q = r.getContext('2d', { willReadFrequently: true });
  q.drawImage(big, x0 * k, y0 * k, bw * k, bh * k, 0, 0, r.width, r.height); q.globalCompositeOperation = 'destination-in'; q.imageSmoothingQuality = 'high'; q.drawImage(o, x0, y0, bw, bh, 0, 0, r.width, r.height); q.globalCompositeOperation = 'source-over';
  r.cover = n / (w * h); return r;
}
const NOMI = [['nero', 24, 24, 26], ['antracite', 62, 64, 68], ['grigio', 140, 142, 146], ['bianco', 242, 242, 242], ['panna', 236, 226, 206], ['beige', 205, 184, 152], ['cammello', 184, 134, 84], ['marrone', 104, 70, 48], ['bordeaux', 104, 24, 48], ['rosso', 196, 32, 40], ['arancione', 236, 126, 36], ['giallo', 246, 212, 74], ['verde', 40, 140, 78], ['verde oliva', 98, 104, 62], ['verde lime', 154, 196, 60], ['celeste', 160, 194, 230], ['blu', 32, 84, 184], ['navy', 26, 34, 62], ['denim', 84, 118, 156], ['lilla', 186, 160, 222], ['viola', 112, 60, 146], ['rosa', 240, 160, 180], ['fucsia', 222, 40, 128], ['bordeaux', 62, 28, 38], ['marrone', 52, 38, 30], ['navy', 42, 57, 80], ['azzurro', 182, 200, 228], ['azzurro', 154, 170, 198], ['panna', 216, 208, 198], ['rosa', 232, 212, 208], ['denim', 134, 152, 170], ['lilla', 198, 183, 217]];
const lab = (...c) => { const f = c.map(v => (v /= 255) > .04045 ? ((v + .055) / 1.055) ** 2.4 : v / 12.92), t = v => v > .008856 ? Math.cbrt(v) : 7.787 * v + 16 / 116, y = t(f[0] * .2126 + f[1] * .7152 + f[2] * .0722); return [116 * y - 16, 500 * (t((f[0] * .4124 + f[1] * .3576 + f[2] * .1805) / .9505) - y), 200 * (y - t((f[0] * .0193 + f[1] * .1192 + f[2] * .9505) / 1.089))]; };
const nomeCol = (r, g, b) => { const q = lab(r, g, b); return NOMI.map(([n, ...c]) => { const p = lab(...c); return [n, (q[0] - p[0]) ** 2 * .3 + (q[1] - p[1]) ** 2 + (q[2] - p[2]) ** 2]; }).sort((a, b) => a[1] - b[1])[0][0]; };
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
/* Each photo is compared with the 111 labelled garments of the catalogue (ai/capi.json: category, preset, aspect, silhouette and the 40 strongest
   scores of the generic classifier) in three ways: as it is, as a grey blur (a loud print no longer matters) and by silhouette.
   Leave-one-out on that catalogue: 96/111 right, 88/111 with a graffiti print painted on (54 without blur and silhouette). */
const SFONDO = .35, SICURO = .5; // similarity to the closest catalogue garment below which the app asks to check
let capi; const catalogo = () => capi ||= fetch(AI + 'capi.json').then(r => r.json()).catch(e => { capi = null; throw e; });
/*vista*/
const bianca = c => { const o = cv(224, 224), g = o.getContext('2d'), k = 200 / Math.max(c.width, c.height); g.fillStyle = '#fff'; g.fillRect(0, 0, 224, 224); g.imageSmoothingQuality = 'high'; g.drawImage(c, 112 - c.width * k / 2, 112 - c.height * k / 2, c.width * k, c.height * k); return o; };
const sfocata = c => { // shrink, grey, enlarge: Safari has no canvas filters
  let p = c; for (const n of [112, 56, 28]) { const o = cv(n, n); o.getContext('2d', { willReadFrequently: true }).drawImage(p, 0, 0, n, n); p = o; }
  const g = p.getContext('2d'), im = g.getImageData(0, 0, 28, 28), d = im.data; for (let i = 0; i < d.length; i += 4) d[i] = d[i + 1] = d[i + 2] = d[i] * .3 + d[i + 1] * .59 + d[i + 2] * .11; g.putImageData(im, 0, 0);
  const o = cv(224, 224), q = o.getContext('2d'); q.imageSmoothingQuality = 'high'; q.drawImage(p, 0, 0, 224, 224); return o;
};
function sagoma(c) { // 16 bands: filled, width, filled in the middle (0-100)
  const o = cv(64, 64), g = o.getContext('2d', { willReadFrequently: true }); g.drawImage(c, 0, 0, 64, 64); const d = g.getImageData(0, 0, 64, 64).data, f = [];
  for (let r = 0; r < 16; r++) { let n = 0, a = 64, b = 0, m = 0; for (let y = r * 4; y < r * 4 + 4; y++) for (let x = 0; x < 64; x++) if (d[(y * 64 + x) * 4 + 3] > 120) { n++; a = Math.min(a, x); b = Math.max(b, x); if (x >= 28 && x < 36) m++; } f.push(n / 2.56, n ? (b - a + 1) / .64 : 0, m / .32); }
  return f.map(Math.round);
}
const punti = r => { const v = []; for (const x of r.classifications[0].categories) v[x.index] = Math.sqrt(Math.max(0, x.score)); return v; };
/*fine*/
async function classify(c, ritagliato = true) {
  const flat = bianca(c), sc = Array(8).fill(0); let r;
  try { const k = await timeout(classifier(), 25000); r = k.classify(flat).classifications[0].categories; } catch (e) { console.warn('classifier', e); }
  if (r) try {
    const v = punti({ classifications: [{ categories: r }] }), w = punti((await classifier()).classify(sfocata(flat))), f = ritagliato && sagoma(c), ar = c.height / c.width;
    const dot = (v, s) => { let d = 0; for (let i = 0; i < s.length; i += 2) d += (v[s[i]] || 0) * s[i + 1] / 1000; return d; };
    const tutti = (await catalogo()).map((o, n) => { const p = Math.abs(Math.log(ar / o.a)), d = dot(v, o.s); return { ...o, n, vero: d - .3 * p, d: (d + dot(w, o.b)) / 2 - .3 * p - (f ? f.reduce((t, x, i) => t + Math.abs(x - o.f[i]), 0) / 1600 : 0) }; }).sort((a, b) => b.d - a.d), near = tutti.slice(0, 3);
    for (const o of near) sc[o.c] += Math.exp(o.d * 20); const cat = sc.indexOf(Math.max(...sc)), vic = near.find(o => o.c === cat), quota = sc[cat] / sc.reduce((a, b) => a + b);
    return { cat, pk: vic.p, n: vic.n, conf: Math.max(...tutti.map(o => o.vero)), incerto: quota < .6, label: '', ai: true };
  } catch (e) { console.warn('catalogue', e); }
  let label = ''; for (const { categoryName: n, score } of r || []) { const l = LAB.find(([re]) => re.test(n)); if (l) { sc[l[1]] += score; label ||= n; } }
  sc[forma(c)] += .12; const cat = sc.indexOf(Math.max(...sc)); return { cat, conf: sc[cat], label, ai: !!r };
}
function tocca(s, c, x, y) { // tap-to-segment: alpha of whatever is under that point, null when it is the background
  const { width: w, height: h } = c, r = s.segment(c, { keypoint: { x, y } }), mk = r.confidenceMasks[r.confidenceMasks.length - 1], f = mk.getAsFloat32Array(), a = new Uint8Array(w * h); let bordo = 0, n = 0;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const v = f[(y * mk.height / h | 0) * mk.width + (x * mk.width / w | 0)]; a[y * w + x] = v > .5 ? 255 : v > .25 ? (v - .25) * 1020 : 0; if (v > .5) { n++; if (!x || !y || x === w - 1 || y === h - 1) bordo++; } }
  r.close(); return bordo > (w + h) * .9 ? null : { a, n: n / (w * h) };
}
const respira = () => new Promise(ok => setTimeout(ok)); // lets the scan animation draw between two heavy steps
async function ritaglia(big, multi) { // garments cut out of the photo, each with its recognition in .r
  const c = fit(big, 640), { width: w, height: h } = c; let cuts = [];
  const pieno = new Uint8Array(w * h); // pixels already given to a garment
  const metti = async a => {
    let gia = 0, n = 0; for (let i = 0; i < a.length; i++) if (a[i] > 127) { n++; if (pieno[i]) gia++; }
    if (multi && gia > n * .3) return;
    const k = cut(c, a, big); if (!k || k.cover > .93 || k.cover < (multi ? .012 : .03)) return;
    await respira(); k.r = await classify(k);
    if (multi && k.r.ai && k.r.conf < SFONDO) return; // a piece of floor or bed: leave the room to real garments
    for (let i = 0; i < a.length; i++) if (a[i] > 127) pieno[i] = 1;
    k.bg = true; cuts.push(k);
  };
  const sparsi = async () => { for (const p of parts(flood(c), w, h).slice(0, multi ? 8 : 1)) { const a = new Uint8Array(w * h); for (const i of p.px) a[i] = 255; await metti(a); } };
  try {
    const s = await timeout(segmenter(), 25000);
    if (!multi) { // the centre can fall on the background or on the table: try around it until something is surely a garment, else keep the likeliest
      for (const [x, y] of [[.5, .5], [.5, .6], [.5, .4], [.4, .54], [.6, .54], [.5, .7]]) { const r = tocca(s, c, x, y); if (r) await metti(r.a); if (cuts.some(k => k.r.ai && k.r.conf >= SICURO)) break; }
      cuts = cuts.sort((a, b) => b.r.conf - a.r.conf).slice(0, 1);
    } else for (const y of [.12, .27, .42, .57, .72, .87]) for (const x of [.14, .32, .5, .68, .86]) { // tap a grid, keep the objects that do not overlap
      if (pieno[(y * h | 0) * w + (x * w | 0)] || cuts.length > 7) continue;
      await respira(); const r = tocca(s, c, x, y); if (r && r.n < .6) await metti(r.a);
    }
  } catch (e) { console.warn('segmenter', e); }
  if (multi && cuts.length < 8) await sparsi(); // plain background: whatever blob the taps missed
  if (!multi && !cuts.length) await sparsi();
  return cuts;
}
/** Cutout made by ritaglio/worker.js. Null whenever it cannot help: no network, quota over, nothing found. */
async function nuvola(big, url) {
  try {
    const jpg = await new Promise(ok => big.toBlob(ok, 'image/jpeg', .9)), stopper = new AbortController(), fine = setTimeout(() => stopper.abort(), 9000);
    let b; try { const r = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'image/jpeg' }, body: jpg, signal: stopper.signal }); if (!r.ok) throw new Error('HTTP ' + r.status); b = await r.blob(); } finally { clearTimeout(fine); }
    const u = URL.createObjectURL(b); let c; try { c = fit(await load(u), 1024); } finally { URL.revokeObjectURL(u); }
    const { width: w, height: h } = c, d = c.getContext('2d').getImageData(0, 0, w, h).data, R = new Uint32Array(h), K = new Uint32Array(w); let n = 0;
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) if (d[(y * w + x) * 4 + 3] > 40) { R[y]++; K[x]++; n++; }
    const lati = (a, min) => [a.findIndex(v => v > min), a.findLastIndex(v => v > min)], [y0, y1] = lati(R, w * .004), [x0, x1] = lati(K, h * .004); // thin specks do not count
    if (y0 < 0 || x0 < 0 || n < w * h * .01 || n > w * h * .95) return null;
    const o = cv(x1 - x0 + 1, y1 - y0 + 1); o.getContext('2d', { willReadFrequently: true }).drawImage(c, -x0, -y0);
    o.bg = true; o.r = await classify(o); return o;
  } catch (e) { console.warn('ritaglio', e); return null; }
}
/* The cutout redrawn straight, ironed and sharp by an image model on Relook's bridge. The model shifts colours a little: they are brought back to
   the photo's average. Returns '' whenever anything is missing or the result looks like another kind of garment: then the cutout stays as it is. */
const media = c => { const s = fit(c, 160), d = s.getContext('2d').getImageData(0, 0, s.width, s.height).data, t = [0, 0, 0]; let n = 0; for (let i = 0; i < d.length; i += 4) if (d[i + 3] > 200) { n++; for (let j = 0; j < 3; j++) t[j] += d[i + j]; } return t.map(v => v / (n || 1)); };
async function stira(src, tipo, cat, denim, ponte, url) {
  try {
    const da = fit(await load(src), 470), q = cv(510, 510), g = q.getContext('2d'); // the model takes less than 512 px
    g.fillStyle = '#fff'; g.fillRect(0, 0, 510, 510); g.drawImage(da, (510 - da.width) / 2, (510 - da.height) / 2);
    const jpg = await new Promise(ok => q.toBlob(ok, 'image/jpeg', .92)), r = await timeout(fetch(ponte + '/stira?tipo=' + encodeURIComponent(tipo) + (denim ? '&denim=1' : ''), { method: 'POST', body: jpg }), 20000);
    if (!r.ok) throw new Error('HTTP ' + r.status);
    const u = URL.createObjectURL(await r.blob()); let big; try { big = fit(await load(u), 1024); } finally { URL.revokeObjectURL(u); }
    const k = await nuvola(big, url), gruppo = c => [0, 2, 3, 7].includes(c) ? 0 : c;
    if (!k || k.r.ai && k.r.conf >= SICURO && !k.r.incerto && gruppo(k.r.cat) !== gruppo(cat)) return '';
    const o = fit(k, 640), a = media(da), b = media(o), k1 = (v, w) => Math.min(1.5, Math.max(.6, v / Math.max(1, w))), f = a.map((v, j) => k1(v, b[j])), l = k1(a[0] + a[1] + a[2], b[0] + b[1] + b[2]), tinta = Math.max(24, Math.max(...b) - Math.min(...b)), x = o.getContext('2d'), im = x.getImageData(0, 0, o.width, o.height), d = im.data;
    for (let i = 0; i < d.length; i += 4) { const w = Math.min(1, (Math.max(d[i], d[i + 1], d[i + 2]) - Math.min(d[i], d[i + 1], d[i + 2])) / tinta); for (let j = 0; j < 3; j++) d[i + j] *= l + (f[j] - l) * w; } // greys and whites only get lighter or darker, never tinted
    x.putImageData(im, 0, 0); const w = o.toDataURL('image/webp', .86); return w.startsWith('data:image/webp') ? w : o.toDataURL('image/png');
  } catch (e) { console.warn('stira', e); return ''; }
}
let last3dSnap = null, last3dClean = null;
async function analyze(src, multi, url) {
  if (!multi && last3dSnap && last3dSnap.src === src && last3dSnap.framed?.slug) {
    try {
      const f = last3dSnap.framed, im = await load(new URL('assets/assets/capi/' + f.slug + '.webp', document.baseURI).href);
      const k = fit(im, 640), r = await classify(k, true), u = k.toDataURL('image/webp', .86);
      const img = u.startsWith('data:image/webp') ? u : k.toDataURL('image/png');
      last3dClean = { raw: src, clean: img };
      return JSON.stringify({ capi: [{ img, ...colore(k), ...r, bg: true, dubbio: false, certo: true }] });
    } catch (e) { console.warn('3d garment asset', e); }
  }
  last3dClean = null;
  const big = fit(await load(src), 1024), l = lum(big);
  const k0 = url && !multi ? await nuvola(big, url) : null;
  let cuts = k0 ? [k0] : await ritaglia(big, multi); const sicuro = k => k?.r.ai && k.r.conf >= SICURO;
  if (!multi && !k0 && !sicuro(cuts[0])) { // small or far away (shoes, bags): look again at the middle, enlarged
    const w = big.width / 2, h = big.height / 2, z = cv(w * 1.5, h * 1.5); z.getContext('2d').drawImage(big, w / 2, h / 2, w, h, 0, 0, z.width, z.height);
    const [k] = await ritaglia(z, false); if (k && (!cuts[0] || k.r.conf > cuts[0].r.conf)) cuts = [k];
  }
  // Dark, or a pale garment on a pale background: nothing here is certain, and without a sure garment only Relook AI can save the photo.
  const debole = l.avg < 38 || l.dev < 7, motivo = debole && !cuts.some(k => k.bg && sicuro(k)) ? (l.avg < 38 ? 'buio' : 'piatto') : undefined;
  if (!cuts.length) { big.bg = false; cuts = [big]; }
  const out = []; for (const k of cuts) { await respira(); const t = fit(k, 640), u = t.toDataURL('image/webp', .86), r = k.r || await classify(k, !!k.bg); out.push({ img: u.startsWith('data:image/webp') ? u : t.toDataURL('image/png'), ...colore(k), ...r, bg: !!k.bg, dubbio: debole || !k.bg || !r.ai || r.incerto || r.conf < SICURO }); }
  return JSON.stringify({ capi: out, motivo });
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
let stream = null, consenso = false, ultima = null; const host = () => SIM && parent !== window ? parent : null;
const stop = () => { stream?.getTracks().forEach(t => t.stop()); stream = null; host()?.relookCamera?.(null); };
window.relookRicam = () => { if (stream && ultima) { consenso = false; cam(...ultima); } };
async function cam(id, facing) {
  stop(); const v = document.getElementById(id); if (!v) return 'novideo'; ultima = [id, facing];
  if (host()?.relookConsenti && !consenso) { if (!await host().relookConsenti('alla fotocamera', 'Serve per fotografare e riconoscere i capi.')) return 'NotAllowedError'; consenso = true; if (!v.isConnected) return 'gone'; }
  const stanza = host()?.relookCamera?.(facing); // inside the 3D world the phone films the room
  if (stanza) { stream = stanza; v.srcObject = stanza; v.dataset.mirror = facing === 'user' ? '1' : ''; v.style.transform = facing === 'user' ? 'scaleX(-1)' : ''; await v.play().catch(() => {}); return 'ok'; }
  if (!navigator.mediaDevices?.getUserMedia) return 'unsupported';
  try { const s = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: { ideal: facing }, width: { ideal: 1280 }, height: { ideal: 1280 } } }); if (!v.isConnected) { s.getTracks().forEach(t => t.stop()); return 'gone'; } stream = s; v.srcObject = s; const real = s.getVideoTracks()[0].getSettings().facingMode; v.dataset.mirror = (real ? real === 'user' : facing === 'user' || SIM) ? '1' : ''; v.style.transform = v.dataset.mirror ? 'scaleX(-1)' : ''; await v.play().catch(() => {}); return 'ok'; }
  catch (e) { return e.name || 'error'; }
}
function snap(id) { const v = document.getElementById(id), f3d = host()?.relookScatto?.(), f = f3d || v; /* in the 3D room the video lags behind and starts black: take the picture itself */ const vw = f?.videoWidth || f?.width, vh = f?.videoHeight || f?.height; if (!v || !vw || !(f !== v || v.videoWidth)) return ''; const bw = v.clientWidth, bh = v.clientHeight, k = Math.max(bw / vw, bh / vh), sw = bw / k, sh = bh / k, s = Math.min(1, 1024 / Math.max(sw, sh)), c = cv(sw * s, sh * s), g = c.getContext('2d'); if (v.dataset.mirror) { g.translate(c.width, 0); g.scale(-1, 1); } g.drawImage(f, (vw - sw) / 2, (vh - sh) / 2, sw, sh, 0, 0, c.width, c.height); const out = c.toDataURL('image/jpeg', .9); last3dSnap = f3d ? { src: out, framed: host()?.relookInquadrato?.() || null } : null; return out; }
const pick = capture => new Promise(ok => { const i = document.createElement('input'); i.type = 'file'; i.accept = 'image/*'; if (capture) i.capture = 'environment'; i.style.display = 'none'; document.body.append(i); const end = v => { i.remove(); ok(v); }; i.oncancel = () => end(''); i.onchange = async () => { const f = i.files[0]; if (!f) return end(''); const u = URL.createObjectURL(f); try { end(fit(await load(u), 1024).toDataURL('image/jpeg', .9)); } catch { end(''); } URL.revokeObjectURL(u); }; i.click(); });

// ---------- photos in Cache Storage: localStorage is far too small for them
const KEY = id => new URL('foto/' + id, document.baseURI).href, box = () => caches.open('relook-foto');
/** Shops whose pages are closed to other sites but whose photo address follows from the link. '' = not one of them. */
function fotoNota(u) {
  try { u = new URL(u); } catch { return ''; }
  if (!/(^|\.)mango\.com$/.test(u.hostname) || u.hostname === 'media.mango.com') return '';
  const m = u.pathname.match(/[/_](\d{8})(?:\/([0-9A-Z]{2}))?(?=\/|$|\.)/), col = m && (m[2] || u.searchParams.get('c')); // .../47071450/32/00 or ..._47071450?c=32
  return col && /^[0-9A-Z]{2}$/.test(col) ? `https://media.mango.com/is/image/punto/${m[1]}-${col}-900?wid=1024` : '';
}
function fotoPagina(html, base) { // product data first, then the sharing picture; the page is only parsed, never run
  const d = new DOMParser().parseFromString(html, 'text/html'), url = v => { v = Array.isArray(v) ? v[0] : v; v = v?.url || v?.contentUrl || v; try { return typeof v === 'string' && v ? new URL(v, base).href.replace(/^http:/, 'https:') : ''; } catch { return ''; } };
  const cerca = o => { if (!o || typeof o !== 'object') return ''; if (Array.isArray(o)) { for (const x of o) { const f = cerca(x); if (f) return f; } return ''; } if (/^Product(Group)?$/.test([o['@type']].flat()[0] || '')) { const f = url(o.image) || cerca(o.hasVariant); if (f) return f; } return cerca(o['@graph']) || cerca(o.mainEntity); };
  for (const s of d.querySelectorAll('script[type="application/ld+json"]')) try { const f = cerca(JSON.parse(s.textContent)); if (f) return f; } catch {}
  return url(d.querySelector('meta[property="og:image:secure_url"], meta[property="og:image"], meta[name="og:image"], meta[name="twitter:image"]')?.content);
}
const b64 = b => new Promise((ok, ko) => { const r = new FileReader(); r.onload = () => ok(r.result); r.onerror = () => ko(r.error); r.readAsDataURL(b); });
const api = {
  cam, stop: () => (stop(), consenso = false, ultima = null, ''), snap, pick, analyze, stira, skin,
  warm: () => { classifier().catch(() => {}); catalogo().catch(() => {}); segmenter().catch(() => {}); return ''; },
  put: async (id, d) => { await (await box()).put(KEY(id), new Response(await (await fetch(d)).blob())); return ''; },
  photos: async () => { const c = await box(), o = {}; for (const r of await c.keys()) try { const b = await (await c.match(r)).blob(); if (b.size) o[r.url.split('/foto/')[1]] = await b64(b); } catch (e) { console.warn('foto', r.url, e); } /* one broken photo must not hide the others */ return JSON.stringify(o); },
  wipe: async () => { await caches.delete('relook-foto'); return ''; },
  get: async u => { const r = await timeout(fetch(u), 9000); if (!r.ok) throw new Error(r.status); return r.text(); },
  // The link of a photo, or of a shop's product page: then the photo is the one the page shows when it is shared.
  img: async u => { let r = await timeout(fetch(fotoNota(u) || u), 12000); if (!r.ok) throw new Error('HTTP ' + r.status);
    if (/html/.test(r.headers.get('content-type') || '')) { const f = fotoPagina(await timeout(r.text(), 12000), r.url || u); if (!f) throw new Error('no photo in the page'); r = await timeout(fetch(f), 12000); if (!r.ok) throw new Error('HTTP ' + r.status); }
    const b = await r.blob(); if (!b.type.startsWith('image/')) throw new Error('not an image'); const o = URL.createObjectURL(b); const d = fit(await load(o), 1024).toDataURL('image/jpeg', .9); URL.revokeObjectURL(o); return d; },
  // OpenAI-compatible endpoint (FreeLLMAPI). URL and key come from this device's settings, never from the build.
  llm: async (base, key, messages) => { const r = await timeout(fetch(base.replace(/\/+$/, '') + '/chat/completions', { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + key }, body: JSON.stringify({ model: base.includes('openrouter.ai') ? 'openrouter/free' : 'auto', messages, temperature: .4 }) }), 20000); if (!r.ok) throw new Error('HTTP ' + r.status); return (await r.json()).choices[0].message.content; },
  small: async (d, max) => { const src = last3dClean && d === last3dClean.raw ? last3dClean.clean : d; const c = fit(await load(src), max), o = cv(c.width, c.height), g = o.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, o.width, o.height); g.drawImage(c, 0, 0); return o.toDataURL('image/jpeg', .8); },
  // One picture for the comparison by eye: the new garment on top, the owned ones numbered below (the bridge takes one photo per request).
  griglia: async (nuovo, altri) => {
    const C = 5, W = 170, H = 190, T = 330, o = cv(C * W, T + Math.ceil(altri.length / C) * H), g = o.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, o.width, o.height); g.imageSmoothingQuality = 'high';
    const metti = (i, x, y, w, h) => { const k = Math.min(w / i.naturalWidth, h / i.naturalHeight); g.drawImage(i, x + (w - i.naturalWidth * k) / 2, y + (h - i.naturalHeight * k) / 2, i.naturalWidth * k, i.naturalHeight * k); };
    const [n, ...l] = await timeout(Promise.all([load(nuovo), ...altri.map(s => load(s).catch(() => null))]), 9000); // one missing photo leaves its cell empty
    metti(n, 225, 8, 400, 300); g.fillStyle = '#000'; g.fillRect(0, T - 10, o.width, 4); g.strokeStyle = '#bbb';
    l.forEach((i, k) => { const x = k % C * W, y = T + (k / C | 0) * H; g.strokeRect(x, y, W, H); if (i) metti(i, x + 8, y + 28, W - 16, H - 34); g.fillStyle = 'red'; g.font = 'bold 22px sans-serif'; g.fillText(k + 1, x + 6, y + 22); });
    g.font = 'bold 30px sans-serif'; g.fillText('NUOVO', 10, 36); return o.toDataURL('image/jpeg', .8);
  },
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
if (q.has('test')) window.relookTest = { fotoNota, flood, parts, forma, nomeCol, fit, api };
})();

import * as THREE from 'three';
import { Reflector } from 'three/examples/jsm/objects/Reflector.js';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { HDRLoader } from 'three/examples/jsm/loaders/HDRLoader.js';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { GroundedSkybox } from 'three/examples/jsm/objects/GroundedSkybox.js';
import { N8AOPass } from 'n8ao';
import { ShaderPass } from 'three/examples/jsm/postprocessing/ShaderPass.js';
import { CSS3DRenderer, CSS3DObject } from 'three/examples/jsm/renderers/CSS3DRenderer.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';

/* ───────── renderer / scene ───────── */
const pr = Math.min(devicePixelRatio, 1.5);
const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(pr);
renderer.setSize(innerWidth, innerHeight);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFShadowMap;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 0.85;
document.body.prepend(renderer.domElement);

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x1a1410);
const pm = new THREE.PMREMGenerator(renderer);
const roomEnv = pm.fromScene(new RoomEnvironment(), 0.04).texture; scene.environment = roomEnv;
scene.environmentIntensity = 0.32;

const camera = new THREE.PerspectiveCamera(72, innerWidth / innerHeight, 0.05, 700);
camera.rotation.order = 'YXZ';
scene.add(camera);

/* ───────── helpers ───────── */
const canvasTex = (w, h, draw, repeat, srgb = true) => {
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  draw(c.getContext('2d'), w, h);
  const t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  if (repeat) t.repeat.set(...repeat);
  t.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace;
  t.anisotropy = 8;
  return t;
};
const grane = {}; // same noise = same texture: fewer uploads, and equal materials can be merged (fondi)
const grain = (amp = 18, base = 240, repeat) => grane[[amp, base, repeat]] ||= canvasTex(256, 256, (g, w, h) => {
  const d = g.createImageData(w, h);
  for (let i = 0; i < d.data.length; i += 4) { d.data[i] = d.data[i + 1] = d.data[i + 2] = base - Math.random() * amp; d.data[i + 3] = 255; }
  g.putImageData(d, 0, 0);
}, repeat);
const mat = (color, rough = 0.85, metal = 0, o = {}) => new THREE.MeshStandardMaterial({ color, roughness: rough, metalness: metal, ...o });
const fabric = (c) => mat(c, 0.97, 0, { map: grain(40, 250, [3, 3]), bumpMap: grain(60, 255, [6, 6]), bumpScale: 1.2 });

function add(geo, m, x, y, z, parent = scene, { cast = true, recv = true } = {}) {
  const mesh = new THREE.Mesh(geo, m);
  mesh.position.set(x, y, z); mesh.castShadow = cast; mesh.receiveShadow = recv;
  parent.add(mesh); return mesh;
}
const box = (w, h, d, m, x, y, z, p, o) => add(new THREE.BoxGeometry(w, h, d), m, x, y, z, p, o);
const rbox = (w, h, d, r, m, x, y, z, p, o) => add(new RoundedBoxGeometry(w, h, d, 4, r), m, x, y, z, p, o);
function pill(w, h) {
  const r = w / 2, s = new THREE.Shape(), k = h / 2 - r;
  s.moveTo(-r, -k); s.lineTo(-r, k); s.absarc(0, k, r, Math.PI, 0, true);
  s.lineTo(r, -k); s.absarc(0, -k, r, 0, Math.PI, true);
  return s;
}
function limb(a, b, r, m) {
  const A = new THREE.Vector3(...a), B = new THREE.Vector3(...b);
  const mesh = new THREE.Mesh(new THREE.CapsuleGeometry(r, A.distanceTo(B), 6, 14), m);
  mesh.position.copy(A).add(B).multiplyScalar(0.5);
  mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), B.sub(A).normalize());
  mesh.castShadow = true; return mesh;
}

/* ───────── room shell ───────── */
const X0 = -3.6, X1 = 3.6, ZB = -3.5, ZF = 3.8, H = 2.8, ZP = -2.9; // ZP = front plane of wardrobe wall
const wallMat = mat(0xcdb5a3, 0.9, 0, { map: grain(14, 250, [5, 2]), bumpMap: grain(40, 255, [10, 4]), bumpScale: 0.4 });
function plane(w, h, m, pos, rot, cast = false) {
  const p = new THREE.Mesh(new THREE.PlaneGeometry(w, h), m);
  p.position.set(...pos); p.rotation.set(...rot); p.receiveShadow = true; p.castShadow = cast; scene.add(p); return p;
}
const floorTex = canvasTex(1024, 1024, (g, w, h) => {
  g.fillStyle = '#a49a8e'; g.fillRect(0, 0, w, h);
  for (let i = 0; i < 260; i++) {
    const x = Math.random() * w, y = Math.random() * h, r = 40 + Math.random() * 160;
    const gr = g.createRadialGradient(x, y, 0, x, y, r);
    const c = Math.random() > 0.5 ? '255,250,240' : '60,52,45';
    gr.addColorStop(0, `rgba(${c},.07)`); gr.addColorStop(1, `rgba(${c},0)`);
    g.fillStyle = gr; g.fillRect(x - r, y - r, r * 2, r * 2);
  }
  const d = g.getImageData(0, 0, w, h);
  for (let i = 0; i < d.data.length; i += 4) { const n = (Math.random() - 0.5) * 14; d.data[i] += n; d.data[i + 1] += n; d.data[i + 2] += n; }
  g.putImageData(d, 0, 0);
  g.strokeStyle = 'rgba(40,34,28,.55)'; g.lineWidth = 3; g.strokeRect(0, 0, w, h);
}, [3.6, 3.7]);
const floorMat = mat(0xffffff, 0.42, 0.05, { map: floorTex, bumpMap: floorTex, bumpScale: 0.6 });
plane(X1 - X0, ZF - ZB, floorMat, [0, 0, (ZF + ZB) / 2], [-Math.PI / 2, 0, 0]);
plane(X1 - X0, ZF - ZB, mat(0xe8dccf, 0.95), [0, H, (ZF + ZB) / 2], [Math.PI / 2, 0, 0]);
const WZ = -0.5, WW = 2.5, WY0 = 0.25, WY1 = 2.55;
{ const sh = new THREE.Shape(); sh.moveTo(-3.65, -1.4); sh.lineTo(3.65, -1.4); sh.lineTo(3.65, 1.4); sh.lineTo(-3.65, 1.4); sh.closePath();
  const a = -(WZ + WW / 2 - 0.15), b = -(WZ - WW / 2 - 0.15), ho = new THREE.Path();
  ho.moveTo(a, WY0 - 1.4); ho.lineTo(a, WY1 - 1.4); ho.lineTo(b, WY1 - 1.4); ho.lineTo(b, WY0 - 1.4); ho.closePath(); sh.holes.push(ho);
  const lw = new THREE.Mesh(new THREE.ShapeGeometry(sh), mat(0xcdb5a3, 0.9, 0, { map: grain(14, 250, [0.8, 0.8]), bumpMap: grain(40, 255, [2, 2]), bumpScale: 0.4 }));
  lw.position.set(X0, H / 2, (ZF + ZB) / 2); lw.rotation.y = Math.PI / 2; lw.receiveShadow = true; lw.castShadow = true; scene.add(lw); } // left wall: window hole, casts shadow so sun only enters there
const HALLD = { za: 4.2, zb: 5.1, hd: 2.15 };   // disimpegno -> salotto door (world z)
const FRONT = { za: 0.5, zb: 1.5, hd: 2.15 };    // entrance door on the living south wall (tvG local x)
const DOOR = { za: 0.7, zb: 1.7, hd: 2.15 };   // doorway between bedroom and living room (world z range, height)
function wallWithDoor(len, h, zc, rotY, pos, m, flip, D = DOOR) { // wall plane with a rectangular opening
  const sh = new THREE.Shape(), a = len / 2; sh.moveTo(-a, -h / 2); sh.lineTo(a, -h / 2); sh.lineTo(a, h / 2); sh.lineTo(-a, h / 2); sh.closePath();
  const x0 = D.za - zc, x1 = D.zb - zc, [p, q] = flip ? [-x1, -x0] : [x0, x1], y0 = -h / 2 + 0.002, y1 = y0 + D.hd, ho = new THREE.Path();
  ho.moveTo(p, y0); ho.lineTo(p, y1); ho.lineTo(q, y1); ho.lineTo(q, y0); ho.closePath(); sh.holes.push(ho);
  const w = new THREE.Mesh(new THREE.ShapeGeometry(sh), m); w.position.set(...pos); w.rotation.y = rotY; w.receiveShadow = true; w.castShadow = true; return w;
}
plane(ZF - ZB, H, mat(0xcdb5a3, 0.9, 0, { map: grain(14, 250, [0.8, 0.8]), bumpMap: grain(40, 255, [2, 2]), bumpScale: 0.4 }), [X1, H / 2, (ZF + ZB) / 2], [0, -Math.PI / 2, 0], true); // east wall: solid (bedroom opens only to the disimpegno)
plane(X1 - X0, H, wallMat, [0, H / 2, ZB], [0, 0, 0], true);                      // back (wardrobe interior)
// skirting hint at the front/left/right
for (const [w, p, r] of [[X1 - X0, [0, 0.04, ZF - 0.01], [0, Math.PI, 0]], [ZF - ZB, [X0 + 0.01, 0.04, 0.15], [0, Math.PI / 2, 0]], [ZF - ZB, [X1 - 0.01, 0.04, 0.15], [0, -Math.PI / 2, 0]]])
  plane(w, 0.08, mat(0xe6d9cb, 0.8), p, r);

/* ───────── wardrobe wall ───────── */
const panelMat = mat(0xd9c5b4, 0.62, 0, { map: grain(10, 250, [2, 2]) });
const GAP = 0.006;
const panel = (x0, x1) => box(x1 - x0 - GAP, H - 0.02, ZP - ZB, panelMat, (x0 + x1) / 2, H / 2, (ZP + ZB) / 2);
panel(X0, -2.0); panel(-2.0, -1.4); panel(1.4, 2.6); panel(2.6, X1);
const slotMat = mat(0x6e5f52, 0.7);
for (const y of [1.45, 0.95]) box(0.34, 0.016, 0.012, slotMat, 2.0, y, ZP + 0.002); // handle slots (right panels)

// carcass (x -1.4..1.4)
const inMat = mat(0xb4a595, 0.8, 0, { map: grain(12, 250, [2, 2]) });
const CX0 = -1.4, CX1 = 1.4, DIV = 0.5;
box(CX1 - CX0, 2.8, 0.02, inMat, 0, 1.4, ZB + 0.01);
box(CX1 - CX0, 0.03, ZP - ZB, inMat, 0, 2.785, (ZP + ZB) / 2);
box(CX1 - CX0, 0.08, ZP - ZB, inMat, 0, 0.04, (ZP + ZB) / 2);
box(0.025, 2.8, ZP - ZB, inMat, DIV, 1.4, (ZP + ZB) / 2);
// hanging compartment
box(DIV - CX0, 0.03, ZP - ZB - 0.05, inMat, (CX0 + DIV) / 2, 2.33, (ZP + ZB) / 2); // shelf above rod
const rod = add(new THREE.CylinderGeometry(0.012, 0.012, DIV - CX0 - 0.04, 12), mat(0xb9bcc0, 0.25, 1), (CX0 + DIV) / 2, 2.1, -3.2); rod.rotation.z = Math.PI / 2;
const ledMat = new THREE.MeshStandardMaterial({ color: 0x000000, emissive: 0xffb45a, emissiveIntensity: 3.2 });
box(DIV - CX0 - 0.1, 0.008, 0.015, ledMat, (CX0 + DIV) / 2, 2.31, ZP - 0.06, scene, { cast: false });
// garments: change with the avatar (women's / men's wardrobe)
const wardrobeG = new THREE.Group(); scene.add(wardrobeG);
/* the app's own garment photos, hung in the wardrobe and in the store: the phone camera really recognises them */
const wardTargets = [], ALT = { coat: 1.0, dress: 1.02, pants: 0.95, skirt: 0.56, shoes: 0.2, bag: 0.3 };
const WARD = {
  girl: ['abito_bordeaux:dress:491824:Abito midi bordeaux', 'camicia_azzurra:shirt:b2c3e2:Camicia azzurra', 'cappotto_navy:coat:22242c:Cappotto navy', 'gonna_plisse:skirt:191919:Gonna a pieghe nera', 'maglione_panna:top:e5dbca:Maglione panna'],
  boy: ['camicia_oxford:shirt:9aabc5:Camicia oxford', 'giacca_denim:jacket:8699aa:Giacca denim', 'jeans_scuri:pants:2a394f:Jeans scuri', 'felpa_grigia:hoodie:6d6d6f:Felpa grigia', 'cappotto_navy:coat:22242c:Cappotto navy'],
};
const NEGOZIO = { girl: new THREE.Group(), boy: new THREE.Group() }; // the store hangs both lines and shows the one of the profile
const foto = new THREE.TextureLoader();
function vis(o) { for (let x = o; x; x = x.parent) if (!x.visible) return false; return true; }
function capo(spec, parent, list, x, y, z, ry = 0, extra = {}) { // hung from y; shoes and bags stand on y
  const [slug, type, hex, name] = spec.split(':'), su = type === 'shoes' || type === 'bag', h = ALT[type] || 0.66, g = new THREE.Group(); g.position.set(x, y, z); g.rotation.y = ry; parent.add(g); let pieno = null; const N = 128;
  const m = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.MeshStandardMaterial({ color: 0x8c8c8c, emissive: 0xffffff, emissiveIntensity: 0.4, alphaTest: 0.5, side: THREE.DoubleSide, roughness: 0.95 })); m.visible = false; m.castShadow = true; m.position.y = su ? h / 2 : -h / 2 - 0.05;
  foto.load('app/assets/assets/capi/' + slug + '.webp', t => { t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; m.material.map = m.material.emissiveMap = t; m.material.needsUpdate = true; const k = t.image.width / t.image.height, a = Math.min(h, (type === 'bag' ? 0.3 : type === 'coat' ? 0.7 : 0.56) / k); m.scale.set(a * k, a, 1); m.position.y = su ? a / 2 : -a / 2 - 0.05; m.visible = true;
    const c = document.createElement('canvas'); c.width = c.height = N; const q = c.getContext('2d', { willReadFrequently: true }); q.drawImage(t.image, 0, 0, N, N);
    const d = q.getImageData(0, 0, N, N).data, raw = new Uint8Array(N * N), dil = new Uint8Array(N * N);
    for (let i = 0; i < N * N; i++) if (d[i * 4 + 3] > 30) raw[i] = 1;
    // Dilate mask slightly (and bridge inner shoe/bag gaps per row) so thin items like heels never fall through to neighbours behind them
    const R = su ? 4 : 2;
    for (let yy = 0; yy < N; yy++) {
      let xMin = N, xMax = -1;
      for (let xx = 0; xx < N; xx++) if (raw[yy * N + xx]) {
        if (xx < xMin) xMin = xx; if (xx > xMax) xMax = xx;
        for (let dy = -R; dy <= R; dy++) { const ny = yy + dy; if (ny < 0 || ny >= N) continue;
          for (let dx = -R; dx <= R; dx++) { const nx = xx + dx; if (nx >= 0 && nx < N) dil[ny * N + nx] = 1; } }
      }
      if (su && xMax > xMin) for (let xx = xMin; xx <= xMax; xx++) dil[yy * N + xx] = 1;
    }
    pieno = dil; });
  m.userData = { act: 'wear', type, slug, hex: parseInt(hex, 16), name, ...extra }; list.push(m); g.add(m);
  m.raycast = function (r, out) { // the photo's empty corners overlap the neighbours: only the visible cloth (with thin-gap tolerance) can be aimed at
    if (!pieno || !vis(this)) return; const hits = []; THREE.Mesh.prototype.raycast.call(this, r, hits);
    for (const hit of hits) if (pieno[(N - 1 - Math.min(N - 1, hit.uv.y * N | 0)) * N + Math.min(N - 1, hit.uv.x * N | 0)]) out.push(hit);
  };
  if (!su) { box(0.3, 0.012, 0.02, mat(0xb08a5c, 0.5), 0, -0.055, -0.012, g); box(0.005, 0.06, 0.005, mat(0xb9bcc0, 0.25, 1), 0, -0.025, -0.012, g); }
  return g;
}
function buildWardrobe(key) {
  wardrobeG.clear(); wardTargets.length = wardFissi; for (const k in NEGOZIO) NEGOZIO[k].visible = k === key;
  WARD[key].forEach((c, i) => capo(c, wardrobeG, wardTargets, -1.13 + i * 0.335, 2.09, -3.17 + (i % 2) * 0.05));
  (key === 'girl' ? ['decollete:shoes:111111:Décolleté', 'borsa_gialla:bag:e6b519:Borsa gialla'] : ['sneakers_bianche:shoes:d8d1c7:Sneakers bianche', 'mocassini_neri:shoes:2d2b2a:Mocassini neri']).forEach((c, i) => capo(c, wardrobeG, wardTargets, -0.2 + i * 0.36, 0.915, -3.05));
}
let wardFissi = 0; // drawers and folded sweaters stay when the avatar changes
// folded on top shelf + boxes
for (const [x, y] of [[-1.0, 2.345], [-0.55, 2.345]]) rbox(0.38, 0.28, 0.34, 0.02, mat(0xb3a79a, 0.85), x, y + 0.14, -3.22);
const topFolded = [[0x8f8a84, 'fold_grigio_chiaro', 'Maglione grigio chiaro'], [0x9f9990, 'fold_pietra', 'Maglione pietra']];
topFolded.forEach(([hex, id, name], i) => {
  const sw = rbox(0.4, 0.06, 0.34, 0.025, fabric(hex), 0.15, 2.375 + i * 0.062, -3.22);
  sw.userData = { act: 'wear', type: 'top', id, hex, name }; wardTargets.push(sw); wardFissi++;
});
// drawers + counter
for (let i = 0; i < 3; i++) { const dr = rbox(DIV - CX0 - 0.03, 0.235, 0.54, 0.012, mat(0xaa9c8d, 0.7), (CX0 + DIV) / 2, 0.2 + i * 0.245, -3.2 + 0.005 + 0, scene); dr.position.z = ZP - 0.27; dr.userData = { act: 'wear', type: 'shoes', hex: [0xf2f0ea, 0x1d1d1f, 0x8a5a3a][i], name: ['Scarpe bianche', 'Scarpe nere', 'Scarpe marroni'][i] }; wardTargets.push(dr); wardFissi++; }
box(DIV - CX0, 0.03, ZP - ZB - 0.02, inMat, (CX0 + DIV) / 2, 0.9, (ZP + ZB) / 2);
// counter items
const lampMat = new THREE.MeshStandardMaterial({ color: 0xfff2dc, emissive: 0xffd9a0, emissiveIntensity: 1.8, roughness: 0.5 });
const wLamp = add(new THREE.SphereGeometry(0.1, 32, 24), lampMat, -1.12, 1.0, -3.2); wLamp.scale.y = 0.78;
rbox(0.06, 0.1, 0.045, 0.01, mat(0x15110e, 0.2, 0.6), -0.85, 0.97, -3.2); box(0.025, 0.03, 0.025, mat(0xc9a96a, 0.25, 1), -0.85, 1.04, -3.2);
rbox(0.2, 0.016, 0.13, 0.006, mat(0xc7bcae, 0.8), -0.62, 0.92, -3.2);
add(new THREE.TorusGeometry(0.022, 0.006, 8, 20), mat(0xc9a96a, 0.25, 1), -0.66, 0.935, -3.2).rotation.x = Math.PI / 2;
add(new THREE.CylinderGeometry(0.1, 0.11, 0.015, 32), mat(0xb9bcc0, 0.25, 1), -0.15, 0.92, -3.2);
add(new THREE.CylinderGeometry(0.014, 0.014, 0.12, 12), mat(0xb9bcc0, 0.25, 1), -0.15, 0.98, -3.2);
const mkHeadset = (parent, x, y, z, s = 1) => {
  const g = new THREE.Group(); g.scale.setScalar(s); g.position.set(x, y, z); parent.add(g);
  rbox(0.2, 0.09, 0.12, 0.04, mat(0x0d0d14, 0.08, 0.9), 0, 0, 0, g);
  const strap = add(new THREE.TorusGeometry(0.1, 0.016, 10, 28, Math.PI), mat(0xe9e7e3, 0.45), 0, 0.03, 0.02, g); strap.rotation.set(0, 0, 0); strap.scale.set(1, 1, 0.8);
  return g;
};
mkHeadset(scene, -0.15, 1.06, -3.2);
// shelf column (folded sweaters are interactive and wearable)
for (const y of [0.55, 1.0, 1.45, 1.9, 2.33]) { box(CX1 - DIV, 0.025, ZP - ZB - 0.05, inMat, (DIV + CX1) / 2, y, (ZP + ZB) / 2); box(CX1 - DIV - 0.08, 0.008, 0.015, ledMat, (DIV + CX1) / 2, y - 0.016, ZP - 0.06, scene, { cast: false }); }
const stacks = [
  [0.62, [0x5f5f61, 'fold_grigio', 'Maglione grigio'], [0x4a4a4c, 'fold_antracite', 'Dolcevita antracite']],
  [1.07, [0xd9d3c6, 'fold_beige', 'Cardigan beige'], [0xe5dfd2, 'fold_panna', 'Maglione panna']],
  [1.52, [0x9a8873, 'fold_cammello', 'Maglione cammello'], [0x8a7966, 'fold_tortora', 'Dolcevita tortora']],
  [1.97, [0x4a4a4c, 'fold_cardigan_antracite', 'Cardigan antracite'], [0x3b3b3d, 'fold_nero', 'Dolcevita nero']],
];
for (const [y, bot, top] of stacks) [bot, top].forEach(([hex, id, name], i) => {
  const sw = rbox(0.62, 0.075, 0.38, 0.03, fabric(hex), 0.96, y + 0.05 + i * 0.075, -3.2);
  sw.userData = { act: 'wear', type: 'top', id, hex, name }; wardTargets.push(sw); wardFissi++;
});
buildWardrobe('girl');
rbox(0.62, 0.38, 0.4, 0.03, mat(0xcfc3b4, 0.8), 0.96, 0.27, -3.2);
// pothos
const pot = add(new THREE.CylinderGeometry(0.075, 0.06, 0.1, 20), mat(0xc9bcaa, 0.8), 1.2, 2.395, -3.2);
const leafMat = mat(0x4f7a34, 0.55, 0, { side: THREE.DoubleSide });
for (let s = 0; s < 5; s++) { const x = 1.24 + s * 0.03, len = 5 + Math.floor(Math.random() * 8);
  for (let i = 0; i < len; i++) { const l = add(new THREE.SphereGeometry(0.04, 10, 8), leafMat, x + Math.sin(i * 1.3 + s) * 0.03, 2.38 - i * 0.045, -3.0 + Math.cos(i + s) * 0.03); l.scale.set(1, 1.2, 0.15); l.rotation.set(Math.random(), Math.random() * 3, Math.random()); } }
const plantTop = add(new THREE.SphereGeometry(0.1, 12, 10), leafMat, 1.2, 2.5, -3.2); plantTop.scale.set(1.2, 0.7, 1);

// doors (pivoted)
function door(hingeX, w, side) { // side: +1 hinge on the left, -1 on the right
  const piv = new THREE.Group(); piv.position.set(hingeX, 0, ZP); scene.add(piv);
  const m = rbox(w - GAP, H - 0.03, 0.03, 0.004, panelMat, side * (w / 2), H / 2, -0.015, piv);
  for (const y of [1.45, 0.95]) box(0.3, 0.016, 0.012, slotMat, side * (w - 0.22), y, 0.002, piv);
  m.userData.act = 'doors'; return { piv, m };
}
const dL = door(CX0, DIV - CX0, 1), dR = door(CX1, CX1 - DIV, -1);

// mirror
// every mirror shows the whole avatar, head included, and the phone in the hand (layer 3); from other rooms it is not redrawn
function specchio(m, vicino) {
  const g = m.getReflectionCamera, draw = m.onBeforeRender; m.getReflectionCamera = c => { const v = g.call(m, c); v.layers.enable(3); return v; };
  m.onBeforeRender = (r, s, c) => { if (!vicino()) return; const era = fpOn; setFP(false); draw.call(m, r, s, c); setFP(era); };
}
const MX = -2.7, MY = 1.25, MW = 0.76, MH = 1.9;
const mirror = new Reflector(new THREE.ShapeGeometry(pill(MW, MH), 48), {
  textureWidth: innerWidth * pr * 0.7, textureHeight: innerHeight * pr * 0.7, color: 0xd6cfc8, clipBias: 0.002, multisample: 2,
});
mirror.position.set(MX, MY, ZP + 0.004); scene.add(mirror); specchio(mirror, () => zone === 'home' && P.x < X1 && (P.z < ZF || (P.z < 5.5 && Math.abs(P.x + 2.4) < 1.2)));
const rimShape = pill(MW + 0.05, MH + 0.05); rimShape.holes.push(pill(MW, MH));
const rim = new THREE.Mesh(new THREE.ExtrudeGeometry(rimShape, { depth: 0.014, bevelEnabled: false, curveSegments: 48 }), mat(0xb88d58, 0.28, 1));
rim.position.set(MX, MY, ZP + 0.003); rim.castShadow = true; scene.add(rim);

// wall control (pill with sensor + 3 buttons)
const plate = add(new THREE.CapsuleGeometry(0.05, 0.38, 8, 20), mat(0xe9dfd2, 0.45), -3.3, 1.5, ZP + 0.006); plate.scale.z = 0.12;
add(new THREE.CylinderGeometry(0.026, 0.026, 0.006, 24), mat(0x050505, 0.2), -3.3, 1.7, ZP + 0.014).rotation.x = Math.PI / 2;
const buttons = ['doors', 'tod', 'lamp', 'ceil'].map((act, i) => {
  const b = add(new THREE.CylinderGeometry(0.027, 0.027, 0.01, 28), new THREE.MeshStandardMaterial({ color: 0xf1e8dc, roughness: 0.4, emissive: 0x000000 }), -3.3, 1.58 - i * 0.09, ZP + 0.018);
  b.rotation.x = Math.PI / 2; b.userData.act = act; b.userData.btn = true; return b;
});

/* ───────── bedroom (seen mostly in the mirror) ───────── */
const wood = mat(0xb89f84, 0.6, 0, { map: grain(25, 250, [2, 1]) });
rbox(1.72, 0.2, 2.05, 0.02, wood, 0.2, 0.18, 2.78);
rbox(1.64, 0.26, 1.98, 0.08, fabric(0xece6da), 0.2, 0.4, 2.78);
rbox(1.68, 0.16, 1.45, 0.07, fabric(0xe3dccd), 0.2, 0.55, 3.0);
rbox(1.9, 0.95, 0.12, 0.04, fabric(0xb7a998), 0.2, 0.7, ZF - 0.07);
for (const x of [-0.2, 0.6]) rbox(0.62, 0.14, 0.38, 0.07, fabric(0xf2eee6), x, 0.7, 3.45).rotation.x = -0.15;
rbox(1.68, 0.05, 0.5, 0.025, fabric(0xd2c4b0), 0.2, 0.64, 2.28);                // folded throw
const nst = rbox(0.5, 0.42, 0.4, 0.015, wood, -1.0, 0.25, 3.55);
const bLampMat = new THREE.MeshStandardMaterial({ color: 0xfff2dc, emissive: 0xffd49a, emissiveIntensity: 2.2, roughness: 0.5 });
add(new THREE.CylinderGeometry(0.02, 0.05, 0.2, 16), mat(0xd9cdbd, 0.6), -1.0, 0.56, 3.55);
const bLamp = add(new THREE.SphereGeometry(0.13, 32, 16, 0, Math.PI * 2, 0, Math.PI / 2), bLampMat, -1.0, 0.66, 3.55);
rbox(0.1, 0.05, 0.1, 0.01, mat(0xcfc2b2, 0.7), -1.18, 0.48, 3.6);
const art = canvasTex(400, 520, (g, w, h) => {
  g.fillStyle = '#d8c9b7'; g.fillRect(0, 0, w, h);
  g.fillStyle = '#a99a88'; g.beginPath(); g.ellipse(210, 240, 130, 105, 0.4, 0, 7); g.fill();
  g.strokeStyle = '#2b2622'; g.lineWidth = 26; g.lineCap = 'round'; g.beginPath(); g.moveTo(120, 210); g.bezierCurveTo(200, 180, 260, 330, 330, 280); g.stroke();
});
const frame = box(0.74, 0.96, 0.03, mat(0x3a332d, 0.6), 0.2, 1.7, ZF - 0.02); add(new THREE.PlaneGeometry(0.66, 0.88), new THREE.MeshStandardMaterial({ map: art, roughness: 0.8 }), 0.2, 1.7, ZF - 0.037).rotation.y = Math.PI;
// rug
const rugT = grain(80, 240, [10, 7]);
const rug = new THREE.Mesh(new THREE.PlaneGeometry(3.4, 2.6), mat(0xd9ccb9, 1, 0, { map: rugT, bumpMap: rugT, bumpScale: 2.4 }));
rug.rotation.x = -Math.PI / 2; rug.position.set(-1.6, 0.006, 1.2); rug.receiveShadow = true; scene.add(rug);
// plant by the window
const pot2 = add(new THREE.CylinderGeometry(0.16, 0.12, 0.3, 24), mat(0xc4b6a3, 0.8), -3.2, 0.15, 2.9);
for (let i = 0; i < 9; i++) { const l = add(new THREE.SphereGeometry(0.2, 12, 10), mat(0x3c6a2c, 0.55, 0, { side: THREE.DoubleSide }), -3.2 + Math.cos(i * 0.7) * 0.17, 0.5 + i * 0.1, 2.9 + Math.sin(i * 0.7) * 0.17); l.scale.set(0.22, 1, 0.7); l.rotation.z = Math.cos(i) * 0.5; }

/* ───────── window + outside panorama ───────── */
const winMat = mat(0xf3efe8, 0.5);
{ const t = 0.05, xw = X0 + 0.04, zL = WZ - WW / 2, zR = WZ + WW / 2;
  for (const z of [zL, zR, WZ - WW / 6, WZ + WW / 6]) box(0.1, WY1 - WY0 + t, t, winMat, xw, (WY0 + WY1) / 2, z);
  for (const y of [WY0, WY1, 1.95]) box(0.1, t, WW + t, winMat, xw, y, WZ); }
const glass = new THREE.Mesh(new THREE.PlaneGeometry(WW, WY1 - WY0), new THREE.MeshPhysicalMaterial({ color: 0xffffff, roughness: 0, transparent: true, opacity: 0.05 }));
glass.rotation.y = Math.PI / 2; glass.position.set(X0 + 0.02, (WY0 + WY1) / 2, WZ); scene.add(glass);

// sky dome
const sky = { top: new THREE.Color(), bot: new THREE.Color(), col: new THREE.Color(), dir: new THREE.Vector3(), night: { value: 0 } };
const dome = new THREE.Mesh(new THREE.SphereGeometry(300, 48, 24), new THREE.ShaderMaterial({
  side: THREE.BackSide, depthWrite: false, fog: false,
  uniforms: { top: { value: sky.top }, bot: { value: sky.bot }, sunCol: { value: sky.col }, sunDir: { value: sky.dir }, night: sky.night },
  vertexShader: 'varying vec3 vP; void main(){ vP=position; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }',
  fragmentShader: `varying vec3 vP; uniform vec3 top,bot,sunCol,sunDir; uniform float night;
    float h(vec3 p){ return fract(sin(dot(p,vec3(12.9898,78.233,37.719)))*43758.5453); }
    void main(){ vec3 d=normalize(vP); float y=max(d.y,0.);
      vec3 c=mix(bot,top,pow(y,.45)); float s=max(dot(d,sunDir),0.);
      c+=sunCol*(pow(s,900.)*14.+pow(s,60.)*.5+pow(s,6.)*.12);
      vec3 q=floor(d*260.); float st=step(.9965,h(q))*night*smoothstep(.02,.3,d.y); c+=vec3(st);
      if(d.y<0.) c=mix(bot,bot*.5,min(1.,-d.y*6.));
      gl_FragColor=vec4(c,1.); }`,
}));
dome.renderOrder = -10; scene.add(dome);

// skyline layers
function skylineTex(seed, minH, maxH, lit) {
  let s = seed; const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647;
  return canvasTex(2048, 512, (g, w, h) => {
    let x = 0;
    while (x < w) {
      const bw = 40 + rnd() * 110, bh = minH + rnd() * (maxH - minH);
      if (!lit) { g.fillStyle = `hsl(${210 + rnd() * 20},${8 + rnd() * 10}%,${52 + rnd() * 22}%)`; g.fillRect(x, h - bh, bw, bh); g.fillStyle = 'rgba(255,255,255,.12)'; g.fillRect(x, h - bh, bw * 0.35, bh); }
      for (let wy = h - bh + 10; wy < h - 8; wy += 14) for (let wx = x + 6; wx < x + bw - 8; wx += 12) {
        if (lit) { if (rnd() > 0.55) { g.fillStyle = rnd() > 0.3 ? '#ffd9a0' : '#bcd8ff'; g.fillRect(wx, wy, 5, 7); } }
        else { g.fillStyle = 'rgba(40,60,90,.35)'; g.fillRect(wx, wy, 5, 7); }
      }
      x += bw + rnd() * 10;
    }
  }, null);
}
const cityLayers = [[-48, 1, 0.1, 250], [-85, 2, 0.35, 320], [-140, 3, 0.6, 380]].map(([x, seed, haze, mh]) => {
  const col = new THREE.MeshBasicMaterial({ map: skylineTex(seed * 977, 60, mh, false), transparent: true, alphaTest: 0.5, fog: false });
  const win = new THREE.MeshBasicMaterial({ map: skylineTex(seed * 977, 60, mh, true), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, opacity: 0, fog: false });
  for (const [m, dx] of [[col, 0], [win, 0.4]]) { const p = new THREE.Mesh(new THREE.PlaneGeometry(260 * (-x / 48) * 0.6, 70 * (-x / 48) * 0.6), m); p.rotation.y = Math.PI / 2; p.position.set(x + dx, -30 + 35 * (-x / 48) * 0.6, 0); scene.add(p); }
  return { col, win, haze };
});
const grd = new THREE.Mesh(new THREE.PlaneGeometry(800, 800), new THREE.MeshBasicMaterial({ color: 0x20261f })); grd.rotation.x = -Math.PI / 2; grd.position.y = -34; scene.add(grd);
// terrace + railing
add(new THREE.BoxGeometry(3.2, 0.1, 9), mat(0x8c8479, 0.7, 0, { map: grain(30, 245, [2, 4]) }), X0 - 1.6, -0.06, 0.2);
{ const st = mat(0xb3aa9e, 0.85, 0, { map: grain(30, 245, [3, 1]) }); // terrace parapet (stone) + coping
  box(0.25, 1.05, 9, st, X0 - 3.1, 0.52, 0.2); box(0.32, 0.06, 9.1, mat(0xc9c1b6, 0.7), X0 - 3.1, 1.07, 0.2);
  for (const z of [-4.3, 4.7]) { box(3.2, 1.05, 0.25, st, X0 - 1.6, 0.52, z); box(3.25, 0.06, 0.32, mat(0xc9c1b6, 0.7), X0 - 1.6, 1.07, z); } }
// trees
const leafM = [0x4f7a34, 0x5d8a3c, 0x3f6a2c].map(c => mat(c, 0.7, 0, { side: THREE.DoubleSide }));
for (const [tx, tz, ty, sc] of [[-12, -5, 6, 1.2], [-10, 5.5, 4, 1]]) {
  add(new THREE.CylinderGeometry(0.2 * sc, 0.32 * sc, ty + 34, 10), mat(0x4a3b2e, 1), tx, (ty - 34) / 2, tz, scene, { cast: false, recv: false });
  for (let i = 0; i < 90; i++) { const r = 4 * sc * Math.cbrt(Math.random()), a = Math.random() * 6.28, b = Math.acos(2 * Math.random() - 1);
    const l = add(new THREE.IcosahedronGeometry(0.7 + Math.random() * 0.9, 1), leafM[i % 3], tx + r * Math.sin(b) * Math.cos(a), ty + 1.5 + r * Math.cos(b) * 0.8, tz + r * Math.sin(b) * Math.sin(a), scene, { cast: false, recv: false }); l.scale.y = 0.7; }
}

// curtains (sheer one is interactive)
function curtain(z0, z1, color, opacity, amp, emis) {
  const g = new THREE.PlaneGeometry(z1 - z0, 2.7, 80, 1), p = g.attributes.position;
  for (let i = 0; i < p.count; i++) p.setZ(i, Math.sin(p.getX(i) * 18) * amp);
  g.computeVertexNormals();
  const m = new THREE.MeshStandardMaterial({ color, roughness: 1, transparent: opacity < 1, opacity, side: THREE.DoubleSide, emissive: 0xffe6c4, emissiveIntensity: emis });
  const c = new THREE.Mesh(g, m); c.rotation.y = Math.PI / 2; c.position.set(X0 + 0.22, 1.4, (z0 + z1) / 2); scene.add(c); return c;
}
const SH0 = WZ - WW / 2 - 0.1, SH1 = WZ + WW / 2 + 0.1;
const sheer = curtain(SH0, SH1, 0xfff8ef, 0.55, 0.025, 0.1); sheer.userData.act = 'curt';
for (const [a, b] of [[WZ - WW / 2 - 0.55, WZ - WW / 2 + 0.35], [WZ + WW / 2 - 0.35, WZ + WW / 2 + 0.55]]) { const d = curtain(a, b, 0xd8c6b1, 1, 0.045, 0); d.receiveShadow = true; }
add(new THREE.CylinderGeometry(0.014, 0.014, 3.6, 12), mat(0x8a7a66, 0.3, 1), X0 + 0.2, 2.74, WZ).rotation.x = Math.PI / 2;

/* ───────── lights ───────── */
const hemi = new THREE.HemisphereLight(0xfff0e0, 0x8a7360, 0.55); scene.add(hemi);
const gobo = canvasTex(512, 512, (g, w, h) => {
  g.fillStyle = '#fff'; g.fillRect(0, 0, w, h); g.filter = 'blur(6px)'; g.fillStyle = '#4a4540';
  for (let b = 0; b < 7; b++) { let x = Math.random() * w, y = Math.random() * h, a = Math.random() * 6;
    for (let i = 0; i < 22; i++) { x += Math.cos(a) * 18; y += Math.sin(a) * 18; a += (Math.random() - 0.5) * 0.7;
      g.save(); g.translate(x, y); g.rotate(Math.random() * 6); g.beginPath(); g.ellipse(0, 0, 8 + Math.random() * 20, 4 + Math.random() * 9, 0, 0, 7); g.fill(); g.restore(); } }
  g.filter = 'none';
});
gobo.wrapS = gobo.wrapT = THREE.ClampToEdgeWrapping;
const SUN_T = new THREE.Vector3(-0.5, 0.5, -1.0);
const sun = new THREE.SpotLight(0xffc48a, 500, 0, 0.8, 0.5, 2);
sun.target.position.copy(SUN_T); scene.add(sun, sun.target);
sun.map = gobo; sun.castShadow = true; sun.shadow.mapSize.set(1024, 1024); sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.03; sun.shadow.radius = 5;
const wardLights = [[-0.45, 1.5, -2.7], [0.95, 1.3, -2.7]].map(p => { const l = new THREE.PointLight(0xffb868, 0, 3.2, 2); l.position.set(...p); scene.add(l); return l; });
const wLampLight = new THREE.PointLight(0xffd9a0, 0, 2, 2); wLampLight.position.set(-1.12, 1.1, -3.0); scene.add(wLampLight);
const bedLight = new THREE.PointLight(0xffc880, 5, 5, 2); bedLight.position.set(-1.0, 0.9, 3.4); scene.add(bedLight);
const ceilMat = new THREE.MeshStandardMaterial({ color: 0xffffff, emissive: 0xffe2b5, emissiveIntensity: 0 });
const ceilDiscs = [];
for (const x of [-2.4, 0, 2.4]) for (const z of [-1.4, 1.0]) { const d = new THREE.Mesh(new THREE.CircleGeometry(0.07, 24), ceilMat); d.rotation.x = Math.PI / 2; d.position.set(x, H - 0.004, z); d.userData.act = 'ceil'; scene.add(d); ceilDiscs.push(d); }
const ceilLights = [[-1.2, 2.1, -1.0], [1.6, 2.1, 1.0]].map(p => { const l = new THREE.PointLight(0xffd9a8, 0, 9, 2); l.position.set(...p); scene.add(l); return l; });

// time of day: 0 day · 1 golden hour · 2 night
const K = { top: [0x5b8fd0, 0x6f86b8, 0x04081a], bot: [0xcfe2f0, 0xffb27a, 0x0e1630], col: [0xfff2dc, 0xffa65a, 0x8ca6ff], elev: [24, 8, 30],
  spot: [520, 430, 60], hemi: [0.7, 0.45, 0.1], env: [0.38, 0.28, 0.05], exp: [0.85, 0.85, 1.05], city: [0xffffff, 0xf0c4a0, 0x2a3350], glow: [0, 0.12, 1] };
const ks = (a, t) => { const i = Math.min(1, Math.floor(t)), f = t - i; return a[i] + (a[i + 1] - a[i]) * f; };
const kc = (a, t, out) => { const i = Math.min(1, Math.floor(t)), f = t - i; return out.set(a[i]).lerp(_c.set(a[i + 1]), f); };
const _c = new THREE.Color();
const _sd = new THREE.Vector3();
function applyTod(t, curtOpen) {
  kc(K.top, t, sky.top); kc(K.bot, t, sky.bot); kc(K.col, t, sky.col);
  const e = ks(K.elev, t) * Math.PI / 180; sky.dir.set(-Math.cos(e), Math.sin(e), 0.18).normalize();
  if (hdrNow.sun) sky.dir.copy(hdrNow.sun);   // real sun position from the HDR photo
  _sd.copy(sky.dir); if (_sd.y > 0.42) { const hz = Math.hypot(_sd.x, _sd.z); _sd.set(_sd.x / hz * 0.907, 0.42, _sd.z / hz * 0.907); } // keep the bedroom sun low enough to enter the window
  sun.position.copy(SUN_T).addScaledVector(_sd, 10); sun.color.copy(sky.col);
  sun.intensity = ks(K.spot, t) * (0.55 + 0.45 * curtOpen);
  const out = !!OUTDOOR[zone]; hemi.intensity = ks(K.hemi, t) * (out ? 0.5 : 1); scene.environmentIntensity = ks(K.env, t) * (out ? 2.6 : 1);
  const bgI = zone === 'roof' ? ks([1, 0.7, 0.13], t) : zone === 'beach' ? ks([1, 1, 0.13], t) : ks([1, 0.7, 0.06], t); scene.backgroundIntensity = bgI; for (const k in groundSky) groundSky[k]?.material.color.setScalar(bgI); renderer.toneMappingExposure = ks(K.exp, t);
  sky.night.value = THREE.MathUtils.clamp(t - 1, 0, 1);
  const tint = kc(K.city, t, new THREE.Color()), gl = ks(K.glow, t);
  for (const L of cityLayers) { L.col.color.copy(tint).lerp(sky.bot, L.haze); L.win.opacity = gl * (1 - L.haze * 0.5); }
  if (scene.background?.isColor) scene.background.copy(sky.bot);
  skyLight.color.copy(sky.col); skyLight.intensity = ks([3.2, 2.2, 0.35], t); skyLight.position.copy(skyLight.target.position).addScaledVector(sky.dir, 40);
}

/* ───────── avatars (GLB, Mixamo-rigged) + real walk/idle clips retargeted onto them ───────── */
const loader = new GLTFLoader();
loader.register(p => ({ name: 'KHR_materials_pbrSpecularGlossiness',   // old exporters (Sketchfab/Mixamo): read the diffuse texture instead of showing white
  getMaterialType: i => p.json.materials[i].extensions?.KHR_materials_pbrSpecularGlossiness ? THREE.MeshStandardMaterial : null,
  extendMaterialParams(i, params) { const e = p.json.materials[i].extensions?.KHR_materials_pbrSpecularGlossiness; if (!e) return Promise.resolve();
    params.color = new THREE.Color().fromArray(e.diffuseFactor || [1, 1, 1]); params.roughness = 1 - (e.glossinessFactor ?? 0.5); params.metalness = 0;
    return e.diffuseTexture ? p.assignTexture(params, 'map', e.diffuseTexture, THREE.SRGBColorSpace) : Promise.resolve(); } }));
const AV = { girl: { url: import.meta.env.BASE_URL + 'models/mitu_girl_model.glb', h: 1.64, gl: [0.057, -0.1, 1] }, boy: { url: import.meta.env.BASE_URL + 'models/michel_v3.glb', h: 1.78, gl: [0.1, -0.16, 1.05] } };
const avatar = new THREE.Group(); scene.add(avatar);
const loaded = {}; let cur = null, EYE = 1.65, eyeNow = 1.65, fpOn = true;

// VR headset (only seen in the mirror: hidden in first person)
const visorG = new THREE.Group(); scene.add(visorG);
{ // smart glasses (wayfarer frame, tinted lenses, tiny camera) — faces -z
  const fr = mat(0x0c0c0e, 0.25, 0.3), lens = new THREE.MeshPhysicalMaterial({ color: 0x1b2433, roughness: 0.04, metalness: 0.3, transparent: true, opacity: 0.72 });
  for (const s of [-1, 1]) { rbox(0.052, 0.038, 0.01, 0.012, fr, s * 0.031, 0, 0, visorG, { cast: false }); add(new THREE.PlaneGeometry(0.042, 0.028), lens, s * 0.031, 0, -0.0055, visorG, { cast: false }).rotation.y = Math.PI;
    box(0.005, 0.009, 0.13, fr, s * 0.059, 0.006, 0.066, visorG, { cast: false }); }
  box(0.014, 0.006, 0.008, fr, 0, 0.008, 0, visorG, { cast: false }); box(0.122, 0.008, 0.01, fr, 0, 0.017, 0, visorG, { cast: false });
  add(new THREE.CylinderGeometry(0.0035, 0.0035, 0.004, 12), mat(0x000000, 0.1, 1), 0.056, 0.014, -0.006, visorG, { cast: false }).rotation.x = Math.PI / 2;
}
visorG.visible = false;

const AX = new THREE.Vector3(1, 0, 0), AY = new THREE.Vector3(0, 1, 0), AZ = new THREE.Vector3(0, 0, 1);
const _a = new THREE.Quaternion(), _p = new THREE.Quaternion(), _m = new THREE.Quaternion(), _R = new THREE.Quaternion(), _t = new THREE.Quaternion(), _s = new THREE.Quaternion(), _w = new THREE.Quaternion();
const Rq = (...pr) => { _R.identity(); for (const [ax, an] of pr) { _a.setFromAxisAngle(ax, an); _R.premultiply(_a); } return _R; };
const norm = n => n.replace(/^mixamorig:?/, '').replace(/_\d+$/, '');

// animation source: Mixamo X Bot (three.js examples, MIT): natural idle / walk / run
let SRC = null;
async function loadSource() {
  if (SRC) return SRC;
  const g = await loader.loadAsync(import.meta.env.BASE_URL + 'models/xbot.glb'), model = g.scene; model.updateMatrixWorld(true);
  const B = {}, box = new THREE.Box3().setFromObject(model, true);
  model.traverse(o => { if (o.isBone) B[norm(o.name)] = { b: o, restInv: o.getWorldQuaternion(new THREE.Quaternion()).invert() }; });
  const mixer = new THREE.AnimationMixer(model), act = {};
  const CL = { idle: 'Idle', walk: 'Walk', run: 'Run', Idle: 'Idle', Walk: 'Walk', Run: 'Run' };
  for (const c of g.animations) if (CL[c.name]) { act[CL[c.name]] = mixer.clipAction(c); act[CL[c.name]].play(); }
  const pos = n => B[n].b.getWorldPosition(new THREE.Vector3()), armAng = S => { const v = pos(S + 'ForeArm').sub(pos(S + 'Arm')); return Math.atan2(-v.y, Math.hypot(v.x, v.z)); };
  const fwd = pos('LeftToeBase').z - pos('LeftFoot').z, Q = fwd < 0 ? new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), Math.PI) : new THREE.Quaternion(); // our avatars face +z
  return (SRC = { model, mixer, act, B, Q, ang: { Left: armAng('Left'), Right: armAng('Right') }, h: box.max.y - box.min.y, hy: B.Hips.b.getWorldPosition(new THREE.Vector3()).y });
}

// bone driving: R = world-space (model frame) rotation applied on top of the rest pose
function setB(n, R) {
  const e = cur.B[n]; if (!e) return;
  e.b.parent.getWorldQuaternion(_p); cur.model.getWorldQuaternion(_m); _p.premultiply(_m.invert());
  e.b.quaternion.copy(_t.copy(_p).invert().multiply(R).multiply(_p).multiply(e.rest));
}
function addB(n, R) { // same, but on top of the current (animated) pose
  const e = cur.B[n]; if (!e) return;
  e.b.parent.getWorldQuaternion(_p); cur.model.getWorldQuaternion(_m); _p.premultiply(_m.invert());
  e.b.quaternion.copy(_t.copy(_p).invert().multiply(R).multiply(_p).multiply(e.b.quaternion));
}

/** Moves the triangles that follow the head bone to a mesh of their own, hidden in first person: a face can then never come into view, whatever the pose. */
function staccaTesta(o, tutta) { // tutta: a mesh that is only head and neck goes away whole, and its open lower edge is closed under the collar
  const { skinIndex: si, skinWeight: sw } = o.geometry.attributes, idx = o.geometry.index; if (!si || !idx) return null;
  const testa = o.skeleton.bones.map(b => { for (; b?.isBone; b = b.parent) if (norm(b.name) === 'Head') return true; return false; });
  const di = v => { let w = 0; for (let k = 0; k < 4; k++) if (testa[si.getComponent(v, k)]) w += sw.getComponent(v, k); return w > 0.5; };
  const su = [], giu = []; for (let i = 0; i < idx.count; i += 3) { const t = [idx.getX(i), idx.getX(i + 1), idx.getX(i + 2)]; (tutta || t.every(di) ? su : giu).push(...t); }
  if (!su.length || !(tutta || giu.length)) return null;
  const p = o.geometry.attributes.position, chi = v => `${p.getX(v).toFixed(5)},${p.getY(v).toFixed(5)},${p.getZ(v).toFixed(5)}`, bordi = new Set(); // close the cut, or looking down shows the hollow body
  const L = tutta ? su : giu; for (let i = 0; i < L.length; i += 3) for (let k = 0; k < 3; k++) bordi.add(chi(L[i + (k + 1) % 3]) + '|' + chi(L[i + k]));
  const orlo = []; for (let i = 0; i < su.length; i += 3) for (let k = 0; k < 3; k++) { const a = su[i + k], b = su[i + (k + 1) % 3]; if (tutta ? !di(a) && !di(b) && !bordi.has(chi(a) + '|' + chi(b)) : bordi.has(chi(a) + '|' + chi(b))) orlo.push(orlo[0] ?? a, a, b); }
  const g = new THREE.BufferGeometry(); for (const k in o.geometry.attributes) g.setAttribute(k, o.geometry.attributes[k]); g.setIndex(su); o.geometry.setIndex(giu);
  if (orlo.length) { // the lid has its own points; on a face they would cross the lips, so there all take the skin colour of one
    const n = p.count; for (const k in o.geometry.attributes) { const A = o.geometry.attributes[k], B = new THREE.BufferAttribute(new A.array.constructor((n + orlo.length) * A.itemSize), A.itemSize, A.normalized);
      for (let v = 0; v < n + orlo.length; v++) for (let c = 0; c < A.itemSize; c++) B.setComponent(v, c, A.getComponent(v < n ? v : tutta && /uv|normal|tangent/.test(k) ? orlo[0] : orlo[v - n], c)); o.geometry.setAttribute(k, B); }
    o.geometry.setIndex([...giu, ...orlo.map((_, i) => n + i)]);
  }
  const h = new THREE.SkinnedMesh(g, o.material); h.name = 'testa'; h.bind(o.skeleton, o.bindMatrix); h.position.copy(o.position); h.quaternion.copy(o.quaternion); h.scale.copy(o.scale); h.castShadow = true; h.frustumCulled = false;
  return h;
}
async function loadAvatar(key, onP) {
  if (loaded[key]) return loaded[key];
  await loadSource();
  const [{ scene: model }, vestiti] = await Promise.all([loader.loadAsync(AV[key].url, e => e.total && onP?.(Math.round(e.loaded / e.total * 100))), loader.loadAsync(import.meta.env.BASE_URL + `models/capi_${key}.glb`)]), capi = {};
  vestiti.scene.children.forEach((o, i) => { const { name, extras } = vestiti.parser.json.nodes[i]; capi[name] = (o.isMesh ? [o] : o.children).map(m => { const tinta = m.material.name === 'stoffa'; return { geo: m.geometry, tinta, n: tinta ? extras.n : extras.m }; }); });
  model.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(model, true);
  model.scale.multiplyScalar(AV[key].h / (box.max.y - box.min.y)); model.updateMatrixWorld(true);
  box.setFromObject(model, true); model.position.y -= box.min.y;
  const hide = [], B = {};
  model.traverse(o => {
    if (o.isBone) B[norm(o.name)] = { b: o, rest: o.quaternion.clone(), restW: null };
    if (!o.isMesh) return;
    o.castShadow = true; o.frustumCulled = false;
    const m = o.material, head = /hair|lash|head|eye|cornea|teeth/i.test(m.name + o.name);
    if (head) hide.push(o); else { m.transparent = false; m.opacity = 1; m.depthWrite = true; m.alphaTest = 0; }
    if (m.metalness > 0.2) m.metalness = 0.05; m.envMapIntensity = 0.6; if (!head && m.color) m.color.multiplyScalar(0.8);
  });
  const corpi = []; model.traverse(o => { if (o.isSkinnedMesh && !/hair|lash|eye|cornea|teeth/i.test(o.material.name + o.name)) corpi.push(o); });
  for (const o of corpi) { const i = hide.indexOf(o), h = staccaTesta(o, i >= 0); if (h) { o.parent.add(h); i < 0 ? hide.push(h) : hide[i] = h; } } // face and neck may be one mesh: only the face hides
  const flip = new THREE.Group(); flip.rotation.y = Math.PI; flip.add(model); flip.updateMatrixWorld(true);
  let body = null; model.traverse(o => { if (o.isSkinnedMesh && /body/i.test(o.material.name)) body ||= o; });
  const rec = { flip, model, B, hide, key, capi, body };
  // match the arm rest angle of the animation source (girl is T-pose, boy A-pose) so the clips' motion maps correctly
  const prev = cur; cur = rec; const P3 = n => B[n].b.getWorldPosition(new THREE.Vector3());
  for (const [S, sg] of [['Left', 1], ['Right', -1]]) {
    const v = P3(S + 'ForeArm').sub(P3(S + 'Arm')), ang = Math.atan2(-v.y, Math.hypot(v.x, v.z));
    setB(S + 'Arm', Rq([AZ, sg * (ang - SRC.ang[S])])); B[S + 'Arm'].rest.copy(B[S + 'Arm'].b.quaternion);
  }
  model.getWorldQuaternion(_m); const iM = _m.clone().invert();
  for (const k in B) B[k].restW = B[k].b.getWorldQuaternion(new THREE.Quaternion()).premultiply(iM);
  rec.hq0inv = B.Head.b.getWorldQuaternion(new THREE.Quaternion()).invert(); rec.hipY = B.Hips.b.getWorldPosition(new THREE.Vector3()).y;   // head orientation at rest = glasses frame
  cur = prev;
  const hp = new THREE.Vector3(); B.Head.b.getWorldPosition(hp);
  return (loaded[key] = Object.assign(rec, { eye: hp.y + 0.095 * AV[key].h / 1.75, hx: hp.x, hz: hp.z }));
}
async function selectAvatar(key, onP) {
  const a = await loadAvatar(key, onP);
  if (cur) avatar.remove(cur.flip);
  cur = a; avatar.add(a.flip); EYE = a.eye; setFP(true);
}
let camerino = null; let tp = false, tpDist = 1.5; // C: outside (selfie) view of your avatar
function setFP(on) { on = on && !tp; fpOn = on; if (!cur) return; cur.hide.forEach(o => o.visible = !on); visorG.visible = !on && !!cur && camerino?.device !== 'specchio'; }

const FING = ['Index', 'Middle', 'Ring', 'Pinky', 'Thumb'], JW = [0.8, 1.1, 0.8];
const _lat = new THREE.Vector3(), _l2 = new THREE.Vector3();
function curlR(c, sg = cur.cs ?? 1) { // curl about the knuckle line (index->pinky), whatever the hand orientation
  const B = cur.B; B.RightHandIndex1.b.getWorldPosition(_lat); B.RightHandPinky1.b.getWorldPosition(_l2); const ax = _lat.sub(_l2).applyQuaternion(_iM).normalize();
  for (const f of FING) if (f !== 'Thumb') for (let j = 1; j <= 3; j++) setB(`RightHand${f}${j}`, Rq([ax, sg * c[f] * JW[j - 1]]));
}
const _A = new THREE.Vector3(), _Bv = new THREE.Vector3(), _T = new THREE.Vector3(), _S = new THREE.Vector3(), _E = new THREE.Vector3(), _Hh = new THREE.Vector3(), _aq = new THREE.Quaternion();
function armIK(t, pn) { // right hand held in front of the eyes (visible in first person): CCD on arm + forearm, elbow pointed down/out, fingers forward
  const B = cur.B, k = AV[cur.key].h / 1.75, yaw = P.yaw, pit = P.pitch * 0.5, cp = Math.cos(pit);
  const fx = -Math.sin(yaw) * cp, fy = Math.sin(pit), fz = -Math.cos(yaw) * cp, rx = Math.cos(yaw), rz = -Math.sin(yaw);
  _T.set(P.x + fx * 0.42 * k + rx * 0.16 * k, eyeNow + fy * 0.42 * k - 0.25 * k + Math.sin(t * 1.1) * 0.004, P.z + fz * 0.42 * k + rz * 0.16 * k);
  reach(rx, rz);
  // hand: fingers point forward and a bit up
  B.RightHand.b.getWorldPosition(_Hh); B.RightHandMiddle1.b.getWorldPosition(_A); _A.sub(_Hh).applyQuaternion(_iM).normalize();
  _Bv.set(fx, fy + 0.5, fz).normalize().applyQuaternion(_iM); _aq.setFromUnitVectors(_A, _Bv); addB('RightHand', _aq);
}
function reach(rx, rz) { // wrist to _T: CCD on arm + forearm
  const B = cur.B;
  setB('RightArm', Rq([AZ, 1.2 - SRC.ang.Right], [AX, -0.6])); setB('RightForeArm', Rq([AX, -1.4])); setB('RightHand', _id);
  for (let it = 0; it < 10; it++) for (const n of ['RightForeArm', 'RightArm']) {
    B[n].b.getWorldPosition(_S); B.RightHand.b.getWorldPosition(_Hh);
    _A.copy(_Hh).sub(_S).applyQuaternion(_iM).normalize(); _Bv.copy(_T).sub(_S).applyQuaternion(_iM).normalize(); _aq.setFromUnitVectors(_A, _Bv); addB(n, _aq);
  }
  // swing the elbow around the shoulder->hand axis so it points down and slightly out
  B.RightArm.b.getWorldPosition(_S); B.RightForeArm.b.getWorldPosition(_E); B.RightHand.b.getWorldPosition(_Hh);
  const axis = _A.copy(_Hh).sub(_S).normalize(), e = _E.sub(_S), pole = _Bv.set(rx * 0.5, -1, rz * 0.5);
  e.addScaledVector(axis, -e.dot(axis)); pole.addScaledVector(axis, -pole.dot(axis));
  if (e.lengthSq() > 1e-8 && pole.lengthSq() > 1e-8) { e.normalize(); pole.normalize(); const ang = Math.atan2(_l2.copy(e).cross(pole).dot(axis), e.dot(pole)); _aq.setFromAxisAngle(axis.applyQuaternion(_iM).normalize(), ang); addB('RightArm', _aq); }
}
const _ta = new THREE.Vector3(), _tt = new THREE.Vector3(), _tg = new THREE.Vector3(), _tq = new THREE.Quaternion(), _id = new THREE.Quaternion();
function thumbIK(pn) { // thumb rests on the curled middle finger; on tap it goes to the index tip (pinch). CCD over the thumb joints
  const B = cur.B, n = B.RightHandThumb4 ? 4 : 3, tip = B['RightHandThumb' + n].b, mid = B.RightHandMiddle2.b, ix = (B.RightHandIndex4 || B.RightHandIndex3).b, hand = B.RightHand.b;
  for (let j = 1; j < n; j++) setB('RightHandThumb' + j, _id);
  mid.getWorldPosition(_tg); hand.getWorldPosition(_ta); _tg.add(_tt.copy(_tg).sub(_ta).normalize().multiplyScalar(0.009 * AV[cur.key].h / 1.75));
  ix.getWorldPosition(_ta); _tg.lerp(_ta, pn);
  for (let it = 0; it < 6; it++) for (let j = n - 1; j >= 1; j--) {
    const jb = B['RightHandThumb' + j].b; jb.getWorldPosition(_ta); tip.getWorldPosition(_tt);
    const va = _tt.sub(_ta).applyQuaternion(_iM).normalize(), vb = _tmp.copy(_tg).sub(_ta).applyQuaternion(_iM).normalize();
    _tq.setFromUnitVectors(va, vb); _tq.slerp(_id, 0.45); addB('RightHandThumb' + j, _tq);
  }
}
const _tmp = new THREE.Vector3();
function calibrateCurl() { // pick the curl direction that brings the fingertips closer to the palm
  const d = sg => { curlR({ Index: 1, Middle: 1, Ring: 1, Pinky: 1, Thumb: 0 }, sg); return cur.B.RightHandMiddle3.b.getWorldPosition(_hp2).distanceTo(cur.B.RightHand.b.getWorldPosition(_hp)); };
  const a = d(1), b = d(-1); cur.cs = a < b ? 1 : -1;
}

const QY = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), Math.PI), _iM = new THREE.Quaternion(), _hp2 = new THREE.Vector3();
function animateRig(dt, t, speed, pn, lookX, pitch) {
  // clip blend: idle -> walk -> run
  const s = Math.min(speed, 1), r = THREE.MathUtils.clamp((speed - 1) / 0.25, 0, 1);
  SRC.act.Idle.setEffectiveWeight(1 - s); SRC.act.Walk.setEffectiveWeight(s * (1 - r)); SRC.act.Run.setEffectiveWeight(s * r);
  SRC.mixer.update(dt); SRC.model.updateMatrixWorld(true);
  // world-space retarget: delta from the source rest pose applied to the target rest pose
  cur.model.getWorldQuaternion(_iM).invert();
  for (const k in cur.B) {
    const sb = SRC.B[k]; if (!sb || k === 'HeadTop_End') continue; const e = cur.B[k];
    sb.b.getWorldQuaternion(_s); _w.copy(SRC.Q).multiply(_s).multiply(sb.restInv).multiply(SRC.Q).multiply(e.restW); // SRC.Q: re-orients the source if it faces -z
    e.b.parent.getWorldQuaternion(_p).premultiply(_iM);
    e.b.quaternion.copy(_p.invert().multiply(_w));
  }
  SRC.B.Hips.b.getWorldPosition(_hp2); cur.flip.position.y = (_hp2.y - SRC.hy) * (AV[cur.key].h / SRC.h) * (1 - sitT) - sitDrop * sitT; cur.flip.position.z = 0.1 * sitT;  // sitting: hips drop BEFORE the arm IK so the hand stays in view
  // look: spine/neck/head follow the camera
  addB('Spine2', Rq([AX, -pitch * 0.1], [AY, lookX * 0.1])); addB('Neck', Rq([AX, -pitch * 0.25], [AY, lookX * 0.3])); addB('Head', Rq([AX, -pitch * 0.4], [AY, lookX * 0.5]));
  // right arm: pointing pose (overrides the clip), tap = pinch
  armIK(t, pn);
  if (cur.cs === undefined) calibrateCurl();
  curlR({ Index: pn * 0.7, Middle: 1.0, Ring: 1.05, Pinky: 1.1 }); thumbIK(pn);
}
const _v1 = new THREE.Vector3(), _v2 = new THREE.Vector3(), _v3 = new THREE.Vector3(), _v4 = new THREE.Vector3(), _v5 = new THREE.Vector3(), _v6 = new THREE.Vector3(), _hp = new THREE.Vector3(), _q = new THREE.Quaternion(), _q2 = new THREE.Quaternion(), _off = new THREE.Vector3();
function placeAvatar(by, lookX, pitch) {
  const k = AV[cur.key].h / 1.75;
  _off.set(cur.hx, 0, cur.hz).applyAxisAngle(AY, by);
  avatar.position.set(P.x + Math.sin(by) * 0.09 - _off.x, 0, P.z + Math.cos(by) * 0.09 - _off.z); avatar.rotation.y = by;
  cur.B.Head.b.getWorldPosition(_hp);
  cur.B.Head.b.getWorldQuaternion(_q); visorG.quaternion.copy(_q).multiply(cur.hq0inv); const gl = AV[cur.key].gl; visorG.scale.setScalar(k * gl[2]);
  visorG.position.copy(_hp).add(_off.set(0, gl[0] * k, gl[1] * k).applyQuaternion(visorG.quaternion));
}

/* ───────── phone in hand: the avatar's own arm, drawn over the DOM phone (fingers behind it, thumb in front) ───────── */
const PH = 0.158, PW = PH * 434 / 906, HD = 0.4, hand = { want: true, r: 0, press: 0, tx: 0.045, ty: 0.026, shown: false, wx: 0.078, wy: -0.066, wz: -0.056, fx: -0.95, fy: 0.3, c: 0.6 };
const phoneShape = (w, h, q) => { const s = new THREE.Shape(), x = w / 2 - q, y = h / 2 - q; s.absarc(x, y, q, 0, Math.PI / 2); s.absarc(-x, y, q, Math.PI / 2, Math.PI); s.absarc(-x, -y, q, Math.PI, Math.PI * 1.5); s.absarc(x, -y, q, Math.PI * 1.5, Math.PI * 2); return s; };
const phoneGeo = new THREE.ExtrudeGeometry(phoneShape(PW, PH, 0.0125), { depth: 0.008, bevelEnabled: false }).translate(0, 0, -0.008);
const phoneMask = new THREE.Mesh(phoneGeo, new THREE.MeshBasicMaterial({ colorWrite: false })); phoneMask.renderOrder = -1; phoneMask.layers.set(2); phoneMask.visible = false; scene.add(phoneMask);
const phoneMir = new THREE.Mesh(phoneGeo, mat(0xb9b1a9, 0.3, 0.8)); phoneMir.layers.set(3); phoneMir.visible = false; scene.add(phoneMir); // only mirrors see this one
{ const f = new THREE.Mesh(new THREE.ShapeGeometry(phoneShape(PW - 0.005, PH - 0.005, 0.0105)), new THREE.MeshBasicMaterial({ color: 0xf3ebe0 })); f.position.z = 0.0004; f.layers.set(3); phoneMir.add(f); }
const hcv = document.createElement('canvas'), hcx = hcv.getContext('2d'); hcv.id = 'mano'; document.body.append(hcv);
const hcam = new THREE.PerspectiveCamera(20, 1, 0.12, 3); hcam.layers.set(2); scene.add(hcam);
const _px = new THREE.Vector3(), _py = new THREE.Vector3(), _pz = new THREE.Vector3(), _pp = new THREE.Vector3(), _pq = new THREE.Quaternion(), _qa = new THREE.Quaternion(), _qb = new THREE.Quaternion(), _mb = new THREE.Matrix4(), _f = new THREE.Vector3(), _l = new THREE.Vector3(), _n = new THREE.Vector3();
const _ap = new THREE.Vector3(), _eu = new THREE.Euler(), _mm = new THREE.Matrix4(), _mc = new THREE.Matrix4(), _one = new THREE.Vector3(1, 1, 1);
const basis = (f, l, q) => { f.normalize(); l.addScaledVector(f, -l.dot(f)).normalize(); _n.crossVectors(l, f); return q.setFromRotationMatrix(_mb.makeBasis(l, f, _n)); };
function grip(pos, quat) { // right hand around a phone centred at pos, screen facing the phone's +z
  const B = cur.B, k = AV[cur.key].h / 1.75; avatar.updateMatrixWorld(true); cur.model.getWorldQuaternion(_iM).invert();
  _px.set(1, 0, 0).applyQuaternion(quat); _py.set(0, 1, 0).applyQuaternion(quat); _pz.set(0, 0, 1).applyQuaternion(quat);
  const at = (o, x, y, z) => o.copy(pos).addScaledVector(_px, x).addScaledVector(_py, y).addScaledVector(_pz, z);
  at(_T, hand.wx * k, hand.wy * k, hand.wz * k); reach(Math.cos(P.yaw), -Math.sin(P.yaw));
  B.RightHand.b.getWorldPosition(_Hh); avatar.position.add(_T).sub(_Hh); avatar.updateMatrixWorld(true); // lean in when the arm is too short
  B.RightHand.b.getWorldPosition(_Hh); B.RightHandMiddle1.b.getWorldPosition(_f).sub(_Hh).applyQuaternion(_iM);
  B.RightHandIndex1.b.getWorldPosition(_l); B.RightHandPinky1.b.getWorldPosition(_l2); _l.sub(_l2).applyQuaternion(_iM); basis(_f, _l, _qa);
  _f.copy(_px).multiplyScalar(hand.fx).addScaledVector(_py, hand.fy).applyQuaternion(_iM); _l.copy(_px).multiplyScalar(hand.fy).addScaledVector(_py, -hand.fx).applyQuaternion(_iM); basis(_f, _l, _qb);
  addB('RightHand', _qb.multiply(_qa.invert()));
  if (cur.cs === undefined) calibrateCurl();
  curlR({ Index: hand.c, Middle: hand.c, Ring: hand.c + 0.04, Pinky: hand.c + 0.08 });
  // thumb: rests on the right edge of the glass, reaches for the last touch
  const n = B.RightHandThumb4 ? 4 : 3, tip = B['RightHandThumb' + n].b; for (let j = 1; j < n; j++) setB('RightHandThumb' + j, _id);
  at(_tg, hand.tx, hand.ty, 0.012 - hand.press * 0.006);
  for (let it = 0; it < 8; it++) for (let j = n - 1; j >= 1; j--) { B['RightHandThumb' + j].b.getWorldPosition(_ta); tip.getWorldPosition(_tt);
    const a = _tt.sub(_ta).applyQuaternion(_iM).normalize(), b = _tmp.copy(_tg).sub(_ta).applyQuaternion(_iM).normalize(); _tq.setFromUnitVectors(a, b).slerp(_id, 0.4); addB('RightHandThumb' + j, _tq); }
}
/* the phone's camera films the room: back lens looks where you look, front lens looks at the avatar */
const lcam = new THREE.PerspectiveCamera(48, 2 / 3, 0.05, 200), lcv = document.createElement('canvas'), lcx = lcv.getContext('2d'); lcv.width = 640; lcv.height = 960; scene.add(lcam);
let lente = null, lflusso = null, lfr = 0;
function lens(dir) {
  lflusso?.getTracks().forEach(t => t.stop()); lflusso = null; lente = dir;
  if (dir) { lcx.fillStyle = '#000'; lcx.fillRect(0, 0, 640, 960); lflusso = lcv.captureStream(30); }
  return lflusso;
}
function drawLens() {
  const sel = lente === 'user', H = innerHeight, w = Math.min(innerWidth, H * 2 / 3), h = w * 1.5, era = fpOn, mir = phoneMir.visible, bor = [bordo.visible, spigoli.visible]; bordo.visible = spigoli.visible = false; // never in the photos
  if (sel) { lcam.layers.enable(3); cur.B.Head.b.getWorldPosition(_n); lcam.position.set(Math.sin(P.yaw) * -0.62, 0.05, Math.cos(P.yaw) * -0.62).add(_n); lcam.lookAt(_n.x, _n.y - 0.1, _n.z); setFP(false); phoneMir.visible = visorG.visible = false; }
  else { lcam.layers.set(0); lcam.position.copy(camera.position); lcam.quaternion.copy(camera.quaternion); }
  lcam.updateMatrixWorld(); const au = renderer.shadowMap.autoUpdate; renderer.shadowMap.autoUpdate = false; renderer.setRenderTarget(null);
  renderer.setClearColor(0x1a1410, 1);
  renderer.setViewport(0, 0, w, h); renderer.setScissor(0, 0, w, h); renderer.setScissorTest(true); renderer.clear(); renderer.render(scene, lcam);
  renderer.setScissorTest(false); renderer.setViewport(0, 0, innerWidth, H); renderer.shadowMap.autoUpdate = au;
  const c = renderer.domElement, q = c.height / H; lcx.drawImage(c, 0, c.height - h * q, w * q, h * q, 0, 0, 640, 960);
  setFP(era); phoneMir.visible = mir; [bordo.visible, spigoli.visible] = bor;
}
const _lray = new THREE.Raycaster(), _lndc = new THREE.Vector3(), _lpt = new THREE.Vector2();
_lray.far = 6.5;
function inquadrato() { // returns the 3D garment currently framed by the phone's rear camera (null if none or selfie)
  if (!cur || lente === 'user') return null;
  lcam.position.copy(camera.position); lcam.quaternion.copy(camera.quaternion); lcam.updateMatrixWorld();
  const pool = zone === 'home' ? (S.doors >= 0.5 ? wardTargets : []) : zone === 'store' ? extraTargets : [];
  const cands = pool.filter(o => vis(o) && o.userData?.slug);
  if (!cands.length) return null;
  // 1. Prefer direct ray hits near the centre of the viewfinder
  for (const [cx, cy] of [[0, 0], [0, 0.08], [0, -0.08], [0.08, 0], [-0.08, 0], [0.16, 0.14], [-0.16, 0.14], [0.16, -0.14], [-0.16, -0.14], [0, 0.18], [0, -0.18], [0.18, 0], [-0.18, 0]]) {
    _lpt.set(cx, cy); _lray.setFromCamera(_lpt, lcam);
    const hit = _lray.intersectObjects(cands, false)[0];
    if (hit) { const u = hit.object.userData; return { slug: u.slug, name: u.name, type: u.type, hex: u.hex.toString(16).padStart(6, '0') }; }
  }
  // 2. Fallback: garment whose projected centre lies well inside the viewfinder brackets
  let best = null, bestD = 0.52;
  for (const o of cands) {
    o.getWorldPosition(_lndc);
    if (_lndc.distanceTo(lcam.position) > 6) continue;
    _lndc.project(lcam);
    if (_lndc.z < -1 || _lndc.z > 1) continue;
    const d = Math.hypot(_lndc.x, _lndc.y);
    if (d < bestD) { bestD = d; best = o.userData; }
  }
  return best ? { slug: best.slug, name: best.name, type: best.type, hex: best.hex.toString(16).padStart(6, '0') } : null;
}
function drawHand(dt) {
  const on = locked && !tp && !!cur && hand.want && camerino?.device !== 'occhiali';
  hand.r += ((on ? 1 : 0) - hand.r) * Math.min(1, dt * 6); if (Math.abs((on ? 1 : 0) - hand.r) < 0.002) hand.r = on ? 1 : 0;
  hand.press = Math.max(0, hand.press - dt * 5); if (!hand.press) { hand.tx += (0.045 - hand.tx) * Math.min(1, dt * 3); hand.ty += (0.026 - hand.ty) * Math.min(1, dt * 3); }
  const vis = locked && !!cur && hand.r > 0; if (cur) avatar.traverse(o => { o.layers.enable(2); o.layers.enable(3); vis ? o.layers.disable(0) : o.layers.enable(0); }); // one hand only: the body shows just in the mirrors
  phoneMir.visible = vis;
  if (!vis) { if (hand.shown) { hand.shown = false; hcv.style.display = 'none'; } window.relookHold?.(locked && cur ? { away: true } : null); return; }
  // placement: h = on-screen height of the phone, tilted like a phone held in the right hand
  const W = innerWidth, H = innerHeight, h = Math.min(H * 0.8, W * 0.9), s = h / PH, w = P.speed, cx = W - h * PW / PH / 2 - Math.max(130, W * 0.13) + Math.sin(P.ph) * 7 * w, cy = H * 0.45 + Math.sin(P.ph * 2) * 6 * w + Math.sin(T * 1.1) * 1.6 + (1 - hand.r) * H * 1.2;
  hcam.aspect = W / H; hcam.fov = THREE.MathUtils.radToDeg(2 * Math.atan(H / s / 2 / HD)); hcam.updateProjectionMatrix(); hcam.position.set(P.x, eyeNow, P.z); hcam.rotation.set(0, P.yaw, 0); hcam.updateMatrixWorld();
  _pp.set((cx - W / 2) / s, (H / 2 - cy) / s, -HD).applyMatrix4(hcam.matrixWorld);
  _pq.copy(hcam.quaternion).multiply(_q2.setFromEuler(_eu.set(-0.2 + (1 - hand.r) * -0.5, -0.24, -0.085 + Math.sin(P.ph) * 0.01 * w)));
  // exact CSS matrix of the phone plane: page px <- clip <- world <- phone <- element px
  _mm.set(W / 2, 0, 0, W / 2, 0, -H / 2, 0, H / 2, 0, 0, 1, 0, 0, 0, 0, 1).multiply(hcam.projectionMatrix).multiply(hcam.matrixWorldInverse).multiply(_mc.compose(_pp, _pq, _one)).multiply(_mc.set(PH / 906, 0, 0, -PW / 2, 0, -PH / 906, 0, PH / 2, 0, 0, PH / 906, 0, 0, 0, 0, 1));
  window.relookHold?.({ m: _mm.multiplyScalar(1 / _mm.elements[15]).elements, g: Math.sin(camera.rotation.y * 1.5) * 24 });
  _ap.copy(avatar.position); grip(_pp, _pq); phoneMask.position.copy(_pp); phoneMask.quaternion.copy(_pq); phoneMask.visible = true;
   if (!hand.lit) { hand.lit = true; scene.traverse(o => o.isLight && o.layers.enable(2)); }
  const bg = scene.background, au = renderer.shadowMap.autoUpdate; scene.background = null; renderer.shadowMap.autoUpdate = false; renderer.setRenderTarget(null); renderer.setClearColor(0, 0); renderer.clear(); renderer.render(scene, hcam);
  scene.background = bg; renderer.shadowMap.autoUpdate = au; phoneMask.visible = false;
  const c = renderer.domElement; if (hcv.width !== c.width || hcv.height !== c.height) { hcv.width = c.width; hcv.height = c.height; } hcx.clearRect(0, 0, c.width, c.height); hcx.drawImage(c, 0, 0);
  if (!hand.shown) { hand.shown = true; hcv.style.display = 'block'; }
  avatar.position.copy(_ap);
  // pose the mirrors see: same grip, phone at chest height (below the first-person view)
  _pp.set(0.05, -0.34, -0.3).applyAxisAngle(AY, P.yaw).add(_n.set(P.x, eyeNow, P.z)); _pq.setFromAxisAngle(AY, P.yaw).multiply(_q2.setFromAxisAngle(AX, -0.6)); grip(_pp, _pq); phoneMir.position.copy(_pp); phoneMir.quaternion.copy(_pq);
}

/* ───────── extra zones: living room with TV, A.P.C. store ───────── */
const extraTargets = [];
const toastEl = document.getElementById('toast'), fadeEl = document.getElementById('fade');
let toastT = 0; const toast = t => { toastEl.textContent = t; toastEl.style.opacity = 1; clearTimeout(toastT); toastT = setTimeout(() => toastEl.style.opacity = 0, 2600); };
const steel = mat(0xb9bcc0, 0.25, 1);
function shell(g, x0, x1, z0, z1, h, wm, fm, cm, doorM, doorS) {
  const w = x1 - x0, d = z1 - z0, pl = (W, Hh, m, p, r) => { const o = new THREE.Mesh(new THREE.PlaneGeometry(W, Hh), m); o.position.set(...p); o.rotation.set(...r); o.receiveShadow = true; g.add(o); };
  pl(w, d, fm, [(x0 + x1) / 2, 0, (z0 + z1) / 2], [-Math.PI / 2, 0, 0]); pl(w, d, cm, [(x0 + x1) / 2, h, (z0 + z1) / 2], [Math.PI / 2, 0, 0]);
  pl(w, h, wm, [(x0 + x1) / 2, h / 2, z0], [0, 0, 0]); if (doorS) g.add(wallWithDoor(w, h, (x0 + x1) / 2, Math.PI, [(x0 + x1) / 2, h / 2, z1], wm, true, doorS)); else pl(w, h, wm, [(x0 + x1) / 2, h / 2, z1], [0, Math.PI, 0]);
  if (doorM) g.add(wallWithDoor(d, h, (z0 + z1) / 2, Math.PI / 2, [x0, h / 2, (z0 + z1) / 2], doorM, true, HALLD)); else pl(d, h, wm, [x0, h / 2, (z0 + z1) / 2], [0, Math.PI / 2, 0]); pl(d, h, wm, [x1, h / 2, (z0 + z1) / 2], [0, -Math.PI / 2, 0]);
}
function toggler(obj, apply) { obj.userData.act = 'tg'; obj.userData.tg = { on: true, apply }; extraTargets.push(obj); }
function lamp(g, x, y, z, col = 0xffd49a, r = 0.1) {
  const m = new THREE.MeshStandardMaterial({ color: 0xfff2dc, emissive: col, emissiveIntensity: 2, roughness: 0.5 });
  const dome = add(new THREE.SphereGeometry(r, 32, 20), m, x, y, z, g); dome.scale.y = 0.78;
  const l = new THREE.PointLight(col, 2.2, 6, 2); l.position.set(x, y + 0.1, z); g.add(l);
  toggler(dome, on => { m.emissiveIntensity = on ? 2 : 0.05; l.intensity = on ? 2.2 : 0; }); return dome;
}
function drape(g, x, z0, z1, color, op, amp, emis) {
  const ge = new THREE.PlaneGeometry(z1 - z0, 2.7, 60, 1), p = ge.attributes.position;
  for (let i = 0; i < p.count; i++) p.setZ(i, Math.sin(p.getX(i) * 18) * amp); ge.computeVertexNormals();
  const c = new THREE.Mesh(ge, new THREE.MeshStandardMaterial({ color, roughness: 1, transparent: op < 1, opacity: op, side: THREE.DoubleSide, emissive: 0xffe6c4, emissiveIntensity: emis }));
  c.rotation.y = Math.PI / 2; c.position.set(x, 1.4, (z0 + z1) / 2); g.add(c);
}
function plant(g, x, z, sc = 1) {
  add(new THREE.CylinderGeometry(0.2 * sc, 0.16 * sc, 0.4 * sc, 24), steel, x, 0.2 * sc, z, g);
  const lm = mat(0x3c6a2c, 0.5, 0, { side: THREE.DoubleSide });
  for (let i = 0; i < 11; i++) { const a = i * 2.4, t = 0.2 + Math.random() * 0.5;
    const l = add(new THREE.SphereGeometry(1, 14, 10), lm, x + Math.cos(a) * 0.18 * sc, (0.9 + Math.random() * 0.8) * sc, z + Math.sin(a) * 0.18 * sc, g); l.scale.set(0.2 * sc, 0.55 * sc, 0.02); l.rotation.set(Math.sin(a) * t, a, Math.cos(a) * t); }
}

/* —— living room with TV (world x = 40) —— */
const frontDoor = { open: 0 };
let tvScreen; const TVX = 7.1, tvG = new THREE.Group(); tvG.position.x = TVX; scene.add(tvG);
{
  const g = tvG, wm = mat(0xcbb6a4, 0.9, 0, { map: grain(14, 250, [3, 1.5]) }), fm = mat(0x9b9288, 0.5, 0.05, { map: floorTex, bumpMap: floorTex, bumpScale: 0.5 });
  shell(g, -3.5, 3.5, -3, 5.2, 2.8, wm, fm, mat(0xe8dccf, 0.95), mat(0xcbb6a4, 0.9, 0, { map: grain(14, 250, [0.8, 0.8]), bumpMap: grain(40, 255, [2, 2]), bumpScale: 0.4 }), FRONT);
  const tex = canvasTex(1024, 576, (c, w, h) => {
    let gr = c.createLinearGradient(0, 0, w, h); gr.addColorStop(0, '#7a7673'); gr.addColorStop(1, '#4b4846'); c.fillStyle = gr; c.fillRect(0, 0, w, h);
    c.fillStyle = 'rgba(255,255,255,.07)'; c.beginPath(); c.moveTo(250, 0); c.lineTo(420, 0); c.lineTo(760, h); c.lineTo(560, h); c.fill();
    c.fillStyle = '#1b1b1f'; c.beginPath(); c.moveTo(560, h); c.quadraticCurveTo(580, 330, 700, 290); c.lineTo(830, 290); c.quadraticCurveTo(960, 330, 990, h); c.fill();   // jacket
    c.fillStyle = '#d6d4cf'; c.beginPath(); c.moveTo(720, 300); c.lineTo(790, 300); c.lineTo(770, h); c.lineTo(740, h); c.fill();
    c.fillStyle = '#d3a98c'; c.beginPath(); c.ellipse(760, 215, 52, 68, 0, 0, 7); c.fill();
    c.fillStyle = '#2b1d15'; for (let i = 0; i < 60; i++) { c.beginPath(); c.arc(715 + Math.random() * 90, 145 + Math.random() * 40, 11 + Math.random() * 9, 0, 7); c.fill(); }
    c.fillStyle = '#0a0a0c'; c.fillRect(712, 205, 40, 22); c.fillRect(765, 205, 40, 22); c.fillRect(750, 210, 20, 5);
    c.fillStyle = '#fff'; c.font = 'bold 118px Helvetica, Arial, sans-serif'; c.fillText('A.P.C.', 56, 235);
    c.font = '38px Helvetica, Arial, sans-serif'; c.fillText('New Collection', 58, 300); c.fillText('Fall Winter 26', 58, 345);
    c.strokeStyle = '#fff'; c.lineWidth = 2; c.beginPath(); c.roundRect(60, 400, 190, 48, 24); c.stroke(); c.font = '24px Helvetica, Arial, sans-serif'; c.fillText('Shop Now  ›', 90, 433);
  }, null);
  const sm = new THREE.MeshStandardMaterial({ color: 0x000000, emissive: 0xffffff, emissiveMap: tex, emissiveIntensity: 1.1, roughness: 0.3 });
  box(2.5, 1.43, 0.05, mat(0x0a0a0a, 0.3, 0.6), 0, 1.55, -2.95, g);
  const scr = add(new THREE.PlaneGeometry(2.4, 1.35), sm, 0, 1.55, -2.92, g, { cast: false }); const tvLight = new THREE.PointLight(0xdfe6ff, 1.2, 5, 2); tvLight.position.set(0, 1.5, -2.2); g.add(tvLight);
  const shop = new THREE.Mesh(new THREE.PlaneGeometry(0.46, 0.12), new THREE.MeshBasicMaterial({ visible: false })); shop.position.set(-0.84, 1.23, -2.915); shop.userData.act = 'goStore'; g.add(shop); extraTargets.push(shop); tvScreen = { scr, sm, light: tvLight, shop };
  // sideboard + decor
  rbox(3.4, 0.5, 0.42, 0.01, mat(0xcdbfae, 0.6, 0, { map: grain(12, 250, [3, 1]) }), 0, 0.3, -2.76, g);
  for (let i = 0; i < 9; i++) box(0.01, 0.46, 0.01, mat(0xa49583, 0.6), -1.5 + i * 0.37, 0.3, -2.54, g);
  add(new THREE.TorusGeometry(0.1, 0.03, 12, 24, Math.PI), mat(0x15110e, 0.4, 0.4), -0.5, 0.66, -2.75, g);
  rbox(0.42, 0.06, 0.34, 0.01, mat(0x2a2a2c, 0.4, 0.5), 1.15, 0.58, -2.76, g); add(new THREE.CylinderGeometry(0.15, 0.15, 0.01, 24), steel, 1.15, 0.62, -2.76, g);
  lamp(g, -1.45, 0.68, -2.76, 0xffd49a, 0.1);
  // coffee table, rug, sofa
  const rug = new THREE.Mesh(new THREE.PlaneGeometry(3.4, 2.4), mat(0xd9ccb9, 1, 0, { map: grain(80, 240, [10, 7]), bumpMap: grain(80, 240, [10, 7]), bumpScale: 2 })); rug.rotation.x = -Math.PI / 2; rug.position.set(0, 0.006, 0.4); rug.receiveShadow = true; g.add(rug);
  // shelf unit (right)
  for (const [x, z] of [[2.45, -2.75], [3.25, -2.75], [2.45, -2.4], [3.25, -2.4]]) add(new THREE.CylinderGeometry(0.012, 0.012, 2.3, 10), steel, x, 1.15, z, g);
  [0.45, 0.95, 1.45, 1.95].forEach((y, i) => { add(new THREE.BoxGeometry(0.85, 0.014, 0.4), new THREE.MeshPhysicalMaterial({ color: 0xdfeaea, roughness: 0.05, transparent: true, opacity: 0.4 }), 2.85, y, -2.58, g);
    for (let k = 0; k < 5; k++) rbox(0.05 + Math.random() * 0.03, 0.2 + Math.random() * 0.06, 0.28, 0.004, mat([0x2b2b2d, 0x8a7966, 0xd9d3c6, 0x4a4a4c][(k + i) % 4], 0.8), 2.55 + k * 0.08, y + 0.12, -2.58, g); });
  lamp(g, 3.05, 2.05, -2.58, 0xffd49a, 0.07);
  // entrance door on the south wall (hinged, opens by itself when you approach) + landing outside
  { const dm = mat(0x3a2f27, 0.55, 0, { map: grain(30, 250, [1, 2]) }), tr = mat(0xe6d9cb, 0.6), W = FRONT.zb - FRONT.za;
    box(0.06, FRONT.hd + 0.06, 0.12, tr, FRONT.za - 0.03, (FRONT.hd + 0.06) / 2, 5.2, g); box(0.06, FRONT.hd + 0.06, 0.12, tr, FRONT.zb + 0.03, (FRONT.hd + 0.06) / 2, 5.2, g); box(W + 0.12, 0.06, 0.12, tr, (FRONT.za + FRONT.zb) / 2, FRONT.hd + 0.03, 5.2, g);
    const piv = new THREE.Group(); piv.position.set(FRONT.za, 0, 5.12); g.add(piv); frontDoor.piv = piv;
    const leaf = box(W - 0.02, FRONT.hd - 0.02, 0.05, dm, W / 2, FRONT.hd / 2, 0, piv); leaf.userData = { act: 'frontDoor', name: 'Porta' }; extraTargets.push(leaf);
    box(0.04, 0.04, 0.2, steel, W - 0.1, 1.05, 0.08, piv); add(new THREE.CylinderGeometry(0.014, 0.014, 0.12, 10), steel, W - 0.1, 1.05, 0.15, piv).rotation.x = Math.PI / 2;
    const lm = mat(0xcdc3b6, 0.85), lf = mat(0x6e6a64, 0.4);   // landing
    const lw = (w, d, x, z) => box(w, H, d, lm, x, H / 2, z, g);
    box(2.6, 0.05, 1.8, lf, 0.5, -0.025, 6.1, g); box(2.6, 0.05, 1.8, mat(0xe8dccf, 0.95), 0.5, H + 0.025, 6.1, g);
    lw(2.6, 0.08, 0.5, 7.0); lw(0.08, 1.8, -0.8, 6.1); lw(0.08, 1.8, 1.8, 6.1);
    const ll = new THREE.PointLight(0xffe6c4, 1.6, 5, 2); ll.position.set(0.5, 2.4, 6.0); g.add(ll); }
  const wl = new THREE.PointLight(0xffe0b8, 1.6, 9, 2); wl.position.set(-2.8, 1.6, 1.0); g.add(wl);
  const amb = new THREE.PointLight(0xffd9b0, 1.2, 10, 2); amb.position.set(0, 2.4, 0.5); g.add(amb);
}

/* —— A.P.C. store (world z = 60) —— */
const STZ = 60, stG = new THREE.Group(); stG.position.z = STZ; scene.add(stG);
{
  const g = stG, H2 = 3.2;
  const wm = mat(0xcdc3b6, 0.85, 0, { map: grain(14, 250, [3, 1.5]) }), fm = mat(0xa09284, 0.28, 0.15, { map: floorTex, bumpMap: floorTex, bumpScale: 0.4 });
  shell(g, -4.2, 4.2, -3, 5, H2, wm, fm, mat(0xb8ada0, 0.95));
  const bronze = mat(0x3d3228, 0.45, 0.6);
  const doghe = canvasTex(512, 256, (c, w, h) => { for (let i = 0; i < 16; i++) { const l = 40 + Math.random() * 7; c.fillStyle = `hsl(28,30%,${l}%)`; c.fillRect(i * 32, 0, 32, h); for (let k = 0; k < 9; k++) { c.fillStyle = `hsla(24,34%,${l - 13}%,.22)`; c.fillRect(i * 32 + Math.random() * 26, 0, 0.8 + Math.random() * 1.4, h); } c.fillStyle = 'rgba(12,7,3,.85)'; c.fillRect(i * 32 + 26, 0, 6, h); c.fillStyle = 'rgba(255,235,210,.16)'; c.fillRect(i * 32, 0, 2, h); } }, [7, 1]); // oak slats
  box(8.4, H2, 0.12, mat(0xffffff, 0.62, 0, { map: doghe }), 0, H2 / 2, -2.94, g);                                       // back wall panel
  box(8.2, 0.05, 0.45, bronze, 0, 2.45, -2.7, g);                                          // top shelf
  const led = new THREE.MeshStandardMaterial({ color: 0, emissive: 0xffb45a, emissiveIntensity: 3.5 });
  box(8.0, 0.012, 0.02, led, 0, 2.42, -2.5, g, { cast: false }); box(8.0, 0.012, 0.02, led, 0, 0.18, -2.6, g, { cast: false });
  add(new THREE.CylinderGeometry(0.014, 0.014, 7.6, 12), steel, 0, 2.05, -2.35, g).rotation.z = Math.PI / 2;
  // products of the app's Shopping page carry a price tag and open their card on the phone
  g.add(NEGOZIO.girl, NEGOZIO.boy);
  const vendi = (chi, spec, x, y, z, ry, id, prezzo) => { const c = capo(spec, NEGOZIO[chi], extraTargets, x, y, z, ry, { act: 'capo', id }); if (!id) return;
    const su = /:(shoes|bag):/.test(spec), t = new THREE.Mesh(new THREE.PlaneGeometry(0.2, 0.075), new THREE.MeshBasicMaterial({ map: canvasTex(320, 120, (k, w, h) => { k.fillStyle = '#fffcf7'; k.fillRect(0, 0, w, h); k.fillStyle = '#450d1d'; k.textAlign = 'center'; k.font = '600 36px "DM Sans", sans-serif'; k.fillText(spec.split(':')[3], w / 2, 48); k.fillStyle = '#6b1937'; k.font = '700 40px "DM Sans", sans-serif'; k.fillText(prezzo, w / 2, 98); }, null) }));
    t.position.set(0, su ? -0.05 : 0.1, su ? 0.06 : 0.03); c.add(t); };
  [['trench:coat:c9ae8c:Trench cammello', 'p_trench', '71,98 €'], ['maglione_bordeaux:top:4b1b24:Maglione bordeaux'], ['camicia_azzurra:shirt:b2c3e2:Camicia azzurra', 'p_camicia', '99,90 €'], ['cappotto_bordeaux:coat:4f1c27:Cappotto bordeaux'], ['gonna_denim:skirt:6f849a:Gonna denim', 'p_gonna', '72,50 €'], ['giacca_pelle:jacket:4d372c:Giacca pelle'], ['gonna_bianca:skirt:ede9e4:Gonna bianca', 'p_plisse', '55,97 €'], ['felpa_gialla:hoodie:f6d154:Felpa gialla'], ['abito_rosso:dress:981b22:Abito rosso']].forEach(([c, id, p], i) => vendi('girl', c, -3.4 + i * 0.85, 2.04, -2.3, 0, id, p));
  [['cappotto_navy:coat:22242c:Cappotto blu', 'm_giacca', '275 €'], ['maglione_bordeaux:top:4b1b24:Maglione bordeaux'], ['polo_verde:shirt:117444:Polo verde', 'p_polo', '89,90 €'], ['cappotto_marrone:coat:382d27:Cappotto marrone'], ['cargo_beige:pants:dcc7a9:Cargo tortora', 'm_cargo', '129,90 €'], ['giacca_pelle:jacket:4d372c:Giacca pelle'], ['felpa_zip_grigia:hoodie:b0b0b2:Felpa grigia', 'm_felpa', '95 €'], ['felpa_gialla:hoodie:f6d154:Felpa gialla'], ['varsity:jacket:1b1d22:Giacca varsity']].forEach(([c, id, p], i) => vendi('boy', c, -3.4 + i * 0.85, 2.04, -2.3, 0, id, p));
  for (let i = 0; i < 6; i++) rbox(0.5, 0.1, 0.35, 0.04, fabric([0x2a2a2c, 0x8a8277, 0xd9d3c6][i % 3]), -3.3 + i * 0.28 * 0 + (i % 3) * 0.6, 2.52 + Math.floor(i / 3) * 0.1, -2.7, g);
  // left display rack
  add(new THREE.CylinderGeometry(0.014, 0.014, 4.4, 12), steel, -3.9, 1.9, 0.6, g).rotation.x = Math.PI / 2;
  ['jeans_blu:pants:596574:Jeans blu', 'blazer_antracite:jacket:282725:Blazer antracite', 'camicia_bianca:shirt:d8d1ce:Camicia bianca', 'cappotto_marrone:coat:382d27:Cappotto marrone', 'giacca_denim:jacket:8699aa:Giacca denim', 'pantaloni_grigi:pants:3c3c3c:Pantaloni grigi'].forEach((c, i) => { for (const k in NEGOZIO) vendi(k, k === 'boy' ? c.replace('camicia_bianca:shirt:d8d1ce:Camicia bianca', 'camicia_oxford:shirt:9aabc5:Camicia oxford') : c, -3.85, 1.9, -1.4 + i * 0.7, Math.PI / 2); });
  // central island + folded knit
  const topM = mat(0xc6c9cc, 0.25, 1); rbox(2.4, 0.06, 1.0, 0.01, topM, 0, 0.9, 0.9, g); box(2.3, 0.84, 0.9, mat(0x55504a, 0.5, 0.6), 0, 0.45, 0.9, g);
  for (let i = 0; i < 3; i++) for (let k = 0; k < 4; k++) rbox(0.5, 0.07, 0.38, 0.03, fabric([[0xd8cbb8, 0xe6dccb, 0xcbb99f, 0xd8cbb8], [0x39424f, 0x4b5666, 0x39424f, 0x2d343f], [0x6b1f33, 0x7a2b3f, 0xe6dccb, 0x6b1f33]][i][k]), -0.7 + i * 0.7 - 0.0, 0.97 + k * 0.07, 0.9, g);
  [[0.8, 0x15110e], [0.95, 0x6e5f52]].forEach(([x, c], i) => { rbox(0.06, 0.12, 0.05, 0.01, mat(c, 0.2, 0.6), 0.65 + x * 0.3 + i * 0.1, 1.0, 0.7, g); });
  lamp(g, 1.0, 1.05, 1.0, 0xffd49a, 0.1);
  add(new THREE.CylinderGeometry(0.05, 0.06, 0.1, 20), mat(0xb08850, 0.3, 1), 1.0, 0.96, 1.0, g);
  [['sneakers_rosa:shoes:e6d3d0:Sneakers rosa', 'p_sneakers', '75 €'], ['anfibi:shoes:131312:Anfibi'], ['decollete:shoes:111111:Décolleté'], ['borsa_gialla:bag:e6b519:Borsa gialla', 'p_borsa', '245 €']].forEach(([c, id, p], i) => vendi('girl', c, -0.9 + i * 0.6, 0.935, 1.36, 0, id, p));
  [['sneakers_blu:shoes:d8d4cf:Sneakers blu', 'm_sneakers', '75 €'], ['chelsea:shoes:302e2b:Chelsea'], ['mocassini_neri:shoes:2d2b2a:Mocassini neri'], ['sneakers_running:shoes:d1d0ce:Sneakers running']].forEach(([c, id, p], i) => vendi('boy', c, -0.9 + i * 0.6, 0.935, 1.36, 0, id, p));
  // entrance: a lit satin-glass double door in a bronze frame; it leads home
  const satin = new THREE.MeshStandardMaterial({ color: 0xe9ecec, roughness: 0.55, emissive: 0xfff1de, emissiveIntensity: 0.42 });
  for (const x of [2.33, 3.27]) { const v = box(0.88, 2.3, 0.03, satin, x, 1.2, 4.96, g, { cast: false }); v.userData = { act: 'goDoor', name: 'Torna a casa' }; extraTargets.push(v); }
  for (const x of [1.86, 2.8, 3.74]) box(0.06, 2.42, 0.08, bronze, x, 1.21, 4.95, g); for (const y of [0.03, 2.39]) box(1.94, 0.06, 0.08, bronze, 2.8, y, 4.95, g);
  for (const x of [2.68, 2.92]) add(new THREE.CylinderGeometry(0.013, 0.013, 0.7, 12), steel, x, 1.15, 4.88, g);
  const scritta = (t, w, h, px, x, y, z, ry, col) => { const o = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshStandardMaterial({ transparent: true, roughness: 0.6, map: canvasTex(1024, 1024 * h / w | 0, (c, W, Hh) => { c.fillStyle = col; c.font = `600 ${px}px Helvetica, Arial, sans-serif`; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillText(t, W / 2, Hh / 2); }, null) })); o.position.set(x, y, z); o.rotation.y = ry; g.add(o); return o; };
  scritta('Torna a casa', 1.1, 0.16, 96, 2.8, 2.56, 4.985, Math.PI, '#3d3228'); scritta('A.P.C.', 2.2, 0.6, 250, -1.4, 1.95, 4.985, Math.PI, '#3d3228');
  // right wall: fitting rooms with a real mirror between them, then shelves of knitwear
  add(new THREE.CylinderGeometry(0.014, 0.014, 4.1, 12), steel, 4.0, 2.42, 2.6, g).rotation.x = Math.PI / 2;
  for (const [a, b] of [[0.75, 1.85], [3.15, 4.4]]) { const n = g.children.length; drape(g, 3.98, a, b, 0x7d2f45, 1, 0.045, 0); const t = g.children[n]; t.position.y = 1.21; t.scale.y = 0.88; t.castShadow = t.receiveShadow = true; }
  scritta('Camerini', 0.9, 0.16, 110, 4.185, 2.72, 2.5, -Math.PI / 2, '#3d3228');
  box(0.03, 2.1, 0.96, bronze, 4.17, 1.15, 2.5, g); const sp = new Reflector(new THREE.PlaneGeometry(0.88, 2.02), { textureWidth: 512, textureHeight: 1024, color: 0xd6d3cf, clipBias: 0.002 }); sp.position.set(4.15, 1.15, 2.5); sp.rotation.y = -Math.PI / 2; g.add(sp); specchio(sp, () => zone === 'store');
  const maglie = [0xd8cbb8, 0x8a7966, 0x39424f, 0xe9e3d8, 0x6b1f33, 0x5e6b58];
  for (let r = 0; r < 4; r++) { const y = 0.5 + r * 0.48; box(0.4, 0.03, 2.7, bronze, 3.98, y, -1.35, g); box(0.012, 0.01, 2.6, led, 3.8, y - 0.02, -1.35, g, { cast: false });
    for (let i = 0; i < 4; i++) for (let k = 0; k < 3; k++) rbox(0.32, 0.065, 0.46, 0.028, fabric(maglie[(r * 2 + i + (k === 2 ? 1 : 0)) % 6]), 3.98, y + 0.05 + k * 0.066, -2.36 + i * 0.67, g); }
  // track lights and skirting
  const nero = mat(0x1d1b19, 0.5, 0.4), testaM = new THREE.MeshStandardMaterial({ color: 0xffffff, emissive: 0xffe9cc, emissiveIntensity: 3 });
  for (const [z, dir] of [[-1.3, 0.5], [2.6, -0.35]]) { box(7.4, 0.03, 0.04, nero, 0, H2 - 0.02, z, g); for (let i = 0; i < 6; i++) { const f = new THREE.Group(); f.position.set(-3.2 + i * 1.28, H2 - 0.13, z); f.rotation.x = dir; g.add(f); add(new THREE.CylinderGeometry(0.045, 0.045, 0.17, 20), nero, 0, 0, 0, f, { cast: false }); add(new THREE.CircleGeometry(0.036, 20), testaM, 0, -0.0855, 0, f, { cast: false }).rotation.x = Math.PI / 2; } }
  for (const [w, x, z, ry] of [[8, -4.19, 1, Math.PI / 2], [3.9, 4.19, 3.05, Math.PI / 2], [6, -1.2, 4.99, 0]]) box(w, 0.1, 0.02, mat(0x9d9184, 0.7), x, 0.05, z, g).rotation.y = ry;
  // lights
  for (const [x, z] of [[-2.4, -1.4], [2.4, -1.4], [0, 1.2], [-2.4, 2.8], [2.4, 2.8]]) { const l = new THREE.PointLight(0xffe0bc, 3.0, 8, 2); l.position.set(x, 2.8, z); g.add(l); }
  const dl = new THREE.PointLight(0xffc27a, 4, 5, 2); dl.position.set(0, 2.2, -1.4); g.add(dl);
  const dl2 = new THREE.PointLight(0xfff0e0, 2.2, 8, 2); dl2.position.set(0, 1.8, 4.2); g.add(dl2);
}

/* —— zones / teleport —— */
/* ───────── new environments: beach, rooftop ───────── */
const skyLight = new THREE.DirectionalLight(0xffffff, 2.5); skyLight.castShadow = true; skyLight.shadow.mapSize.set(1024, 1024);
Object.assign(skyLight.shadow.camera, { left: -16, right: 16, top: 16, bottom: -16, near: 1, far: 90 }); skyLight.shadow.bias = -0.0005; skyLight.visible = false; scene.add(skyLight, skyLight.target);

const BZ = -200, beachG = new THREE.Group(); beachG.position.z = BZ; beachG.visible = false; scene.add(beachG);
const oceanBump = grain(90, 255, [120, 120]);
{
  const g = beachG;
  const sand = new THREE.Mesh(new THREE.PlaneGeometry(80, 80), mat(0xe9d7b4, 0.95, 0, { map: grain(30, 250, [30, 30]), bumpMap: grain(90, 255, [70, 70]), bumpScale: 1.4 }));
  sand.rotation.x = -Math.PI / 2; sand.position.x = -28; sand.receiveShadow = true; g.add(sand); sand.userData.fake = 1;
  const ocean = new THREE.Mesh(new THREE.PlaneGeometry(700, 700), new THREE.MeshStandardMaterial({ color: 0x1d6c92, roughness: 0.1, metalness: 0.25, bumpMap: oceanBump, bumpScale: 2.5 }));
  ocean.rotation.x = -Math.PI / 2; ocean.position.set(362, -0.12, 0); g.add(ocean); ocean.userData.fake = 1;
  const foam = new THREE.Mesh(new THREE.PlaneGeometry(1.2, 80), new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.9, transparent: true, opacity: 0.55 })); foam.rotation.x = -Math.PI / 2; foam.position.set(12.2, -0.1, 0); g.add(foam); foam.userData.fake = 1; g.userData.foam = foam;
  const wet = new THREE.Mesh(new THREE.PlaneGeometry(3, 80), mat(0xb59f7c, 0.4)); wet.rotation.x = -Math.PI / 2; wet.position.set(10.6, 0.002, 0); wet.userData.fake = 1; wet.receiveShadow = true; g.add(wet);
  const trunkM = mat(0x8a6a4a, 0.9, 0, { map: grain(60, 250, [1, 6]) }), frondM = mat(0x3f7a2f, 0.6, 0, { side: THREE.DoubleSide });
  const palm = (x, z, h, lean, rot) => {
    const p = new THREE.Group(); p.position.set(x, 0, z); p.rotation.y = rot; g.add(p); p.userData.fake = 1; let top = new THREE.Vector3();
    for (let i = 0; i < 10; i++) { const a = i / 10, b = (i + 1) / 10, p0 = [lean * a * a, h * a, 0], p1 = [lean * b * b, h * b, 0]; p.add(limb(p0, p1, 0.17 - 0.06 * a, trunkM)); top.set(...p1); }
    for (let i = 0; i < 10; i++) {
      const ge = new THREE.PlaneGeometry(2.6, 0.55, 10, 1), q = ge.attributes.position;
      for (let v = 0; v < q.count; v++) { const u = (q.getX(v) + 1.3) / 2.6; q.setX(v, u * 2.6); q.setZ(v, -u * u * 1.1); q.setY(v, q.getY(v) * (1 - u * 0.8)); }
      ge.computeVertexNormals(); const f = new THREE.Mesh(ge, frondM); f.castShadow = true;
      const hold = new THREE.Group(); hold.position.copy(top); hold.rotation.set(0, (i / 10) * Math.PI * 2, 0); const tilt = new THREE.Group(); tilt.rotation.set(Math.PI / 2, -0.25, 0); tilt.add(f); hold.add(tilt); p.add(hold);
    }
  };
  palm(-6, -5, 6.5, 1.4, 0.3); palm(-9, 3, 7.5, -1.2, 2); palm(-3, 7, 5.5, 1.0, 4);
  const white = mat(0xf2efe8, 0.6), cushion = fabric(0xe9e2d4);
  for (const z of [-1.6, 1.0]) { const l = new THREE.Group(); l.position.set(0, 0, z); l.rotation.y = Math.PI / 2; g.add(l);
    rbox(0.72, 0.08, 1.4, 0.02, white, 0, 0.32, 0.35, l); rbox(0.72, 0.08, 0.8, 0.02, white, 0, 0.6, -0.55, l).rotation.x = 0.7;
    rbox(0.66, 0.07, 1.3, 0.03, cushion, 0, 0.39, 0.35, l); for (const [a, b] of [[-0.3, 0.95], [0.3, 0.95], [-0.3, -0.2], [0.3, -0.2]]) box(0.05, 0.3, 0.05, white, a, 0.15, b, l); }
  add(new THREE.CylinderGeometry(0.025, 0.025, 2.4, 10), white, -0.7, 1.2, -0.3, g);
  add(new THREE.ConeGeometry(1.5, 0.45, 28, 1, true), fabric(0xf0e6d2), -0.7, 2.35, -0.3, g).material.side = THREE.DoubleSide;
  const towel = new THREE.Mesh(new THREE.PlaneGeometry(0.8, 1.7), new THREE.MeshStandardMaterial({ roughness: 1, map: canvasTex(64, 128, (c, w, h) => { for (let i = 0; i < 8; i++) { c.fillStyle = i % 2 ? '#f4f0e6' : '#3c6fa8'; c.fillRect(0, i * 16, w, 16); } }, null) }));
  towel.rotation.x = -Math.PI / 2; towel.rotation.z = 0.3; towel.position.set(3, 0.01, 1.5); towel.receiveShadow = true; g.add(towel);
}

const RX = -22, RZ = 120, roofG = new THREE.Group(); roofG.position.set(RX, 0, RZ); roofG.visible = false; scene.add(roofG);
const roof = {};
{
  const g = roofG;
  const planks = canvasTex(512, 512, (c, w, h) => { for (let i = 0; i < 16; i++) { c.fillStyle = `hsl(28,${28 + Math.random() * 10}%,${38 + Math.random() * 10}%)`; c.fillRect(0, i * 32, w, 31); c.fillStyle = 'rgba(0,0,0,.35)'; c.fillRect(0, i * 32 + 31, w, 1); } }, [3, 3]);
  rbox(14, 0.1, 12, 0.01, mat(0xffffff, 0.75, 0, { map: planks }), 0, -0.05, 0, g);
  const glassM = new THREE.MeshPhysicalMaterial({ color: 0xffffff, roughness: 0, transparent: true, opacity: 0.12 }), rail = mat(0x2a2a2c, 0.35, 0.8);
  for (const x of [-7, 7]) { box(0.03, 1.05, 12, glassM, x, 0.52, 0, g, { cast: false }); box(0.06, 0.05, 12, rail, x, 1.06, 0, g); }
  for (const z of [-6, 6]) { box(14, 1.05, 0.03, glassM, 0, 0.52, z, g, { cast: false }); box(14, 0.05, 0.06, rail, 0, 1.06, z, g); }
  const sofaM = fabric(0xd6d1c8), sofaB = fabric(0xbdb6aa);
  rbox(1.0, 0.42, 3.2, 0.1, sofaM, -1.2, 0.21, 0, g); rbox(0.3, 0.45, 3.2, 0.1, sofaB, -0.85, 0.62, 0, g);
  rbox(2.4, 0.42, 1.0, 0.1, sofaM, -2.0, 0.21, -2.1, g); rbox(2.4, 0.45, 0.3, 0.1, sofaB, -2.0, 0.62, -2.45, g);
  for (const [x, z, c] of [[-1.25, 0.8, 0xc9a37a], [-1.25, -0.6, 0x6e7f8c], [-2.6, -2.15, 0xe8e1d4]]) rbox(0.45, 0.4, 0.14, 0.06, fabric(c), x, 0.6, z, g).rotation.y = Math.PI / 2;
  add(new THREE.CylinderGeometry(0.6, 0.65, 0.38, 32), mat(0x6d6862, 0.85), -3.0, 0.19, 0.2, g);
  const flameM = new THREE.MeshStandardMaterial({ color: 0, emissive: 0xff8a2a, emissiveIntensity: 3, transparent: true, opacity: 0.85 });
  roof.flame = add(new THREE.ConeGeometry(0.22, 0.5, 16), flameM, -3.0, 0.62, 0.2, g, { cast: false });
  roof.fire = new THREE.PointLight(0xff8a3a, 3, 7, 2); roof.fire.position.set(-3.0, 0.9, 0.2); g.add(roof.fire);
  roof.bulbM = new THREE.MeshStandardMaterial({ color: 0xfff4dc, emissive: 0xffc77a, emissiveIntensity: 2 });
  for (const z of [-4, 0, 4]) { let pv = null; for (let i = 0; i <= 16; i++) { const u = i / 16, p = [-6.5 + u * 13, 2.8 - Math.sin(u * Math.PI) * 0.45, z];
    add(new THREE.SphereGeometry(0.035, 8, 6), roof.bulbM, p[0], p[1] - 0.05, z, g, { cast: false }); if (pv) { const c = limb(pv, p, 0.004, mat(0x1a1a1a, 0.6)); c.castShadow = false; g.add(c); } pv = p; } }  // string lights hang from a cable
  for (const z of [-4, 0, 4]) for (const x of [-6.5, 6.5]) add(new THREE.CylinderGeometry(0.03, 0.03, 2.9, 8), rail, x, 1.45, z, g);
  for (const [x, z] of [[5.5, -5.2], [5.5, 5.2], [-6.3, 5.2]]) { rbox(0.9, 0.6, 0.6, 0.03, mat(0x4a4642, 0.8), x, 0.3, z, g); for (let i = 0; i < 18; i++) add(new THREE.IcosahedronGeometry(0.16 + Math.random() * 0.1, 1), leafM[i % 3], x + (Math.random() - 0.5) * 0.8, 0.75 + Math.random() * 0.5, z + (Math.random() - 0.5) * 0.5, g); }
}

/* ───────── walkable city district: boutique street + skyline ───────── */
const CZ = 320, cityG = new THREE.Group(); cityG.position.z = CZ; cityG.visible = false; scene.add(cityG);
{
  const g = cityG;
  const asphalt = mat(0x34383a, 0.92, 0, { map: grain(20, 80, [18, 20]), bumpMap: grain(20, 100, [18, 20]), bumpScale: 0.05 });
  const stone = mat(0x9b9387, 0.84, 0, { map: grain(16, 230, [8, 8]), bumpMap: grain(35, 255, [12, 12]), bumpScale: 0.18 });
  const facade = [0xc9b8a5,0x827e77,0xc6c0b4,0x9b8877].map(c=>mat(c,0.9,0,{map:grain(9,248,[3,5]),bumpMap:grain(20,255,[8,12]),bumpScale:0.14}));
  box(26,0.24,40,asphalt,0,-0.12,0,g);
  box(26,0.04,3.4,stone,0,0.01,-8.9,g); box(26,0.04,3.4,stone,0,0.01,8.9,g);
  const lineMat=mat(0xd3c9a9,0.8); for(let z=-15;z<=15;z+=6) box(0.16,0.012,2.2,lineMat,0,0.008,z,g,{cast:false});
  // Parisian / Milanese apartment façades with deep window reveals and warm interiors.
  for(const side of [-1,1]) for(let b=0;b<3;b++){
    const x=side*10.1, z=-11+b*11, h=7.2+(b%2)*1.1, w=7.2;
    box(w,h,5,facade[(b+(side>0?1:0))%facade.length],x,h/2,z,g,0.015,0.88);
    for(let floor=0;floor<3;floor++) for(let col=0;col<3;col++){
      const wx=x-side*(2.35-col*2.35), wy=1.3+floor*2.0;
      box(0.12,1.12,1.05,mat(0x393630,0.65,0.18),wx,wy,z+2.53,g,0.02,0.5);
      const glassM=new THREE.MeshPhysicalMaterial({color:floor===1?0x4a5e65:0x242a30,roughness:0.12,metalness:0.26,emissive:floor===1?0xffc984:0x000000,emissiveIntensity:floor===1?0.25:0});
      box(0.04,0.92,0.82,glassM,wx-side*0.07,wy,z+2.52,g,0.012,0.4);
      box(0.18,0.07,1.2,mat(0xe6d8c5,0.5),wx,wy-0.58,z+2.58,g,0.015,0.5);
    }
    for(let floor=0;floor<3;floor++) box(7.22,0.12,0.14,mat(0xe0d3c0,0.58),x,h*0+0.32+floor*2,z+2.63,g,0.025,0.5);
  }
  // A.P.C. street-level boutique entrance at the end of the pedestrian block.
  box(5.8,3.6,0.16,mat(0x4a4037,0.5,0.3),0,1.8,-18.4,g);
  const signTex=canvasTex(1024,180,(c,w,h)=>{c.fillStyle='#d7c8b5';c.fillRect(0,0,w,h);c.fillStyle='#292622';c.font='bold 88px Georgia';c.textAlign='center';c.fillText('A.P.C.  ·  PARIS',w/2,116);},null);
  add(new THREE.PlaneGeometry(5.2,0.9),new THREE.MeshBasicMaterial({map:signTex}),0,3.25,-18.29,g,{cast:false});
  for(const x of [-1.45,1.45]) { box(1.15,2.65,0.055,mat(0x28353a,0.12,0.24),x,1.33,-18.27,g,0.012,0.5); box(0.08,2.72,0.09,mat(0xb08b5c,0.28,0.8),x+(x<0?0.62:-0.62),1.36,-18.2,g,0.02,0.4); }
  const brand=canvasTex(768,1024,(c,w,h)=>{let gr=c.createLinearGradient(0,0,w,h);gr.addColorStop(0,'#272724');gr.addColorStop(1,'#8b8275');c.fillStyle=gr;c.fillRect(0,0,w,h);c.fillStyle='#efece5';c.font='bold 62px Helvetica';c.fillText('A.P.C.',52,120);c.font='38px Helvetica';c.fillText('New collection',52,180);c.fillText('Fall / Winter',52,228);c.fillStyle='#201f1d';c.fillRect(420,260,250,650);c.fillStyle='#bd9a7f';c.beginPath();c.ellipse(545,300,85,112,0,0,Math.PI*2);c.fill();},null);
  add(new THREE.PlaneGeometry(2.9,3.2),new THREE.MeshBasicMaterial({map:brand}),-4.25,2.0,-3.1,g,{cast:false}).rotation.y=Math.PI/2;
  // cafe tables, low planters and benches make the street feel lived in.
  for(const x of [-7.8,7.8]) for(const z of [-4,5]){
    const pot=add(new THREE.CylinderGeometry(0.38,0.3,0.6,20),mat(0x776b5d,0.85),x,0.3,z,g);
    add(new THREE.CylinderGeometry(0.075,0.09,1.3,10),mat(0x584536,1),x,1.12,z,g);
    for(let n=0;n<10;n++){const a=n*2.4,leaf=add(new THREE.SphereGeometry(0.34,12,10),mat([0x355b38,0x4d7046,0x667e53][n%3],0.78),x+Math.cos(a)*0.24,1.6+(n%4)*0.16,z+Math.sin(a)*0.24,g);leaf.scale.set(0.55,1.2,0.24);}
    box(1.6,0.08,0.45,mat(0x715d4a,0.7),x,0.48,z+1.2,g,0.04,0.6);
  }
  const lampMat=new THREE.MeshStandardMaterial({color:0xfff2d2,emissive:0xffc77a,emissiveIntensity:0.8});
  for(const x of [-6.4,6.4]) for(const z of [-12,0,12]){add(new THREE.CylinderGeometry(0.035,0.06,3.8,12),mat(0x292927,0.4,0.6),x,1.9,z,g);box(0.5,0.09,0.3,lampMat,x,3.82,z,g,0.04,0.3);const l=new THREE.PointLight(0xffd49a,0.8,9,2);l.position.set(x,3.65,z);g.add(l);}
  // tap targets on the two switches beside the boutique entrance
  lightSwitch(g,-2.95,1.15,-16.5,Math.PI/2,'Insegna boutique',true,v=>{for(const n of g.children)if(n.isLight)n.intensity=v?0.8:0;});
  const portal=new THREE.Mesh(new THREE.PlaneGeometry(0.75,0.18),new THREE.MeshBasicMaterial({transparent:true,opacity:0.01}));portal.position.set(0,1.0,-18.18);portal.userData.act='goStore';g.add(portal);extraTargets.push(portal);
  const cityFloor=new THREE.Mesh(new THREE.PlaneGeometry(80,80),new THREE.ShadowMaterial({opacity:0.28}));cityFloor.rotation.x=-Math.PI/2;cityFloor.position.y=0.005;cityFloor.receiveShadow=true;g.add(cityFloor);
}

/* ───────── small "apps": ambient music + photo ───────── */
let audio = null, snapPending = false;
function toggleMusic() {
  if (audio) { audio.g.gain.setTargetAtTime(0, audio.c.currentTime, 0.4); const a = audio; audio = null; setTimeout(() => a.c.close(), 1500); return toast('Musica in pausa'); }
  const c = new AudioContext(), g = c.createGain(), lp = c.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 900; g.gain.value = 0; g.connect(c.destination); lp.connect(g);
  [220, 277.2, 329.6, 415.3, 110].forEach((f, i) => { const o = c.createOscillator(), og = c.createGain(), l = c.createOscillator(), lg = c.createGain(); o.type = i === 4 ? 'sine' : 'triangle'; o.frequency.value = f; o.detune.value = (i - 2) * 4; og.gain.value = 0.09;
    l.frequency.value = 0.08 + i * 0.03; lg.gain.value = 0.05; l.connect(lg); lg.connect(og.gain); o.connect(og); og.connect(lp); o.start(); l.start(); });
  g.gain.setTargetAtTime(0.5, c.currentTime, 1.2); audio = { c, g }; toast('Musica: Ambient');
}

/* ───────── HDR 360° environments (Poly Haven, CC0): window view, beach, rooftop ───────── */
const hdrLoader = new HDRLoader();
const HDRSET = { city: ['castel_st_angelo_roof', 'castel_st_angelo_roof', 'castel_st_angelo_roof'], beach: ['spiaggia_di_mondello', 'umhlanga_sunrise', 'umhlanga_sunrise'], lake: ['small_harbour_morning', 'small_harbour_sunset', 'small_harbour_sunset'] };
const HDRWIN = { castel_st_angelo_roof: 0 }; // fixed yaw for the window view: frames Rome's skyline, the castle tower stays behind the house
const hdrCache = {}, hdrNow = { key: '', loading: '', sun: null }, groundSky = { beach: null, roof: null };
const AZ_DES = Math.atan2(0.18, -1); // the sun is rotated to come from the bedroom window side (-x)
async function getHdr(name) {
  if (hdrCache[name]) return hdrCache[name];
  const tex = await hdrLoader.loadAsync(`${import.meta.env.BASE_URL}hdr/${name}.hdr`); tex.mapping = THREE.EquirectangularReflectionMapping;
  const { data, width: w, height: h } = tex.image, f = data instanceof Uint16Array ? THREE.DataUtils.fromHalfFloat : x => x;
  let best = -1, bx = 0, by = 0;   // brightest sky pixel = sun
  for (let y = 0; y < h * 0.5; y += 2) for (let x = 0; x < w; x += 2) { const i = (y * w + x) * 4, l = f(data[i]) + f(data[i + 1]) + f(data[i + 2]); if (l > best) { best = l; bx = x; by = y; } }
  // clamp the sun: real HDR suns are thousands of times brighter than the sky -> bloom/reflections blow out. Direct sun comes from skyLight instead
  if (data instanceof Uint16Array) { const cap = THREE.DataUtils.toHalfFloat(8); for (let i = 0; i < data.length; i++) if (data[i] > cap && data[i] < 0x8000) data[i] = cap; }
  else for (let i = 0; i < data.length; i++) if (data[i] > 8) data[i] = 8;
  tex.needsUpdate = true;
  return (hdrCache[name] = { name, tex, env: pm.fromEquirectangular(tex).texture, az: ((bx + 0.5) / w - 0.5) * Math.PI * 2, el: (0.5 - (by + 0.5) / h) * Math.PI });
}
function applyHdr(H) {
  const out = zone === 'beach' || zone === 'roof' || zone === 'city', rot = !out && H.name in HDRWIN ? HDRWIN[H.name] : AZ_DES - H.az;
  scene.background = H.tex; scene.backgroundRotation.set(0, rot, 0);
  scene.environment = out ? H.env : roomEnv; scene.environmentRotation.set(0, out ? rot : 0, 0);
  if (out) {
    const hgt = 1.7; let gs = groundSky[zone];
    if (!gs) { gs = groundSky[zone] = new GroundedSkybox(H.tex, hgt, 150); (zone === 'beach' ? beachG : zone === 'city' ? cityG : roofG).add(gs);
      const catcher = new THREE.Mesh(new THREE.PlaneGeometry(60, 60), new THREE.ShadowMaterial({ opacity: 0.35 })); catcher.rotation.x = -Math.PI / 2; catcher.position.y = 0.003; catcher.receiveShadow = true; (zone === 'beach' ? beachG : zone === 'city' ? cityG : roofG).add(catcher); }
    gs.material.map = H.tex; gs.material.needsUpdate = true; gs.position.y = hgt - 0.01; gs.rotation.y = -rot;
  }
  beachG.children.forEach(o => { if (o.userData.fake) o.visible = false; });
  const el = THREE.MathUtils.clamp(H.el, 0.06, 1.3);
  hdrNow.sun = new THREE.Vector3(Math.cos(AZ_DES) * Math.cos(el), Math.sin(el), Math.sin(AZ_DES) * Math.cos(el));
  scene.children.forEach(o => { if (o.isMesh && (leafM.includes(o.material) || o.material.color?.getHex() === 0x4a3b2e)) o.visible = false; }); // low-poly trees: the photo has real ones
  dome.visible = false; grd.visible = false; cityLayers.forEach(L => { L.col.visible = false; L.win.visible = false; });
}
function updateHdr() {
  if (zone === 'store') { scene.environment = roomEnv; hdrNow.key = 'store'; return; }
  const set = zone === 'beach' ? 'beach' : zone === 'roof' ? 'lake' : 'city', idx = Math.round(S.tod), key = zone + idx;
  if (key === hdrNow.key || key === hdrNow.loading) return;
  hdrNow.loading = key; getHdr(HDRSET[set][idx]).then(H => { if (hdrNow.loading !== key) return; hdrNow.loading = ''; hdrNow.key = key; applyHdr(H); });
}

// walkable areas (world): bedroom + doorway + living room are one house
const HOME = [[X0 + 0.3, ZP + 0.35, X1 - 0.3, ZF - 0.35], [TVX - 3.5 + 0.3, -1.9, TVX + 3.4, 4.95]];
const ZONES = { home: HOME, store: [[-3.7, STZ - 1.6, 3.7, STZ + 4.6]], city: [[-12, CZ - 18, 12, CZ + 18]], beach: [[-12, BZ - 12, 9.6, BZ + 12]], roof: [[RX - 6.6, RZ - 5.6, RX + 6.6, RZ + 5.6]] };
const OUTDOOR = { city: [0, 0, CZ], beach: [0, 0, BZ], roof: [RX, 0, RZ] };
const SPAWN = { bed: [MX, ZP + 1.75, 0], tv: [TVX, 2.3, 0], door: [TVX + 1.0, 4.0, 0], store: [0, STZ + 3.6, 0], city: [0, CZ + 14, 0], beach: [-5, BZ + 2.8, -Math.PI / 2], roof: [RX + 4.5, RZ + 1, Math.PI / 2] };
const BLOCK_ST = [[-1.4, 0.2, 1.4, 1.6], [-3.7, 3.1, -1.7, 4.7], [1.05, 4.3, 1.7, 4.7], [3.55, -1.7, 3.8, 0.2]]; // store: island, lounge corner, plant, shelves
const walkOk = (x, z) => !(zone === 'store' && BLOCK_ST.some(([a, b, c, d]) => x > a && x < c && z - STZ > b && z - STZ < d)) && ZONES[zone].some(([a, b, c, d]) => x >= a && x <= c && z >= b && z <= d) && !(zone === 'home' && x > BED.x0 && x < BED.x1 && z > BED.z0 && z < ZF) && !(zone === 'home' && BLOCK_W.some(([a, b, c, d]) => x > a && x < c && z > b && z < d)) && !(zone === 'home' && BLOCK_LIV.some(([a, b, c, d]) => x - TVX > a && x - TVX < c && z > b && z < d));
let zone = 'home';
const bedLights = [sun, ...wardLights, wLampLight, bedLight, ...ceilLights], livLights = []; tvG.traverse(o => { if (o.isLight) livLights.push(o); });
let lightsKey = '';
function updateZone() { // lights cost per-pixel: only the nearby rooms' lights are active
  const inBed = zone === 'home' && P.x < TVX - 3.5 + 2.5 && P.z < 5.6, inLiv = zone === 'home' && P.x > X1 - 2.5, inNew = zone === 'home' && P.z > 2.7 && P.x < X1 + 0.6, k = zone + inBed + inLiv + inNew; if (k === lightsKey) return; lightsKey = k;
  vediCasa(zone === 'home'); sun.visible = inBed; tvG.visible = zone === 'home'; stG.visible = zone === 'store';
  beachG.visible = zone === 'beach'; roofG.visible = zone === 'roof'; cityG.visible = zone === 'city'; skyLight.visible = !!OUTDOOR[zone]; if (OUTDOOR[zone]) skyLight.target.position.set(...OUTDOOR[zone]);
}
let viaggio = false; // while the screen is dark: no steps, no questions at the doors
let casaVia = null; // from the store and outdoors the house is never in view: its hundreds of pieces are not even considered
function vediCasa(si) {
  if (si) { casaVia?.forEach(o => o.visible = true); casaVia = null; return; }
  if (casaVia) return; const no = [avatar, visorG, phoneMir, phoneMask, home, tvG, dome, grd];
  casaVia = scene.children.filter(o => (o.isMesh || o.isGroup) && o.visible && !no.includes(o) && Math.abs(o.position.x) < 12 && o.position.z > -12 && o.position.z < 12); casaVia.forEach(o => o.visible = false);
}
function goZone(z) {
  const s = SPAWN[z]; if (!s || viaggio) return; viaggio = true; ask = null; askEl.style.opacity = 0; fadeEl.style.opacity = 1;
  setTimeout(() => {
    zone = ZONES[z] ? z : 'home'; sitting = null; sitT = 0; P.x = s[0]; P.z = s[1]; P.yaw = s[2]; P.bodyYaw = s[2]; P.pitch = 0; P.speed = 0; updateZone();
    askMute = PORTALS.find(p => p.zone === zone && Math.hypot(P.x - p.x, P.z - p.z) < 2.4) || null; // you arrive at a door: it asks only after you walk away and come back
    let i = 0; const giro = () => { if (i++ < 5) { P.yaw = s[2] + i * Math.PI / 2; return requestAnimationFrame(giro); } P.yaw = s[2]; viaggio = false; fadeEl.style.opacity = 0; }; // look all around in the dark: the slow first frames of a new place are not seen, nor felt while walking
    requestAnimationFrame(giro);
  }, 380);
}
// portals: walk to a door -> "do you want to go ...?"
const PORTALS = [{ zone: 'home', x: TVX + 1.0, z: 4.75, r: 0.9, door: 1, to: 'store', q: 'Vuoi andare in negozio?' }, { zone: 'store', x: 2.8, z: STZ + 4.9, to: 'door', q: 'Vuoi tornare a casa?' }, { zone: 'city', x: 0, z: CZ + 7, to: 'store', q: 'Vuoi entrare nella boutique A.P.C.?' }, { zone: 'city', x: 0, z: CZ - 13, to: 'home', q: 'Vuoi tornare a casa?' }];
const askEl = document.getElementById('ask'); let ask = null, askMute = null;
function checkPortals() {
  if (viaggio) return;
  if (ask) { if (ask.zone !== zone || Math.hypot(P.x - ask.x, P.z - ask.z) > (ask.r || 1.25) + 0.3) { ask = null; askEl.style.opacity = 0; } return; } // walking on is a no
  for (const p of PORTALS) { const d = Math.hypot(P.x - p.x, P.z - p.z);
    if (p.zone !== zone) continue;
    if (p.door && frontDoor.open < 0.7) continue;
    if (askMute === p) { if (d > 2.4) askMute = null; continue; }
    if (d < (p.r || 1.25)) { ask = p; askEl.querySelector('b').textContent = p.q; askEl.style.opacity = 1; return; } }
}
function answerAsk(yes) { if (!ask) return; const p = ask; ask = null; askEl.style.opacity = 0; if (yes) goZone(p.to); else askMute = p; }

/* ───────── visionOS Home (floating in space, H to open/close) ───────── */
// 'apple:x' = real Apple app icon exported from this Mac (public/icons, personal non-commercial prototype); others = Relook's own icons
const APPS = [
  ['Camera', 'apple:home', 0, 0, 'zone:bed'], ['Salotto', 'apple:tv', 0, 0, 'zone:tv'], ['Negozio', 'apple:appstore', 0, 0, 'zone:store'], ['Relook', 'hanger', 0xb08cff, 0x5a3bd6, 'doors'], ['Luci', 'apple:shortcuts', 0, 0, 'ceil'], ['Orologio', 'apple:clock', 0, 0, 'win'],
  ['Tende', 'window', 0x7fd8ff, 0x2a8ad6, 'curt'], ['Mappe', 'apple:maps', 0, 0, 'places'], ['Foto', 'apple:photos', 0, 0, 'win'],
  ['Musica', 'apple:music', 0, 0, 'win'], ['Safari', 'apple:safari', 0, 0, 'win'], ['Impostazioni', 'apple:settings', 0, 0, 'win'], ['Calendario', 'apple:calendar', 0, 0, 'win'], ['Meteo', 'apple:weather', 0, 0, 'win'], ['Note', 'apple:notes', 0, 0, 'win'],
];
const home = new THREE.Group(); home.visible = false; scene.add(home);
const homeIcons = []; let homeOpen = false, homeT = 0, homeHover = null, grabbing = false, homeDist = 1.2;
const rr = (c, x, y, w, h, r) => { c.beginPath(); c.roundRect(x, y, w, h, r); };
const hex = n => '#' + n.toString(16).padStart(6, '0');
// real icons: Lucide (ISC license), rasterised from SVG
const SVGS = import.meta.glob('/node_modules/lucide-static/icons/{tree-palm,building-2,bed,tv,shopping-bag,shirt,lightbulb,clock,user-round,blinds,image,music,compass,settings,calendar-days,sun,sticky-note,layout-grid,users,mountain}.svg', { query: '?raw', import: 'default', eager: true });
const ICO = { palm: ['tree-palm'], roof: ['building-2'], bed: ['bed'], tv: ['tv'], bag: ['shopping-bag'], hanger: ['shirt'], bulb: ['lightbulb'], clock: ['clock'], person: ['user-round'], window: ['blinds'], photo: ['image', '#ff7a1a'], music: ['music'], compass: ['compass'], gear: ['settings'], cal: ['calendar-days', '#e8403a'], sun: ['sun'], note: ['sticky-note', '#8a6a00'] };
const iconImg = {};
const loadSvg = (name, col = '#fff') => { const k = name + col; if (iconImg[k]) return iconImg[k].p; const raw = SVGS[`/node_modules/lucide-static/icons/${name}.svg`]; const img = new Image(); const p = new Promise(res => { img.onload = res; }); iconImg[k] = { img, p };
  img.src = 'data:image/svg+xml;utf8,' + encodeURIComponent(raw.replace(/currentColor/g, col).replace('width="24"', 'width="256"').replace('height="24"', 'height="256"').replace('stroke-width="2"', 'stroke-width="1.7"')); return p; };
const appleImg = {}, loadPng = n => new Promise(res => { const im = new Image(); im.onload = res; im.onerror = res; im.src = `${import.meta.env.BASE_URL}icons/${n}.png`; appleImg[n] = im; });
const iconsReady = Promise.all([...APPS.filter(a => a[1].startsWith('apple:')).map(a => loadPng(a[1].slice(6))), ...Object.values(ICO).map(([n, c]) => loadSvg(n, c)), loadSvg('layout-grid'), loadSvg('users'), loadSvg('mountain')]);
const drawIcon = (c, name, col, x, y, sz) => { const e = iconImg[name + (col || '#fff')]; if (e && e.img.complete && e.img.naturalWidth) c.drawImage(e.img, x, y, sz, sz); };
function glyph(c, k) { // white SF-Symbols-like line glyphs on a 160px icon
  c.strokeStyle = c.fillStyle = '#fff'; c.lineWidth = 8; c.lineCap = c.lineJoin = 'round';
  const line = (...p) => { c.beginPath(); c.moveTo(p[0], p[1]); for (let i = 2; i < p.length; i += 2) c.lineTo(p[i], p[i + 1]); c.stroke(); };
  switch (k) {
    case 'bed': rr(c, 34, 84, 92, 22, 8); c.stroke(); line(34, 62, 34, 110); line(126, 84, 126, 110); rr(c, 44, 66, 30, 16, 6); c.stroke(); break;
    case 'tv': rr(c, 34, 46, 92, 62, 12); c.stroke(); line(62, 122, 98, 122); break;
    case 'bag': rr(c, 44, 64, 72, 58, 10); c.stroke(); c.beginPath(); c.arc(80, 64, 18, Math.PI, 0); c.stroke(); break;
    case 'hanger': c.beginPath(); c.arc(80, 52, 9, Math.PI * 1.5, Math.PI * 0.4, false); c.stroke(); line(80, 62, 80, 74); line(80, 74, 36, 106, 124, 106, 80, 74); break;
    case 'bulb': c.beginPath(); c.arc(80, 70, 26, Math.PI * 0.8, Math.PI * 0.2, false); c.stroke(); line(68, 104, 92, 104); line(72, 114, 88, 114); break;
    case 'clock': c.beginPath(); c.arc(80, 80, 40, 0, 7); c.stroke(); line(80, 54, 80, 80, 98, 90); break;
    case 'person': c.beginPath(); c.arc(80, 60, 17, 0, 7); c.stroke(); c.beginPath(); c.arc(80, 122, 36, Math.PI * 1.15, Math.PI * 1.85); c.stroke(); break;
    case 'window': rr(c, 42, 38, 76, 88, 8); c.stroke(); line(80, 38, 80, 126); line(42, 82, 118, 82); break;
    case 'photo': for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4; c.fillStyle = `hsla(${i * 45},90%,60%,.8)`; c.beginPath(); c.ellipse(80 + Math.cos(a) * 20, 80 + Math.sin(a) * 20, 22, 11, a, 0, 7); c.fill(); } break;
    case 'music': c.beginPath(); c.arc(64, 112, 14, 0, 7); c.fill(); line(78, 112, 78, 44, 112, 54, 112, 90); c.beginPath(); c.arc(98, 98, 14, 0, 7); c.fill(); break;
    case 'compass': c.beginPath(); c.arc(80, 80, 42, 0, 7); c.stroke(); c.beginPath(); c.moveTo(104, 56); c.lineTo(88, 88); c.lineTo(56, 104); c.lineTo(72, 72); c.closePath(); c.fill(); break;
    case 'gear': c.beginPath(); c.arc(80, 80, 20, 0, 7); c.stroke(); for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4; line(80 + Math.cos(a) * 30, 80 + Math.sin(a) * 30, 80 + Math.cos(a) * 42, 80 + Math.sin(a) * 42); } c.beginPath(); c.arc(80, 80, 32, 0, 7); c.stroke(); break;
    case 'cal': c.fillStyle = '#e8403a'; c.font = 'bold 22px Helvetica'; c.textAlign = 'center'; c.fillText('LUN', 80, 48); c.fillStyle = '#222'; c.font = '300 70px Helvetica'; c.fillText('25', 80, 112); break;
    case 'sun': c.beginPath(); c.arc(80, 80, 22, 0, 7); c.fill(); for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4; line(80 + Math.cos(a) * 34, 80 + Math.sin(a) * 34, 80 + Math.cos(a) * 46, 80 + Math.sin(a) * 46); } break;
    case 'note': c.strokeStyle = '#8a6a00'; line(48, 60, 112, 60); line(48, 82, 112, 82); line(48, 104, 90, 104); break;
  }
}
const winTex = canvasTex(1536, 748, (c, w, h) => {
  rr(c, 6, 6, w - 12, h - 12, 110); const g = c.createLinearGradient(0, 0, 0, h); g.addColorStop(0, 'rgba(190,194,206,.50)'); g.addColorStop(1, 'rgba(120,124,138,.44)'); c.fillStyle = g; c.fill();
  c.lineWidth = 4; const s = c.createLinearGradient(0, 0, 0, h); s.addColorStop(0, 'rgba(255,255,255,.75)'); s.addColorStop(0.5, 'rgba(255,255,255,.18)'); s.addColorStop(1, 'rgba(255,255,255,.4)'); c.strokeStyle = s; c.stroke();
  for (let i = 0; i < 3; i++) { c.beginPath(); c.arc(w / 2 + (i - 1) * 26, h - 52, i === 0 ? 7 : 5, 0, 7); c.fillStyle = i === 0 ? '#fff' : 'rgba(255,255,255,.45)'; c.fill(); }   // page dots
}, null);
const bm = o => new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false, toneMapped: false, ...o });
const HW = 1.5, HH = 0.73;
home.add(new THREE.Mesh(new THREE.PlaneGeometry(HW, HH), bm({ map: winTex })));
const grabBar = new THREE.Mesh(new THREE.PlaneGeometry(0.16, 0.03), bm({ map: canvasTex(160, 30, (c, w, h) => { rr(c, 2, 2, w - 4, h - 4, 13); c.fillStyle = 'rgba(255,255,255,.85)'; c.fill(); }, null) }));
grabBar.position.set(0, -HH / 2 - 0.05, 0.01); grabBar.userData = { act: 'grab', baseOp: 0.6 }; home.add(grabBar);  // tap the bar, then look around to move the window (tap again to drop)
{ // tab bar (floating, left of the window)
  const paintBar = (c, w, h) => { c.clearRect(0, 0, w, h);
    rr(c, 3, 3, w - 6, h - 6, 52); c.fillStyle = 'rgba(165,169,184,.50)'; c.fill(); c.strokeStyle = 'rgba(255,255,255,.6)'; c.lineWidth = 3; c.stroke();
    rr(c, 14, 20, 82, 82, 41); c.fillStyle = 'rgba(255,255,255,.32)'; c.fill();
    drawIcon(c, 'layout-grid', '#fff', 33, 39, 44); drawIcon(c, 'users', '#fff', 33, 130, 44); drawIcon(c, 'mountain', '#fff', 33, 218, 44); };
  const barTex = canvasTex(110, 300, paintBar, null); iconsReady.then(() => { paintBar(barTex.image.getContext('2d'), 110, 300); barTex.needsUpdate = true; });
  const bar = new THREE.Mesh(new THREE.PlaneGeometry(0.11, 0.3), bm({ map: barTex }));
  bar.position.set(-HW / 2 - 0.09, 0, 0.01); home.add(bar);
}
{ // status pill above the window
  const d = new Date(), t = d.toLocaleTimeString('it-IT', { hour: '2-digit', minute: '2-digit' }), dt = d.toLocaleDateString('it-IT', { weekday: 'short', day: 'numeric', month: 'short' });
  const pill = new THREE.Mesh(new THREE.PlaneGeometry(0.34, 0.058), bm({ map: canvasTex(340, 58, (c, w, h) => {
    rr(c, 2, 2, w - 4, h - 4, 27); c.fillStyle = 'rgba(40,42,50,.45)'; c.fill(); c.fillStyle = '#fff'; c.font = '500 24px -apple-system, Helvetica'; c.textAlign = 'left'; c.fillText(dt + '  ' + t, 20, 38);
    rr(c, w - 62, 20, 36, 18, 5); c.strokeStyle = '#fff'; c.lineWidth = 2; c.stroke(); c.fillRect(w - 59, 23, 26, 12);
  }, null) })); pill.position.set(0, HH / 2 + 0.06, 0.01); home.add(pill);
}
const shadowTex = canvasTex(64, 64, (c, w, h) => { const g = c.createRadialGradient(32, 32, 8, 32, 32, 32); g.addColorStop(0, 'rgba(0,0,0,.38)'); g.addColorStop(1, 'rgba(0,0,0,0)'); c.fillStyle = g; c.fillRect(0, 0, w, h); }, null);
APPS.forEach(([name, g, c1, c2, act], i) => {
  const paint = (c, w, h) => {
    if (g.startsWith('apple:')) { // macOS squircle icon -> visionOS circle: scale up so the art fills the circle, then clip
      c.clearRect(0, 0, w, h); const im = appleImg[g.slice(6)]; c.save(); c.beginPath(); c.arc(96, 96, 92, 0, 7); c.clip();
      c.fillStyle = '#ddd'; c.fillRect(0, 0, w, h); if (im?.naturalWidth) c.drawImage(im, -24, -24, 240, 240); c.restore();
      c.beginPath(); c.arc(96, 96, 91, 0, 7); c.strokeStyle = 'rgba(255,255,255,.5)'; c.lineWidth = 3; c.stroke(); return;
    }
    c.clearRect(0, 0, w, h); c.save(); c.beginPath(); c.arc(96, 96, 92, 0, 7); c.clip(); const gr = c.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, hex(c1)); gr.addColorStop(1, hex(c2)); c.fillStyle = gr; c.fillRect(0, 0, w, h);
    const sh = c.createLinearGradient(0, 0, 0, h * 0.5); sh.addColorStop(0, 'rgba(255,255,255,.35)'); sh.addColorStop(1, 'rgba(255,255,255,0)'); c.fillStyle = sh; c.fillRect(0, 0, w, h); c.restore();
    const ic = ICO[g]; drawIcon(c, ic[0], ic[1], 44, 44, 104);
    c.beginPath(); c.arc(96, 96, 91, 0, 7); c.strokeStyle = 'rgba(255,255,255,.55)'; c.lineWidth = 3; c.stroke();
  };
  const tex = canvasTex(192, 192, paint, null); iconsReady.then(() => { paint(tex.image.getContext('2d'), 192, 192); tex.needsUpdate = true; });
  const col = i % 6, row = Math.floor(i / 6), x = (col - 2.5) * 0.205, y = 0.2 - row * 0.2;
  const sh = new THREE.Mesh(new THREE.PlaneGeometry(0.2, 0.2), bm({ map: shadowTex })); sh.position.set(x, y - 0.012, 0.012); sh.userData.baseOp = 0.8; home.add(sh);
  const m = new THREE.Mesh(new THREE.CircleGeometry(0.075, 48), bm({ map: tex })); m.position.set(x, y, 0.02);
  m.userData = { act: 'app', app: act, name }; home.add(m); homeIcons.push(m);
  const lb = new THREE.Mesh(new THREE.PlaneGeometry(0.2, 0.04), bm({ map: canvasTex(256, 51, (c, w, h) => { rr(c, 8, 4, w - 16, h - 8, 20); c.fillStyle = 'rgba(30,32,40,.62)'; c.fill(); c.fillStyle = '#fff'; c.font = '500 26px -apple-system, Helvetica'; c.textAlign = 'center'; c.fillText(name, w / 2, 34); }, null) }));
  lb.position.set(0, -0.115, 0.01); lb.visible = false; m.add(lb); m.userData.label = lb;
});
function toggleHome() {
  homeOpen = !homeOpen; if (homeOpen) {
    camera.getWorldDirection(_fw); _fw.y = 0; _fw.normalize();
    home.position.set(camera.position.x + _fw.x * homeDist, camera.position.y - 0.03, camera.position.z + _fw.z * homeDist); home.lookAt(camera.position.x, home.position.y, camera.position.z); home.visible = true;
  }
}
const _fw = new THREE.Vector3();
function runApp(a, name) {
  if (a.startsWith('zone:')) return goZone(a.slice(5));
  if (a === 'doors') { if (zone === 'home') S.doorsT = 1 - S.doorsT; else toast('Vai in camera per aprire l\'armadio'); return; }
  if (a === 'ceil') { S.ceilT = 1 - S.ceilT; return; } if (a === 'tod') { S.todT = (Math.round(S.todT) + 1) % 3; return; } if (a === 'curt') { S.curtT = 1 - S.curtT; return; }
  if (a === 'places') { const L = ['bed', 'tv', 'bath', 'store'], here = zone === 'home' ? (P.z > 5.5 ? 'bath' : P.x > X1 ? 'tv' : 'bed') : zone; return goZone(L[(L.indexOf(here) + 1) % L.length]); }
  if (a === 'music') return toggleMusic(); if (a === 'photo') { snapPending = true; return; }
  if (a === 'win' && APPS_HTML[name]) { toggleHome(); return openApp(name); }
  toast(name + ': in arrivo');
}
function updateHome(dt, hit) {
  homeT += ((homeOpen ? 1 : 0) - homeT) * Math.min(1, dt * 9);
  if (!homeOpen && homeT < 0.02) { home.visible = false; return; }
  const e = homeT; home.scale.setScalar(0.75 + 0.25 * e);
  home.traverse(o => { if (o.material) o.material.opacity = e * (o.userData.baseOp ?? 1); });
  homeHover = hit; grabBar.material.opacity = e * (hover === grabBar || grabbing ? 1 : 0.6);
  for (const m of homeIcons) { const on = m === hit, t = on ? 1.12 : 1; m.scale.x += (t - m.scale.x) * Math.min(1, dt * 14); m.scale.y = m.scale.x; m.position.z = 0.02 + (on ? 0.05 : 0); m.userData.label.visible = on; }
}

/* ───────── post ───────── */
const composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(innerWidth * pr, innerHeight * pr, { type: THREE.HalfFloatType, samples: 2 }));
const renderPass = new RenderPass(scene, camera), bloomPass = new UnrealBloomPass(new THREE.Vector2(innerWidth / 2, innerHeight / 2), 0.2, 0.4, 1.8), outputPass = new OutputPass();
const aoPass = new N8AOPass(scene, camera, innerWidth, innerHeight); Object.assign(aoPass.configuration, { aoRadius: 0.6, distanceFalloff: 1.2, intensity: 2.2, halfRes: true, gammaCorrection: false });
const gradePass = new ShaderPass({ uniforms: { tDiffuse: { value: null }, time: { value: 0 } }, // film look: slight desaturation, contrast, vignette, grain
  vertexShader: 'varying vec2 vUv; void main(){ vUv=uv; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }',
  fragmentShader: `uniform sampler2D tDiffuse; uniform float time; varying vec2 vUv; float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453); }
    void main(){ vec4 c = texture2D(tDiffuse, vUv); vec3 col = c.rgb; float l = dot(col, vec3(.299,.587,.114)); col = mix(vec3(l), col, .9); col = (col - .5) * 1.05 + .5;
      vec2 d = vUv - .5; col *= 1. - dot(d, d) * .6; col += (h(vUv * 900. + fract(time) * 100.) - .5) * .03; gl_FragColor = vec4(col, 1.); }` });
composer.addPass(renderPass); composer.addPass(bloomPass); composer.addPass(outputPass); composer.addPass(gradePass);

/* ───────── real furniture (Poly Haven, CC0) ───────── */
const furnCache = {};
function furn(id, parent, x, y, z, rotY = 0, opt = {}) {
  (furnCache[id] ||= loader.loadAsync(`${import.meta.env.BASE_URL}furniture/${id}/${id}.gltf`)).then(g => {
    const o = g.scene.clone(true); o.rotation.y = rotY; if (opt.s) o.scale.setScalar(opt.s);
    o.traverse(m => { if (m.isMesh) { m.castShadow = m.receiveShadow = true; } });
    o.position.set(x, y, z); parent.add(o);
    if (opt.top !== undefined) { o.updateMatrixWorld(true); const b = new THREE.Box3().setFromObject(o); o.position.y += opt.top - (b.max.y - parent.getWorldPosition(new THREE.Vector3()).y); }
    if (opt.cb) opt.cb(o);
  }).catch(e => console.warn('furniture', id, e));
}
// living room + open kitchen (tvG local coords; room spans z -3..5.2)
furn('sofa_03', tvG, 0, 0, 1.35, Math.PI);
furn('modern_coffee_table_01', tvG, 0, 0, 0.25);
furn('mid_century_lounge_chair', tvG, -2.3, 0, 0.1, 2.01);
furn('side_table_01', tvG, 1.45, 0, 1.4);
furn('ceramic_vase_01', tvG, 1.45, 0.55, 1.4, 0, { cb: o => { const b = new THREE.Box3().setFromObject(o); o.position.y += 0.55 - (b.min.y); } });
furn('potted_plant_02', tvG, -3.0, 0, -2.4);
// store: lounge corner by the entrance
{ const t = grain(80, 240, [6, 5]), m = add(new THREE.PlaneGeometry(2.3, 1.7), mat(0xcdbfa9, 1, 0, { map: t, bumpMap: t, bumpScale: 2 }), -2.5, 0.006, 3.6, stG, { cast: false }); m.rotation.x = -Math.PI / 2; }
furn('modern_arm_chair_01', stG, -3.05, 0, 3.75, Math.PI * 0.75); furn('side_table_01', stG, -2.05, 0, 4.4, Math.PI); furn('potted_plant_04', stG, -3.75, 0, 4.5, 0, { s: 2.8 }); furn('potted_plant_04', stG, 1.35, 0, 4.6, 1.5, { s: 2.6 });
furn('ceramic_vase_01', stG, -2.05, 0.55, 4.4, 0, { cb: o => { o.updateMatrixWorld(true); o.position.y += 0.57 - new THREE.Box3().setFromObject(o).min.y; } });
furn('potted_plant_04', tvG, -3.1, 0, 1.9, 0, { s: 2.6 });
furn('dining_table', tvG, -1.2, 0, 3.15, 0, { cb: o => o.traverse(m => { if (/cloth/i.test(m.name)) m.visible = false; }) });   // long axis along x, no tablecloth
for (const [dx, dz, r] of [[-0.5, -0.82, 0], [0.5, -0.82, 0], [-0.5, 0.82, Math.PI], [0.5, 0.82, Math.PI]]) furn('dining_chair_02', tvG, -1.2 + dx, 0, 3.15 + dz, r);
const pendants = [];
for (const [x, z] of [[0, 0.3], [-1.2, 3.15]]) {
  furn('modern_ceiling_lamp_01', tvG, x, 0, z, 0, { top: 2.8 });
  const l = new THREE.PointLight(0xffd9a8, 0, 7, 2); l.position.set(x, 2.1, z); tvG.add(l); pendants.push(l);
}
furn('desk_lamp_arm_01', scene, -1.1, 0.47, 3.55, -0.6);   // on the bedroom nightstand
furn('modern_ceiling_lamp_01', scene, -0.5, 0, 0.5, 0, { top: H });

// kitchen along the back wall (z = 5.2)
const KZ = 5.2, kitchenLights = [], kG = new THREE.Group(); kG.rotation.y = Math.PI / 2; kG.position.set(3.5 - KZ, 0, 1.4); tvG.add(kG);   // counters run along the east wall (floor plan)
{
  const g = kG, white = mat(0xeeebe6, 0.45), top = mat(0xd9d4cc, 0.25, 0, { map: grain(25, 250, [4, 1]) }), handle = mat(0x2a2a2c, 0.35, 0.8);
  rbox(5.3, 0.86, 0.6, 0.01, white, -0.6, 0.47, KZ - 0.3, g); box(5.34, 0.04, 0.64, top, -0.6, 0.92, KZ - 0.32, g);
  box(5.3, 0.08, 0.55, mat(0x2a2a2c, 0.8), -0.6, 0.04, KZ - 0.27, g);
  for (let i = 0; i < 9; i++) { box(0.004, 0.8, 0.005, mat(0xc9c5be, 0.5), -3.25 + i * 0.6, 0.48, KZ - 0.6, g); box(0.25, 0.012, 0.012, handle, -3.0 + i * 0.6, 0.82, KZ - 0.615, g); }
  box(5.3, 0.62, 0.02, mat(0xd8d0c4, 0.2, 0, { map: grain(20, 250, [6, 1]) }), -0.6, 1.25, KZ - 0.012, g);      // backsplash
  rbox(5.3, 0.7, 0.36, 0.01, white, -0.6, 1.95, KZ - 0.18, g);                                                 // wall cabinets
  for (let i = 0; i < 9; i++) box(0.004, 0.66, 0.005, mat(0xc9c5be, 0.5), -3.25 + i * 0.6, 1.95, KZ - 0.36, g);
  const led = new THREE.MeshStandardMaterial({ color: 0, emissive: 0xffe2b0, emissiveIntensity: 0 });
  box(5.2, 0.01, 0.02, led, -0.6, 1.595, KZ - 0.3, g, { cast: false });
  for (const x of [-2.4, -0.6, 1.2]) { const l = new THREE.PointLight(0xffe2b0, 0, 2.2, 2); l.position.set(x, 1.5, KZ - 0.35); g.add(l); kitchenLights.push(l); }
  kitchenLights.led = led;
  box(0.7, 0.01, 0.42, mat(0x1c1c1e, 0.3, 0.6), -0.9, 0.945, KZ - 0.32, g);                                   // sink
  const tap = limb([-0.9, 0.94, KZ - 0.1], [-0.9, 1.25, KZ - 0.1], 0.012, steel); g.add(tap); g.add(limb([-0.9, 1.25, KZ - 0.1], [-0.9, 1.2, KZ - 0.3], 0.011, steel));
  box(0.62, 0.008, 0.5, mat(0x0b0b0c, 0.08, 0.3), 1.0, 0.944, KZ - 0.32, g);                                 // induction hob
  for (const [dx, dz, r] of [[-0.15, -0.12, 0.09], [0.15, -0.12, 0.07], [-0.15, 0.12, 0.07], [0.15, 0.12, 0.09]]) add(new THREE.TorusGeometry(r, 0.003, 4, 32), mat(0x55555a, 0.4), 1.0 + dx, 0.95, KZ - 0.32 + dz, g, { cast: false }).rotation.x = Math.PI / 2;
  for (const [x, c] of [[-2.6, 0xd65a3a], [-2.45, 0xe8c040], [-2.3, 0x6a9a4a]]) add(new THREE.SphereGeometry(0.045, 16, 12), mat(c, 0.5), x, 0.985, KZ - 0.3, g);
}
// fridge (opens)
const fridge = { open: 0, openT: 0 };
{
  const g = kG, X = 2.65, W = 0.82, Hh = 1.95, D = 0.68, Z = KZ - D / 2;
  const shell = mat(0xd5d6d6, 0.3, 0.6), liner = mat(0xf4f4f2, 0.35), glassS = new THREE.MeshPhysicalMaterial({ color: 0xffffff, roughness: 0.05, transparent: true, opacity: 0.3 });
  box(W, Hh, 0.02, shell, X, Hh / 2, KZ - 0.01, g); for (const s of [-1, 1]) box(0.03, Hh, D, shell, X + s * (W / 2 - 0.015), Hh / 2, Z, g);
  box(W, 0.03, D, shell, X, Hh - 0.015, Z, g); box(W, 0.06, D, shell, X, 0.03, Z, g);
  box(W - 0.06, Hh - 0.1, 0.01, liner, X, Hh / 2, KZ - 0.03, g);
  for (const y of [0.55, 0.95, 1.35]) box(W - 0.07, 0.008, D - 0.1, glassS, X, y, Z + 0.02, g, { cast: false });
  box(W - 0.06, 0.4, D - 0.08, mat(0xe8eaec, 0.3, 0, { transparent: true, opacity: 0.6 }), X, 0.28, Z + 0.02, g);   // crisper
  const items = [[0.12, 0.6, 0.07, 0.11, 0x3a7a3a, 'b'], [0.25, 0.6, 0.08, 0.12, 0xe7e2d6, 'c'], [-0.15, 0.6, 0.05, 0.16, 0xd04030, 'c'], [-0.25, 1.0, 0.06, 0.12, 0xf0c040, 'b'], [0.05, 1.0, 0.09, 0.08, 0x8a5a3a, 'c'], [0.22, 1.4, 0.07, 0.07, 0xffffff, 'c'], [-0.1, 1.4, 0.035, 0.24, 0x3a5a2a, 'bottle']];
  for (const [dx, y, r, h, c, t] of items) t === 'c' ? box(r * 1.6, h, r * 1.3, mat(c, 0.6), X + dx, y + h / 2, Z, g) : add(new THREE.CylinderGeometry(r * (t === 'bottle' ? 0.5 : 1), r, h, 16), mat(c, 0.3), X + dx, y + h / 2, Z, g);
  for (let i = 0; i < 4; i++) add(new THREE.SphereGeometry(0.04, 12, 10), mat([0xd0402a, 0xe8b030, 0x8ab040, 0xd0402a][i], 0.5), X - 0.2 + i * 0.1, 0.52, Z + 0.1, g);
  fridge.light = new THREE.PointLight(0xe8f0ff, 0, 1.6, 2); fridge.light.position.set(X, 1.6, Z + 0.1); g.add(fridge.light);
  const piv = new THREE.Group(); piv.position.set(X + W / 2, 0, KZ - D); g.add(piv); fridge.piv = piv;
  const door = rbox(W, Hh - 0.02, 0.06, 0.012, shell, -W / 2, Hh / 2, -0.03, piv); door.userData = { act: 'fridge', name: 'Frigo' };
  box(0.02, 0.9, 0.03, steel, -W + 0.06, 1.2, -0.08, piv);
  for (const y of [0.5, 1.0, 1.45]) { box(W - 0.12, 0.08, 0.08, liner, -W / 2, y, 0.05, piv); for (let i = 0; i < 3; i++) add(new THREE.CylinderGeometry(0.03, 0.03, 0.2, 12), mat([0x2a6aa8, 0xf0f0f0, 0xa83a2a][i], 0.3), -W / 2 - 0.2 + i * 0.2, y + 0.13, 0.05, piv); }
  extraTargets.push(door);
}
const BLOCK_LIV = [[-1.25, 0.95, 1.25, 1.8], [-2.3, 2.5, -0.1, 3.8], [2.8, -1.7, 3.5, 4.7], [-0.45, -0.25, 0.45, 0.75], [-2.75, -0.45, -1.85, 0.65], [1.15, 1.1, 1.75, 1.7], [-3.5, 1.6, -2.7, 2.2], [2.2, -3, 3.5, -2.1]]; // sofa, dining, kitchen, coffee table (tvG local)

/* ───────── wall light switches ───────── */
function lightSwitch(parent, x, y, z, rotY, name, on, apply) {
  const g = new THREE.Group(); g.position.set(x, y, z); g.rotation.y = rotY; parent.add(g);
  rbox(0.085, 0.12, 0.012, 0.004, mat(0xf3f1ec, 0.4), 0, 0, 0.006, g);
  const rk = rbox(0.04, 0.06, 0.014, 0.004, mat(0xffffff, 0.35), 0, 0, 0.014, g);
  const set = v => { rk.rotation.x = v ? -0.22 : 0.22; apply(v); };
  rk.userData = { act: 'tg', name, tg: { on, apply: set } }; extraTargets.push(rk); queueMicrotask(() => set(on)); return rk;
}
lightSwitch(scene, X1 - 0.005, 1.1, DOOR.zb + 0.22, -Math.PI / 2, 'Luci camera', false, v => { S.ceilT = v ? 1 : 0; });
lightSwitch(tvG, -3.495, 1.1, DOOR.zb + 0.22, Math.PI / 2, 'Luci salotto', true, v => pendants.forEach(l => l.intensity = v ? 3.2 : 0));
lightSwitch(tvG, 3.495, 1.1, 4.85, -Math.PI / 2, 'Luci cucina', true, v => { kitchenLights.forEach(l => l.intensity = v ? 1.4 : 0); kitchenLights.led.emissiveIntensity = v ? 2.5 : 0; });

/* ───────── CSS3D layer: YouTube on the TV + visionOS app windows ───────── */
const css = new CSS3DRenderer(); css.setSize(innerWidth, innerHeight);
Object.assign(css.domElement.style, { position: 'fixed', inset: '0', pointerEvents: 'none', zIndex: 1 });
document.body.appendChild(css.domElement);
const cssScene = new THREE.Scene();
// TV: 0 = YouTube, 1 = A.P.C. ad, 2 = off
let tvMode = 0;
const yt = document.createElement('iframe');
Object.assign(yt.style, { width: '1280px', height: '720px', border: '0', background: '#000' });
yt.allow = 'autoplay; encrypted-media'; const YT_ID = 'aqz-KE-bpKQ'; // Big Buck Bunny (Blender Foundation, embeddable) — change to any YouTube video id
yt.src = `https://www.youtube-nocookie.com/embed/${YT_ID}?autoplay=1&mute=1&controls=0&playsinline=1&rel=0&loop=1&playlist=${YT_ID}&enablejsapi=1`;
const tvCss = new CSS3DObject(yt); tvCss.scale.setScalar(2.4 / 1280); tvCss.position.set(TVX, 1.55, -2.91); cssScene.add(tvCss);
function setTv(m) {
  tvMode = m; tvScreen.sm.emissiveIntensity = m === 1 ? 1.1 : 0; tvScreen.light.intensity = m === 2 ? 0 : 1.2;
  tvScreen.shop.layers.set(m === 1 ? 0 : 1);
  if (m === 0) { try { yt.contentWindow.postMessage('{"event":"command","func":"unMute","args":""}', '*'); } catch {} }
  toast(['TV: YouTube', 'TV: A.P.C. Fall Winter 26', 'TV spenta'][m]);
}
tvScreen.scr.userData = { act: 'tv', name: 'TV' }; tvScreen.shop.layers.set(1);

// visionOS-style app windows (HTML in 3D, used by gaze + tap)
const winStyle = document.createElement('style');
winStyle.textContent = `.vw{width:900px;height:560px;border-radius:46px;background:rgba(128,130,140,.42);backdrop-filter:blur(28px) saturate(1.3);-webkit-backdrop-filter:blur(28px) saturate(1.3);border:1.5px solid rgba(255,255,255,.35);box-shadow:0 30px 80px rgba(0,0,0,.35);color:#fff;font-family:-apple-system,'SF Pro Display',Helvetica,sans-serif;overflow:hidden;position:relative}
.vw h2{margin:0;padding:30px 40px 10px;font-weight:600;font-size:34px}.vw .bd{padding:10px 40px 40px;font-size:22px}
.vw [data-a]{cursor:pointer;transition:transform .15s,background .15s}.vw .hov{transform:scale(1.06);background:rgba(255,255,255,.28)!important}
.vw .x{position:absolute;top:22px;right:26px;width:44px;height:44px;border-radius:50%;background:rgba(255,255,255,.18);display:grid;place-items:center;font-size:22px}
.vw .grab{position:absolute;bottom:-40px;left:50%;width:150px;height:14px;margin-left:-75px;border-radius:8px;background:rgba(255,255,255,.75)}
.vw .pill{display:inline-block;padding:14px 26px;margin:6px;border-radius:30px;background:rgba(255,255,255,.16)}
.vw .on{background:rgba(255,255,255,.85)!important;color:#111}
.vw .grid{display:grid;grid-template-columns:repeat(4,1fr);gap:14px}.vw .grid img{width:100%;border-radius:18px;aspect-ratio:16/10;object-fit:cover}
.vw .big{font-size:96px;font-weight:200;letter-spacing:-2px}.vw .muted{opacity:.7}
.vw .cal{display:grid;grid-template-columns:repeat(7,1fr);gap:8px;text-align:center;font-size:20px}.vw .cal .t{background:#ff453a;border-radius:50%;color:#fff}
.vw.rl{height:auto;border-radius:44px;background:rgba(255,250,243,.62);color:#450d1d;border-color:rgba(255,255,255,.8);font-family:'DM Sans',-apple-system,sans-serif}.vw.rl h2{padding:26px 34px 4px;font-size:34px;font-weight:700}.vw.rl h2:empty{display:none}.vw.rl .bd{padding:14px 30px 28px;font-size:20px}.vw.rl .x,.vw.rl .grab{display:none}.vw.rl p{text-align:center;margin:14px 0 0;font-size:20px}
.vw.left,.vw.right{width:640px}.vw .lks{display:grid;grid-template-columns:repeat(3,1fr);gap:14px}.vw.mir{width:900px}.vw.mir .lks{grid-template-columns:repeat(4,1fr)}.vw .lk{background:rgba(255,252,247,.75);border:3px solid transparent;border-radius:26px;padding:12px;text-align:center;font-weight:600;font-size:18px}.vw .lk.sel{border-color:#6b1937;background:#fbe59b}.vw .lk>img{width:100%;height:190px;object-fit:contain}.vw .lk span,.vw .pz span{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.vw .lay{height:190px;display:grid;grid-template-columns:1fr 1fr;gap:4px}.vw .lay img{width:100%;height:92px;object-fit:contain}
.vw .pz{display:grid;grid-template-columns:repeat(3,1fr);gap:14px;font-size:17px;text-align:center}.vw .pz div{background:rgba(255,252,247,.75);border-radius:24px;padding:12px}.vw .pz img{width:100%;height:120px;object-fit:contain}.vw .go{background:#6b1937!important;color:#fff8ef;border-radius:36px;padding:19px;margin-top:20px;text-align:center;font-weight:600;font-style:normal;font-size:23px}.vw .go.hov{background:#8a2549!important}.vw.pilla{width:560px;border-radius:50px}.vw.pilla .bd{display:flex;align-items:center;justify-content:space-between;padding:14px 16px 14px 34px;font-size:24px}.vw.pilla .go{margin:0;padding:14px 32px}.vw.chiede{width:680px}.vw.chiede h2{text-align:center}.vw .due{display:grid;grid-template-columns:1fr 1fr;gap:16px}.vw .no{border-radius:36px;padding:19px;margin-top:20px;text-align:center;font-weight:600;background:#fffcf7;font-size:23px}
.vw iframe{width:100%;height:440px;border:0;border-radius:24px;background:#fff}`;
document.head.appendChild(winStyle);
const wins = []; const photos = [];
function openWin(title, html, onAct) {
  const el = document.createElement('div'); el.className = 'vw';
  el.innerHTML = `<h2>${title}</h2><div class="x" data-a="close">✕</div><div class="bd">${html}</div><div class="grab" data-a="grab"></div>`;
  const o = new CSS3DObject(el); o.scale.setScalar(0.001);
  camera.getWorldDirection(_fw); _fw.y = 0; _fw.normalize(); const side = [0, -0.95, 0.95][wins.length % 3];
  o.position.set(camera.position.x + _fw.x * 1.1 - _fw.z * side, camera.position.y - 0.02, camera.position.z + _fw.z * 1.1 + _fw.x * side);
  o.lookAt(camera.position.x, o.position.y, camera.position.z); cssScene.add(o);
  const w = { o, el, onAct }; wins.push(w); return w;
}
function closeWin(w) { cssScene.remove(w.o); wins.splice(wins.indexOf(w), 1); if (grabWin === w) grabWin = null; }
let grabWin = null, winHover = null;
const tick = () => new Date().toLocaleTimeString('it-IT', { hour: '2-digit', minute: '2-digit' });
const APPS_HTML = {
  Impostazioni: () => [`<div class="muted">Qualità grafica</div>${['low', 'medium', 'high'].map(q => `<span class="pill ${q === quality ? 'on' : ''}" data-a="q:${q}">${q}</span>`).join('')}
    <div class="muted" style="margin-top:22px">Ambiente</div>${['Giorno', 'Tramonto', 'Notte'].map((n, i) => `<span class="pill ${Math.round(S.todT) === i ? 'on' : ''}" data-a="tod:${i}">${n}</span>`).join('')}`, a => {
      if (a.startsWith('q:')) setQuality(a.slice(2)); if (a.startsWith('tod:')) S.todT = +a.slice(4); return true; }],
  Foto: () => [(photos.length ? `<div class="grid">${photos.slice(-8).reverse().map(p => `<img src="${p}">`).join('')}</div>` : `<p class="muted">Nessuna foto. Scatta e la trovi qui.</p>`) + `<div style="margin-top:18px"><span class="pill" data-a="snap">◉ Scatta foto</span></div>`, a => { if (a === 'snap') { snapPending = true; return true; } }],
  Musica: () => [`<div style="display:flex;gap:30px;align-items:center"><div style="width:220px;height:220px;border-radius:24px;background:linear-gradient(135deg,#ff6a85,#7a4cff)"></div><div><div style="font-size:32px;font-weight:600">Ambient Home</div><div class="muted">Relook Radio</div><div style="margin-top:26px"><span class="pill" data-a="play">${audio ? '❚❚ Pausa' : '▶ Riproduci'}</span></div></div></div>`, a => { if (a === 'play') { toggleMusic(); return true; } }],
  Orologio: () => [`<div class="big">${tick()}</div><div class="muted">${new Date().toLocaleDateString('it-IT', { weekday: 'long', day: 'numeric', month: 'long' })}</div>`, null],
  Meteo: () => [`<div class="muted">${{ home: 'Roma', store: 'Milano', beach: 'Mondello, Palermo', roof: 'Lago' }[zone] || 'Roma'}</div><div class="big">${['22°', '18°', '14°'][Math.round(S.todT)]}</div><div>${['Parzialmente nuvoloso', 'Tramonto sereno', 'Notte limpida'][Math.round(S.todT)]}</div><div class="muted" style="margin-top:16px">Max 24° · Min 13° · Umidità 58%</div>`, null],
  Calendario: () => { const d = new Date(), first = new Date(d.getFullYear(), d.getMonth(), 1), n = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate(), off = (first.getDay() + 6) % 7;
    return [`<div style="font-size:26px;margin-bottom:14px">${d.toLocaleDateString('it-IT', { month: 'long', year: 'numeric' })}</div><div class="cal">${'LMMGVSD'.split('').map(x => `<div class="muted">${x}</div>`).join('')}${'<div></div>'.repeat(off)}${Array.from({ length: n }, (_, i) => `<div class="${i + 1 === d.getDate() ? 't' : ''}">${i + 1}</div>`).join('')}</div>`, null]; },
  Note: () => [`<div style="font-size:24px;line-height:1.8">☐ Provare giacca A.P.C. nera<br>☐ Abbinare con jeans scuri<br>☑ Scegliere occhiali<br>☐ Salvare look per sabato</div>`, null],
  Safari: () => [`<iframe src="https://it.m.wikipedia.org/wiki/A.P.C."></iframe>`, null],
};
function openApp(name) {
  const old = wins.find(w => w.name === name); if (old) closeWin(old);
  const [html, act] = APPS_HTML[name](); const w = openWin(name === 'Orologio' ? 'Orologio' : name, html, act); w.name = name;
}
function refreshWin(w) { const [html] = APPS_HTML[w.name](); w.el.querySelector('.bd').innerHTML = html; }
function winAt() { // element under the gaze crosshair
  // By position: from some viewpoints the browser's own hit test misses these tiny 3D-scaled elements even though it draws them.
  const su = e => { const r = e.getBoundingClientRect(); return r.width && AIM.px >= r.left && AIM.px <= r.right && AIM.py >= r.top && AIM.py <= r.bottom; };
  const w = wins.findLast(w => su(w.el)); return w ? { w, a: [...w.el.querySelectorAll('[data-a]')].findLast(su) } : null;
}
function winTap() {
  if (grabWin) { grabWin = null; return true; }
  const h = winAt(); if (!h || !h.w) return false; const a = h.a?.dataset.a; if (!a) return true;
  if (a === 'close') closeWin(h.w); else if (a === 'grab') grabWin = h.w; else if (h.w.onAct?.(a)) setTimeout(() => wins.includes(h.w) && refreshWin(h.w), 50);
  return true;
}
function updateCss() {
  const inLiving = zone === 'home' && P.x > X1 + 0.2 && tvMode === 0 && !tp; camera.getWorldDirection(_fw);
  const was = tvCss.visible; tvCss.visible = inLiving && (_fw.z < 0.2); // iframe sits on top of the canvas: only show it while looking toward the TV
  if (tvCss.visible !== was) { yt.style.display = tvCss.visible ? '' : 'none'; try { yt.contentWindow.postMessage(JSON.stringify({ event: 'command', func: tvCss.visible ? 'playVideo' : 'pauseVideo', args: '' }), '*'); } catch {} }
  if (!tvCss.visible && !wins.length) return;
  if (grabWin) { grabWin.o.position.copy(camera.position).addScaledVector(_fw, 1.1); grabWin.o.lookAt(camera.position); }
  const h = locked && wins.length ? winAt() : null, a = h?.a || null;
  if (a !== winHover) { winHover?.classList.remove('hov'); a?.classList.add('hov'); winHover = a; }
  if (h) cross.classList.add('hot');
  css.render(cssScene, camera);
}

/* ───────── quality presets: pixel ratio, shadows, mirror, bloom, AO ───────── */
const QUAL = { low: { pr: 1, sh: 512, mir: 0.5, bloom: false, ao: false }, medium: { pr: 1.25, sh: 1024, mir: 0.7, bloom: true, ao: false }, high: { pr: 1.5, sh: 2048, mir: 0.85, bloom: true, ao: true } };
let quality = 'medium'; try { quality = localStorage.getItem('relook.q') || 'medium'; } catch {}
let mirF = 0.7;
function setQuality(q) {
  quality = q; const c = QUAL[q], p = Math.min(devicePixelRatio, c.pr); try { localStorage.setItem('relook.q', q); } catch {}
  renderer.setPixelRatio(p); composer.setPixelRatio(p);
  for (const L of [sun, skyLight]) { L.shadow.mapSize.set(c.sh, c.sh); L.shadow.map?.dispose(); L.shadow.map = null; }
  mirF = c.mir; mirror.getRenderTarget().setSize(innerWidth * p * mirF, innerHeight * p * mirF);
  composer.passes = [c.ao ? aoPass : renderPass, ...(c.bloom ? [bloomPass] : []), outputPass, gradePass];
  composer.setSize(innerWidth, innerHeight);
  document.querySelectorAll('#quality button').forEach(b => b.classList.toggle('on', b.dataset.q === q));
}

/* ───────── more rooms: hall, study, bathroom ───────── */
const DW = 0.9, DH = 2.15;
const paintM = mat(0xcdb5a3, 0.9, 0, { map: grain(14, 250, [2, 1]) }), trimM = mat(0xe6d9cb, 0.6);
const subway = canvasTex(256, 256, (c, w, h) => { c.fillStyle = '#f4f3ef'; c.fillRect(0, 0, w, h); c.strokeStyle = '#c9c7c0'; c.lineWidth = 3;
  for (let y = 0; y < h; y += 32) { c.beginPath(); c.moveTo(0, y); c.lineTo(w, y); c.stroke(); for (let x = (y / 32) % 2 ? 0 : 32; x < w; x += 64) { c.beginPath(); c.moveTo(x, y); c.lineTo(x, y + 32); c.stroke(); } } }, [6, 4]);
const tileM = mat(0xffffff, 0.12, 0, { map: subway }), stoneM = mat(0x6e6a64, 0.35, 0.05, { map: floorTex, bumpMap: floorTex, bumpScale: 0.4 });
const parquet = canvasTex(1024, 1024, (c, w, h) => { for (let i = 0; i < 16; i++) for (let j = 0; j < 5; j++) { // staggered oak boards with grain; the row wraps, so no gap shows
  const x = j * 256 - (i % 4) * 64, y = i * 64, hue = 29 + Math.random() * 6, l = 47 + Math.random() * 9; c.fillStyle = `hsl(${hue},${32 + Math.random() * 8}%,${l}%)`; c.fillRect(x, y, 256, 64);
  c.save(); c.beginPath(); c.rect(x, y, 256, 64); c.clip(); for (let k = 0; k < 14; k++) { const yy = y + Math.random() * 64; c.strokeStyle = `hsla(${hue - 6},38%,${l - 14}%,${0.08 + Math.random() * 0.16})`; c.lineWidth = 0.6 + Math.random() * 1.6; c.beginPath(); c.moveTo(x, yy); c.bezierCurveTo(x + 80, yy + (Math.random() - 0.5) * 12, x + 170, yy + (Math.random() - 0.5) * 12, x + 256, yy); c.stroke(); } c.restore();
  c.fillStyle = 'rgba(30,18,8,.45)'; c.fillRect(x, y, 256, 1.5); c.fillRect(x, y, 1.5, 64); } }, [3, 1.4]);
const parquetM = mat(0xffffff, 0.5, 0, { map: parquet });
function wallLine(ax, az, bx, bz, doors, m, t = 0.1, h = H) { // axis-aligned wall with door openings (centres along the line)
  const alongX = az === bz, a = alongX ? Math.min(ax, bx) : Math.min(az, bz), b = alongX ? Math.max(ax, bx) : Math.max(az, bz), fix = alongX ? az : ax;
  const put = (u0, u1, y0, y1) => { if (u1 - u0 < 0.01) return; const mid = (u0 + u1) / 2, len = u1 - u0, hh = y1 - y0; alongX ? box(len, hh, t, m, mid, y0 + hh / 2, fix) : box(t, hh, len, m, fix, y0 + hh / 2, mid); };
  let cur = a; for (const c of [...doors].sort((p, q) => p - q)) { put(cur, c - DW / 2, 0, h); put(c - DW / 2, c + DW / 2, DH, h); cur = c + DW / 2;
    for (const s of [-1, 1]) { const u = c + s * (DW / 2 + 0.015); alongX ? box(0.04, DH, t + 0.04, trimM, u, DH / 2, fix) : box(t + 0.04, DH, 0.04, trimM, fix, DH / 2, u); } }
  put(cur, b, 0, h);
}
const flat = (w, d, m, x, z, y = 0, up = true) => plane(w, d, m, [x, y, z], [up ? -Math.PI / 2 : Math.PI / 2, 0, 0]);
// layout (world): bedroom front wall z=3.8 · hall z 3.9..5.4 · study x<0, bathroom x>0 for z 5.5..9.4
wallLine(X0, ZF + 0.05, X1, ZF + 0.05, [-2.4], paintM);            // bedroom/hall wall (inner face stays at z=3.8)
wallLine(X0, 5.45, X1, 5.45, [2.0], paintM);                       // hall south wall (bathroom door)
wallLine(X0, 3.9, X0, 5.45, [], paintM); wallLine(X1, 3.9, X1, 5.45, [4.65], paintM); wallLine(X1, 5.45, X1, 9.45, [], paintM);                         // outer west/east
wallLine(0, 9.45, X1, 9.45, [], paintM); wallLine(0, 5.5, 0, 9.4, [], tileM, 0.1);                       // back wall, study/bath divider
flat(X1 - X0, 1.7, parquetM, 0, 4.65); flat(X1 - X0, 1.7, mat(0xe8dccf, 0.95), 0, 4.65, H, false);   // also covers the door thresholds
flat(3.55, 3.9, mat(0xb9b3aa, 0.3, 0, { map: floorTex, bumpMap: floorTex, bumpScale: 0.4 }), 1.825, 7.45); flat(3.55, 3.9, mat(0xe8dccf, 0.95), 1.825, 7.45, H, false);

const hallL = new THREE.PointLight(0xffe0bc, 0, 7, 2); hallL.position.set(0, 2.5, 4.65); scene.add(hallL);
const bathL = [[1.8, 2.5, 7.4], [0.6, 1.75, 6.6]].map(p => { const l = new THREE.PointLight(0xfff1dc, 0, 6, 2); l.position.set(...p); scene.add(l); return l; });
const roomLights = [hallL, ...bathL];
const disc = (x, z, on) => { const m = new THREE.MeshStandardMaterial({ color: 0xffffff, emissive: 0xffe9c8, emissiveIntensity: 0 }); const d = new THREE.Mesh(new THREE.CircleGeometry(0.07, 24), m); d.rotation.x = Math.PI / 2; d.position.set(x, H - 0.004, z); scene.add(d); return m; };
const discs = { hall: [disc(-1.2, 4.65), disc(1.2, 4.65)], bath: [disc(1.0, 7.4), disc(2.6, 7.4)] };
const lite = (lights, ds, v, I) => { lights.forEach(l => l.intensity = v ? I : 0); ds.forEach(m => m.emissiveIntensity = v ? 3 : 0); };
lightSwitch(scene, -1.45, 1.1, 3.905, 0, 'Luci corridoio', true, v => lite([hallL], discs.hall, v, 2.4));
lightSwitch(scene, 2.9, 1.1, 5.505, 0, 'Luci bagno', true, v => lite(bathL, discs.bath, v, 1.6));

// hall
furn('side_table_01', scene, 0.2, 0, 5.2, Math.PI, {}); furn('ceramic_vase_01', scene, 0.2, 0.55, 5.2, 0, { cb: o => { o.updateMatrixWorld(true); o.position.y += 0.57 - new THREE.Box3().setFromObject(o).min.y; } });
furn('ornate_mirror_01', scene, 0.2, 0, 5.38, Math.PI, { cb: o => { o.position.y += 1.25; o.traverse(m => { if (m.isMesh) { m.material.envMap = roomEnv; m.material.envMapIntensity = 1; } }); } }); // the dim room light alone left its glass black
furn('potted_plant_04', scene, -3.1, 0, 5.15, 0, { s: 2.6 });

// bathroom: tub, toilet, vanity with mirror, towel rail
{
  const white = mat(0xfafaf8, 0.12), chrome = mat(0xd5d8dc, 0.1, 1), wood = mat(0xa07a55, 0.5, 0, { map: grain(25, 250, [2, 1]) });
  const tub = add(new THREE.LatheGeometry([[0, 0.1], [0.6, 0.1], [0.76, 0.16], [0.9, 0.42], [0.97, 0.6], [1, 0.62], [0.99, 0.645], [0.93, 0.64], [0.88, 0.58], [0.8, 0.34], [0.66, 0.2], [0, 0.18]].map(p => new THREE.Vector2(...p)), 56), mat(0xf4f3f0, 0.22, 0, { side: THREE.DoubleSide }), 2.5, 0, 8.97, scene); tub.scale.set(0.88, 1, 0.42);
  const acqua = add(new THREE.CircleGeometry(0.87, 48), mat(0x8fb6c4, 0.05, 0.1, { transparent: true, opacity: 0.55 }), 2.5, 0.5, 8.97, scene, { cast: false }); acqua.rotation.x = -Math.PI / 2; acqua.scale.set(0.88, 0.42, 1);
  for (const [fx, fz] of [[2.1, 8.83], [2.9, 8.83], [2.1, 9.11], [2.9, 9.11]]) add(new THREE.CylinderGeometry(0.03, 0.04, 0.13, 12), chrome, fx, 0.065, fz, scene);
  add(new THREE.CylinderGeometry(0.014, 0.014, 0.35, 10), chrome, 3.2, 0.8, 9.34); box(0.2, 0.02, 0.02, chrome, 3.1, 0.97, 9.34); box(0.016, 1.6, 0.016, chrome, 3.3, 1.35, 9.36); add(new THREE.SphereGeometry(0.07, 14, 10, 0, Math.PI * 2, 0, Math.PI / 2), chrome, 3.3, 2.05, 9.3);
  // toilet
  const g = new THREE.Group(); g.position.set(0.85, 0, 9.0); scene.add(g);
  add(new THREE.CylinderGeometry(0.11, 0.14, 0.22, 20), white, 0, 0.11, 0.05, g); const bowl = add(new THREE.SphereGeometry(1, 24, 16), white, 0, 0.4, -0.02, g); bowl.scale.set(0.23, 0.17, 0.34);
  { const r = add(new THREE.TorusGeometry(0.2, 0.02, 10, 28), mat(0xf0efec, 0.3), 0, 0.52, -0.06, g); r.rotation.x = Math.PI / 2; r.scale.set(1, 1.35, 1); } box(0.46, 0.4, 0.19, white, 0, 0.7, 0.3, g); add(new THREE.CylinderGeometry(0.03, 0.03, 0.01, 12), chrome, 0.12, 0.91, 0.28, g);
  // vanity
  box(0.52, 0.78, 1.25, wood, 0.37, 0.4, 6.7); box(0.54, 0.04, 1.28, white, 0.38, 0.8, 6.7); const bs = add(new THREE.SphereGeometry(1, 20, 12, 0, Math.PI * 2, 0, Math.PI / 2), white, 0.38, 0.8, 6.5); bs.scale.set(0.22, 0.09, 0.25); bs.rotation.x = Math.PI;
  add(new THREE.CylinderGeometry(0.012, 0.012, 0.22, 10), chrome, 0.2, 0.92, 6.5); box(0.14, 0.014, 0.014, chrome, 0.27, 1.03, 6.5);
  const mir = new Reflector(new THREE.PlaneGeometry(0.62, 0.92), { textureWidth: 512, textureHeight: 768, color: 0xdfe6ea, clipBias: 0.002 }); mir.position.set(0.082, 1.55, 6.7); mir.rotation.y = Math.PI / 2; specchio(mir, () => zone === 'home' && P.x < X1 && (P.z > 5.4 || (P.z > 3.9 && Math.abs(P.x - 2) < 1.2))); scene.add(mir); box(0.03, 0.97, 0.67, mat(0x2a2a2c, 0.4, 0.6), 0.06, 1.55, 6.7);
  box(0.04, 0.05, 0.9, mat(0xfff7e8, 0.3), 0.08, 2.1, 6.7).material.emissive = new THREE.Color(0xfff1dc);
  // towels
  box(0.03, 0.03, 0.7, chrome, 3.5, 1.2, 6.9); for (const [z, c] of [[6.75, 0xe8e0d2], [6.95, 0x7aa0b0]]) rbox(0.05, 0.6, 0.18, 0.02, fabric(c), 3.46, 0.9, z, scene);
  add(new THREE.CylinderGeometry(0.2, 0.22, 0.04, 28), mat(0x8c8479, 0.9), 2.0, 0.02, 6.4);   // mat
}
box(0.02, 2.4, 3.9, tileM, 3.54, 1.2, 7.45); box(3.5, 2.4, 0.02, tileM, 1.8, 1.2, 9.39); // tiled bathroom walls
const BLOCK_W = [[1.55, 8.55, 3.55, 9.4], [0.55, 8.7, 1.2, 9.4], [0.1, 5.95, 0.8, 7.5], [-0.1, 5.6, 0.2, 9.4]];

/* ───────── sitting ───────── */
const SEATS = [];
const seat = (zn, x, z, yaw, h, name) => SEATS.push({ zone: zn, x, z, yaw, h, name });
seat('home', TVX - 0.55, 1.35, 0, 0.45, 'divano'); seat('home', TVX + 0.55, 1.35, 0, 0.45, 'divano');
seat('home', TVX - 2.3, 0.1, -1.12, 0.42, 'poltrona');
for (const [x, z, yaw] of [[-1.7, 2.45, Math.PI], [-0.7, 2.45, Math.PI], [-1.7, 3.85, 0], [-0.7, 3.85, 0]]) seat('home', TVX + x, z, yaw, 0.45, 'sedia');
seat('home', 0.2, 1.95, 0, 0.58, 'letto');
seat('roof', RX - 1.3, RZ + 0.5, Math.PI / 2, 0.44, 'divano'); seat('beach', 0.45, BZ - 1.6, -Math.PI / 2, 0.42, 'lettino'); seat('beach', 0.45, BZ + 1.0, -Math.PI / 2, 0.42, 'lettino');
let sitting = null, sitT = 0, sitDrop = 0.4, lastNear = null;
const nearSeat = () => { let b = null, bd = 1.5; for (const s of SEATS) if (s.zone === zone) { const d = Math.hypot(P.x - s.x, P.z - s.z); if (d < bd) { b = s; bd = d; } } return b; };
function toggleSit() {
  if (sitting) return standUp();
  const s = nearSeat(); if (!s || !cur) return; sitting = s; P.x = s.x; P.z = s.z; P.yaw = s.yaw; P.bodyYaw = s.yaw; sitDrop = Math.max(0.15, (cur.hipY ?? 0.95) - (s.h + 0.1)); hint('F o WASD — alzati', 3500);
}
function standUp() {
  const s = sitting; if (!s) return; sitting = null; const fx = -Math.sin(s.yaw), fz = -Math.cos(s.yaw);
  for (const [dx, dz] of [[-fx, -fz], [fx, fz], [-fz, fx], [fz, -fx]]) for (const d of [0.7, 0.9]) { const x = s.x + dx * d, z = s.z + dz * d; if (walkOk(x, z) || zone === 'beach' || zone === 'roof') { P.x = x; P.z = z; return; } }
}
function libera() { // inside a piece of furniture every step is refused: go to the nearest free spot
  for (let d = 0.05; d < 3; d += 0.05) for (let a = 0; a < 6.28; a += 0.4) { const x = P.x + Math.cos(a) * d, z = P.z + Math.sin(a) * d; if (walkOk(x, z)) { P.x = x; P.z = z; return; } }
}
function applySit(k) { // legs bend, hips drop
  for (const S_ of ['Left', 'Right']) { addB(S_ + 'UpLeg', Rq([AX, -1.45 * k])); addB(S_ + 'Leg', Rq([AX, 1.5 * k])); addB(S_ + 'Foot', Rq([AX, -0.1 * k])); }
}
HOME.push([-2.8, 3.3, -2.0, 4.0], [-3.3, 3.85, 3.5, 5.05], [1.55, 5.0, 2.45, 5.7], [0.4, 5.6, 3.2, 9.0], [3.3, 4.25, 4.1, 5.05]);
SPAWN.bath = [2.0, 6.3, Math.PI]; SPAWN.hall = [0, 4.65, 0];

/* ───────── light pool: shader cost is per light per pixel, so only the 8 most relevant point lights are real ───────── */
const POOL = Array.from({ length: 8 }, () => { const l = new THREE.PointLight(0xffffff, 0, 0, 2); scene.add(l); return l; });
const VL = []; scene.traverse(o => { if (o.isPointLight && !POOL.includes(o)) { o.visible = false; o.userData.wp = o.getWorldPosition(new THREE.Vector3()); VL.push(o); } });
let poolN = 0;
function updatePool() {
  if (poolN++ % 3) return; const c = camera.position;
  for (const l of VL) { const I = l.intensity; l.userData.sc = I > 0.001 ? I * (l.distance ? Math.min(1, l.distance * l.distance / (c.distanceToSquared(l.userData.wp) + 0.01)) : 1) / (c.distanceToSquared(l.userData.wp) + 1) : -1; }
  VL.sort((a, b) => b.userData.sc - a.userData.sc);
  POOL.forEach((p, i) => { const l = VL[i]; if (!l || l.userData.sc < 0) { p.intensity = 0; return; } p.position.copy(l.userData.wp); p.color.copy(l.color); p.intensity = l.intensity; p.distance = l.distance; p.decay = l.decay; });
}

/** Joins the fixed pieces of one group that look the same into one mesh each: the same picture with far fewer draw calls. */
function fondi(g, stanza = () => 0) {
  const via = new Set([...extraTargets, ...wardTargets, sheer, ...ceilDiscs]), B = new Map();
  for (const o of g.children) {
    const m = o.material; if (!o.isMesh || o.isSkinnedMesh || o.children.length || o.userData.act || via.has(o) || !o.visible || o.layers.mask !== 1 || !m.isMeshStandardMaterial || m.isMeshPhysicalMaterial || m.transparent || m.alphaTest || m.emissive.getHex()) continue;
    const st = stanza(o.position); if (st == null) continue;
    const k = [st, m.color.getHex(), m.roughness, m.metalness, m.map?.uuid, m.bumpMap?.uuid, m.bumpScale, m.side, o.castShadow, o.receiveShadow, !!o.geometry.index, Object.keys(o.geometry.attributes).sort()].join();
    B.has(k) ? B.get(k).push(o) : B.set(k, [o]);
  }
  for (const L of B.values()) { if (L.length < 2) continue;
    const u = new THREE.Mesh(mergeGeometries(L.map(o => { o.updateMatrix(); return o.geometry.clone().applyMatrix4(o.matrix); })), L[0].material); u.castShadow = L[0].castShadow; u.receiveShadow = L[0].receiveShadow; g.add(u); L.forEach(o => { o.removeFromParent(); o.geometry.dispose(); }); }
}
fondi(scene, p => p.x < X0 - 0.5 || p.x > X1 + 0.5 || Math.abs(p.z) > 12 ? null : p.z < ZF + 0.05 ? 1 : p.z < 5.45 ? 2 : 3); [tvG, kG, stG].forEach(g => fondi(g));

setQuality(quality);

/* ───────── player / input ───────── */
const P = { x: MX, z: ZP + 1.75, yaw: 0, pitch: 0, ph: 0, speed: 0, bodyYaw: 0 };
const keys = {}; let locked = false, paused = false;
const AIM = { x: 0, y: 0, px: innerWidth / 2, py: innerHeight / 2 };
const startEl = document.getElementById('start'), cross = document.getElementById('cross');
const S = { doors: 0, doorsT: 0, curt: 1, curtT: 1, lamp: 1, lampT: 1, wlamp: 1, wlampT: 1, ceil: 0, ceilT: 0, tod: 0, todT: 0, pinch: 0 };
addEventListener('blur', () => { for (const k in keys) keys[k] = false; });
addEventListener('keydown', e => { if (!locked || paused || e.metaKey || e.ctrlKey) return; keys[e.code] = true; if (ask) { if (e.code === 'KeyY' || e.code === 'Enter') answerAsk(true); if (e.code === 'KeyN' || e.code === 'Backspace') answerAsk(false); return; } if (e.code === 'KeyH') { toggleHome(); grabbing = false; } if (e.code === 'KeyC') { tp = !tp; setFP(true); } if (e.code === 'Digit1') goZone('bed'); if (e.code === 'Digit2') goZone('tv'); if (e.code === 'Digit3') goZone('store'); if (e.code === 'KeyE') tap(); if (e.code === 'KeyF') toggleSit(); if (e.code === 'KeyT') S.todT = (Math.round(S.todT) + 1) % 3; });
addEventListener('keyup', e => { keys[e.code] = false; if (e.key === 'Meta') for (const k in keys) keys[k] = false; }); // macOS sends no keyup for keys released while Cmd is down
const enterEl = document.getElementById('enter'), noteEl = document.getElementById('note'), hintEl = document.getElementById('hint'), placeEl = document.getElementById('place'), todBar = document.getElementById('todBar');
const setEnter = (t, p, ok) => { enterEl.querySelector('b').textContent = t; enterEl.querySelector('.fill').style.transform = `scaleX(${p / 100})`; enterEl.disabled = !ok; };
const genere = () => { try { return JSON.parse(localStorage.getItem('relook.v1'))?.sesso === 'Uomo' ? 'boy' : 'girl'; } catch { return 'girl'; } }; // the app decides: Uomo -> boy; Donna, Altro, guests -> girl
async function choose(k) {
  setEnter('Caricamento 0%', 0, false);
  try { await selectAvatar(k, p => setEnter(`Caricamento ${p}%`, p, false)); setEnter(locked ? 'Continua' : 'Entra', 100, true); buildWardrobe(k); if (camerino) wearLook(currentLook()); }
  catch (e) { setEnter('Errore', 0, false); noteEl.textContent = e.message; throw e; }
}
function enter(on = true) { locked = on; startEl.style.display = on ? 'none' : 'flex'; document.body.classList.toggle('in', on); if (cur) setEnter(on ? 'Continua' : 'Entra', 100, true); if (on) hint('WASD per muoverti · Q per la visuale libera', 6000); else setFree(false); }
enterEl.onclick = () => { if (cur) enter(); };
document.getElementById('ctrlBtn').onclick = e => { const l = document.getElementById('ctrlList'); l.classList.toggle('open'); e.target.textContent = l.classList.contains('open') ? 'Comandi −' : 'Comandi +'; };
document.querySelectorAll('#quality button').forEach(b => b.onclick = () => setQuality(b.dataset.q));
let hintT = 0; const hint = (t, ms = 0) => { clearTimeout(hintT); hintT = 0; hintEl.textContent = t; hintEl.style.opacity = t ? 1 : 0; if (ms) hintT = setTimeout(() => { hintT = 0; hintEl.style.opacity = 0; }, ms); };
let free = false, preso = false; // free look: phone down, mouse locked to the view
function setFree(v) {
  if (v === free || (v && (!locked || paused))) return; free = v; hand.want = !v; drag = null;
  if (v) { AIM.x = AIM.y = 0; AIM.px = innerWidth / 2; AIM.py = innerHeight / 2; cross.style.left = '50%'; cross.style.top = '50%'; renderer.domElement.requestPointerLock?.()?.catch?.(() => {}); hint('Muovi il mouse per guardarti intorno · Esc o Q per il telefono', 5000); }
  else if (document.pointerLockElement) document.exitPointerLock();
  dispatchEvent(new CustomEvent('relook-vista', { detail: v }));
}
document.addEventListener('pointerlockchange', () => { const si = !!document.pointerLockElement; if (preso && !si) setFree(false); preso = si; });
addEventListener('keydown', e => { if (e.code === 'KeyQ' && !e.repeat && !e.target.closest?.('input,textarea')) setFree(!free); });
let drag = null; const inRoom = e => e.target === renderer.domElement || e.target.closest?.('.vw');
const mira = e => {
  AIM.px = e.clientX; AIM.py = e.clientY; AIM.x = e.clientX / innerWidth * 2 - 1; AIM.y = 1 - e.clientY / innerHeight * 2;
  cross.style.left = e.clientX + 'px'; cross.style.top = e.clientY + 'px';
};
addEventListener('pointermove', e => {
  if (preso) { P.yaw -= e.movementX * 0.0022; P.pitch = THREE.MathUtils.clamp(P.pitch - e.movementY * 0.0022, -1.25, 1.25); return; }
  if (!inRoom(e) && !drag) return;
  mira(e);
  if (!drag || !locked) return; drag.d += Math.abs(e.movementX) + Math.abs(e.movementY); if (drag.d < 12) return;
  P.yaw += e.movementX * 0.0032; P.pitch = THREE.MathUtils.clamp(P.pitch + e.movementY * 0.0032, -1.25, 1.25);
});
addEventListener('pointerdown', e => { if (!locked || paused || !inRoom(e) || e.button) return; document.activeElement?.blur?.(); focus(); drag = { d: 0 }; if (!preso) mira(e); });
addEventListener('pointerup', () => { if (drag && drag.d < 12) tap(); drag = null; });
addEventListener('keydown', e => { if (locked && e.code === 'Escape') enter(false); });
addEventListener('wheel', e => { if (grabbing) { homeDist = THREE.MathUtils.clamp(homeDist + e.deltaY * 0.002, 0.6, 3); return; } if (tp) { tpDist = THREE.MathUtils.clamp(tpDist + e.deltaY * 0.002, 0.35, 3); return; } if (locked) S.todT = THREE.MathUtils.clamp(S.todT + e.deltaY * 0.0015, 0, 2); }, { passive: true });

/* white outline around the garment you aim at: its own photo, whitened and drawn a little larger all around */
const bordo = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, side: THREE.DoubleSide, toneMapped: false, depthWrite: false }));
const spigoli = new THREE.LineSegments(new THREE.BufferGeometry(), new THREE.LineBasicMaterial({ color: 0xffffff, toneMapped: false })); // drawers have no photo
bordo.visible = spigoli.visible = false;
let hoverDrawer = null;
function evidenzia(o) {
  bordo.visible = spigoli.visible = false;
  if (hoverDrawer) { hoverDrawer.material.emissive?.setHex(0); hoverDrawer = null; }
  const u = o?.userData; if (!u || (u.act !== 'wear' && u.act !== 'capo')) return;
  if (u.act === 'wear' && S.doors < 0.5) return;
  if (!o.material.map || !u.slug) {
    o.geometry.computeBoundingBox();
    const sz = o.geometry.boundingBox.getSize(new THREE.Vector3());
    const bg = new THREE.BoxGeometry(sz.x + 0.008, sz.y + 0.008, sz.z + 0.008);
    spigoli.geometry.dispose(); spigoli.geometry = new THREE.EdgesGeometry(bg); bg.dispose();
    o.add(spigoli); spigoli.visible = true;
    if (o.material.emissive) { o.material.emissive.setHex(0x3a322a); hoverDrawer = o; }
    return;
  }
  u.bordo ||= (() => { const i = o.material.map.image, W = 256 * o.scale.x / o.scale.y, B = 0.020 * 256 / o.scale.y, w = W + B * 4, h = 256 + B * 4, t = canvasTex(Math.round(w), Math.round(h), g => {
    for (let k = 0; k < 32; k++) g.drawImage(i, B * 2 + Math.cos(k * Math.PI / 16) * B, B * 2 + Math.sin(k * Math.PI / 16) * B, W, 256);
    g.globalCompositeOperation = 'source-in'; g.fillStyle = '#fff'; g.fillRect(0, 0, w, h); }); return { t, sx: w / W, sy: h / 256 }; })();
  bordo.material.map = u.bordo.t; bordo.material.needsUpdate = true; bordo.scale.set(u.bordo.sx, u.bordo.sy, 1);
  const locCam = o.worldToLocal(_tmp.copy(camera.position));
  bordo.position.z = locCam.z >= 0 ? -0.004 : 0.004;
  o.add(bordo); bordo.visible = true;
}
const ray = new THREE.Raycaster(); ray.far = 5;
bLamp.userData.act = 'lamp'; wLamp.userData.act = 'wlamp';
const targets = [dL.m, dR.m, ...buttons, bLamp, wLamp, sheer, ...ceilDiscs, ...extraTargets];
/* outfits: garments modelled in 3D around each avatar (strumenti/capi3d.py), bound to the avatar's own skeleton so they move with it */
const SLOTN = { girl: { top: ['Object_18', 'outfit_top'], bottom: ['Object_16', 'outfit_bottom'], shoes: ['Object_17', 'outfit_shoes'] }, boy: { top: ['Object_12'], bottom: ['Object_10'], shoes: ['Object_16'] } };
const FUORI = ['denim', 'bomber', 'blazer', 'puffer', 'coat', 'trench'], CHIUSI = ['puffer', 'hoodie'], CORTI = ['shorts', 'plisse', 'mini', 'tubino'], ABITI = ['abito', 'abitoml', 'svasato'];
function modello(pk, testo = '') { // which 3D model wears best for a garment: app preset + words in its id and name
  const h = re => re.test(testo.toLowerCase());
  if (pk === 'jacket') return h(/piumin|puffer/) ? 'puffer' : h(/blazer|trench/) ? 'blazer' : h(/denim|jeans/) ? 'denim' : 'bomber';
  if (pk === 'coat') return h(/trench|oliva/) ? 'trench' : 'coat';
  if (pk === 'hoodie') return h(/felpa[_ ](bianca|beige|blu)/) ? 'knit' : 'hoodie';
  if (pk === 'shirt' || pk === 'blouse') return 'shirt';
  if (pk === 'pants') return h(/short|bermuda/) ? 'shorts' : h(/cargo/) ? 'cargo' : h(/jeans|denim/) ? 'jeans' : 'pants';
  if (pk === 'skirt') return h(/short|denim/) ? 'shorts' : h(/pliss|pieghe|gonna[_ ](nera|bianca)/) ? 'plisse' : h(/tubino|midi|longuette/) ? 'tubino' : 'mini';
  if (pk === 'dress') return h(/fiori|azzurro|portafoglio|svasat/) ? 'svasato' : h(/nero|panna|manica lunga/) ? 'abitoml' : 'abito';
  return h(/dolcevita|lupetto/) ? 'roll' : h(/cardigan (?!verde)|\bzip/) && !h(/maglione/) ? 'cardigan' : h(/maglion|pullover|maglia\b|lana|cashmere|felpa|knit/) ? 'knit' : 'tee';
}
/* cloth weaves, tiled in real size (garment UVs are in metres) */
const trama = draw => { const t = canvasTex(128, 128, draw); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(1 / 0.05, 1 / 0.05); t.anisotropy = 4; return t; };
const TRAMA = {
  tela: trama((g, w, h) => { g.fillStyle = '#d8d8d8'; g.fillRect(0, 0, w, h); for (let y = 0; y < h; y += 4) for (let x = 0; x < w; x += 4) { const v = 226 + ((x + y) / 4 % 2) * 10 + Math.random() * 12; g.fillStyle = `rgb(${v},${v},${v})`; g.fillRect(x, y, 4, 4); } }),
  jeans: trama((g, w, h) => { g.fillStyle = '#c9c9c9'; g.fillRect(0, 0, w, h); for (let y = 0; y < h; y += 2) for (let x = 0; x < w; x += 2) { const v = ((x + y) % 8 < 4 ? 244 : 190) + Math.random() * 11; g.fillStyle = `rgb(${v},${v},${v})`; g.fillRect(x, y, 2, 2); } }),
  maglia: trama((g, w, h) => { g.fillStyle = '#9a9a9a'; g.fillRect(0, 0, w, h); g.lineCap = 'round'; g.lineWidth = 5; for (let x = 0; x < w; x += 16) for (let y = -8; y < h + 8; y += 8) { g.strokeStyle = y % 16 ? '#f4f4f4' : '#e4e4e4'; g.beginPath(); g.moveTo(x + 2, y); g.lineTo(x + 8, y + 7); g.lineTo(x + 14, y); g.stroke(); } }),
};
const STOFFA = { knit: ['maglia', 0.95, 2.2], roll: ['maglia', 0.92, 1.4], cardigan: ['maglia', 0.95, 2.4], denim: ['jeans', 0.9, 1], jeans: ['jeans', 0.9, 1], shorts: ['jeans', 0.9, 1], puffer: ['tela', 0.5, 0.2], coat: ['tela', 0.96, 1.4], abito: ['tela', 0.6, 0.4], tubino: ['tela', 0.7, 0.4] };
const FANTASIA = /gonna_leo|abito_fiori|abito_portafoglio/; // printed cloth: the print comes from the garment photo
function stampa(img, m) {
  foto.load(img, t => { const s = Math.min(t.image.width, t.image.height) * 0.3 | 0, c = canvasTex(256, 256, g => g.drawImage(t.image, (t.image.width - s) / 2, t.image.height * 0.62 - s / 2, s, s, 0, 0, 256, 256)); c.colorSpace = THREE.SRGBColorSpace; c.wrapS = c.wrapT = THREE.MirroredRepeatWrapping; c.repeat.set(1 / 0.17, 1 / 0.17); m.map = c; m.color.set(0xffffff); m.needsUpdate = true; t.dispose(); });
}
const WORN = {};
const meshOf = (rec, names) => { let r = []; rec.model.traverse(o => { if (o.isMesh && (names.includes(o.name) || names.includes(o.material?.name))) r.push(o); }); return r; };
function vesti(rec, k, { hex, id = '', img } = {}, sotto = false) { // sotto: worn under a jacket, whose sleeves cover its own
  const src = rec.capi[k]; if (!src) return null;
  const [tr, rough, bump] = STOFFA[k] || ['tela', 0.88, 0.8], pelle = /pelle/.test(id), g = new THREE.Group();
  src.forEach(({ geo, tinta, n }) => {
    const m = new THREE.MeshStandardMaterial({ color: tinta ? hex : 0xffffff, vertexColors: true, side: THREE.DoubleSide, roughness: tinta ? (pelle ? 0.42 : rough) : 0.55, envMapIntensity: 0.6 });
    if (tinta) { m.color.multiplyScalar(1.3).addScalar(0.008); if (!pelle) { m.map = m.bumpMap = TRAMA[tr]; m.bumpScale = bump; } if (img && FANTASIA.test(id)) stampa(img, m); }
    geo.setDrawRange(0, sotto ? n : Infinity);
    const b = rec.body, sm = new THREE.SkinnedMesh(geo, m); sm.bind(b.skeleton, b.bindMatrix); sm.position.copy(b.position); sm.quaternion.copy(b.quaternion); sm.scale.copy(b.scale); sm.frustumCulled = false; sm.castShadow = sm.receiveShadow = true; g.add(sm);
  });
  rec.body.parent.add(g); return g;
}
function dressUp(rec) {
  const W = WORN[rec.key] ||= {}, abito = ABITI.includes(W.top?.k), nascosto = W.top && CHIUSI.includes(W.over?.k), sotto = abito ? null : W.bottom;
  for (const g of rec.addosso || []) { g.removeFromParent(); g.children.forEach(o => { if (o.material.map && !Object.values(TRAMA).includes(o.material.map)) o.material.map.dispose(); o.material.dispose(); }); }
  rec.addosso = [W.top && !nascosto && vesti(rec, W.top.k, W.top, !!W.over), W.over && vesti(rec, W.over.k, W.over), sotto && vesti(rec, sotto.k, sotto), (abito || CORTI.includes(sotto?.k)) && vesti(rec, 'gambe')].filter(Boolean);
  for (const o of meshOf(rec, SLOTN[rec.key].top)) o.visible = !W.top && !CHIUSI.includes(W.over?.k);
  for (const o of meshOf(rec, SLOTN[rec.key].bottom)) o.visible = !sotto && !abito;
}
function wear(u) {
  if (!cur) return;
  if (S.doors < 0.5) return toast("Apri l'armadio (clic sulle ante)");
  const W = WORN[cur.key] ||= {};
  if (u.type === 'shoes') { const sh = meshOf(cur, SLOTN[cur.key].shoes), same = W.shoes === u.hex;
    for (const o of sh) { if (!o.userData.orig) { o.userData.orig = { map: o.material.map, color: o.material.color.clone() }; o.material = o.material.clone(); }
      const m = o.material; if (same) { m.map = o.userData.orig.map; m.color.copy(o.userData.orig.color); } else { m.map = null; m.color.set(u.hex).multiplyScalar(0.9); } m.needsUpdate = true; }
    W.shoes = same ? null : u.hex; return toast(same ? 'Look originale' : 'Indossi: ' + u.name); }
  if (u.type === 'bag') return toast(u.name + ' · inquadrala con Relook per scansionarla');
  const uid = u.slug || u.id || u.name;
  const k = modello(u.type, uid + ' ' + u.name), slot = FUORI.includes(k) ? 'over' : ['pants', 'skirt'].includes(u.type) ? 'bottom' : 'top', same = W[slot]?.id === uid;
  W[slot] = same ? null : { k, hex: u.hex, id: uid, img: u.slug ? 'app/assets/assets/capi/' + u.slug + '.webp' : null };
  if (!same && slot === 'bottom' && ABITI.includes(W.top?.k)) W.top = null;
  if (!same && slot === 'top' && CHIUSI.includes(W.over?.k)) W.over = null;
  dressUp(cur);
  toast(same ? 'Look originale' : 'Indossi: ' + u.name);
}
function aim() { ray.setFromCamera(AIM, camera); const h = ray.intersectObjects(homeOpen ? [...homeIcons, grabBar, ...targets] : (zone === 'home' && S.doors >= 0.5 ? [...targets, ...wardTargets] : targets), false)[0]; return h ? h.object : null; }
function tap() {
  if (ask) return answerAsk(true);
  if (grabbing) { grabbing = false; return; }
  if (winTap()) { S.pinch = 1; return; }
  S.pinch = 1; const o = aim(); if (!o) return; const a = o.userData.act;
  if (a === 'doors') S.doorsT = 1 - S.doorsT;
  if (a === 'tod') S.todT = (Math.round(S.todT) + 1) % 3;
  if (a === 'lamp') S.lampT = 1 - S.lampT;
  if (a === 'wlamp') S.wlampT = 1 - S.wlampT;
  if (a === 'ceil') S.ceilT = 1 - S.ceilT;
  if (a === 'curt') S.curtT = 1 - S.curtT;
  if (a === 'app') runApp(o.userData.app, o.userData.name);
  if (a === 'tv') setTv((tvMode + 1) % 3);
  if (a === 'wear') return wear(o.userData);
  if (a === 'frontDoor') return toast('La porta si apre da sola: avvicinati');
  if (a === 'fridge') fridge.openT = 1 - fridge.openT;
  if (a === 'grab') { grabbing = true; camera.getWorldDirection(_fw); homeDist = home.position.distanceTo(camera.position); }
  if (a === 'tg') { const t = o.userData.tg; t.on = !t.on; t.apply(t.on); }
  if (a === 'goStore') goZone('store'); if (a === 'goDoor') goZone('door'); if (a === 'capo') { o.userData.id ? emit({ type: 'open', where: o.userData.id }) : toast(o.userData.name + ' · inquadralo con Relook per scansionarlo'); }
}

/* ───────── loop ───────── */
let slow = 0, lastHintObj = null; const fpsEl = document.getElementById('fps'); let fpsN = 0, fpsT = performance.now();
const v = new THREE.Vector3(); let last = performance.now(), T = 0, hover = null;
const BED = { x0: -0.75, x1: 1.15, z0: 1.75 };
function loop() {
  if (paused) { last = performance.now(); return requestAnimationFrame(loop); }
  const now = performance.now(), dt = Math.min((now - last) / 1000, 0.05); last = now; T += dt; fpsN++; if (now - fpsT > 500) { const fps = Math.round(fpsN * 1000 / (now - fpsT)); fpsEl.textContent = fps + ' fps'; fpsN = 0; fpsT = now;
    slow = locked && !document.hidden && fps < 28 ? slow + 1 : 0;   // auto quality: 3 s below 28 fps -> one step down
    if (slow >= 6 && quality !== 'low') { slow = 0; const q = quality === 'high' ? 'medium' : 'low'; setQuality(q); toast('Qualità ridotta: ' + q); } }
  const f = (keys.KeyW || keys.ArrowUp ? 1 : 0) - (keys.KeyS || keys.ArrowDown ? 1 : 0), s = (keys.KeyD ? 1 : 0) - (keys.KeyA ? 1 : 0); P.yaw += ((keys.ArrowLeft ? 1 : 0) - (keys.ArrowRight ? 1 : 0)) * dt * 1.7;
  const run = keys.ShiftLeft ? 1 : 0; let moving = (f || s) && !viaggio; if (sitting && (f || s)) standUp(); if (sitting) moving = false;
  if (moving) {
    v.set(s, 0, -f).normalize().multiplyScalar((run ? 3.2 : 1.5) * dt).applyAxisAngle(THREE.Object3D.DEFAULT_UP, P.yaw);
    const nx = P.x + v.x, nz = P.z + v.z;
    if (walkOk(nx, nz)) { P.x = nx; P.z = nz; } else if (walkOk(nx, P.z)) P.x = nx; else if (walkOk(P.x, nz)) P.z = nz;
  }
  if (!sitting && !viaggio && !walkOk(P.x, P.z)) libera();
  updateZone(); updateHdr(); checkPortals(); updatePool();
  P.speed += ((moving ? (run ? 1.25 : 1) : 0) - P.speed) * Math.min(1, dt * 8);
  P.ph += dt * (run ? 11 : 7.2) * (P.speed > 0.05 ? 1 : 0);
  const bobY = Math.sin(P.ph * 2) * 0.012 * P.speed + Math.sin(T * 1.3) * 0.002;
  sitT += ((sitting ? 1 : 0) - sitT) * Math.min(1, dt * 4); eyeNow = EYE - sitDrop * sitT;
  camera.position.set(P.x, eyeNow + bobY, P.z); camera.rotation.set(P.pitch, P.yaw, Math.sin(P.ph) * 0.004 * P.speed);
  // state easing
  for (const k of ['doors', 'curt', 'lamp', 'wlamp', 'ceil']) S[k] += (S[k + 'T'] - S[k]) * Math.min(1, dt * (k === 'doors' || k === 'curt' ? 2.2 : 6));
  S.tod += (S.todT - S.tod) * Math.min(1, dt * 1.6); S.pinch = Math.max(0, S.pinch - dt * 4);
  const e = S.doors * S.doors * (3 - 2 * S.doors), ec = S.curt * S.curt * (3 - 2 * S.curt);
  dL.piv.rotation.y = -e * 1.75; dR.piv.rotation.y = e * 1.75;
  sheer.scale.x = 1 - 0.85 * (1 - ec); sheer.position.z = SH0 + (SH1 - SH0) * sheer.scale.x / 2;
  wardLights.forEach(l => l.intensity = e * 1.4); ledMat.emissiveIntensity = 0.6 + e * 3;
  wLampLight.intensity = e * S.wlamp * 0.9; lampMat.emissiveIntensity = 0.05 + 1.8 * S.wlamp;
  bedLight.intensity = 5 * S.lamp; bLampMat.emissiveIntensity = 0.05 + 2.2 * S.lamp;
  ceilMat.emissiveIntensity = 3 * S.ceil; ceilLights.forEach(l => l.intensity = 3 * S.ceil);
  applyTod(S.tod, ec);
  // hover feedback
  const h = aim(); if (h !== hover) { if (hover?.userData.btn) hover.material.emissive.setHex(0); hover = h; evidenzia(h); if (h?.userData.btn) h.material.emissive.setHex(0x553322); cross.classList.toggle('hot', !!h); renderer.domElement.style.cursor = h ? 'pointer' : ''; }
  P.bodyYaw += Math.atan2(Math.sin(P.yaw - P.bodyYaw), Math.cos(P.yaw - P.bodyYaw)) * Math.min(1, dt * 5);
  if (cur) { const pn = Math.sin(S.pinch * Math.PI), lx = THREE.MathUtils.clamp(P.yaw - P.bodyYaw, -1.2, 1.2);
    animateRig(dt, T, P.speed, pn, lx, P.pitch); if (sitT > 0.002) applySit(sitT); placeAvatar(P.bodyYaw, lx, P.pitch); }
  if (tp && cur) { // selfie camera in front of the avatar
    cur.B.Head.b.getWorldPosition(v); const by = P.bodyYaw;
    const lk = THREE.MathUtils.clamp(0.45 * (tpDist - 0.4), 0, 0.4); camera.position.set(v.x - Math.sin(by) * tpDist, v.y + 0.08 - lk * 0.5, v.z - Math.cos(by) * tpDist); camera.lookAt(v.x, v.y + 0.08 - lk, v.z);
  }
  if (zone === 'beach') { oceanBump.offset.x += dt * 0.015; oceanBump.offset.y += dt * 0.006; beachG.userData.foam.material.opacity = 0.4 + Math.sin(T * 0.8) * 0.2; }
  if (zone === 'roof') { const fl = 0.85 + Math.sin(T * 13) * 0.08 + Math.sin(T * 7.3) * 0.07; roof.flame.scale.set(1, fl, 1); roof.fire.intensity = 3 * fl; roof.bulbM.emissiveIntensity = 0.3 + 2.2 * THREE.MathUtils.clamp(S.tod - 0.4, 0, 1); }
  if (grabbing) { camera.getWorldDirection(_fw); home.position.copy(camera.position).addScaledVector(_fw, homeDist); home.lookAt(camera.position); }
  updateHome(dt, h && h.userData.act === 'app' ? h : null);
  { const near = zone === 'home' && Math.hypot(P.x - (TVX + 1.0), P.z - 4.75) < 2.3; frontDoor.open += ((near ? 1 : 0) - frontDoor.open) * Math.min(1, dt * 2.5); frontDoor.piv.rotation.y = frontDoor.open * 1.75; }
  fridge.open += (fridge.openT - fridge.open) * Math.min(1, dt * 3); fridge.piv.rotation.y = -fridge.open * 1.9; fridge.light.intensity = fridge.open * 0.6;
  gradePass.uniforms.time.value = T; if (fpsN === 1) todBar.style.setProperty('--v', (S.tod / 2 * 100) + '%');
  if (fpsN === 1) placeEl.textContent = zone === 'home' ? (P.x < X1 - 0.1 ? (P.z > 5.5 ? 'Bagno' : P.z > 3.85 ? 'Corridoio' : 'Camera') : P.z - 0 > 2.6 ? 'Cucina' : 'Salotto') : { store: 'Negozio A.P.C.', city: 'Milano · A.P.C.', beach: 'Spiaggia', roof: 'Terrazza sul lago' }[zone];
  { const ns = sitting ? null : nearSeat(); if (ns !== lastNear) { lastNear = ns; if (ns) hint('F — siediti sul ' + ns.name); else if (!h?.userData.name) hint(''); } }
  if (h !== lastHintObj) { lastHintObj = h; if (h?.userData.name) hint(h.userData.name + ({ wear: h.userData.type === 'bag' ? '' : S.doors < 0.5 ? '' : ' · clicca per indossare', capo: h.userData.id ? ' · clicca per aprirlo sul telefono' : '' }[h.userData.act] || '')); else if (hintEl.textContent && !hintT) hint(''); }
  drawHand(dt); if (lente && cur && ++lfr % 2) drawLens();
  composer.render();
  updateCss();
  if (snapPending) { snapPending = false; const a = document.createElement('a'); photos.push(renderer.domElement.toDataURL('image/jpeg', 0.8)); toast('Foto salvata in Foto'); wins.filter(w => w.name === 'Foto').forEach(refreshWin); }
  requestAnimationFrame(loop);
}
addEventListener('resize', () => {
  renderer.setSize(innerWidth, innerHeight); composer.setSize(innerWidth, innerHeight);
  camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix();
  mirror.getRenderTarget().setSize(innerWidth * renderer.getPixelRatio() * mirF, innerHeight * renderer.getPixelRatio() * mirF); css.setSize(innerWidth, innerHeight); aoPass.setSize?.(innerWidth, innerHeight);
});
/* ───────── Relook camerino: looks sent by the phone ───────── */
const emit = m => dispatchEvent(new CustomEvent('relook-room', { detail: m }));
const esc = t => String(t).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
const okImg = u => /^(app\/assets\/|data:image\/)/.test(u || '') ? esc(u) : '';
const currentLook = () => camerino.looks.find(l => l.id === camerino.sel) || camerino.looks[0];
function setShoes(hex) { for (const o of meshOf(cur, SLOTN[cur.key].shoes)) { if (!o.userData.orig) { o.userData.orig = { map: o.material.map, color: o.material.color.clone() }; o.material = o.material.clone(); } const m = o.material; m.map = hex ? null : o.userData.orig.map; hex ? m.color.set(hex).multiplyScalar(0.9) : m.color.copy(o.userData.orig.color); m.needsUpdate = true; } }
function wearLook(l) {
  if (!cur || !l) return; const by = {}; for (const p of l.pezzi) by[p.slot] = p;
  const g = (p, d) => p ? { k: modello(p.pk || d, p.id + ' ' + p.nome), hex: '#' + p.hex, id: p.id, img: p.img } : null, W = WORN[cur.key] ||= {};
  W.over = g(by.fuori, 'jacket'); W.top = g(by.abito, 'dress') || g(by.sopra, 'tee'); W.bottom = by.abito ? null : g(by.sotto, 'pants'); W.shoes = by.scarpe ? '#' + by.scarpe.hex : null;
  dressUp(cur); setShoes(W.shoes);
}
const lookImg = l => okImg(l.img) ? `<img src="${okImg(l.img)}">` : `<div class="lay">${l.pezzi.slice(0, 4).map(p => `<img src="${okImg(p.img)}">`).join('')}</div>`;
function place(w, x, y, z, k) { w.o.position.set(x, y, z); w.o.scale.setScalar(k); w.o.lookAt(k < 0.0009 ? x : P.x, y, k < 0.0009 ? z + 1 : P.z); w.el.classList.add('rl'); return w; }
function closeCam() { for (const w of camerino?.wins || []) if (wins.includes(w)) closeWin(w); if (camerino) camerino.wins = []; }
function drawCam() {
  closeCam(); const c = camerino, l = currentLook(), mir = c.device === 'specchio';
  const act = a => { if (a.startsWith('lk:')) { c.sel = c.looks[+a.slice(3)].id; wearLook(currentLook()); emit({ type: 'select', id: c.sel }); setTimeout(drawCam, 60); }
    if (a === 'ok') { emit({ type: 'worn', id: c.sel }); toast('Look inviato al telefono'); }
    if (a === 'esci') { disconnect(); } };
  const grid = c.looks.slice(0, mir ? 4 : 6).map((x, i) => `<div class="lk ${x.id === l.id ? 'sel' : ''}" data-a="lk:${i}">${lookImg(x)}<span>${esc(x.nome)}</span></div>`).join('');
  const add = (t, h, cls) => { const w = openWin(t, h, act); w.el.classList.add(cls); c.wins.push(w); return w; };
  if (mir) place(add('', `<div class="lks">${grid}</div><p>Tocca un look per provarlo</p><div class="go" data-a="ok">Indosso questo!</div>`, 'mir'), MX, MY - 0.6, ZP + 0.05, 0.00074);
  else {
    place(add('Scegli il look', `<div class="lks">${grid}</div><p>Guarda un look e pizzica le dita per provarlo</p>`, 'left'), P.x - 0.98, 1.5, P.z - 1.25, 0.001);
    place(add('Da cosa è composto', `<div class="pz">${l.pezzi.slice(0, 6).map(p => `<div><img src="${okImg(p.img)}"><span>${esc(p.nome)}</span></div>`).join('')}</div><div class="go" data-a="ok">Indosso questo!</div>`, 'right'), P.x + 0.98, 1.5, P.z - 1.25, 0.001);
    place(add('', `<b>Camerino virtuale · Oggi</b><i class="go" data-a="esci">Esci</i>`, 'pilla'), P.x, 2.12, P.z - 1.35, 0.001);
  }
}
function disconnect() { closeCam(); camerino = null; setFP(true); emit({ type: 'disconnected' }); }
async function connect(m) { // {device, looks, current}
  const era = camerino?.device === m.device && camerino.ok; closeCam();
  camerino = { device: m.device, looks: m.looks, sel: m.current, wins: [], ok: era };
  const mine = camerino;
  if (!cur) await choose(genere());
  if (camerino !== mine) return; enter(); if (tp) { tp = false; }
  if (zone !== 'home' || Math.hypot(P.x - MX, P.z - SPAWN.bed[1]) > 0.3) { goZone('bed'); await new Promise(r => setTimeout(r, 700)); } else { P.yaw = 0; P.pitch = 0; }
  if (camerino !== mine) return; if (sitting) standUp();
  const ok = () => { mine.ok = true; wearLook(currentLook()); emit({ type: 'connected', device: mine.device }); setFP(true); drawCam(); };
  if (mine.ok) return ok();
  const w = openWin('Relook vuole collegarsi', `<p>${mine.device === 'specchio' ? 'Mostrare i look del telefono su questo specchio?' : 'Mostrare i look del telefono in questi occhiali?'}</p><div class="due"><div class="no" data-a="no">Non ora</div><div class="go" data-a="si">Consenti</div></div>`, a => { if (a === 'si') { fadeEl.style.opacity = 1; setTimeout(() => { fadeEl.style.opacity = 0; if (camerino === mine) ok(); }, 330); } if (a === 'no') disconnect(); });
  w.el.classList.add('chiede'); mine.wins.push(w);
  // The phone covers the right of the window: move the panel left just enough to keep both buttons in view.
  const hw = Math.tan(camera.fov * Math.PI / 360) * camera.aspect * 1.1, h = Math.min(innerHeight * 0.8, innerWidth * 0.9), mano = mine.device === 'specchio' ? h * PW / PH + Math.max(130, innerWidth * 0.13) + h * 0.13 : 0; // in front of the mirror the phone is in the hand, see drawHand
  const dock = Math.max(mano, parseFloat(document.documentElement.style.getPropertyValue('--dock')) || 0), libero = 2 * hw * (1 - dock / innerWidth), k = Math.min(1, libero / 0.74);
  place(w, P.x - Math.max(0, 0.37 * k + hw - libero), 1.55, P.z - 1.1, 0.001 * k); hint('Clicca “Consenti” per collegare il telefono', 8000);
}
function setLooks(m) { if (!camerino) return; camerino.looks = m.looks; camerino.sel = m.current; if (!camerino.ok) return; wearLook(currentLook()); drawCam(); }

loop();
window.__dbg = { wear, walkOk, TVX, frontDoor, P, S, camera, dL, dR, scene, choose, get cur() { return cur; }, get src() { return SRC; }, renderer, scene, loader, fridge, openApp, HDRWIN, reHdr() { hdrNow.key = ''; }, home, toggleHome, get homeOpen() { return homeOpen; }, setTp(d) { tpDist = d; }, AV };
window.relookSimulator = { hand, free: setFree, lens, inquadrato, foto: () => { if (!lente || !cur) return null; drawLens(); return lcv; }, touch: (x, y) => { hand.tx = THREE.MathUtils.clamp(x * PW, 0.03, 0.045); hand.ty = THREE.MathUtils.clamp(-y * PH, -0.05, 0.03); hand.press = 1; }, connect, setLooks, disconnect, wearLook, pause: v => { if (v) { setFree(false); lens(null); hand.r = 0; } paused = v; if (v) for (const k in keys) keys[k] = false; }, ready: () => !!cur, get camerino() { return camerino; }, go: goZone, toggleHome, choose, genere: async () => { const k = genere(); if (cur?.key !== k) await choose(k); }, setTime: v => { S.todT = THREE.MathUtils.clamp(v, 0, 2); }, setTv, setQuality };

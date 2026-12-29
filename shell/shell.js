// Desktop simulator: iPhone (home, lock, notifications, app window) + bridge between the Flutter app and the 3D room.
const $ = id => document.getElementById(id), B = import.meta.env.BASE_URL;
const frame = $('app'), appw = $('appw'), scr = $('screen'), dev = $('dev');
const calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
const SPRING = 'linear(0,.028,.103 4.6%,.366 11.5%,.63 18.4%,.822 25%,.93 31%,1.003 38.5%,1.026 46%,1.02 58%,1.003 76%,1)';

/* ---------- layout */
let in3d = false, nasc = false;
function layout() {
  const W = innerWidth, H = innerHeight, k = Math.min((H - 36) / 906, in3d ? .92 : 1, W * .46 / 434), w = 434 * k;
  const x = nasc ? W + 40 : in3d ? W - w - 22 : W < 900 ? W - w - 24 : W * .52 + (W * .48 - w) / 2, y = (H - 906 * k) / 2;
  dev.style.transform = `translate(${x}px,${y}px) scale(${k})`;
  document.documentElement.style.setProperty('--dock', in3d && !nasc ? w + 44 + 'px' : '0px');
}
addEventListener('resize', () => { if (!held) layout(); });
// The room moves the phone while it is in the avatar's hand; null gives it back to the page.
let held = false, m0 = 0, from = null;
const lume = v => $('screen').style.setProperty('--g', v);
window.relookHold = h => {
  if (!in3d) return;
  if (!h) { if (held) { held = false; dev.style.transition = dev.style.visibility = ''; dev.offsetWidth; layout(); } return; }
  if (!held) {
    held = true; m0 = performance.now(); const b = dev.getBoundingClientRect(), k = b.width / 434; from = [k, 0, 0, 0, 0, k, 0, 0, 0, 0, k, 0, b.left, b.top, 0, 1];
    dev.style.transition = 'none'; document.documentElement.style.setProperty('--dock', '0px');
  }
  dev.style.visibility = h.away ? 'hidden' : ''; if (h.away) return;
  if (h.g != null) lume(h.g);
  const q = 1 - (1 - Math.min(1, (performance.now() - m0) / 700)) ** 4;
  dev.style.transform = `matrix3d(${from.map((a, i) => a + (h.m[i] - a) * q)})`;
};

/* ---------- home screen */
const APPS = [['relook', 'Relook'], ['facetime', 'Video'], ['calendar', 'Calendario'], ['photos', 'Foto'], ['camera', 'Fotocamera'], ['clock', 'Orologio'], ['weather', 'Meteo'], ['maps', 'Mappe'], ['notes', 'Note'], ['appstore', 'App'], ['settings', 'Impostazioni'], ['home', 'Casa'], ['music', 'Musica']], DOCK = [['phone', 'Telefono'], ['safari', 'Browser'], ['messages', 'Messaggi'], ['mail', 'Posta']];
const icon = ([i, n]) => { const b = document.createElement('button'); b.className = 'ai'; b.setAttribute('aria-label', n); b.innerHTML = `<img src="${B}icons/${i}.png" alt="" draggable="false">${n}`; b.onclick = () => i === 'relook' ? openApp() : (b.classList.remove('no'), b.offsetWidth, b.classList.add('no')); return b; };
APPS.forEach(a => $('grid').append(icon(a))); DOCK.forEach(a => $('dock').append(icon(a)));
const relIcon = $('grid').firstChild.firstChild;
document.querySelector('.rel').onclick = () => openApp('oggi');
function clock() { const d = new Date(), h = d.toLocaleTimeString('it-IT', { hour: 'numeric', minute: '2-digit' }); $('clk').textContent = $('lh').textContent = h; $('ld').textContent = d.toLocaleDateString('it-IT', { weekday: 'long', day: 'numeric', month: 'long' }); $('wd').textContent = d.toLocaleDateString('it-IT', { weekday: 'long' }); $('wn').textContent = d.getDate(); }
clock(); setInterval(clock, 5000);

/* ---------- app window: zooms out of its icon, iframe stays alive */
let open = false, ready = false, queue = [], anim = null;
const send = m => ready ? frame.contentWindow.postMessage({ relook: 1, ...m }, location.origin) : queue.push(m);
function rect() { let x = 0, y = 0, e = relIcon; while (e && e !== scr) { x += e.offsetLeft; y += e.offsetTop; e = e.offsetParent; } return { x, y, k: 62 / 402 }; }
const small = () => { const r = rect(); return { transform: `translate(${r.x}px,${r.y}px) scale(${r.k})`, clipPath: `inset(0 0 472px 0 round 97px)` }; };
const FULL = { transform: 'translate(0,0) scale(1)', clipPath: 'inset(0 0 0 0 round 56px)' };
const chrome = () => { const l = $('lock').classList.contains('on'); $('stat').classList.toggle('d', open && !l); $('ind').classList.toggle('on', open && !l); scr.classList.toggle('off', open || l); };
function openApp(where) {
  if (!frame.src) frame.src = 'app/?sim=1';
  if (where) send({ type: 'open', where });
  if ($('lock').classList.contains('on')) lock(false);
  if (open) return; open = true; chrome(); appw.classList.add('on'); anim?.cancel();
  anim = appw.animate([small(), FULL], { duration: calm ? 1 : 620, easing: SPRING, fill: 'both' });
  $('appic').animate([{ opacity: 1 }, { opacity: 0 }], { duration: 260, easing: 'ease-out', fill: 'both' });
}
function closeApp(from) {
  if (!open) return; open = false; chrome(); anim?.cancel();
  anim = appw.animate([from || FULL, small()], { duration: calm ? 1 : 460, easing: 'cubic-bezier(.32,.72,0,1)', fill: 'both' });
  $('appic').animate([{ opacity: 0 }, { opacity: 0, offset: .35 }, { opacity: 1 }], { duration: 400, fill: 'both' });
  anim.onfinish = () => { if (!open) appw.classList.remove('on'); };
}
{ // swipe up on the home indicator
  let y0 = null, k = 1; const ind = $('ind'), sc = () => dev.getBoundingClientRect().width / 434;
  const st = d => { k = Math.max(.35, 1 - Math.max(0, d) / 1100); return { transform: `translate(${201 * (1 - k)}px,${874 * (1 - k) - Math.max(0, d) * .55}px) scale(${k})`, clipPath: 'inset(0 0 0 0 round 56px)' }; };
  ind.onpointerdown = e => { y0 = e.clientY; ind.setPointerCapture(e.pointerId); };
  ind.onpointermove = e => { if (y0 == null) return; anim?.cancel(); Object.assign(appw.style, st((y0 - e.clientY) / sc())); };
  ind.onpointerup = ind.onpointercancel = e => { if (y0 == null) return; const d = (y0 - e.clientY) / sc(), from = st(d); y0 = null; appw.style.transform = appw.style.clipPath = ''; if (d > 70 || Math.abs(d) < 4) closeApp(from); else { anim = appw.animate([from, FULL], { duration: 380, easing: SPRING, fill: 'both' }); } };
}

/* ---------- lock screen + notifications */
const notifs = [];
function lock(on) { $('lock').classList.toggle('on', on); if (on) drawN(); else notifs.length = 0; chrome(); }
$('power').onclick = () => lock(!$('lock').classList.contains('on'));
{ let y0 = null; const l = $('lock'); l.onpointerdown = e => y0 = e.clientY; l.onpointerup = e => { if (e.target.closest('.n')) return; if (y0 != null && y0 - e.clientY > -10) lock(false); y0 = null; }; }
function card(n) { const b = document.createElement('button'); b.className = 'n'; b.innerHTML = `<img src="${B}icons/relook.png" alt=""><b></b><small>ora</small><span></span>`; b.querySelector('b').textContent = n.title; b.querySelector('span').textContent = n.body; b.onclick = e => { e.stopPropagation(); $('ban').classList.remove('on'); openApp(n.where || 'oggi'); }; return b; }
const drawN = () => $('ln').replaceChildren(...notifs.slice(-3).map(card));
let bt = 0;
function notify(n) { notifs.push(n); if ($('lock').classList.contains('on')) return drawN(); closeApp(); setTimeout(() => { $('ban').replaceChildren(card(n)); $('ban').classList.add('on'); clearTimeout(bt); bt = setTimeout(() => $('ban').classList.remove('on'), 5200); }, 520); }

/* ---------- 3D room, loaded on demand */
let roomP = null;
function room() { return roomP ||= import('./room.js').then(() => window.relookSimulator).catch(e => { roomP = null; throw e; }); }
const ricam = () => { try { frame.contentWindow.relookRicam?.(); } catch {} }; // an open camera page switches between webcam and room
async function enter3d() {
  if (in3d) return window.relookSimulator || room(); in3d = true; document.body.classList.add('r3'); $('room').hidden = $('bar3d').hidden = false; layout();
  if (!window.relookSimulator) $('roomLoad').hidden = false;
  try { await new Promise(r => setTimeout(r, 60)); const s = await room(); s.pause(!in3d); ricam(); await s.genere(); return s; } catch (e) { console.error(e); exit3d(); alert('Il mondo 3D non parte su questo computer: serve WebGL attivo.'); } finally { $('roomLoad').hidden = true; }
}
addEventListener('storage', e => { if (in3d && e.key === 'relook.v1') window.relookSimulator?.genere().catch(console.error); }); // gender changed on the phone while in the room
function exit3d() { window.relookHold(null); in3d = false; window.relookSimulator?.disconnect(); window.relookSimulator?.pause(true); ricam(); document.body.classList.remove('r3'); $('room').hidden = $('bar3d').hidden = true; layout(); }
$('go3d').onclick = enter3d; $('esci3d').onclick = exit3d;
$('vista').onclick = e => { e.target.blur(); window.relookSimulator?.free(true); }; $('usaTel').onclick = e => { e.target.blur(); window.relookSimulator?.free(false); };
addEventListener('relook-vista', e => { nasc = e.detail; $('vista').classList.toggle('on', nasc); $('usaTel').classList.toggle('on', !nasc); if (!held) layout(); });

/* ---------- camera for the app: the 3D room when inside it, the webcam otherwise; consent is asked every time */
let negato = null;
window.relookConsenti = (chi, perche) => new Promise(ok => { negato?.(false); const c = $('consenso'), [no, si] = c.querySelectorAll('button'); c.querySelector('b').textContent = `“Relook” vuole accedere ${chi}`; c.querySelector('p').textContent = perche; c.hidden = false; negato = v => { negato = null; c.hidden = true; ok(v); }; no.onclick = () => negato?.(false); si.onclick = () => negato?.(true); });
window.relookCamera = dir => in3d ? window.relookSimulator?.lens(dir) : null;
window.relookScatto = () => in3d ? window.relookSimulator?.foto() : null;
window.relookInquadrato = () => in3d ? window.relookSimulator?.inquadrato?.() : null;

/* ---------- bridge */
addEventListener('message', async e => {
  if (e.origin !== location.origin || e.source !== frame.contentWindow || !e.data?.relook) return; const m = e.data;
  if (m.type === 'ready') { frame.contentWindow.addEventListener('pointerdown', p => window.relookSimulator?.touch(p.clientX / 402 - .5, p.clientY / 874 - .5), true); ready = true; queue.splice(0).forEach(send); }
  if (m.type === 'notify') notify({ title: String(m.title), body: String(m.body), where: m.where });
  if (m.type === 'connect') { const s = await enter3d(); s?.free(false); if (!s) return send({ type: 'disconnected' }); s.connect(m).catch(x => { console.error(x); send({ type: 'disconnected' }); }); }
  if (m.type === 'look') window.relookSimulator?.setLooks(m);
  if (m.type === 'disconnect') window.relookSimulator?.disconnect();
});
addEventListener('relook-room', e => { send(e.detail); if (/connected$/.test(e.detail.type)) document.body.classList.toggle('collegato', e.detail.type === 'connected'); if (e.detail.type === 'worn') openApp(); if (e.detail.type === 'open') { window.relookSimulator?.free(false); openApp(); } });

layout(); chrome(); setTimeout(openApp, 900);

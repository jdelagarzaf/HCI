"""Models the wearable garments: one GLB per avatar in public/models/capi_<avatar>.glb.
Every garment is a real surface with ease, folds, hems, collars, pockets and buttons, modelled around the avatar in its
bind pose and carrying the avatar's own joint indices and weights (room.js binds it to the avatar skeleton).
Usage: pip install numpy scipy scikit-image fast-simplification; python capi3d.py [boy|girl] [type ...]
Work space: metres on a 1.75 m body, y up, feet at 0, front +z."""
import json, struct, sys, os, re, math
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import binary_fill_holes, binary_closing, distance_transform_edt, gaussian_filter, gaussian_filter1d, map_coordinates
from skimage.measure import marching_cubes
import fast_simplification

HERE = os.path.dirname(os.path.abspath(__file__)); MOD = os.path.join(HERE, '..', 'public', 'models')
FILES = {'boy': 'michel_v3.glb', 'girl': 'mitu_girl_model.glb'}
V = 0.008  # voxel
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
smin = lambda a, b, k: np.minimum(a, b) - np.maximum(k - np.abs(a - b), 0) ** 2 / (4 * k)


def read(f):
    b = open(f, 'rb').read(); n = struct.unpack_from('<I', b, 12)[0]; j = json.loads(b[20:20 + n]); bn = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
        T = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]; c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
        o = v.get('byteOffset', 0) + a.get('byteOffset', 0); sz = np.dtype(T).itemsize * c; st = v.get('byteStride') or sz
        return np.stack([np.ndarray((a['count'],), T, bn, o + k * np.dtype(T).itemsize, (st,)) for k in range(c)], 1)
    return j, acc


def skin(j, acc, key):
    """Average forearm colour of the avatar texture, linear, with the same darkening room.js gives the body."""
    import io; from PIL import Image
    b = open(os.path.join(MOD, FILES[key]), 'rb').read(); bn = b[28 + struct.unpack_from('<I', b, 12)[0]:]
    for nd in j['nodes']:
        if 'mesh' not in nd: continue
        p = j['meshes'][nd['mesh']]['primitives'][0]; m = j['materials'][p['material']]
        if not re.search('body', m['name'], re.I): continue
        tx = (m.get('pbrMetallicRoughness', {}).get('baseColorTexture') or m['extensions']['KHR_materials_pbrSpecularGlossiness']['diffuseTexture'])['index']; t = j['textures'][tx]; im = j['images'][t.get('extensions', {}).get('EXT_texture_webp', t)['source']]; v = j['bufferViews'][im['bufferView']]
        a = np.asarray(Image.open(io.BytesIO(bn[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])).convert('RGB')) / 255.0; P = acc(p['attributes']['POSITION']); uv = acc(p['attributes']['TEXCOORD_0'])[(abs(P[:, 0]) > 0.6 * abs(P[:, 0]).max()) & (abs(P[:, 0]) < 0.75 * abs(P[:, 0]).max())] % 1
        c = np.median(a[(uv[:, 1] * (a.shape[0] - 1)).astype(int), (uv[:, 0] * (a.shape[1] - 1)).astype(int)], 0); return c ** 2.2 * 0.8


class Body:
    def __init__(s, key):
        j, acc = read(os.path.join(MOD, FILES[key])); s.key = key
        sk = j['skins'][0]; s.names = [re.sub(r'_\d+$', '', re.sub(r'^mixamorig:?', '', j['nodes'][q]['name'])) for q in sk['joints']]
        ib = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1); J = np.linalg.inv(ib)[:, :3, 3]
        P, T, Wt, part, off = [], [], [], [], 0
        for nd in j['nodes']:
            if 'mesh' not in nd: continue
            p = j['meshes'][nd['mesh']]['primitives'][0]; mn = j['materials'][p['material']]['name'] + nd['name']
            if re.search('hair|lash|cornea|eyeball|teeth', mn, re.I): continue
            v = acc(p['attributes']['POSITION']).astype(float); w = acc(p['attributes']['WEIGHTS_0']).astype(float); ji = acc(p['attributes']['JOINTS_0']).astype(int)
            w /= {np.dtype('u1'): 255, np.dtype('<u2'): 65535}.get(acc(p['attributes']['WEIGHTS_0']).dtype, 1)
            W = np.zeros((len(v), len(s.names))); np.add.at(W, (np.arange(len(v))[:, None], ji), w)
            P.append(v); Wt.append(W); T.append(acc(p['indices']).reshape(-1, 3).astype(int) + off); part += [mn] * len(v); off += len(v)
        P = np.vstack(P); T = np.vstack(T); W = np.vstack(Wt); s.skin = skin(j, acc, key)
        s.y0 = P[:, 1].min(); s.k = 1.75 / (P[:, 1].max() - s.y0); P[:, 1] -= s.y0; P *= s.k; J[:, 1] -= s.y0; J *= s.k
        s.J = {n: J[i] for i, n in enumerate(s.names)}; s.ix = {n: i for i, n in enumerate(s.names)}
        # dense surface samples with interpolated weights
        a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]; ar = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2; rng = np.random.default_rng(1)
        n = rng.poisson(ar / 0.004 ** 2) + 1; t = np.repeat(np.arange(len(T)), n); r = rng.random((len(t), 2)); q = r.sum(1) > 1; r[q] = 1 - r[q]; bc = np.c_[1 - r.sum(1), r]
        s.S = np.vstack([P, (P[T[t]] * bc[:, :, None]).sum(1)]); s.SW = np.vstack([W, (W[T[t]] * bc[:, :, None]).sum(1)]); s.P = P; s.part = np.array(part); s.tree = cKDTree(s.S)
        top = s.part_pts('Object_12' if key == 'boy' else 'Object_18'); c0 = s.J['Neck'][[0, 2]]
        nk = top[(np.hypot(top[:, 0], top[:, 2] - c0[1]) < 0.13) & (top[:, 1] > s.J['Neck'][1] - 0.09)]
        s.neck = np.array([0, s.J['Neck'][1], c0[1] + 0.02])
        # neckline plane of the original top: highest cloth at each angle around the neck
        an = np.arctan2(nk[:, 0], nk[:, 2] - s.neck[2]); q = np.floor((an + np.pi) / (2 * np.pi) * 24).astype(int) % 24
        rim = np.array([nk[q == i][np.argmax(nk[q == i][:, 1])] for i in range(24) if (q == i).any()])
        s.np = np.linalg.lstsq(np.c_[rim[:, 0] * 0, rim[:, 2], np.ones(len(rim))], rim[:, 1], rcond=None)[0]  # y = b*z + c
        s.nr = float(np.median(np.hypot(rim[:, 0], rim[:, 2] - s.neck[2])))
        # grid + signed distance (every horizontal slice is closed, so interiors are filled slice by slice)
        s.o = np.array([-0.95, -0.03, -0.36]); s.n = np.array([238, 210, 92]); s.ax = [s.o[i] + V * np.arange(s.n[i]) for i in range(3)]
        s.X, s.Y, s.Z = np.meshgrid(*s.ax, indexing='ij'); G = np.stack([s.X, s.Y, s.Z], -1)
        occ = np.zeros(s.n, bool); q = np.round((s.S - s.o) / V).astype(int); q = q[((q >= 0) & (q < s.n)).all(1)]; occ[tuple(q.T)] = True
        occ = binary_closing(np.pad(occ, 4), iterations=2)[4:-4, 4:-4, 4:-4]
        ins = np.stack([binary_fill_holes(occ[:, k]) for k in range(s.n[1])], 1)
        d = s.tree.query(G.reshape(-1, 3), distance_upper_bound=0.12, workers=-1)[0].reshape(s.n); d[~np.isfinite(d)] = 0.12
        s.sd = np.where(ins & ~(d < 0.004), -d, d); s.sd = gaussian_filter(s.sd, 0.8)
        # support function of the trunk, slice by slice: a convex cage the cloth hangs from
        s.th = np.arange(72) * 2 * np.pi / 72; C = np.stack([np.cos(s.th), np.sin(s.th)]); xs = abs(s.J['LeftArm'][0]); ay = s.J['LeftArm'][1]
        H = np.full((s.n[1], 72), np.nan); arm = s.SW[:, [i for i, n in enumerate(s.names) if re.search('Arm|Hand', n)]].sum(1)
        leg = re.compile('Object_14|Object_10|Object_16') ; trunk = s.S[(arm < 0.5) & (np.abs(s.S[:, 0]) < xs + 0.02) & (s.S[:, 1] > s.J['LeftUpLeg'][1] - 0.12) & (s.S[:, 1] < ay + 0.05)]
        for k, y in enumerate(s.ax[1]):
            q = trunk[np.abs(trunk[:, 1] - y) < V]
            if len(q) > 40: H[k] = (q[:, [0, 2]] @ C).max(0)
        g = np.flatnonzero(~np.isnan(H[:, 0])); s.ylo, s.yhi = s.ax[1][g[0]], s.ax[1][g[-1]]
        for i in range(72): H[:, i] = np.interp(np.arange(s.n[1]), g, H[g, i])
        s.H = gaussian_filter1d(H, 2.5, axis=0)
        s.noise = {}

    def part_pts(s, n): return s.P[np.char.find(s.part.astype(str), n) >= 0]
    def nz(s, seed, sx, sy, sz):
        k = (seed, sx, sy, sz)
        if k not in s.noise:
            a = gaussian_filter(np.random.default_rng(seed).standard_normal(s.n).astype('f4'), (sx, sy, sz)); s.noise[k] = a / a.std()
        return s.noise[k]


def cage(B, ease, hang=0.12, flare=None, pleat=None):
    """Convex cloth cage. hang: how much the cloth may fall back in per metre below its widest point. flare(y) adds width."""
    H = B.H.copy()
    for k in range(len(H) - 2, -1, -1): H[k] = np.maximum(H[k], H[k + 1] - hang * V)
    e = np.array([ease(y) if callable(ease) else ease for y in B.ax[1]]); f = np.full(B.n, 9.0, 'f4'); X, Z = B.X[:, 0], B.Z[:, 0]
    if flare: H = H + np.array([flare(y) for y in B.ax[1]])[:, None]
    C = np.stack([np.cos(B.th), np.sin(B.th)]); D = X[..., None] * C[0] + Z[..., None] * C[1]
    for k in range(B.n[1]): f[:, k] = (D - H[k]).max(-1) - e[k]
    if pleat: n, a, y0, y1 = pleat; an = np.arctan2(B.X, B.Z - B.J['Hips'][2]); f = f - a * np.cos(n * an) * sm(y0, y1, B.Y)
    return f


def tube(B, pts, rad, sq=1.0, ext=0.4):
    """Tube along a polyline; rad: radius at evenly spaced arc positions."""
    pts = np.array(pts); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]; best = np.full(B.n, 9.0); T = np.zeros(B.n); R = np.array(rad); xs = np.linspace(0, L[-1], len(R))
    G = np.stack([B.X, B.Y, B.Z], -1)
    for i in range(len(pts) - 1):
        a, d = pts[i], pts[i + 1] - pts[i]; q = G - a; t = np.clip((q @ d) / (d @ d), -ext if i == 0 else 0, 1.4 if i == len(pts) - 2 else 1); e = q - t[..., None] * d; e[..., 2] /= sq
        l = np.linalg.norm(e, axis=-1); m = l < best; best = np.where(m, l, best); T = np.where(m, L[i] + t * (L[i + 1] - L[i]), T)
    return best - np.interp(T, xs, R), T / L[-1]


class Cloth:
    """Collects the parts of one garment: tinted cloth and trims with their own colour."""
    def __init__(s, B, f):
        s.B = B; s.f = gaussian_filter(f.astype('f8'), 0.7); s.g = np.stack(np.gradient(s.f, V), -1); s.parts = []; s.trim = []
    def at(s, p): return map_coordinates(s.f, ((p - s.B.o) / V).T, order=1, mode='nearest')
    def nor(s, p):
        n = np.stack([map_coordinates(s.g[..., i], ((p - s.B.o) / V).T, order=1, mode='nearest') for i in range(3)], 1); return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)
    def push(s, p, off):  # lift points until they lie at least `off` above the cloth
        for _ in range(5): d = s.at(p); p = p + s.nor(p) * np.maximum(off - d, 0)[:, None]
        return p
    def stick(s, p, off):
        for _ in range(6): p = p + s.nor(p) * (off - s.at(p))[:, None]
        return p
    def main(s, cuts, tris=6500, thick=0.004, crop=None, turn=0.018):
        f = s.f.copy()
        if crop: f = np.where((s.B.Y < crop[0]) | (s.B.Y > crop[1]), 0.05, f)
        f[[0, -1]] = 1; f[:, [0, -1]] = 1; f[:, :, [0, -1]] = 1
        v, t, _, _ = marching_cubes(f, 0, spacing=(V,) * 3); v += s.B.o; t = t[:, ::-1]
        n0 = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); 
        if (n0 * s.nor(v[t[:, 0]])).sum() < 0: t = t[:, ::-1]
        for c in cuts:  # rough trim first so the triangle budget is spent on what stays
            d = c(v); t = t[(d[t] > -0.009).all(1)]
        u, q = np.unique(t, return_inverse=True); v = v[u]; t = q.reshape(-1, 3)
        if len(t) > tris: v, t = fast_simplification.simplify(v.astype('f4'), t.astype('i4'), 1 - tris / len(t)); v = v.astype(float)
        for c in cuts: v, t = clip(v, t, c(v))
        # keep only pieces of a sensible size
        from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
        k, lab = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (len(v), len(v)))); cnt = np.bincount(lab[t[:, 0]], minlength=k); t = t[cnt[lab[t[:, 0]]] > 0.04 * len(t)]
        n = s.nor(v); s.parts.append((v, t, n, s.ao(v, n))); s.hem(v, t, n, thick, turn); return s
    def ao(s, p, n): return 0.55 + 0.45 * np.clip(s.at(p + n * 0.035) / 0.03, 0, 1)
    def hem(s, v, t, n, th, turn):  # edges get a rounded thickness and turn inside
        e = np.vstack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); k = {(a, b) for a, b in e.tolist()}; bd = np.array([(a, b) for a, b in k if (b, a) not in k])
        if not len(bd): return
        # direction into the cloth: average of (opposite vertex - edge)
        op = {}
        for tri in t.tolist():
            for i in range(3): op[(tri[i], tri[(i + 1) % 3])] = tri[(i + 2) % 3]
        u, q = np.unique(bd, return_inverse=True); q = q.reshape(-1, 2); inn = np.zeros((len(u), 3))
        for (a, b), (i, j) in zip(bd.tolist(), q.tolist()):
            ed = v[b] - v[a]; d = v[op[(a, b)]] - v[a]; d = d - ed * (d @ ed) / (ed @ ed + 1e-12); d /= np.linalg.norm(d) + 1e-9; inn[i] += d; inn[j] += d
        for _ in range(6):  # even out the direction along the edge: slivers would make spikes
            inn /= np.linalg.norm(inn, axis=1, keepdims=True) + 1e-9; k_ = inn.copy(); np.add.at(k_, q[:, 0], inn[q[:, 1]]); np.add.at(k_, q[:, 1], inn[q[:, 0]]); inn = k_
        p, m = v[u], n[u]; inn -= m * (inn * m).sum(1, keepdims=True); inn /= np.linalg.norm(inn, axis=1, keepdims=True) + 1e-9
        rows = [(p, m), (p - inn * th * 0.5 - m * th * 0.5, -inn), (p - m * th, -m), (p - m * th * 1.3 + inn * turn, -m)]; L = len(u)
        P = np.vstack([r[0] for r in rows]); N = np.vstack([r[1] for r in rows]); T = []
        for r in range(3): a, b = q[:, 0] + r * L, q[:, 1] + r * L; T += [np.c_[b, a, a + L], np.c_[b, a + L, b + L]]
        s.parts.append((P, np.vstack(T), N, np.r_[np.full(2 * L, 0.92), np.full(2 * L, 0.6)]))
    def sheet(s, P, col=None, shade=1.0, flip=False):  # P: (a, b, 3) grid
        a, b = P.shape[:2]; i = np.arange(a * b).reshape(a, b); t = np.vstack([np.c_[i[:-1, :-1].ravel(), i[1:, :-1].ravel(), i[1:, 1:].ravel()], np.c_[i[:-1, :-1].ravel(), i[1:, 1:].ravel(), i[:-1, 1:].ravel()]]); p = P.reshape(-1, 3)
        n = np.zeros_like(p); fn = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]); [np.add.at(n, t[:, k], fn) for k in range(3)]; n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
        if flip: n = -n; t = t[:, ::-1]
        if col is None: s.parts.append((p, t, n, np.full(len(p), shade)))
        else: s.trim.append((p, t, n, np.tile(col, (len(p), 1))))
    def front(s, x, y, back=False):  # first cloth hit looking from the front (or the back)
        q = np.c_[(np.asarray(x) - s.B.o[0]) / V, (np.asarray(y) - s.B.o[1]) / V]; nz = s.B.n[2]; col = np.stack([map_coordinates(s.f, np.c_[q, np.full(len(q), k)].T, order=1, mode='nearest') for k in range(nz)], 1)
        if back: col = col[:, ::-1]
        neg = col < 0; hit = nz - 1 - np.argmax(neg[:, ::-1], 1); a = col[np.arange(len(q)), hit]; b = col[np.arange(len(q)), np.minimum(hit + 1, nz - 1)]; k = hit + a / (a - b + 1e-9)
        if back: k = nz - 1 - k
        return np.where(neg.any(1), s.B.o[2] + k * V, s.B.neck[2])
    def patch(s, fn, off=0.003, a=8, b=8, col=None, shade=0.97, back=False):
        """fn(s, t) -> x, y in the front view. The patch sits on the cloth, with its rim tucked into it."""
        S, T = np.meshgrid(np.r_[0, np.linspace(0, 1, a), 1], np.r_[0, np.linspace(0, 1, b), 1], indexing='ij'); x, y = fn(S.ravel(), T.ravel()); p = np.c_[x, y, s.front(x, y, back)]
        o = np.full(S.shape, off); o[[0, -1]] = -0.002; o[:, [0, -1]] = -0.002; P = (p + s.nor(p) * o.ravel()[:, None]).reshape(*S.shape, 3)
        ct = P[1:-1, 1:-1]; fl = np.cross(ct[1, 0] - ct[0, 0], ct[0, 1] - ct[0, 0]) @ s.nor(ct[0, 0][None])[0] < 0; s.sheet(P, col, shade, fl)
    def rect(s, x, y, w, h, taper=0, tip=0, **k):
        s.patch(lambda a, b: (x + (a - 0.5) * w * (1 - taper * (1 - b)), y + (b - 0.5) * h - tip * (1 - np.abs(2 * a - 1)) * (1 - b)), **k)
    def button(s, x, y, r=0.008, col=(0.1, 0.08, 0.07), back=False, zoff=0.004):
        p = np.array([[x, y, s.front([x], [y], back)[0]]]); n = s.nor(p)[0]; u = np.cross([0, 1, 0], n); u /= np.linalg.norm(u); w = np.cross(n, u); a = np.arange(13) * 2 * np.pi / 12
        s.sheet(np.stack([p[0] + n * (zoff + h) + (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w) * rr for rr, h in ((r, -0.003), (r, 0.0015), (r * 0.8, 0.003), (r * 0.65, 0.002), (1e-5, 0.002))]), np.array(col))
    def ring(s, y0, y1, off=0.004, n=72, rows=4, col=None, shade=0.94, gap=None, xmax=9):
        """Band around the trunk: belts, waistbands, ribbed hems."""
        a = np.linspace(0, 2 * np.pi, n + 1); c = np.array([0, s.B.J['Hips'][2]]); R = []
        for y, o in zip(np.r_[y0, np.linspace(y0, y1, rows), y1], np.r_[-0.003, np.full(rows, off), -0.003]):
            r = np.linspace(0.0, 0.42, 90); pr = np.stack([c[0] + np.sin(a)[:, None] * r, np.full((n + 1, 90), y), c[1] + np.cos(a)[:, None] * r], -1); f = s.at(pr.reshape(-1, 3)).reshape(n + 1, 90); i = np.argmax(f > 0, 1); i = np.maximum(i, 1); k = np.arange(n + 1); rr = r[i - 1] + (r[1]) * (-f[k, i - 1]) / (f[k, i] - f[k, i - 1] + 1e-9)
            rr = rr + o; R.append(np.c_[c[0] + np.sin(a) * rr, np.full(n + 1, y), c[1] + np.cos(a) * rr])
        P = np.array(R); 
        if gap:
            g = gap(P[2, :, 1]) + 0.004; k = ~((np.abs(P[2, :, 0]) < g) & (P[2, :, 2] > c[1])); k = np.flatnonzero(k[:-1]); P = P[:, k]
        s.sheet(P, col, shade, True)
    def line(s, pts, r=0.0022, col=(0.9, 0.88, 0.85), off=0.003, n=6):  # cord lying on the cloth
        p = np.array(pts); d = np.gradient(p, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); m = s.nor(p); p = p + m * off; b = np.cross(d, m); a = np.arange(n + 1) * 2 * np.pi / n
        s.sheet(p[:, None] + r * (np.cos(a)[None, :, None] * m[:, None] + np.sin(a)[None, :, None] * b[:, None]), None if col is None else np.array(col), 0.75, True)
    def collar(s, a0, stand=0.028, fall=0.045, tip=0.03, out=0.012, spread=0.0, shade=1.0):
        """Turned-down collar around the neck; a0: half opening at the front (radians); tip: extra length of the points."""
        B = s.B; an = np.linspace(a0, 2 * np.pi - a0, 49); R = []; r = B.nr + 0.03; d = np.stack([np.sin(an), 0 * an, np.cos(an)], 1); base = []
        for q in d:  # where the cloth crosses the neckline plane
            rr = np.linspace(0.03, 0.2, 60); p = B.neck + q * rr[:, None]; p[:, 1] = B.np[1] * p[:, 2] + B.np[2] + 0.004 + 0.9 * np.maximum(rr - B.nr - 0.012, 0); f = s.at(p); i = max(1, int(np.argmax(f > 0))); base.append(p[i] if (f > 0).any() else p[20])
        base = np.array(base); u = np.array([0, 1.0, 0]); fr = np.clip(1 - np.minimum(an - a0, 2 * np.pi - a0 - an) / 0.75, 0, 1)[:, None] ** 2; w = fall + tip * fr
        low = base - d * 0.004 - u * 0.008; top = base + u * stand - d * 0.006
        for p in (low, base * 0.5 + top * 0.5 - d * 0.004, top): R.append(p)
        side = np.stack([np.sign(np.sin(an)), 0 * an, 0 * an], 1) * spread * fr
        for t, o in ((0.0, 0.4), (0.12, 0.9), (0.4, 1.0), (0.7, 1.25), (1, 1.5)): R.append(s.push(top + u * (0.004 * (1 - t)) + d * (out * o + 0.35 * w * t) - u * w * t * 0.95 + side * t, 0.006))
        R.append(s.push(R[-1] - u * 0.002 - d * 0.004, 0.002)); s.sheet(np.array(R), None, shade, False)


def clip(v, t, d):
    """Cuts a triangle mesh along d = 0, keeping d > 0, with new vertices exactly on the line."""
    d = np.where(np.abs(d) < 1e-6, 1e-6, d); V_, new, out = list(v), {}, []
    def cut(a, b):
        k = (min(a, b), max(a, b))
        if k not in new: s = d[a] / (d[a] - d[b]); new[k] = len(V_); V_.append(v[a] + (v[b] - v[a]) * s)
        return new[k]
    pos = d[t] > 0; full = pos.all(1); out = t[full].tolist()
    for tri, p in zip(t[~full & pos.any(1)].tolist(), pos[~full & pos.any(1)].tolist()):
        if sum(p) == 1: i = p.index(True); a, b, c = tri[i], tri[(i + 1) % 3], tri[(i + 2) % 3]; out.append([a, cut(a, b), cut(a, c)])
        else: i = p.index(False); a, b, c = tri[i], tri[(i + 1) % 3], tri[(i + 2) % 3]; x, y = cut(a, b), cut(a, c); out += [[x, b, c], [x, c, y]]
    t = np.array(out); V_ = np.array(V_); u, q = np.unique(t, return_inverse=True); v, t = V_[u], q.reshape(-1, 3)
    # weld slivers left by the cut
    key = np.round(v / 0.0012).astype(int); _, f, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); t = inv.reshape(-1)[t]; v = v[f]; return v, t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]


# ───────── garments ─────────
def top_field(B, e, sl, wr=0.004, hang=0.12, flare=None, neck_e=None, seed=3, one=False):
    """Trunk cage + shoulders + sleeves. e: ease; sl: sleeve radii shoulder -> wrist; wr: fold depth."""
    wa = 1.0 if B.key == 'boy' else 1.05; low_e = 0.0 if one else 0.017  # room at the hips for the waistband worn underneath
    f = cage(B, lambda y: e + low_e * sm(wa + 0.09, wa - 0.01, y), hang, flare); ne = neck_e if neck_e is not None else min(e, 0.007); nk = sm(0.13, 0.2, np.hypot(B.X, B.Z - B.neck[2]) + np.maximum(B.neck[1] - 0.05 - B.Y, 0) * 2)
    f = -smin(-f, B.J['LeftArm'][1] - 0.01 - B.Y, 0.07); f = smin(f, np.maximum(B.sd - (ne + (e - ne) * nk), B.Y - (B.np[1] * B.Z + B.np[2]) - 0.055), 0.035)  # shoulders, without the head; arms = 9.0
    for S in ('Left', 'Right'):
        a, m, w = B.J[S + 'Arm'], B.J[S + 'ForeArm'], B.J[S + 'Hand']; a = a - [0, 0.012, 0]; g, T = tube(B, [a, m, w], [sl[0] * 0.86] + list(sl[1:]), ext=0.12)
        fold = np.exp(-((T - 0.5) / 0.13) ** 2) + 0.7 * np.exp(-((T - 0.9) / 0.09) ** 2) + 0.4 * np.exp(-((T - 0.12) / 0.1) ** 2)
        g = g - wr * fold * (np.sin(T * 88 + 2.2 * B.nz(seed, 9, 9, 9) + np.arctan2(B.Y - a[1], B.Z - a[2]))) * 0.75; f = smin(f, np.where(np.abs(B.X) > abs(a[0]) - 0.05, g, 9), 0.045)
    low = sm(1.32, 1.05, B.Y); f = f - wr * (0.45 * B.nz(seed + 1, 7, 9, 7) + 0.55 * low * B.nz(seed + 2, 5, 16, 5)) * nk
    return f


def neck_cut(B, up=0.0, r=None):
    r = r or B.nr + 0.04
    def c(v):
        h = B.np[1] * v[:, 2] + B.np[2] + up - v[:, 1]; d = np.hypot(v[:, 0], v[:, 2] - B.neck[2]); return np.maximum(h + 0.9 * np.maximum(d - B.nr - 0.012, 0), d - r)
    return c


hemc = lambda y, amp=0.0: (lambda v: v[:, 1] - y - amp * np.cos(np.arctan2(v[:, 0], v[:, 2]) * 2))
def cuffc(B, k):  # k: 0 shoulder, 1 wrist
    a, w = B.J['LeftArm'][0], B.J['LeftHand'][0]; return lambda v: a + (w - a) * k - np.abs(v[:, 0])
def openc(B, g): return lambda v: np.where(v[:, 2] > B.neck[2] - 0.02, np.abs(v[:, 0]) - g(v[:, 1]), 1.0)
def cuffs(c, B, k0, k1, off=0.003, shade=0.93):  # band around the sleeve
    for S in ('Left', 'Right'):
        a, w = B.J[S + 'ForeArm'], B.J[S + 'Hand']; a0 = B.J[S + 'Arm']; R = []; an = np.linspace(0, 2 * np.pi, 25)
        for k, o in ((k0, -0.002), (k0, off), (k0 * .5 + k1 * .5, off), (k1, off), (k1, -0.003)):
            x = a0[0] + (w[0] - a0[0]) * k; t = (x - a[0]) / (w[0] - a[0]); p0 = a + (w - a) * t; r = np.linspace(0, 0.14, 50); d = np.stack([0 * an, np.sin(an), np.cos(an)], 1); q = p0 + d[:, None] * r[None, :, None]; f = c.at(q.reshape(-1, 3)).reshape(25, 50); i = np.maximum(np.argmax(f > 0, 1), 1); R.append(p0 + d * (r[i] - r[1] * f[np.arange(25), i] / (f[np.arange(25), i] - f[np.arange(25), i - 1] + 1e-9) + o)[:, None])
        c.sheet(np.array(R), None, shade, S == 'Right')


def make(B, kind):
    boy = B.key == 'boy'; J = B.J; sh = J['LeftArm'][1]; hemT = 0.9 if boy else 0.95; cr = B.J['LeftUpLeg'][1] - 0.075; DK = (0.09, 0.075, 0.07); MT = (0.62, 0.6, 0.57); WH = (0.85, 0.83, 0.78)
    wa = 1.0 if boy else 1.05; chest = sh - 0.13; q = 1.0 if boy else 0.9; sl = lambda *r: [x * q for x in r]
    if kind == 'tee':
        c = Cloth(B, top_field(B, 0.011, sl(.088, .083, .08, .078, .076), 0.004)); c.main([neck_cut(B, 0.003), hemc(hemT), cuffc(B, 0.44)], 5000); return c
    if kind in ('knit', 'roll', 'cardigan'):
        c = Cloth(B, top_field(B, 0.014 if kind == 'roll' else 0.019, sl(.088, .075, .066, .062, .062, .056, .045) if kind != 'roll' else sl(.08, .064, .055, .05, .046, .042), 0.004 if kind == 'roll' else 0.006, 0.1, neck_e=0.011)); cuts = [hemc(hemT - 0.005), cuffc(B, 0.985)]; gap = None
        if kind == 'cardigan': gap = lambda y: 0.004 + 0.055 * sm(chest, B.neck[1], y) + 0 * y; cuts.append(openc(B, gap))
        c.main([neck_cut(B, 0.006 if kind != 'roll' else 0.05)] + cuts, 6000, 0.006); c.ring(hemT - 0.003, hemT + 0.055, 0.0025, shade=0.88, gap=gap); cuffs(c, B, 0.88, 0.98, 0.002, 0.88)
        if kind == 'cardigan':
            for sgn in (-1, 1): c.patch(lambda a, b, g=sgn: (g * (gap(hemT + (B.neck[1] - 0.03 - hemT) * b) + 0.002 + 0.022 * a), hemT + (B.neck[1] - 0.03 - hemT) * b), 0.004, 3, 24, shade=0.88)
            for i in range(5): c.button(0.014, hemT + 0.04 + i * (chest - hemT - 0.04) / 4.2, 0.009, (0.72, 0.62, 0.45), zoff=0.006)
        return c
    if kind == 'shirt':
        c = Cloth(B, top_field(B, 0.013, sl(.086, .074, .064, .061, .058, .05), 0.0055, neck_e=0.008)); c.main([neck_cut(B, 0.004), hemc(hemT - 0.02, 0.02), cuffc(B, 0.99)], 6000, 0.003); c.collar(0.12, 0.026, 0.042, 0.03, spread=0.012); cuffs(c, B, 0.9, 0.985, 0.0035, 0.97)
        yt = B.np[1] * (B.neck[2] + B.nr) + B.np[2] - 0.004; c.patch(lambda a, b: ((a - 0.5) * 0.032, hemT - 0.012 + (yt - hemT + 0.012) * b), 0.0025, 4, 28, shade=1.0); c.rect(0.075 * q, chest - 0.005, 0.085 * q, 0.095, 0.1, 0.012, off=0.0025, shade=0.97)
        for i in range(7): c.button(0, hemT + 0.03 + i * (yt - hemT - 0.045) / 6, 0.0055, WH, zoff=0.0045)
        return c
    if kind == 'hoodie':
        f = top_field(B, 0.024, sl(.094, .08, .072, .069, .068, .06, .048), 0.007, 0.08, neck_e=0.014); an = np.arctan2(B.X, -(B.Z - B.neck[2])); bk = np.cos(np.clip(an, -np.pi, np.pi) / 2) ** 2
        R = np.hypot(B.X, B.Z - B.neck[2]); r0 = B.nr + 0.046 + 0.022 * bk; yc = B.np[1] * B.Z + B.np[2] - 0.004 - 0.012 * bk; tr = np.hypot((R - r0) / 1.05, (B.Y - yc) / (1.0 + 0.5 * bk)) - (0.02 + 0.026 * bk); f = smin(f, tr, 0.012)
        c = Cloth(B, f); c.main([neck_cut(B, 0.004, B.nr + 0.032), hemc(hemT - 0.02), cuffc(B, 0.985)], 7500, 0.007); c.ring(hemT - 0.018, hemT + 0.045, 0.003, shade=0.88); cuffs(c, B, 0.88, 0.98, 0.0025, 0.88)
        w = 0.26 * q; y0 = hemT + 0.05; c.patch(lambda a, b: ((a - 0.5) * w * (1 - 0.42 * sm(0.35, 1, b)), y0 + 0.17 * b), 0.006, 12, 10, shade=0.96)
        for g in (-1, 1): y = np.linspace(B.np[1] * (B.neck[2] + B.nr) + B.np[2] - 0.012, chest - 0.01, 14); x = g * (0.03 + 0.008 * np.sin(np.linspace(0, 2, 14))); c.line(np.c_[x, y, c.front(x, y)], 0.0028, None)
        return c
    if kind in ('denim', 'bomber', 'blazer', 'puffer', 'coat', 'trench'):
        long = kind in ('coat', 'trench'); hem = {'coat': 0.6, 'trench': 0.58, 'blazer': hemT - 0.05}.get(kind, hemT - 0.005); e = {'puffer': 0.042, 'coat': 0.031, 'trench': 0.031, 'bomber': 0.03, 'blazer': 0.026, 'denim': 0.026}[kind]
        S = {'puffer': (.105, .1, .092, .09, .086, .074, .055), 'bomber': (.1, .088, .078, .076, .073, .064, .05), 'coat': (.1, .087, .077, .074, .072, .07), 'trench': (.1, .087, .077, .074, .072, .07)}.get(kind, (.096, .081, .071, .068, .065, .061))
        f = top_field(B, e, sl(*S), 0.007 if kind != 'blazer' else 0.0045, 0.0 if long else 0.1 if kind != 'blazer' else 0.25, (lambda y: 0.07 * max(0, 1.2 - y) / 0.6) if long else None, 0.013)
        if kind == 'puffer':
            x = np.abs(B.X); arm = sm(abs(J['LeftArm'][0]) - 0.01, abs(J['LeftArm'][0]) + 0.05, x); f = f - 0.012 * (1 - arm) * (np.abs(np.sin(np.pi * (B.Y - hem) / 0.075)) ** 0.5 - 0.6) - 0.011 * arm * (np.abs(np.sin(np.pi * x / 0.07)) ** 0.5 - 0.6)
        if kind == 'trench': f = f + 0.012 * np.exp(-((B.Y - 1.06) / 0.035) ** 2) * (np.abs(B.X) < 0.3)
        c = Cloth(B, f); nk = B.neck[1]; vp = {'blazer': 1.04, 'coat': 1.1, 'trench': 1.16}.get(kind)
        if kind == 'puffer': gap = lambda y: 0.002 + 0.03 * sm(chest + 0.06, nk + 0.02, y)
        elif vp: gap = lambda y: 0.022 + 0.018 * sm(vp - 0.03, hem, y) + (B.nr * 0.92 - 0.022) * sm(vp - 0.02, nk + 0.03, y)
        else: gap = lambda y: 0.03 + 0.012 * sm(1.2, hem, y) + 0.03 * sm(chest, nk, y)
        c.main([neck_cut(B, 0.008), hemc(hem), cuffc(B, 0.985 if kind != 'coat' else 1.0), openc(B, gap)], 8000 if kind != 'puffer' else 9000, 0.006, turn=0.05); edge = lambda b: hem + 0.004 + (nk - 0.012 - hem) * b
        if vp:  # notched lapels rolling out of the opening
            c.collar(0.62, 0.02, 0.055, 0.012, 0.014, 0.01, 0.97)
            for g in (-1, 1):
                def lap(a, b, g=g):
                    y = vp + (nk - 0.022 - vp) * b; w = (0.105 if long else 0.085) * q * np.clip(b / 0.72, 0, 1) ** 0.9 * (1 - 0.55 * sm(0.78, 1.0, b)); return g * (gap(y) - 0.003 + w * a), y + 0.016 * a * sm(0.4, 0.75, b)
                c.patch(lap, 0.007, 8, 22, shade=1.0)
                c.rect(g * 0.115 * q, 0.98 if not long else 0.93, 0.12 * q, 0.045, 0, off=0.0045, shade=0.95)
            if not long: c.rect(0.085 * q, chest + 0.005, 0.075 * q, 0.014, off=0.003, shade=0.85)
            for y in ([vp - 0.03, vp - 0.13] if kind != 'trench' else [vp - 0.03, vp - 0.2, vp - 0.3]):
                c.button(gap(y) + 0.018, y, 0.011, DK)
                if long: c.button(-(gap(y) + 0.018), y, 0.011, DK)
            if kind == 'trench': c.ring(1.04, 1.08, 0.004, gap=gap, shade=0.86); c.rect(gap(1.06) + 0.02, 1.06, 0.034, 0.05, off=0.009, col=DK)
        elif kind == 'puffer':
            r = np.linspace(hem + 0.01, nk - 0.03, 30); c.line(np.c_[0 * r, r, c.front(0 * r, r)], 0.004, MT, 0.001); c.collar(0.16, 0.05, 0.02, 0.0, 0.016)
        else:
            c.collar(0.3, 0.024, 0.055, 0.022, 0.012, 0.016, 0.98); c.ring(hem + 0.001, hem + (0.045 if kind == 'denim' else 0.055), 0.0035, gap=gap, shade=0.95 if kind == 'denim' else 0.8); cuffs(c, B, 0.89, 0.98, 0.003, 0.95 if kind == 'denim' else 0.8)
            for g in (-1, 1):
                c.patch(lambda a, b, g=g: (g * (gap(edge(b)) + (0.028 if kind == 'denim' else 0.007) * a), edge(b)), 0.003, 3, 26, shade=0.97, col=None if kind == 'denim' else MT)
                if kind == 'denim':
                    c.rect(g * 0.1 * q, chest - 0.01, 0.1 * q, 0.1, 0.12, 0.014, off=0.003, shade=0.93); c.rect(g * 0.1 * q, chest + 0.028, 0.108 * q, 0.036, 0, 0.014, off=0.0065, shade=0.99); c.button(g * 0.1 * q, chest + 0.012, 0.0065, (0.6, 0.45, 0.28), zoff=0.0075)
                    c.patch(lambda a, b, g=g: (g * ((0.075 + 0.05 * b) * q + 0.004 * a), hem + 0.05 + (chest - 0.075 - hem - 0.05) * b), 0.002, 2, 14, shade=0.72)
                else: c.patch(lambda a, b, g=g: (g * (0.1 + 0.03 * b + 0.012 * a) * q, hem + 0.08 + 0.12 * b), 0.0025, 3, 10, shade=0.7)
            if kind == 'denim':
                for i in range(6): y = hem + 0.022 + i * (nk - 0.06 - hem) / 5; c.button(gap(y) + 0.014, y, 0.0075, (0.6, 0.45, 0.28))
        return c
    if kind in ('pants', 'jeans', 'cargo', 'shorts'):
        an, kn, hp = J['LeftFoot'][1], J['LeftLeg'], J['LeftUpLeg']; f = -smin(-cage(B, 0.009, 0.6), B.Y - cr - 0.015, 0.05); w = {'pants': (.1, .101, .098, .097, .1, .104), 'jeans': (.098, .094, .084, .079, .08, .082), 'cargo': (.104, .103, .098, .096, .094, .086), 'shorts': (.1, .108, .112, .115, .115, .115)}[kind]
        for S in ('Left', 'Right'):
            h, k_, a = (J[S + n].copy() for n in ('UpLeg', 'Leg', 'Foot')); h[0] *= 1.02; h[2] = B.J['Hips'][2]; r0 = B.H[int((hp[1] - 0.02 - B.o[1]) / V), 0] + 0.007 - abs(h[0]); w_ = np.interp(np.linspace(0, 1, 13), np.linspace(0, 1, 6), sl(*w)); w_[:4] = np.maximum(w_[:4], r0 * np.array([1, 1, 0.97, 0.92])); g, T = tube(B, [h, k_, a - [0, 0.03, 0]], w_, 1.04)
            fo = 0.9 * np.exp(-((T - 0.5) / 0.1) ** 2) + 1.2 * np.exp(-((T - 0.86) / 0.07) ** 2) + 0.8 * np.exp(-((T - 0.04) / 0.1) ** 2)
            g = g - 0.0042 * (kind != 'shorts') * fo * np.sin(T * 80 + 3.4 * B.nz(5, 7, 9, 7) + np.arctan2(B.X - h[0], B.Z) * 1.0) - 0.003 * B.nz(6, 5, 18, 5)
            if kind == 'pants': fx = np.arctan2(B.X - (h[0] + (a[0] - h[0]) * T), B.Z - h[2]); g = g - 0.007 * np.exp(-(fx / 0.16) ** 2) * sm(0.0, 0.15, T)  # pressed crease
            o = sm(cr - 0.1, cr + 0.005, B.Y); g = np.maximum(g, 0.0065 - np.sign(h[0]) * B.X - 0.2 * o); f = smin(f, np.where(B.Y < h[1] + 0.05, g, 9), 0.003 + 0.027 * o)  # below the crotch the legs never merge
        f = smin(f, np.where((B.Y < cr + 0.1) & (B.Y > 0.25), B.sd - 0.006, 9), 0.01) if kind != 'pants' and boy and kind != 'shorts' else f
        hem = 0.5 if kind == 'shorts' and boy else 0.66 if kind == 'shorts' else 0.055; c = Cloth(B, f); c.main([lambda v: wa - v[:, 1], hemc(hem)], 7000, 0.004); c.ring(wa - 0.038, wa + 0.001, 0.003, shade=0.95); cz = wa - 0.02
        fly = lambda a, b: (0.002 + 0.03 * a * (0.3 + 0.7 * np.sqrt(np.clip(b * 1.6, 0, 1))), wa - 0.17 + 0.13 * b); c.patch(fly, 0.002, 4, 10, shade=0.93)
        c.button(0, cz, 0.008, (0.6, 0.45, 0.28) if kind in ('jeans', 'shorts') else DK, zoff=0.006)
        for g in (-1, 1):
            if kind != 'pants':
                c.patch(lambda a, b, g=g: (g * (0.065 + 0.075 * b + 0.004 * a) * q, wa - 0.045 - 0.055 * b ** 2.2), 0.0022, 2, 10, shade=0.68)
                c.patch(lambda a, b, g=g: (g * (0.085 + (a - 0.5) * 0.115 * (1 - 0.12 * (1 - b))) * q, wa - 0.225 + 0.125 * b - 0.018 * (1 - np.abs(2 * a - 1)) * (1 - b)), 0.0035, 8, 8, shade=0.93, back=True)
            else: c.patch(lambda a, b, g=g: (g * (0.105 + 0.035 * b + 0.004 * a) * q, wa - 0.045 - 0.13 * b), 0.002, 2, 10, shade=0.65); c.patch(lambda a, b, g=g: (g * (0.085 + (a - 0.5) * 0.1) * q, wa - 0.13 + 0.008 * b), 0.002, 8, 2, shade=0.65, back=True)
            for x in (0.06, 0.13): c.rect(g * x * q, wa - 0.019, 0.011, 0.05, off=0.0055, shade=0.98, a=3, b=5)
            if kind == 'cargo':
                kx = g * abs(hp[0] * .4 + kn[0] * .6) * 1.55; ky = (hp[1] + kn[1]) / 2 - 0.02; c.rect(kx, ky, 0.085, 0.16, off=0.012, shade=0.95); c.rect(kx, ky + 0.07, 0.092, 0.045, off=0.017, shade=0.99); c.button(kx, ky + 0.058, 0.007, DK, zoff=0.018)
        return c
    if kind in ('plisse', 'mini', 'tubino'):
        hip = J['LeftUpLeg'][1]; hem = {'plisse': 0.6, 'mini': 0.62, 'tubino': 0.36}[kind]; fl = {'plisse': 0.1, 'mini': 0.05, 'tubino': 0.004}[kind]; fr = B.H.copy(); k0 = int((hip - 0.02 - B.o[1]) / V); old = B.H; B.H = old.copy(); B.H[:k0] = old[k0]
        f = cage(B, 0.011, 0.12, lambda y: fl * max(0, wa - 0.11 - y) / (wa - 0.11 - hem), (22, 0.009, wa - 0.12, hem + 0.05) if kind == 'plisse' else (7, 0.006, hip, hem) if kind == 'mini' else None); B.H = old; f = f - 0.002 * B.nz(8, 5, 18, 5)
        c = Cloth(B, f); c.main([lambda v: wa - v[:, 1], hemc(hem)], 6500 if kind == 'plisse' else 4500, 0.004); c.ring(wa - 0.038, wa + 0.001, 0.003, shade=0.92)
        if kind == 'tubino': c.rect(0, wa - 0.019, 0.045, 0.045, off=0.006, col=MT); c.rect(0, wa - 0.019, 0.032, 0.03, off=0.009, shade=0.8)
        return c
    if kind in ('abito', 'abitoml', 'svasato'):
        hip = J['LeftUpLeg'][1]; hem = {'abito': 0.55, 'abitoml': 0.6, 'svasato': 0.5}[kind]; old = B.H; k0 = int((hip - 0.02 - B.o[1]) / V); B.H = old.copy(); B.H[:k0] = old[k0]; sv = kind == 'svasato'
        f = top_field(B, 0.01, sl(.08, .064, .055, .05, .046, .042) if kind == 'abitoml' else sl(.092, .088, .084, .08, .08) if sv else sl(.08, .074, .072, .07, .07), 0.0035, 1.2, (lambda y: 0.15 * max(0, 1.08 - y) / 0.58) if sv else (lambda y: -0.012 * max(0, hip - y) / 0.3), one=True); B.H = old
        if sv: an = np.arctan2(B.X, B.Z); f = f - 0.014 * np.cos(11 * an) * sm(1.06, 0.6, B.Y) * (np.abs(B.X) < 0.4)
        c = Cloth(B, f); c.main([neck_cut(B, 0.002), hemc(hem), cuffc(B, 0.98 if kind == 'abitoml' else 0.4)], 7500, 0.004)
        if sv: c.ring(1.065, 1.095, 0.003, shade=0.88)
        if kind == 'abitoml':
            for i in range(9): c.button(0, 0.68 + i * 0.085, 0.007, (0.62, 0.5, 0.33))
        return c
    if kind == 'gambe':  # bare legs under skirts and shorts: the avatars have none under their clothes
        f = np.full(B.n, 9.0)
        for S in ('Left', 'Right'):
            h, k_, a = (J[S + n].copy() for n in ('UpLeg', 'Leg', 'Foot')); m = (k_ + a) / 2 + [0, 0.07, -0.012]; g, _ = tube(B, [h + [0, 0.05, 0], k_ + [0, 0, 0.008], m, a, a - [0, 0.05, 0]], [.082, .083, .079, .072, .063, .055, .051, .052, .051, .045, .037, .032, .033, .036]); f = smin(f, g, 0.008)
        c = Cloth(B, f); c.main([lambda v: J['LeftUpLeg'][1] + 0.01 - v[:, 1], hemc(0.47 if boy else 0.04)], 3500, 0.001, turn=0.002); c.trim = [(v, t, n, a[:, None] * B.skin) for v, t, n, a in c.parts]; c.parts = []; return c
    raise KeyError(kind)


def weights(B, kind, v, t):
    d, i = B.tree.query(v, 12, workers=-1); w = 1 / (d + 0.004) ** 2; w /= w.sum(1, keepdims=True); W = (B.SW[i] * w[..., None]).sum(1)
    fam = 'leg' if kind in ('pants', 'jeans', 'cargo', 'shorts', 'gambe') else 'arm'; ix = B.ix
    if fam == 'leg':  # each trouser leg follows its own leg, whatever cloth of the original outfit is nearest
        y = v[:, 1]; hp, kn, ft = B.J['LeftUpLeg'][1], B.J['LeftLeg'][1], B.J['LeftFoot'][1]; W[:] = 0; up = sm(hp + 0.09, hp - 0.07, y); lo = sm(kn + 0.055, kn - 0.055, y); r = sm(-0.02, 0.02, v[:, 0]); fo = 0.0
        W[:, ix['Hips']] = 1 - up
        for S, k in (('Left', r), ('Right', 1 - r)): W[:, ix[S + 'UpLeg']] = up * (1 - lo) * k; W[:, ix[S + 'Leg']] = up * lo * k
    else:
        W[:, [k for n, k in ix.items() if re.search('Hand(Thumb|Index|Middle|Ring|Pinky)|Head|Eye', n)]] = 0
        hp, kn = B.J['LeftUpLeg'][1], B.J['LeftLeg'][1]; below = sm(hp + 0.1, hp + 0.02, v[:, 1]) * (np.abs(v[:, 0]) < 0.45); r = sm(-0.09, 0.09, v[:, 0]); up = sm(hp + 0.08, hp - 0.16, v[:, 1]) * 0.92; lo = sm(kn + 0.06, kn - 0.2, v[:, 1]) * 0.55; K = np.zeros_like(W); K[:, ix['Hips']] = 1 - up
        for S, k in (('Left', r), ('Right', 1 - r)): K[:, ix[S + 'UpLeg']] = up * (1 - lo) * k; K[:, ix[S + 'Leg']] = up * lo * k
        W[W.sum(1) < 1e-6, ix['Spine2']] = 1; W = W / W.sum(1, keepdims=True); W = W * (1 - below[:, None]) + K * below[:, None]
    return W / (W.sum(1, keepdims=True) + 1e-9)


def smooth(W, v, r=0.028):  # weights vary slowly over the cloth, so nothing creases or tears when joints bend
    tr = cKDTree(v); d, i = tr.query(v, 16, distance_upper_bound=r, workers=-1); k = np.where(np.isfinite(d), np.exp(-(np.minimum(d, 1) / (r * 0.6)) ** 2), 0); i = np.where(np.isfinite(d), i, 0); k /= k.sum(1, keepdims=True)
    for _ in range(3): W = (W[i] * k[..., None]).sum(1)
    return W


def one_leg(B, kind, v, W):  # below the crotch no cloth may follow the other leg
    if kind not in ('pants', 'jeans', 'cargo', 'shorts', 'gambe'): return W
    hp = B.J['LeftUpLeg'][1]; k = sm(hp - 0.06, hp - 0.12, v[:, 1])
    for n in ('UpLeg', 'Leg'):
        for a, b, m in (('Left', 'Right', v[:, 0] > 0), ('Right', 'Left', v[:, 0] <= 0)): q = W[:, B.ix[b + n]] * k * m; W[:, B.ix[a + n]] += q; W[:, B.ix[b + n]] -= q
    return W


def main():
    ALL = ['tee', 'knit', 'roll', 'cardigan', 'shirt', 'hoodie', 'denim', 'bomber', 'blazer', 'puffer', 'coat', 'trench', 'pants', 'jeans', 'cargo', 'shorts']; SKIRT = ['plisse', 'mini', 'tubino', 'abito', 'abitoml', 'svasato', 'gambe']
    keys = [a for a in sys.argv[1:] if a in FILES] or list(FILES); only = [a for a in sys.argv[1:] if a not in FILES]
    for key in keys:
        B = Body(key); print(key, 'neck', B.neck.round(3), 'r', round(B.nr, 3), 'plane', B.np.round(3), flush=True); kinds = only or ALL + SKIRT; g = {'asset': {'version': '2.0', 'generator': 'relook capi3d'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'accessors': [], 'bufferViews': [], 'materials': [{'name': 'stoffa'}, {'name': 'dettagli'}]}; bin_ = bytearray()
        def put(a, typ, ct, norm=False, target=34962, mm=False):
            while len(bin_) % 4: bin_.append(0)
            g['bufferViews'].append({'buffer': 0, 'byteOffset': len(bin_), 'byteLength': a.nbytes, 'target': target}); bin_.extend(a.tobytes()); x = {'bufferView': len(g['bufferViews']) - 1, 'componentType': ct, 'count': len(a) if a.ndim > 1 else a.size, 'type': typ}
            if norm: x['normalized'] = True
            if mm: x['min'] = a.min(0).tolist(); x['max'] = a.max(0).tolist()
            g['accessors'].append(x); return len(g['accessors']) - 1
        for kind in kinds:
            c = make(B, kind); prims = []; tot = 0; ex = {}
            for mi, group in enumerate((c.parts, c.trim)):
                if not group: continue
                o = np.cumsum([0] + [len(p[0]) for p in group]); v = np.vstack([p[0] for p in group]); t = np.vstack([p[1] + o[i] for i, p in enumerate(group)]); n = np.vstack([p[2] for p in group]); col = np.vstack([np.repeat(np.asarray(p[3], float).reshape(len(p[0]), -1), 3 if mi == 0 else 1, 1) for p in group])
                W = one_leg(B, kind, v, smooth(weights(B, kind, v, t), v)); j4 = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, j4, 1); w4 /= w4.sum(1, keepdims=True); wb = np.round(w4 * 255).astype(int); wb[:, 0] += 255 - wb.sum(1)
                # sleeves last, so an outer layer can leave them out
                arm = np.abs(v[t].mean(1)[:, 0]) > abs(B.J['LeftArm'][0]) + 0.05; ex[('n', 'm')[mi]] = int((~arm).sum() * 3); t = np.vstack([t[~arm], t[arm]]); uv = np.c_[np.where(np.abs(n[:, 0]) > 0.7, v[:, 2], v[:, 0]), v[:, 1]]; sl = (np.abs(v[:, 0]) > abs(B.J['LeftArm'][0]) + 0.02) & (v[:, 1] > 1.2); uv[sl] = np.c_[np.where(np.abs(n[:, 1]) > 0.7, v[:, 2], v[:, 1]), v[:, 0]][sl]
                p = v / B.k; p[:, 1] += B.y0; pad = lambda a, f=0: np.c_[a, np.full(len(a), f)].astype(a.dtype); ok = np.isfinite(p).all() and np.isfinite(n).all(); assert ok, kind
                at = {'POSITION': put(p.astype('<f4'), 'VEC3', 5126, mm=True), 'NORMAL': put(pad(np.round(n * 127).astype('i1')), 'VEC4', 5120, True), 'TEXCOORD_0': put(uv.astype('<f4'), 'VEC2', 5126), 'COLOR_0': put(pad((np.clip(col, 0, 1) * 255).astype('u1'), 255), 'VEC4', 5121, True), 'JOINTS_0': put(j4.astype('u1'), 'VEC4', 5121), 'WEIGHTS_0': put(wb.astype('u1'), 'VEC4', 5121, True)}
                prims.append({'attributes': at, 'indices': put(t.astype('<u2' if len(v) < 65535 else '<u4').ravel(), 'SCALAR', 5123 if len(v) < 65535 else 5125, target=34963), 'material': mi}); tot += len(t)
            g['meshes'].append({'name': kind, 'primitives': prims, 'extras': ex}); g['nodes'].append({'name': kind, 'mesh': len(g['meshes']) - 1, 'extras': ex}); g['scenes'][0]['nodes'].append(len(g['nodes']) - 1); print(' ', kind, tot, 'tri', flush=True)
        while len(bin_) % 4: bin_.append(0)
        g['buffers'] = [{'byteLength': len(bin_)}]; js = json.dumps(g, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); out = os.environ.get('OUT') or os.path.join(MOD, f'capi_{key}.glb')
        open(out, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(bin_)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(bin_), b'BIN\0') + bytes(bin_)); print(out, len(bin_) // 1024, 'KB')


if __name__ == '__main__': main()

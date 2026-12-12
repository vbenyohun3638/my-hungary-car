# Felfüggesztés generátor: models/felfuggesztes/felfuggesztes.glb + scripts/felfuggesztes_adatok.gd
# Használat:  python build.py <forrás mappa> <projekt mappa>
#   a forrás mappában a Sketchfab zipek kicsomagolva, mappánként:
#   suzuki_cappuccino_front_subframe/, machperson_suspension_strud/, coil_spring/,
#   low_poly_brakes/   (mind CC-BY-4.0, ld. docs/KREDITEK.txt)
# Python csomagok: trimesh numpy scipy pillow fast-simplification
import sys, os, json, numpy as np, trimesh, fast_simplification as fs
from PIL import Image
from scipy.spatial import cKDTree

SRC, PROJ = sys.argv[1], sys.argv[2]
rng = np.random.default_rng(7)

# ================================================================ közös
def lin(c): return [((x / 12.92) if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c]

def dec(m, target):
    if len(m.faces) <= target: return m.copy()
    v2, f2 = fs.simplify(np.asarray(m.vertices, np.float32), np.asarray(m.faces, np.int32), target_reduction=1 - target / len(m.faces))
    return trimesh.Trimesh(v2.astype(float), f2, process=False)

def noise3(p, scale):
    # olcsó érték-zaj: néhány véletlen szinusz összege
    s = np.zeros(len(p))
    for k in range(6):
        d = rng.normal(size=3); d /= np.linalg.norm(d)
        f = scale * (1.7 ** k); ph = rng.uniform(0, 6.28)
        s += np.sin(p @ d * f + ph) / (1.4 ** k)
    return (s - s.min()) / max(1e-9, s.max() - s.min())

# anyagok: a név végén (felf_<id>__<rész>__<anyag>), a GD ez alapján ad érdességet/fémességet.
# A csúcsszín = alapszín (sRGB) * enyhe árnyalás (a szkennből vagy finom zajból).
ANYAG = {
    'festek': [0.075, 0.075, 0.08],    # fekete festett acél (keret, lengőkar, gólyaláb)
    'ontvas': [0.30, 0.295, 0.29],     # öntöttvas (csonkállvány, dob, kormánymű)
    'acel':   [0.52, 0.53, 0.55],      # acél (rudak, csavarok)
    'krom':   [0.78, 0.78, 0.80],      # krómozott dugattyúrúd
    'gumi':   [0.045, 0.045, 0.045],   # gumi (porvédő, persely)
    'rugo':   [0.55, 0.07, 0.05],      # piros festett rugó
}
def szin(m, anyag, arny=None):
    base = np.array(ANYAG[anyag])
    if arny is None:
        arny = 0.94 + 0.12 * noise3(m.vertices, 40.0)
    return np.clip(base[None, :] * np.asarray(arny)[:, None], 0, 1)

def sima(m, it=8):
    m = m.copy(); m.merge_vertices()
    trimesh.smoothing.filter_taubin(m, lamb=0.5, nu=-0.53, iterations=it)
    return m

NODES = []          # (név, mesh autó-koordinátában, színek (n,3) sRGB vagy None, anyag)
def node(name, m, anyag, arny=None):
    if m is None or len(m.faces) == 0: return
    NODES.append((name + '__' + anyag, m, szin(m, anyag, arny), None, 0, 0))

PARTS = {}
def part(pid, nev, tipus, tomeg, kell=(), takaro=(), sugar=0.15, szulo='auto', oldal=0):
    PARTS[pid] = dict(id=pid, nev=nev, tipus=tipus, tomeg=tomeg, kell=list(kell), takaro=list(takaro), sugar=sugar,
                      szulo=szulo, oldal=oldal, csavarok=[], pivot=None, aabb=None)
def csavar(pid, pos, tengely, meret, nev, ut=0.02):
    PARTS[pid]['csavarok'].append(dict(pos=[float(x) for x in pos], tengely=[float(x) for x in tengely], meret=meret, nev=nev, ut=ut))

def T(m, M):
    m = m.copy(); m.apply_transform(M); return m

def rot_axis(axis, ang, center):
    R = trimesh.transformations.rotation_matrix(ang, axis, center)
    return R

# ================================================================ Cappuccino szkenn
print('szkenn betöltése')
sc = trimesh.load(os.path.join(SRC, 'suzuki_cappuccino_front_subframe/scene.gltf'), force='scene')
V = []; F = []; UV = []; off = 0
for gn in sc.graph.nodes_geometry:
    Tm, g = sc.graph[gn]; mm = sc.geometry[g].copy(); mm.apply_transform(Tm)
    V.append(mm.vertices); F.append(mm.faces + off); UV.append(mm.visual.uv); off += len(mm.vertices)
V = np.concatenate(V); F = np.concatenate(F); UV = np.concatenate(UV)
tex = np.asarray(Image.open(os.path.join(SRC, 'suzuki_cappuccino_front_subframe/textures/material_0_diffuse.png')).convert('RGB')).astype(np.float32) / 255
H, W = tex.shape[:2]
ui = np.clip((UV[:, 0] % 1.0) * (W - 1), 0, W - 1).astype(int)
vi = np.clip((1 - UV[:, 1] % 1.0) * (H - 1), 0, H - 1).astype(int)
VCOL = tex[vi, ui]
TREE = cKDTree(V)
full = trimesh.Trimesh(V, F, process=False)
full.merge_vertices()      # varratok összevarrása (a színt a KD-fa adja)
FV = full.vertices; FF = full.faces
C = FV[FF].mean(1)

def label(P):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]; ax = np.abs(x)
    L = np.zeros(len(P), int)
    L[(y < -62) & (ax < 300)] = 1                                                   # segédkeret
    L[(y < -40) & (ax >= 300) & (ax < 548) & (z > -215) & (z < 150)] = 2            # alsó lengőkar
    L[(((ax > 515) & (y > -85)) | (ax >= 548)) & (ax <= 588) & (y < 75)] = 3        # csonkállvány
    L[(z > 175) & (z < 240) & (y > -80) & (y < -20) & (ax > 345) & (ax < 590)] = 4  # kormányösszekötő rúd
    L[(ax < 345) & (z > 150) & (y > -95) & (y < -12)] = 5                           # kormánymű (a segédkereten)
    return L
LAB = label(C)

def arnyalas(c):
    # a szkenn textúrájának fényessége finom árnyalásként (koszos sarkok sötétebbek)
    lum = c.mean(1)
    lo, hi = np.percentile(lum, 5), np.percentile(lum, 95)
    t = np.clip((lum - lo) / max(1e-6, hi - lo), 0, 1)
    return 0.72 + 0.4 * t

def szin_korrekcio(c):
    # a szkenn textúrája nagyon sötét és lilás: világosítjuk, a lila árnyalatot rozsdabarnába húzzuk
    lum = c.mean(1, keepdims=True)
    l2 = np.clip(lum * 2.6, 0, 1) ** 0.85
    hue = c / np.maximum(lum, 1e-3)
    warm = np.clip(hue[:, :1] - hue[:, 2:3], 0, 1.2)               # vörösesség
    base = np.array([0.30, 0.29, 0.28]) * (0.45 + 1.1 * l2)
    rust = np.array([0.44, 0.27, 0.17]) * (0.5 + 1.0 * l2)
    t = np.clip(warm * 0.8 - 0.1, 0, 0.85)
    return np.clip(base * (1 - t) + rust * t, 0, 1)

def resz_mesh(mask, target):
    fi = np.where(mask)[0]
    m = trimesh.Trimesh(FV, FF[fi], process=False); m.remove_unreferenced_vertices()
    comps = m.split(only_watertight=False)
    comps = [c for c in comps if len(c.faces) >= 300]
    m = trimesh.util.concatenate(comps)
    d = sima(dec(m, target))
    _, idx = TREE.query(d.vertices, k=12)
    return d, arnyalas(VCOL[idx].mean(1))

S = 0.00104
def scan2car(p):   # mm (szkenn) -> m (autó), a kerékközép a (±0.64, 0.292, -1.17) körül
    p = np.asarray(p, float)
    return np.c_[p[..., 0] * S, (p[..., 1] + 10) * 0.001 + 0.292, -1.17 + (p[..., 2] - 94) * 0.001]
M0 = np.array([[S, 0, 0, 0], [0, 0.001, 0, 0.302], [0, 0, 0.001, -1.17 - 0.094], [0, 0, 0, 1.0]])

LE = 0.07          # a segédkeret és a kormánymű ennyivel lejjebb kerül (a motor olajteknője alá)
Mle = trimesh.transformations.translation_matrix([0, -LE, 0])

# ---- segédkeret (+ kormánymű rajta)
print('segédkeret')
sub, subc = resz_mesh(LAB == 1, 60000)
rack, rackc = resz_mesh(LAB == 5, 16000)
sub = T(T(sub, M0), Mle); rack = T(T(rack, M0), Mle)
part('segedkeret', 'Első segédkeret', 'segedkeret', 18.0, sugar=0.35)
node('felf_segedkeret__keret', sub, 'festek', subc)
node('felf_segedkeret__kormanymu', rack, 'ontvas', rackc)
b = sub.bounds
# 4 db 17-es csavar alulról a karosszériába: a hátsó (autó felőli) végeken és a keret első végein
for sx in (-1, 1):
    # a hosszanti tartók vége (a szkennben a z -320 körüli fül, autóban elöl)
    csavar('segedkeret', scan2car([sx * 255, -125, -320])[0] - [0, LE, 0], [0, -1, 0], 17, 'segédkeret csavar')
    csavar('segedkeret', scan2car([sx * 300, -135, 112])[0] - [0, LE, 0], [0, -1, 0], 17, 'segédkeret csavar')

# ---- alsó lengőkarok, csonkállványok, kormányösszekötő rudak
GOMBCSUKLO = np.array([505.0, -120.0, 80.0])      # alsó gömbcsukló (|x|)
BELSO = np.array([320.0, -110.0, 0.0])            # belső csapágyazás vonala
RUDVEG = np.array([560.0, -50.0, 205.0])          # kormányrúd külső vége (|x|)
for oldal, sx in (('bal', -1), ('jobb', 1)):
    sm = (C[:, 0] * sx > 0)
    # lengőkar: a gömbcsukló körül elforgatva, hogy a belső vége a leengedett keretre essen
    arm, armc = resz_mesh((LAB == 2) & sm, 16000)
    arm = T(arm, M0)
    gc = scan2car(GOMBCSUKLO * [sx, 1, 1])[0]
    dx = abs(gc[0]) - BELSO[0] * S
    ang = np.arctan2(LE, dx) * (1 if sx < 0 else -1)
    R = rot_axis([0, 0, 1], ang, gc)
    arm = T(arm, R)
    pid = 'lengokar_' + oldal
    part(pid, 'Alsó lengőkar', pid, 4.5, kell=['segedkeret'], sugar=0.2, oldal=sx)
    node('felf_%s__kar' % pid, arm, 'festek', armc)
    for z in (-150.0, 95.0):        # két belső csapágybak, 14-es csavarok (vízszintes, előre néz)
        p = scan2car([sx * 318, -112, z])[0]; p = (R @ np.r_[p, 1])[:3]
        csavar(pid, p, [0, 0, -1 if z < 0 else 1], 14, 'lengőkar csavar')
    # csonkállvány: a kerékkel együtt kormányoz és rugózik (a kerék forgáspontjához képest)
    sp, spc = resz_mesh((LAB == 3) & sm, 14000)
    sp = T(sp, M0)
    pid = 'csonkallvany_' + oldal
    part(pid, 'Csonkállvány', pid, 5.0, kell=['lengokar_' + oldal], sugar=0.2, szulo='kerek', oldal=sx)
    node('felf_%s__allvany' % pid, sp, 'ontvas', spc)
    csavar(pid, gc + [0, 0.035, 0], [0, 1, 0], 17, 'gömbcsukló anya', 0.02)
    # kormányösszekötő rúd: a külső vége körül elforgatva (a kormánymű is lejjebb van)
    tr, trc = resz_mesh((LAB == 4) & sm, 3000)
    tr = T(tr, M0)
    rv = scan2car(RUDVEG * [sx, 1, 1])[0]
    dx = abs(rv[0]) - 345 * S
    ang = np.arctan2(LE, dx) * (1 if sx < 0 else -1)
    R2 = rot_axis([0, 0, 1], ang, rv)
    tr = T(tr, R2)
    pid = 'kormanyrud_' + oldal
    part(pid, 'Kormányösszekötő rúd', pid, 1.2, kell=['csonkallvany_' + oldal, 'segedkeret'], sugar=0.15, oldal=sx)
    node('felf_%s__rud' % pid, tr, 'acel', trc)
    csavar(pid, rv + [0, 0.03, 0], [0, 1, 0], 13, 'gömbfej anya', 0.015)
    p = scan2car([sx * 352, -50, 205])[0] - [0, LE, 0]
    csavar(pid, p, [sx, 0, 0], 17, 'belső rúdvég', 0.02)

# ================================================================ gólyaláb, rugó, lengéscsillapító (első)
# A gólyaláb 15°-kal befelé dől (mint az igazi autókban): az alja a csonkállványon, a teteje a
# motortér sarkában, a sárvédő alatt. A kerékjárat belső falán a GD lyukat vág neki (LYUKAK).
print('gólyaláb')
st = trimesh.load(os.path.join(SRC, 'machperson_suspension_strud/scene.gltf'), force='scene')
comps = []
for gn in st.graph.nodes_geometry:
    Tm, g = st.graph[gn]; mm = st.geometry[g].copy(); mm.apply_transform(Tm); mm.merge_vertices()
    comps += [c for c in mm.split(only_watertight=False) if len(c.faces) > 5]
def sel(fn):
    ms = [c for c in comps if fn(c.bounds, len(c.faces))]
    return trimesh.util.concatenate(ms) if ms else None
cso = sel(lambda b, n: b[1][1] <= 152.5 and b[0][1] >= 49)                               # cső, konzol, alsó tányér
rugo = sel(lambda b, n: b[0][1] > 130 and b[1][1] < 240 and (b[1][0] - b[0][0]) > 60)      # tekercs
rud = sel(lambda b, n: (b[1][0] - b[0][0]) < 16 and b[0][1] < 110)                         # dugattyúrúd
gumi = sel(lambda b, n: abs(b[1][0] - 20) < 0.5 and b[0][1] > 145)                          # porvédő
fej = sel(lambda b, n: b[0][1] > 232 and not (abs(b[1][0] - 20) < 0.5))                     # felső tányér, toronyfej, anya
print(' cső', len(cso.faces), 'rugó', len(rugo.faces), 'rúd', len(rud.faces), 'gumi', len(gumi.faces), 'fej', len(fej.faces))
GK = 0.262 / 225.0          # a teteje a sárvédő belső lemeze (y 0,606) alatt maradjon
STRUT_Y0 = 0.335            # az alja (a konzol) a csonkállvány felső fülét fogja
DOLES = np.radians(15.0)
LYUKAK = []            # [mesh név, [lo], [hi]]: a karosszéria hálójából itt kivágandó háromszögek
for oldal, sx in (('bal', -1), ('jobb', 1)):
    ax = np.array([sx * 0.548, STRUT_Y0, -1.17 + (60 - 94) * 0.001])
    also = ax.copy()
    M = np.eye(4); M[:3, :3] = np.diag([GK, GK, GK])
    Rz = trimesh.transformations.rotation_matrix(np.pi / 2 * (-sx), [0, 1, 0])   # a konzol a csonkállvány felé
    M = Rz @ M
    M[:3, 3] = also - np.array([0, 50 * GK, 0])
    Rt = rot_axis([0, 0, 1], sx * DOLES, also)            # befelé dőlés az alsó pont körül
    M = Rt @ M
    P3 = lambda p: (Rt @ np.r_[p, 1.0])[:3]
    up = Rt[:3, :3] @ np.array([0, 1.0, 0])
    g = dec(T(cso, M), 6000); r = dec(T(rugo, M), 6000)
    cr = dec(T(rud, M), 1500); cg = dec(T(gumi, M), 4000); cf = dec(T(fej, M), 5000)
    pid = 'golyalab_' + oldal
    part(pid, 'Első gólyaláb', pid, 3.5, kell=['csonkallvany_' + oldal], sugar=0.15, oldal=sx)
    node('felf_%s__cso' % pid, g, 'festek')
    for dy in (0.012, 0.045):
        csavar(pid, P3(ax + [0, dy, 0.04]), [0, 0, 1], 17, 'gólyaláb csavar', 0.025)
    pid = 'elso_rugo_' + oldal
    part(pid, 'Első rugó (rövid)', 'elso_rugo', 1.6, kell=['golyalab_' + oldal], sugar=0.12, oldal=sx)
    node('felf_%s__tekercs' % pid, r, 'rugo')
    pid = 'elso_csillapito_' + oldal
    part(pid, 'Első lengéscsillapító', 'elso_csillapito', 1.8, kell=['elso_rugo_' + oldal], sugar=0.12, oldal=sx)
    node('felf_%s__rud' % pid, cr, 'krom')
    node('felf_%s__porvedo' % pid, cg, 'gumi')
    node('felf_%s__fej' % pid, cf, 'festek')
    top = P3(ax + [0, 225 * GK, 0])
    e1 = np.cross(up, [0, 0, 1.0]); e1 /= np.linalg.norm(e1); e2 = np.cross(e1, up)
    for k in range(3):
        a = k * 2 * np.pi / 3 + np.pi / 6
        csavar(pid, top + up * 0.004 + e1 * np.cos(a) * 0.045 + e2 * np.sin(a) * 0.045, up, 12, 'toronyanya', 0.015)
    # ahol a gólyaláb átmegy a kerékjárat belső falán (|x| 0,555 körül): ott lyuk a falon
    allv = np.concatenate([g.vertices, r.vertices, cg.vertices, cf.vertices])
    q = allv[(np.abs(allv[:, 0]) > 0.548) & (np.abs(allv[:, 0]) < 0.572)]
    lo = q.min(0) - 0.012; hi = q.max(0) + 0.012
    lo[0], hi[0] = (min(sx * 0.53, sx * 0.58), max(sx * 0.53, sx * 0.58))
    LYUKAK.append(['karosszeria__kerekjarat_elso_' + oldal, lo.tolist(), hi.tolist()])
    print(' lyuk', oldal, np.round(lo, 3), np.round(hi, 3), 'teteje', np.round(allv[:, 1].max(), 3))

# ================================================================ hátsó: hosszlengőkar, rugó, csillapító
# A hátsó kerékjárat szorosan öleli a kereket, és a csomagtér padlója alacsony, ezért:
# a hosszlengőkar a padló alatt fut, a rövid rugó a kar hátsó végén lévő tányér és a padló között ül,
# a lengéscsillapító a kerékjárat fala és a gumi közötti résben áll.
print('hátsó')
def henger(a, b, r, sections=20):
    a = np.asarray(a, float); b = np.asarray(b, float)
    m = trimesh.creation.cylinder(radius=r, segment=[a, b], sections=sections); return m
def doboz(lo, hi):
    lo = np.asarray(lo, float); hi = np.asarray(hi, float)
    return trimesh.creation.box(extents=hi - lo, transform=trimesh.transformations.translation_matrix((lo + hi) / 2))
def gerenda(pts, w, h, sections=10):
    # téglalap keresztmetszetű, a pontok mentén söpört tartó (a keresztmetszet függőleges síkban)
    out = []
    for a, b in zip(pts[:-1], pts[1:]):
        a = np.asarray(a, float); b = np.asarray(b, float)
        d = b - a; L = np.linalg.norm(d); d /= L
        up = np.array([0, 1.0, 0]); s = np.cross(d, up); s /= np.linalg.norm(s); u = np.cross(s, d)
        bx = trimesh.creation.box(extents=[w, h, L + min(w, h) * 0.9])
        R = np.eye(4); R[:3, 0] = s; R[:3, 1] = u; R[:3, 2] = d; R[:3, 3] = (a + b) / 2
        bx.apply_transform(R); out.append(bx)
    return trimesh.util.concatenate(out)

cs = trimesh.load(os.path.join(SRC, 'coil_spring/scene.gltf'), force='scene')
coil = trimesh.util.concatenate([T(cs.geometry[g], Tm) for gn in cs.graph.nodes_geometry for Tm, g in [cs.graph[gn]]])
REAR_Z = 1.168
for oldal, sx in (('bal', -1), ('jobb', 1)):
    X = lambda v: sx * v
    V = lambda x, y, z: np.array([X(x), y, z])
    piv = V(0.50, 0.175, 0.84)
    hub = V(0.585, 0.292, REAR_Z)
    seat = V(0.50, 0.092, 1.305)          # rugótányér teteje
    lug = V(0.575, 0.15, 1.305)           # csillapító alsó szeme
    arm = [gerenda([piv + [0, 0, 0.02], V(0.503, 0.165, 1.0), V(0.505, 0.15, 1.17), V(0.502, 0.105, 1.27), V(0.50, 0.072, 1.33)], 0.05, 0.055)]
    arm.append(henger(piv + [X(-0.04), 0, 0], piv + [X(0.04), 0, 0], 0.03, 24))                  # csapágyszem
    arm.append(henger(piv + [X(-0.045), 0, 0], piv + [X(0.045), 0, 0], 0.015, 16))
    # kerékagy-tartó: a karról kifelé, aztán fel a kerékagyig (a kerékjárat fala és a gumi között)
    arm.append(gerenda([V(0.505, 0.16, REAR_Z), V(0.574, 0.165, REAR_Z), V(0.576, 0.25, REAR_Z)], 0.07, 0.035))
    lo_, hi_ = V(0.566, 0.19, REAR_Z - 0.065), V(0.586, 0.39, REAR_Z + 0.065)
    arm.append(doboz(np.minimum(lo_, hi_), np.maximum(lo_, hi_)))                                 # agytartó lap
    arm.append(henger(hub + [X(0.0), 0, 0], hub + [X(0.012), 0, 0], 0.095, 32))                  # fékpajzs
    arm.append(henger(hub + [X(0.01), 0, 0], hub + [X(0.05), 0, 0], 0.022, 20))                  # tengelycsonk
    arm.append(henger(seat + [0, -0.012, 0], seat, 0.05, 32))                                     # rugótányér
    arm.append(gerenda([V(0.50, 0.10, 1.305), V(0.575, 0.135, 1.305)], 0.03, 0.03))              # csillapító-konzol
    arm.append(henger(lug + [0, 0, -0.022], lug + [0, 0, 0.022], 0.016, 16))                      # szem
    a = trimesh.util.concatenate(arm)
    pid = 'hosszlengokar_' + oldal
    part(pid, 'Hátsó hosszlengőkar', pid, 6.0, sugar=0.25, oldal=sx)
    node('felf_%s__kar' % pid, a, 'festek')
    node('felf_%s__agy' % pid, trimesh.util.concatenate([henger(hub + [X(0.05), 0, 0], hub + [X(0.056), 0, 0], 0.03, 20)]), 'acel')
    csavar(pid, piv + [X(-0.05), 0, 0], [-sx, 0, 0], 17, 'hosszlengőkar csavar', 0.03)
    csavar(pid, piv + [X(0.05), 0, 0], [sx, 0, 0], 17, 'hosszlengőkar anya', 0.03)
    # rugó: a tányér és a padló (y 0,224) között, rövid
    rb = coil.bounds; hgt = 0.224 - 0.004 - seat[1]; dia = 0.088
    kxz = dia / (rb[1][0] - rb[0][0]); ky = hgt / (rb[1][1] - rb[0][1])
    M = np.diag([kxz, ky, kxz, 1.0])
    M[:3, 3] = seat - np.array([(rb[0][0] + rb[1][0]) / 2 * kxz, rb[0][1] * ky, (rb[0][2] + rb[1][2]) / 2 * kxz])
    r = dec(T(coil, M), 7000)
    fel = henger(V(0.50, 0.214, 1.305), V(0.50, 0.224, 1.305), 0.048, 28)                        # felső gumi alátét
    pid = 'hatso_rugo_' + oldal
    part(pid, 'Hátsó rugó', 'hatso_rugo', 1.4, kell=['hosszlengokar_' + oldal], sugar=0.12, oldal=sx)
    node('felf_%s__tekercs' % pid, r, 'rugo')
    node('felf_%s__alatet' % pid, fel, 'gumi')
    # csillapító: a kar konzoljától fel a kerékjárat falán lévő fülig
    top = V(0.575, 0.50, 1.305)
    # egyszerű, tiszta lengéscsillapító: alul a munkahenger, felül a krómrúd porvédővel
    L = top[1] - lug[1]
    test = trimesh.util.concatenate([henger(lug + [0, 0.012, 0], lug + [0, 0.20, 0], 0.016, 24),
                                     henger(lug + [0, 0.20, 0], lug + [0, 0.208, 0], 0.013, 24)])
    rud_ = henger(lug + [0, 0.205, 0], top - [0, 0.03, 0], 0.0055, 14)
    porv = henger(top - [0, 0.105, 0], top - [0, 0.012, 0], 0.012, 18)
    szem = trimesh.util.concatenate([henger(lug + [0, 0, -0.02], lug + [0, 0, 0.02], 0.011, 14),
                                     henger(top + [0, 0, -0.02], top + [0, 0, 0.02], 0.011, 14)])
    konz = doboz(np.minimum(V(0.561, 0.475, 1.28), V(0.572, 0.525, 1.33)), np.maximum(V(0.561, 0.475, 1.28), V(0.572, 0.525, 1.33)))
    pid = 'hatso_csillapito_' + oldal
    part(pid, 'Hátsó lengéscsillapító', 'hatso_csillapito', 1.5, kell=['hosszlengokar_' + oldal, 'hatso_rugo_' + oldal], sugar=0.12, oldal=sx)
    node('felf_%s__test' % pid, test, 'festek')
    node('felf_%s__rud' % pid, rud_, 'krom')
    node('felf_%s__porvedo' % pid, porv, 'gumi')
    node('felf_%s__szem' % pid, szem, 'gumi')
    node('felf_%s__konzol' % pid, konz, 'festek')
    csavar(pid, lug + [0, 0, -0.03], [0, 0, -1], 14, 'csillapító alsó csavar', 0.02)
    csavar(pid, top + [0, 0, -0.03], [0, 0, -1], 14, 'csillapító felső csavar', 0.02)

# ================================================================ dobfék (a kerékre: a kerékközéphez képest, bal oldali állásban)
print('dobfék')
lb = trimesh.load(os.path.join(SRC, 'low_poly_brakes/scene.gltf'), force='scene')
dob = []
for gn in lb.graph.nodes_geometry:
    Tm, g = lb.graph[gn]; mm = lb.geometry[g].copy(); mm.apply_transform(Tm)
    keep = mm.triangles_center[:, 0] > 5.0
    if keep.any():
        mm.update_faces(keep); mm.remove_unreferenced_vertices(); dob.append(mm)
dob = trimesh.util.concatenate(dob)
db = dob.bounds; ctr = (db[0] + db[1]) / 2
print(' dob bounds', db.round(3).tolist())
# a dob tengelye a modellben Z; a csavaros (zárt) oldala a +Z felé néz -> a kerék felé (bal kerékben -X kifelé)
k = 0.22 / (db[1][0] - db[0][0]); kz = 0.07 / (db[1][2] - db[0][2])
M = np.diag([k, k, kz, 1.0]); M[:3, 3] = -ctr * [k, k, kz]
Ry = trimesh.transformations.rotation_matrix(-np.pi / 2, [0, 1, 0])        # +Z -> -X
dobm = T(T(dob, M), Ry)
dobm.apply_translation([0.004, 0, 0])      # a zárt oldala a kerékagy peremén (-3,6 cm), a nyitott befelé (bal kerék: +X befelé)
node('felf_dobfek__dob', dobm, 'ontvas')
part('dobfek', 'Dobfék', 'dobfek', 4.0, kell=[], sugar=0.15, szulo='kerek', oldal=-1)

# ================================================================ export
def to_node_mesh(m, cols, mat):
    m = m.copy()
    if cols is not None:
        c8 = (np.c_[np.clip(cols, 0, 1), np.ones(len(cols))] * 255).astype(np.uint8)
        m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=c8)
    return m

out_sc = trimesh.Scene()
for (name, m, cols, mat, rough, metal) in NODES:
    pid = name[5:].split('__')[0]
    if pid in PARTS:
        p = PARTS[pid]
        lo, hi = m.bounds
        if p['aabb'] is None: p['aabb'] = [lo.tolist(), hi.tolist()]
        else: p['aabb'] = [np.minimum(p['aabb'][0], lo).tolist(), np.maximum(p['aabb'][1], hi).tolist()]
    mm = to_node_mesh(m, cols, mat)
    out_sc.add_geometry(mm, node_name=name, geom_name=name)
# ütközők (felszerelt állapothoz): erősen ritkított hálók
groups = {}
for (name, m, cols, mat, rough, metal) in NODES:
    groups.setdefault(name[5:].split('__')[0], []).append(m)
for pid, ms in groups.items():
    allm = trimesh.util.concatenate(ms)
    lo = dec(allm, 900 if pid != 'segedkeret' else 3000)
    out_sc.add_geometry(lo, node_name='felf_%s__utkozo' % pid, geom_name='felf_%s__utkozo' % pid)
    p = PARTS[pid]
    b = allm.bounds
    p['pivot'] = ((b[0] + b[1]) / 2).tolist()
os.makedirs(os.path.join(PROJ, 'models/felfuggesztes'), exist_ok=True)
glb = os.path.join(PROJ, 'models/felfuggesztes/felfuggesztes.glb')
out_sc.export(glb)
print('glb', os.path.getsize(glb) // 1024, 'KB', sum(len(n[1].faces) for n in NODES), 'háromszög')
with open(os.path.join(PROJ, 'scripts/felfuggesztes_adatok.gd'), 'w') as f:
    f.write('class_name FelfuggesztesAdatok\n# Generált fájl (tools/felfuggesztes/build.py) - ne szerkeszd kézzel.\n')
    f.write('const ADAT := ' + json.dumps(dict(alkatreszek=list(PARTS.values()), le=LE, lyukak=LYUKAK), ensure_ascii=False) + '\n')
print('kész')

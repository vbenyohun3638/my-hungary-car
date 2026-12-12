# Motorgenerátor: a Toyota 1ZZ-FE scan (külső) + az Inline-4 Rigging Study modell
# (főtengely, hajtókarok, dugattyúk) + saját, kódból készült részek.
# Kimenet: motor.glb (autó-koordinátákban, méter) + motor_helyek.json (szerelési adatok)
import sys, json, pickle, numpy as np, trimesh, fast_simplification as fs
sys.path.insert(0, '/tmp/mg')
from geo import *
from shapely.geometry import Polygon, Point, box as sbox
import shapely

DS = '--egyoldalu' not in sys.argv
OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/mg/out'
S = 0.0009                                   # scan mm -> autó m (0,9-es méretarány)
T = np.array([-0.10, 0.5305, -1.182])        # a scan origója az autóban
def car(p): return (np.asarray(p, float) * S + T).tolist()

P = pickle.load(open('/tmp/mg/scan_parts.pkl', 'rb'))
OL = pickle.load(open('/tmp/mg/outlines.pkl', 'rb'))

CYL_X = [65.0, 152.3, 239.6, 327.0]
BZ = 2.0                          # furatok és főtengely z
CR_Y, CR_Z = -183.0, 5.0          # főtengely tengely
YDECK, YCOV, YPAN = 44.0, 162.0, -258.0
BORE = 39.5
STROKE = 91.5
CAM_Y, CAM_Z = 128.0, -30.0       # vezérműtengely
ROCK_Y, ROCK_Z = 140.0, 32.0      # szelephimba-tengely
X_END = 418.0                     # vezérlésoldali blokk-vég

# ---------------------------------------------------------------- anyagok (sRGB)
MAT = {
 'alu':      ((0.66, 0.67, 0.68), 0.62, 0.3),
 'alu_sotet':((0.50, 0.51, 0.52), 0.62, 0.3),
 'ontvas':   ((0.30, 0.30, 0.31), 0.75, 0.55),
 'acel':     ((0.55, 0.56, 0.58), 0.35, 0.9),
 'acel_sotet':((0.22, 0.22, 0.23), 0.5, 0.8),
 'fekete':   ((0.06, 0.06, 0.065), 0.55, 0.2),
 'gumi':     ((0.04, 0.04, 0.04), 0.9, 0.0),
 'fedel':    ((0.16, 0.16, 0.17), 0.45, 0.4),     # szelepfedél: sötétszürke festett
 'tekno':    ((0.10, 0.10, 0.11), 0.5, 0.5),
 'rozsda':   ((0.34, 0.22, 0.15), 0.85, 0.5),     # leömlő
 'tomites':  ((0.25, 0.25, 0.26), 0.5, 0.8),
 'csapagy':  ((0.72, 0.58, 0.35), 0.35, 0.9),     # bronz csapágyhéj
 'dugattyu': ((0.78, 0.78, 0.79), 0.4, 0.7),
 'szuro':    ((0.10, 0.20, 0.55), 0.45, 0.3),
 'cink':     ((0.66, 0.62, 0.45), 0.4, 0.8),      # karburátor
 'tarcsa':   ((0.14, 0.14, 0.15), 0.5, 0.7),
 'surlodo':  ((0.32, 0.27, 0.22), 0.95, 0.0),
 'piros':    ((0.55, 0.06, 0.05), 0.5, 0.1),
 'belso':    ((0.36, 0.35, 0.33), 0.8, 0.4),      # öntvény belső felülete
}
def lin(c): return [((x / 12.92) if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c]

# ---------------------------------------------------------------- gyűjtők
NODES = []        # (név, mesh mm-ben, anyag, kétoldalas)
PARTS = {}        # id -> adat
SCANNEV = set()
def node(name, mesh, mat, double=False, scanbol=False):
    if mesh is None or len(mesh.faces) == 0: return
    parts_ = mesh.split(only_watertight=False) if len(mesh.faces) < 400000 else [mesh]
    fixed = []
    for pm in parts_:
        trimesh.repair.fix_winding(pm)
        c = pm.vertices.mean(0)
        d = (pm.triangles_center - c)
        if (np.einsum('ij,ij->i', d, pm.face_normals) * pm.area_faces).sum() < 0:
            pm.invert()
        fixed.append(pm)
    mesh = trimesh.util.concatenate(fixed)
    NODES.append((name, mesh, mat, double))

def dec(v, f, target):
    if len(f) <= target: return trimesh.Trimesh(v, f, process=False)
    v2, f2 = fs.simplify(np.asarray(v, np.float32), np.asarray(f, np.int32), target_reduction=1 - target / len(f))
    return trimesh.Trimesh(v2, f2, process=False)

def scan(k, target):
    v, f = P[k]
    return dec(v, f, target)

def part(pid, nev, typ, tomeg, motor_id=None, kell=(), takaro=(), sugar=0.14, utkozo='doboz', pivot=None):
    PARTS[pid] = dict(id=pid, nev=nev, tipus=typ, tomeg=tomeg, motor_id=motor_id or pid,
                      kell=list(kell), takaro=list(takaro), sugar=sugar, utkozo=utkozo,
                      csavarok=[], pivot=pivot)
    return PARTS[pid]

def csavar(pid, pos, tengely, meret, nev, ut=None, fej=True):
    PARTS[pid]['csavarok'].append(dict(pos=car(pos), tengely=list(map(float, tengely)), meret=meret,
                                       nev=nev, ut=(ut if ut is not None else 0.018), fej=fej))

# =====================================================================  SCAN RÉSZEK
blokk = scan('blokk', 42000)
node('blokk__ontveny', blokk, 'alu', True, True)
fej = scan('hengerfej', 26000)
node('hengerfej__ontveny', fej, 'alu', True, True)
node('szelepfedel__fedel', scan('szelepfedel', 16000), 'fedel', True, True)
node('vezerlesfedel__fedel', scan('vezerlesfedel', 14000), 'alu_sotet', True, True)
node('olajtekno__tekno', scan('olajtekno', 7000), 'tekno', True, True)
node('lendkerek__tarcsa', scan('lendkerek', 7000), 'acel', True, True)
node('fotengely_tarcsa__tarcsa', scan('fotengely_tarcsa', 4000), 'tarcsa', True, True)
node('vizpumpa_tarcsa__tarcsa', scan('vizpumpa_tarcsa', 2500), 'tarcsa', True, True)
node('vizpumpa__haz', scan('vizpumpa', 1500), 'alu_sotet', True, True)
node('olajszuro__szuro', scan('olajszuro', 1500), 'szuro', True, True)

def poly_cap(poly, y0, y1, holes=()):
    p = poly
    for (hx, hz, hr) in holes:
        p = p.difference(Point(hx, hz).buffer(hr, 12))
    # a sokszög (x,z) síkon van; extrude Z-be, majd forgatás: helyi z -> világ y
    m = trimesh.creation.extrude_polygon(p, y1 - y0)
    R = np.array([[1, 0, 0, 0], [0, 0, 1, y0], [0, 1, 0, 0], [0, 0, 0, 1]], float)  # (x,z_local=h) ->(x,y,z)
    # extrude: pontok (x, z_scan, h) -> világ (x, h+y0, z_scan)
    m.vertices = np.column_stack([m.vertices[:, 0], m.vertices[:, 2] + y0, m.vertices[:, 1]])
    m.fix_normals()
    return m

def endcap(poly, x0, x1, holes=()):
    # sokszög a (z, y) síkon, x irányban vastag
    p = poly
    for (hz, hy, hr) in holes:
        p = p.difference(Point(hz, hy).buffer(hr, 12))
    m = trimesh.creation.extrude_polygon(p, x1 - x0)
    m.vertices = np.column_stack([m.vertices[:, 2] + x0, m.vertices[:, 1], m.vertices[:, 0]])
    m.fix_normals()
    return m

bores = [(x, BZ, BORE + 0.5) for x in CYL_X]
deck = OL['deck_blokk'].buffer(-4)
# --- blokk: fedőlap furatokkal, hengerperselyek, hátsó és elülső zárólap, olajszűrő-talp
node('blokk__fedolap', poly_cap(deck, YDECK - 3, YDECK - 0.3, bores), 'alu')
hylsy = cat([tube([x, -95, BZ], [x, YDECK - 0.5, BZ], BORE + 4, BORE + 0.5, 32) for x in CYL_X])
node('blokk__hengerek', hylsy, 'ontvas', True)
# főcsapágy-bakok (a blokk része): félkör alakú fészkek a főtengelynek
bak = []
for x in [22.0, 109.0, 196.0, 283.0, 370.0]:
    pl = sbox(-80, CR_Y, 80, CR_Y + 80).difference(Point(0, CR_Y).buffer(30, 24))
    m = trimesh.creation.extrude_polygon(pl, 16)
    m.vertices = np.column_stack([m.vertices[:, 2] + x - 8, m.vertices[:, 1], m.vertices[:, 0] + CR_Z])
    bak.append(m)
node('blokk__csapagybakok', cat(bak), 'alu')
hatso = OL['blokk_hatso'].intersection(sbox(-120, -256, 125, 42)).buffer(-3)
node('blokk__hatfal', endcap(hatso, 0.5, 4, [(CR_Z, CR_Y, 32)]), 'alu')
eleje = OL['blokk_elso'].intersection(sbox(-98, -252, 100, 42)).buffer(-3)
node('blokk__homlokfal', endcap(eleje, X_END - 6, X_END - 2, [(CR_Z, CR_Y, 26)]), 'alu')
node('blokk__szurotalp', cyl([205, -226, -118], [205, -222, -118], 34, 24), 'alu')
# --- hengerfej: alsó lap égésterekkel, belső szelepfedélzet, gyertyakutak, szeleprugók
fejalj = OL['deck_fej'].buffer(-4)
node('hengerfej__alaplap', poly_cap(fejalj, YDECK + 0.3, YDECK + 4), 'alu')
egester = cat([cyl([x, YDECK + 0.2, BZ], [x, YDECK + 0.35, BZ], BORE - 1, 32) for x in CYL_X])
node('hengerfej__egesterek', egester, 'ontvas')
belso = OL['fej_belso'].intersection(sbox(-6, -95, 416, 100)).buffer(-8)
node('hengerfej__fedelzet', poly_cap(belso, 104, 108, [(x, BZ, 13) for x in CYL_X]), 'belso')
kutak = cat([tube([x, 70, BZ], [x, 196, BZ], 15, 12.5, 24) for x in CYL_X])
node('hengerfej__gyertyakutak', kutak, 'alu')
rugok = []
for x in CYL_X:
    for dx in (-17, 17):
        for z in (CAM_Z, ROCK_Z):
            rugok.append(cyl([x + dx, 108, z], [x + dx, 116, z], 9, 12))   # tányér
            rugok.append(cyl([x + dx, 116, z], [x + dx, 118, z], 11, 12))
node('hengerfej__szeleprugok', cat(rugok), 'acel')
# vezérműtengely-fészkek (csapágybakok a fejben) - a tengely ezekre ül
fesz = []
for x in [10, 110, 196, 283, 400]:
    pl = sbox(-14, 104, 14, CAM_Y).difference(Point(0, CAM_Y).buffer(13, 16))
    m = trimesh.creation.extrude_polygon(pl, 14)
    m.vertices = np.column_stack([m.vertices[:, 2] + x - 7, m.vertices[:, 1], m.vertices[:, 0] + CAM_Z])
    fesz.append(m)
    pl = sbox(-12, 104, 12, ROCK_Y).difference(Point(0, ROCK_Y).buffer(8, 16))
    m = trimesh.creation.extrude_polygon(pl, 14)
    m.vertices = np.column_stack([m.vertices[:, 2] + x - 7, m.vertices[:, 1], m.vertices[:, 0] + ROCK_Z])
    fesz.append(m)
node('hengerfej__fesek', cat(fesz), 'alu')
# vezérlésoldali zárólap a fejen (lánc mögött)
fej_e = sbox(-110, YDECK + 2, 105, YCOV - 2)
node('hengerfej__homlokfal', endcap(fej_e, X_END - 6, X_END - 2, [(CAM_Z, CAM_Y, 14)]), 'alu')
# szívócsonk (a fej része) a karburátorhoz: elöl (-Z oldal)
SZIVO = []
plenum_c = np.array([196.0, 150.0, -205.0])
for x in CYL_X:
    pth = smooth_path([[x, 120, -112], [x, 122, -140], [x * 0.6 + plenum_c[0] * 0.4, 132, -180], [plenum_c[0] + (x - 196) * 0.25, 142, -200]], 6)
    SZIVO.append(sweep_tube(pth, 17, 14))
SZIVO.append(cyl([120, 140, -205], [272, 140, -205], 24, 20))
SZIVO.append(cyl(plenum_c - [0, 2, 0], plenum_c + [0, 10, 0], 34, 24))           # karburátor-talp
SZIVO.append(bx([196, 118, -112], [330, 34, 10]))                                  # karima a fejen
node('hengerfej__szivocsonk', cat(SZIVO), 'alu')

# ---------------------------------------------------------------- belső mechanika (Rigging Study)
rig = trimesh.load('/tmp/eng/i4rig/scene.gltf')
def rig_mesh(name):
    for gn in rig.graph.nodes_geometry:
        if gn == name:
            Tm, g = rig.graph[gn]
            mm = rig.geometry[g].copy(); mm.apply_transform(Tm); return mm
    raise KeyError(name)
PX = 87.3 / 0.1149                 # rig x -> mm (hengertáv)
PY = (STROKE / 2) / 0.066          # rig forgattyúsugár -> mm
def crank_xf(m):
    v = m.vertices.copy()
    m.vertices = np.column_stack([CYL_X[0] + v[:, 0] * PX, CR_Y + v[:, 1] * PY, CR_Z + v[:, 2] * PY])
    return m
fot = []
for gn in rig.graph.nodes_geometry:
    if gn.startswith(('Crank_', 'Axle', 'Counterweight', 'P2', 'P3', 'P4', 'P5')):
        fot.append(crank_xf(rig_mesh(gn)))
fot = cat(fot)
# a végeit meghosszabbítjuk: hátul a lendkerék-karima, elöl az orr a lánckerékkel és a tárcsával
fot = cat([fot, cyl([-1, CR_Y, CR_Z], [22, CR_Y, CR_Z], 27, 28), cyl([-3, CR_Y, CR_Z], [4, CR_Y, CR_Z], 40, 28),
           cyl([360, CR_Y, CR_Z], [460, CR_Y, CR_Z], 17, 24)])
node('fotengely__tengely', fot, 'acel_sotet')
part('fotengely', 'Főtengely', 'fotengely', 12.0, kell=['blokk'],
     takaro=['olajtekno', 'focsapagy_1', 'focsapagy_2', 'focsapagy_3', 'dugattyu_1', 'dugattyu_2', 'dugattyu_3', 'dugattyu_4',
             'lendkerek', 'motorlemez', 'fotengely_tarcsa', 'vezermulanc', 'vezerlesfedel'], sugar=0.18)

# hajtókarok + dugattyúk: a hajtókar két szemét a forgattyúcsapra és a dugattyúcsapszegre illesztjük
CH = (0.215 - 0.165) * 878.0                 # dugattyúcsapszeg - dugattyútető
PIN_TDC = YDECK - 1.0 - CH
for i in range(4):
    n = i + 1
    rod = rig_mesh('Connecting Rod %d_Engine_0' % n)
    pist = rig_mesh('Piston Head %d_Engine_0' % n)
    pin = rig_mesh('Piston Pin %d__0' % n)
    down = n in (1, 4)                                  # a rig modellben az 1. és 4. van alul
    cp_y = CR_Y + (-1 if down else 1) * STROKE / 2      # forgattyúcsap
    pin_y = PIN_TDC - (STROKE if down else 0.0)
    r_cp = -0.066 if down else 0.066                    # rig koordináták
    r_pin = 0.165 if down else 0.297
    a = (pin_y - cp_y) / (r_pin - r_cp); b = cp_y - a * r_cp
    rx0 = [0.0, 0.1149, 0.2297, 0.3446][i]
    v = rod.vertices
    rod.vertices = np.column_stack([CYL_X[i] + (v[:, 0] - rx0) * PX, a * v[:, 1] + b, BZ + v[:, 2] * PY])
    sc = (2 * (BORE - 0.6)) / 0.090
    for m in (pist, pin):
        v = m.vertices
        m.vertices = np.column_stack([CYL_X[i] + (v[:, 0] - (rx0 + 0.0 * 0)) * sc, pin_y + (v[:, 1] - r_pin) * sc, BZ + v[:, 2] * sc])
    # a rig modell dugattyúi kissé el vannak tolva x-ben: középre igazítás
    dx = CYL_X[i] - (pist.bounds[0][0] + pist.bounds[1][0]) / 2
    pist.vertices[:, 0] += dx; pin.vertices[:, 0] += dx
    dz = BZ - (pist.bounds[0][2] + pist.bounds[1][2]) / 2
    pist.vertices[:, 2] += dz; pin.vertices[:, 2] += dz
    node('dugattyu_%d__dugattyu' % n, pist, 'dugattyu')
    node('dugattyu_%d__csapszeg' % n, pin, 'acel')
    node('dugattyu_%d__hajtokar' % n, rod, 'acel_sotet')
    # hajtókarfedél a forgattyúcsapon (a rig modellben nincs külön), két 12-es anyával
    part('dugattyu_%d' % n, 'Dugattyú hajtókarral', 'dugattyu', 0.9, kell=['blokk', 'fotengely'],
         takaro=['hengerfej_tomites', 'hengerfej', 'olajtekno'], sugar=0.07)
    for dzz in (-14, 14):
        yb = cp_y - 22 if True else cp_y
        csavar('dugattyu_%d' % n, [CYL_X[i], cp_y - 24, BZ + dzz], [0, -1, 0], 12, 'hajtókar-anya', 0.012)

# főcsapágyak: 3 csapágyfedél bronz héjjal (1., 3., 5. főcsap)
for j, x in enumerate([22.0, 196.0, 370.0]):
    n = j + 1
    pl = sbox(-46, CR_Y - 34, 46, CR_Y).difference(Point(0, CR_Y).buffer(28.5, 24))
    fd = trimesh.creation.extrude_polygon(pl, 18)
    fd.vertices = np.column_stack([fd.vertices[:, 2] + x - 9, fd.vertices[:, 1], fd.vertices[:, 0] + CR_Z])
    hej = annulus(r_min=27, r_max=28.6, height=17, sections=32)
    hej.apply_transform(frame([x, CR_Y, CR_Z], [1, 0, 0]))
    hej = trimesh.intersections.slice_mesh_plane(hej, [0, -1, 0], [0, CR_Y + 0.5, 0])
    node('focsapagy_%d__fedel' % n, fd, 'alu')
    node('focsapagy_%d__hej' % n, hej, 'csapagy', True)
    part('focsapagy_%d' % n, 'Főtengelycsapágy', 'focsapagy', 1.2, kell=['blokk', 'fotengely'], takaro=['olajtekno'], sugar=0.07)
    for dz in (-36, 36):
        csavar('focsapagy_%d' % n, [x, CR_Y - 36, CR_Z + dz], [0, -1, 0], 14, 'csapágycsavar', 0.02)

# hengerfejtömítés
tom = poly_cap(OL['deck_blokk'].buffer(-5), YDECK - 0.25, YDECK + 0.3, [(x, BZ, BORE + 1.5) for x in CYL_X] +
               [(x, z, 6) for x in (22, 109, 196, 283, 370) for z in (-62, 66)])
node('hengerfej_tomites__lap', tom, 'tomites')
gyuruk = cat([tube([x, YDECK + 0.31, BZ], [x, YDECK + 0.4, BZ], BORE + 4, BORE + 1.5, 32) for x in CYL_X])
node('hengerfej_tomites__gyuruk', gyuruk, 'acel')
part('hengerfej_tomites', 'Hengerfejtömítés', 'hengerfej_tomites', 0.4, kell=['blokk'], takaro=['hengerfej'], sugar=0.12)

# vezérműtengely (bütykök), vezérműkerék, lánc, szelephimba-tengely
vt = [cyl([-2, CAM_Y, CAM_Z], [412, CAM_Y, CAM_Z], 11, 18)]
for x in CYL_X:
    for dx in (-17, 17):
        lobe = Point(0, 0).buffer(15, 8).union(Point(0, 9).buffer(9, 8)).convex_hull
        ang = {65.0: 0, 152.3: 180, 239.6: 180, 327.0: 0}[x] + (90 if dx > 0 else 0)
        lobe = shapely.affinity.rotate(lobe, ang, origin=(0, 0))
        m = trimesh.creation.extrude_polygon(lobe, 12)
        m.vertices = np.column_stack([m.vertices[:, 2] + x + dx - 6, m.vertices[:, 1] + CAM_Y, m.vertices[:, 0] + CAM_Z])
        vt.append(m)
for x in [10, 110, 196, 283, 400]:
    vt.append(cyl([x - 7, CAM_Y, CAM_Z], [x + 7, CAM_Y, CAM_Z], 13, 18))
node('vezermutengely__tengely', cat(vt), 'acel')
part('vezermutengely', 'Vezérműtengely', 'vezermutengely', 3.5, kell=['hengerfej'], takaro=['szelepfedel'], sugar=0.12)
for x in [110, 283]:
    node('vezermutengely__bak_%d' % x, bx([x, CAM_Y + 9, CAM_Z], [14, 16, 34]), 'alu')
    csavar('vezermutengely', [x, CAM_Y + 18, CAM_Z - 11], [0, 1, 0], 10, 'vezérműtengely-bak csavar', 0.014)

SPROCKET_X = 426.0
CAMG_R = 44.0; CRG_R = 22.0
g1 = trimesh.creation.extrude_polygon(gear_poly(CAMG_R, 36, 4, [(0, 0, 8)] + [(22 * np.cos(a), 22 * np.sin(a), 7) for a in np.linspace(0, 2 * np.pi, 4, endpoint=False)]), 9)
g1.apply_transform(frame([SPROCKET_X - 4.5, CAM_Y, CAM_Z], [1, 0, 0]))
g1.vertices[:, 0] = 2 * SPROCKET_X - 4.5 * 0 - g1.vertices[:, 0] if False else g1.vertices[:, 0]
node('vezermukerek__kerek', g1, 'acel')
part('vezermukerek', 'Vezérműkerék', 'vezermukerek', 0.8, kell=['vezermutengely'], takaro=['vezermulanc', 'vezerlesfedel'], sugar=0.1)
csavar('vezermukerek', [SPROCKET_X + 6, CAM_Y, CAM_Z], [1, 0, 0], 14, 'vezérműkerék-csavar', 0.016)
# főtengely lánckerék (a főtengelyen) - a főtengely része
g2 = trimesh.creation.extrude_polygon(gear_poly(CRG_R, 18, 3.5, [(0, 0, 9)]), 9)
g2.apply_transform(frame([SPROCKET_X - 4.5, CR_Y, CR_Z], [1, 0, 0]))
node('fotengely__lanckerek', g2, 'acel')
# lánc: szemek a két lánckerék körüli hurok mentén (y,z síkban)
loop = belt_loop([(CAM_Z, CAM_Y, CAMG_R + 1.5), (CR_Z, CR_Y, CRG_R + 1.5), (CAM_Z - 40, (CAM_Y + CR_Y) / 2, 8)])
loop = np.vstack([loop, loop[:1]])
segl = np.linalg.norm(np.diff(loop, axis=0), axis=1); tot = segl.sum(); cum = np.concatenate([[0], np.cumsum(segl)])
lanc = []
pitch = 9.5
for k in range(int(tot / pitch)):
    s0 = k * pitch; i0 = np.searchsorted(cum, s0) - 1
    t = (s0 - cum[i0]) / segl[i0]; p = loop[i0] * (1 - t) + loop[i0 + 1] * t
    d = loop[i0 + 1] - loop[i0]; ang = np.arctan2(d[1], d[0])
    R = trimesh.transformations.rotation_matrix(ang, [1, 0, 0])[:3, :3]
    # helyi: z-irány a lánc mentén
    Rz = np.array([[1, 0, 0], [0, np.cos(ang), -np.sin(ang)], [0, np.sin(ang), np.cos(ang)]])
    cz, cy = p
    lanc.append(bx([SPROCKET_X, cy, cz], [8, 3, 8.5], Rz @ np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]]) @ np.array([[1,0,0],[0,0,1],[0,1,0]])))
node('vezermulanc__lanc', cat(lanc), 'acel_sotet')
# feszítő
node('vezermulanc__feszito', bx([SPROCKET_X, (CAM_Y + CR_Y) / 2, CAM_Z - 52], [10, 120, 8]), 'fekete')
part('vezermulanc', 'Vezérműlánc', 'vezermulanc', 0.5, kell=['vezermukerek', 'fotengely'], takaro=['vezerlesfedel'], sugar=0.12)
csavar('vezermulanc', [SPROCKET_X + 6, (CAM_Y + CR_Y) / 2, CAM_Z - 52], [1, 0, 0], 10, 'láncfeszítő csavar', 0.012)

rt = [cyl([-2, ROCK_Y, ROCK_Z], [412, ROCK_Y, ROCK_Z], 8, 14)]
for x in CYL_X:
    for dx in (-17, 17):
        rt.append(bx([x + dx, ROCK_Y - 6, ROCK_Z - 14], [9, 7, 40]))
        rt.append(cyl([x + dx - 5, ROCK_Y, ROCK_Z], [x + dx + 5, ROCK_Y, ROCK_Z], 11, 12))
node('szelephimba_tengely__tengely', cat(rt), 'acel')
part('szelephimba_tengely', 'Szelephimba-tengely', 'szelephimba_tengely', 2.0, kell=['hengerfej', 'vezermutengely'], takaro=['szelepfedel'], sugar=0.12)
for x in [110, 283]:
    node('szelephimba_tengely__bak_%d' % x, bx([x, ROCK_Y + 8, ROCK_Z], [14, 14, 26]), 'alu')
    csavar('szelephimba_tengely', [x, ROCK_Y + 16, ROCK_Z], [0, 1, 0], 12, 'himbatengely-bak csavar', 0.014)

# ---------------------------------------------------------------- generátor, szíj
ALT_C = np.array([395.0, 25.0, -168.0])
PULLEY_X = 456.0
alt = [cyl([ALT_C[0] - 60, ALT_C[1], ALT_C[2]], [ALT_C[0] + 45, ALT_C[1], ALT_C[2]], 58, 32)]
for k in range(14):                                                # hűtőbordák
    a = 2 * np.pi * k / 14
    alt.append(bx([ALT_C[0] + 50, ALT_C[1] + 54 * np.sin(a), ALT_C[2] + 54 * np.cos(a)], [10, 4, 14],
                  trimesh.transformations.rotation_matrix(a, [1, 0, 0])[:3, :3]))
alt.append(cyl([ALT_C[0] + 45, ALT_C[1], ALT_C[2]], [ALT_C[0] + 55, ALT_C[1], ALT_C[2]], 50, 32))
alt.append(cyl([ALT_C[0] - 66, ALT_C[1], ALT_C[2]], [ALT_C[0] - 60, ALT_C[1], ALT_C[2]], 40, 24))
alt.append(bx([ALT_C[0] - 10, ALT_C[1] - 64, ALT_C[2] + 28], [40, 18, 18]))    # tartófül
alt.append(bx([ALT_C[0] - 10, ALT_C[1] + 60, ALT_C[2] + 22], [30, 14, 16]))
node('generator__haz', cat(alt), 'alu')
node('generator__tengely', cyl([ALT_C[0] + 55, ALT_C[1], ALT_C[2]], [PULLEY_X - 10, ALT_C[1], ALT_C[2]], 8, 12), 'acel')
alt_p = [cyl([PULLEY_X - 10, ALT_C[1], ALT_C[2]], [PULLEY_X + 10, ALT_C[1], ALT_C[2]], 30, 28)]
for dx in (-9, 9):
    alt_p.append(cyl([PULLEY_X + dx - 1.5, ALT_C[1], ALT_C[2]], [PULLEY_X + dx + 1.5, ALT_C[1], ALT_C[2]], 34, 28))
node('generator__tarcsa', cat(alt_p), 'tarcsa')
node('generator__csatlakozo', bx([ALT_C[0] - 30, ALT_C[1] + 30, ALT_C[2] - 50], [24, 18, 16]), 'fekete')
part('generator', 'Generátor', 'generator', 5.5, kell=['blokk'], sugar=0.14)
csavar('generator', [ALT_C[0] - 10, ALT_C[1] - 64, ALT_C[2] + 44], [0, 0, 1], 12, 'generátor-tartó csavar', 0.02)
csavar('generator', [ALT_C[0] - 10, ALT_C[1] + 60, ALT_C[2] + 38], [0, 0, 1], 12, 'generátor-feszítő csavar', 0.02)

# szíj a főtengely-tárcsa, a vízpumpa-tárcsa és a generátor-tárcsa körül
belt2d = belt_loop([(CR_Z, CR_Y, 66.0), (-15.0, -50.0, 38.0), (ALT_C[2], ALT_C[1], 31.0)])
belt2d = np.vstack([belt2d, belt2d[:1]])
bp = Polygon(belt2d).buffer(4.5, 8).difference(Polygon(belt2d).buffer(0.5, 8))
szij = trimesh.creation.extrude_polygon(bp, 18)
szij.vertices = np.column_stack([szij.vertices[:, 2] + PULLEY_X - 9, szij.vertices[:, 1], szij.vertices[:, 0]])
node('generator_szij__szij', szij, 'gumi', True)
part('generator_szij', 'Generátorszíj', 'generator_szij', 0.2, kell=['fotengely_tarcsa', 'vizpumpa_tarcsa', 'generator'], sugar=0.15)

# ---------------------------------------------------------------- gyújtógyertya-, elosztó-, szivattyúhelyek (Godot építi)
# ---------------------------------------------------------------- leömlő (hátul, +Z)
EXH_Z = 108.0
hdr = []
coll = np.array([200.0, -110.0, 205.0])
for i, x in enumerate(CYL_X):
    pth = smooth_path([[x, 95, EXH_Z], [x, 95, EXH_Z + 30], [x * 0.7 + coll[0] * 0.3, 60, EXH_Z + 75], [coll[0] + (x - 196) * 0.12, -60, coll[2]], coll + [0, -10, 0]], 6)
    hdr.append(sweep_tube(pth, 17, 14))
hdr.append(bx([196, 95, EXH_Z + 4], [345, 46, 8]))                    # karima
hdr.append(cyl(coll + [0, -10, 0], coll + [0, -40, 0], 30, 20))       # gyűjtő
hdr.append(cyl(coll + [0, -40, 0], coll + [0, -46, 0], 44, 20))       # alsó karima
node('leomlo__csovek', cat(hdr), 'rozsda')
part('leomlo', 'Kipufogó-leömlő', 'leomlo', 6.0, kell=['hengerfej'], sugar=0.16)
for x in (22, 109, 196, 283, 370):
    csavar('leomlo', [x, 95 + (14 if x in (109, 283) else -14), EXH_Z + 8], [0, 0, 1], 12, 'leömlő-anya', 0.014)
# lecső (a karosszérián marad): a gyűjtőtől le a padló alá, majd hátra (autó-koordinátákban adjuk)
DOWN_TOP = coll + [0, -46, 0]

# ---------------------------------------------------------------- karburátor + légszűrő
CARB = plenum_c + [0, 10, 0]
kb = [bx(CARB + [0, 30, 0], [72, 56, 64]), cyl(CARB + [0, 0, 0], CARB + [0, 4, 0], 40, 20)]
kb.append(cyl(CARB + [-46, 40, 0], CARB + [-36, 40, 0], 14, 14))                       # úszóház
kb.append(bx(CARB + [44, 36, -12], [18, 10, 30]))                                       # fojtókar
kb.append(cyl(CARB + [0, 58, 0], CARB + [0, 62, 0], 36, 24))                            # légszűrő talp
node('karburator__test', cat(kb), 'cink')
lsz = [annulus(r_min=40, r_max=92, height=44, sections=48)]
lsz[0].apply_transform(frame(CARB + [0, 84, 0], [0, 1, 0]))
lsz.append(cyl(CARB + [0, 106, 0], CARB + [0, 110, 0], 94, 48))
lsz.append(cyl(CARB + [0, 60, 0], CARB + [0, 62, 0], 94, 48))
node('karburator__legszuro', cat(lsz), 'fekete')
node('karburator__szuroanyag', tube(CARB + [0, 62, 0], CARB + [0, 106, 0], 88, 70, 48), 'surlodo', True)
node('karburator__anya', hexa(CARB + [0, 110, 0], CARB + [0, 118, 0], 10), 'acel')
part('karburator', 'Karburátor', 'karburator', 3.0, kell=['hengerfej'], sugar=0.16)
for dx in (-30, 30):
    for dz in (-28, 28):
        csavar('karburator', CARB + [dx, 5, dz], [0, 1, 0], 10, 'karburátor-anya', 0.012)

# ---------------------------------------------------------------- benzinszivattyú (mechanikus, a fej bal végén)
FP = np.array([22.0, 92.0, -125.0])
bsz = [cyl(FP + [0, 0, -2], FP + [0, 0, 30], 34, 24), cyl(FP + [0, 0, -12], FP + [0, 0, -2], 38, 24),
       bx(FP + [0, 0, 35], [60, 30, 14])]
bsz.append(cyl(FP + [0, 22, -6], FP + [0, 44, -6], 5, 10)); bsz.append(cyl(FP + [18, 0, -6], FP + [40, 0, -6], 5, 10))
node('benzinszivattyu__test', cat(bsz), 'cink')
part('benzinszivattyu', 'Benzinszivattyú', 'benzinszivattyu', 0.8, kell=['hengerfej'], sugar=0.1)
for dx in (-24, 24):
    csavar('benzinszivattyu', FP + [dx, 0, 37], [0, 0, 1], 12, 'szivattyú-csavar', 0.014)

# ---------------------------------------------------------------- vízpumpa, tárcsák
WP = np.array([440.0, -50.0, -15.0])
part('vizpumpa', 'Vízpumpa', 'vizpumpa', 1.6, kell=['vezerlesfedel'], sugar=0.1)
for a in (30, 150, 270):
    r = np.radians(a)
    csavar('vizpumpa', WP + [0, 50 * np.sin(r), 50 * np.cos(r)], [1, 0, 0], 10, 'vízpumpa-csavar', 0.012)
part('vizpumpa_tarcsa', 'Vízpumpa-ékszíjtárcsa', 'vizpumpa_tarcsa', 0.6, kell=['vizpumpa'], sugar=0.08)
csavar('vizpumpa_tarcsa', [471, -50 + 14, -15], [1, 0, 0], 10, 'tárcsacsavar', 0.01)
csavar('vizpumpa_tarcsa', [471, -50 - 14, -15], [1, 0, 0], 10, 'tárcsacsavar', 0.01)
part('fotengely_tarcsa', 'Főtengely-ékszíjtárcsa', 'fotengely_tarcsa', 2.0, kell=['fotengely', 'vezerlesfedel'], sugar=0.12)
csavar('fotengely_tarcsa', [474, CR_Y, CR_Z], [1, 0, 0], 19, 'tárcsacsavar', 0.02)

# ---------------------------------------------------------------- burkolatok
part('szelepfedel', 'Szelepfedél', 'szelepfedel', 2.5, kell=['hengerfej'], sugar=0.2, utkozo='mesh')
for x in (10, 196, 400):
    for z in (-108, 112):
        csavar('szelepfedel', [x, 170, z], [0, 1, 0], 10, 'szelepfedél-csavar', 0.014)
part('vezerlesfedel', 'Vezérlésfedél', 'vezerlesfedel', 3.0, kell=['blokk', 'vezermulanc'], sugar=0.2, utkozo='mesh')
for (y, z) in [(130, -95), (130, 95), (-40, -110), (-40, 110), (-235, -95), (-235, 100)]:
    csavar('vezerlesfedel', [X_END + 22, y, z], [1, 0, 0], 10, 'vezérlésfedél-csavar', 0.014)
part('olajtekno', 'Olajteknő', 'olajtekno', 3.5, kell=['blokk'], sugar=0.2, utkozo='mesh')
for x in (30, 140, 260, 390):
    for z in (-140, 132):
        csavar('olajtekno', [x, YPAN - 4, z], [0, -1, 0], 10, 'teknőcsavar', 0.012)
csavar('olajtekno', [330, -392, -40], [0, -1, 0], 17, 'olajleeresztő csavar', 0.012)
part('olajszuro', 'Olajszűrő', 'olajszuro', 0.4, kell=['blokk'], sugar=0.08)
PARTS['olajszuro']['csavarok'].append(dict(pos=car([205, -266, -118]), tengely=[0.0, -1.0, 0.0], meret=0, nev='olajszűrő (kézzel)', ut=0.02, fej=False, a_resz=True))

part('hengerfej', 'Hengerfej', 'hengerfej', 14.0, kell=['blokk', 'hengerfej_tomites'], sugar=0.22, utkozo='mesh')
for x in (22, 196, 370):
    for z in (-62, 66):
        csavar('hengerfej', [x, 110, z], [0, 1, 0], 14, 'hengerfejcsavar', 0.03)
part('blokk', 'Motorblokk', 'blokk', 38.0, sugar=0.25, utkozo='mesh')
csavar('blokk', [440, 120, -130], [0, 1, 0], 17, 'jobb motortartó csavar', 0.02)
csavar('blokk', [150, -150, 150], [0, 0, 1], 17, 'hátsó motortartó csavar', 0.02)
csavar('blokk', [60, -210, -160], [0, 0, -1], 17, 'első motortartó csavar', 0.02)

# ---------------------------------------------------------------- motorlemez, lendkerék, kuplung, váltó, hajtómű, önindító
mlap = Point(0, 0).buffer(1).union(sbox(-150, -340, 150, 30)).intersection(Point(CR_Z, CR_Y).buffer(205, 32))
mlap = sbox(-140, -330, 150, 25).intersection(Point(CR_Z, CR_Y).buffer(200, 32)).difference(Point(CR_Z, CR_Y).buffer(42, 24))
node('motorlemez__lemez', endcap(mlap, -2.5, -0.6), 'acel_sotet')
part('motorlemez', 'Motorlemez', 'motorlemez', 2.0, kell=['blokk'], sugar=0.2)
for (z, y) in [(-120, -40), (130, -40), (-120, -300), (130, -300)]:
    csavar('motorlemez', [-3, y, z], [-1, 0, 0], 12, 'motorlemez-csavar', 0.01)
part('lendkerek', 'Lendkerék', 'lendkerek', 7.0, kell=['fotengely', 'motorlemez'], sugar=0.15)
for a in range(0, 360, 90):
    r = np.radians(a + 45)
    csavar('lendkerek', [-34, CR_Y + 32 * np.sin(r), CR_Z + 32 * np.cos(r)], [-1, 0, 0], 17, 'lendkerékcsavar', 0.014)
# kuplung: nyomólap-ház bordákkal + tárcsa
kp = [cyl([-70, CR_Y, CR_Z], [-44, CR_Y, CR_Z], 112, 40), cyl([-46, CR_Y, CR_Z], [-42, CR_Y, CR_Z], 122, 40)]
for k in range(3):
    a = 2 * np.pi * k / 3
    kp.append(bx([-62, CR_Y + 100 * np.sin(a), CR_Z + 100 * np.cos(a)], [20, 30, 40], trimesh.transformations.rotation_matrix(a, [1, 0, 0])[:3, :3]))
node('kuplung__nyomolap', cat(kp), 'acel')
node('kuplung__tarcsa', cyl([-44, CR_Y, CR_Z], [-38, CR_Y, CR_Z], 105, 40), 'surlodo')
node('kuplung__rugok', cat([cyl([-74, CR_Y + 50 * np.sin(a), CR_Z + 50 * np.cos(a)], [-70, CR_Y + 50 * np.sin(a), CR_Z + 50 * np.cos(a)], 8, 10) for a in np.linspace(0, 2 * np.pi, 9, endpoint=False)]), 'acel_sotet')
part('kuplung', 'Kuplungszerkezet', 'kuplung', 5.0, kell=['lendkerek'], sugar=0.15)
for k in range(6):
    a = 2 * np.pi * (k + 0.5) / 6
    csavar('kuplung', [-44, CR_Y + 116 * np.sin(a), CR_Z + 116 * np.cos(a)], [-1, 0, 0], 12, 'kuplungcsavar', 0.012)

# váltó: harang + ház (balra, -X); a hajtómű (differenciálmű) hátul lent, a féltengelyek tengelyében
DIFF = np.array([-300.0, -269.0, 152.0])
vx = []
prof = np.array([[0, 0], [152, 0], [152, 52], [146, 70], [118, 100], [90, 112], [0, 112]], float)
bell = trimesh.creation.revolve(prof, sections=48)
bell.apply_transform(frame([-38, CR_Y, CR_Z], [-1, 0, 0]))
vx.append(trimesh.intersections.slice_mesh_plane(bell, [0, 1, 0], [0, -345, 0]))
vx.append(bx([-245, -205, 10], [200, 150, 160]))                    # sebességváltó-ház
vx.append(cyl([-360, -200, 0], [-346, -200, 0], 75, 32))           # zárófedél
vx.append(cyl([-300, DIFF[1], DIFF[2]], [-150, DIFF[1], DIFF[2]], 95, 40))   # hajtómű-ház
for k in range(5):
    vx.append(bx([-170 - 36 * k, -200, -92], [6, 150, 6]))         # bordák
vx.append(cyl([-160, -110, -60], [-160, -60, -60], 12, 12))       # kapcsolórudak
vx.append(cyl([-200, -110, -30], [-200, -50, -30], 12, 12))
vx.append(cyl([-110, -290, -60], [-110, -250, -60], 20, 12))      # tartóbak
node('valto__haz', cat(vx), 'alu_sotet', True)
node('valto__peremgyuru', tube([-46, CR_Y, CR_Z], [-38, CR_Y, CR_Z], 160, 148, 48), 'alu_sotet')
part('valto', 'Sebességváltó', 'valto', 26.0, kell=['motorlemez', 'kuplung'], sugar=0.25, utkozo='mesh')
for (z, y) in [(-140, -80), (140, -80), (-130, -300), (140, -300)]:
    csavar('valto', [-6, y, z], [-1, 0, 0], 17, 'váltócsavar', 0.02)
# hajtómű: tányérkerék + diffiház a váltó végén (a ház nyílásában)
hg = trimesh.creation.extrude_polygon(gear_poly(88, 60, 5, [(0, 0, 18)]), 22)
hg.apply_transform(frame([-135, DIFF[1], DIFF[2]], [1, 0, 0]))
node('hajtomu__tanyerkerek', hg, 'acel')
node('hajtomu__diffihaz', cyl([-140, DIFF[1], DIFF[2]], [-100, DIFF[1], DIFF[2]], 52, 24), 'ontvas')
node('hajtomu__fedel', cyl([-100, DIFF[1], DIFF[2]], [-94, DIFF[1], DIFF[2]], 98, 40), 'alu')
part('hajtomu', 'Hajtómű', 'hajtomu', 4.5, kell=['valto'], sugar=0.14)
for k in range(6):
    a = 2 * np.pi * k / 6
    csavar('hajtomu', [-92, DIFF[1] + 88 * np.sin(a), DIFF[2] + 88 * np.cos(a)], [1, 0, 0], 12, 'hajtómű-fedél csavar', 0.012)

ST = np.array([-60.0, -235.0, -140.0])
st = [cyl(ST + [-170, 0, 0], ST + [-10, 0, 0], 40, 28), cyl(ST + [-10, 0, 0], ST + [0, 0, 0], 52, 28),
      cyl(ST + [-150, 46, 0], ST + [-40, 46, 0], 22, 20), cyl(ST + [-176, 0, 0], ST + [-170, 0, 0], 30, 20)]
node('onindito__test', cat(st), 'fekete')
node('onindito__fogaskerek', cyl(ST + [0, 0, 0], ST + [24, 0, 0], 13, 12), 'acel')
node('onindito__csatlakozo', cyl(ST + [-36, 46, 18], ST + [-36, 46, 30], 6, 6), 'acel')
part('onindito', 'Önindító', 'onindito', 3.5, kell=['valto'], sugar=0.12)
csavar('onindito', ST + [-8, 40, 30], [1, 0, 0], 14, 'önindító-csavar', 0.016)
csavar('onindito', ST + [-8, -40, -30], [1, 0, 0], 14, 'önindító-csavar', 0.016)

# a scan alkatrészek kell/takaró listái és csavarjai a fenti part() hívásokban vannak; ami még hiányzik:
part('hengerfej_tomites', 'Hengerfejtömítés', 'hengerfej_tomites', 0.4, kell=['blokk'], takaro=['hengerfej'], sugar=0.12) if False else None

# ---------------------------------------------------------------- statikus: féltengelyek, lecső, kipufogó
STATIC = []
def static(name, mesh_car, mat):
    STATIC.append((name, mesh_car, mat))
def carpt(p): return np.asarray(car(p))
# féltengelyek (a régi helyett): a hajtóműtől a kerékagyakig, a jobb oldali a teknő mögött fut
HUB_L = np.array([-0.62, 0.29, -1.18]); HUB_R = np.array([0.62, 0.29, -1.18])
dl = carpt(DIFF + [-60, 0, 0]); dr = carpt(DIFF + [160, 0, 0])
def shaft(pts, r):
    pth = smooth_path(pts, 6)
    return sweep_tube(pth, r, 12)
static('felteng_bal', cat([shaft([dl, (dl + HUB_L) / 2, HUB_L], 0.012), cyl(dl, dl + [-0.05, 0, 0], 0.035, 16),
                           cyl(HUB_L + [0.07, 0, 0], HUB_L, 0.035, 16)]), 'acel_sotet')
mid = np.array([0.36, dr[1], dr[2]])
static('felteng_jobb', cat([shaft([dr, (dr + mid) / 2, mid, (mid + HUB_R) / 2, HUB_R], 0.012), cyl(dr, dr + [0.05, 0, 0], 0.03, 16),
                            cyl(mid - [0.03, 0, 0], mid + [0.03, 0, 0], 0.03, 16), cyl(HUB_R - [0.07, 0, 0], HUB_R, 0.035, 16)]), 'acel_sotet')
# lecső: a leömlő gyűjtőjétől le a padló alá, ahol a régi kipufogócső folytatódik
dt = carpt(DOWN_TOP)
lec = smooth_path([dt, dt + [0, -0.08, 0.01], dt + [0.05, -0.17, 0.12], [0.24, 0.19, -0.75], [0.30, 0.185, -0.55]], 8)
static('lecso', cat([sweep_tube(lec, 0.024, 14), cyl(dt, dt + [0, -0.008, 0], 0.04, 20)]), 'rozsda')
_auto = trimesh.load('/tmp/gproj/models/auto/auto.glb')
for gn in _auto.graph.nodes_geometry:
    if gn == 'kipufogo__kipufogo_cso':
        Tm, g = _auto.graph[gn]; kc = _auto.geometry[g].copy(); kc.apply_transform(Tm)
        kc = trimesh.intersections.slice_mesh_plane(kc, [0, 0, 1], [0, 0, -0.56])
        static('kipufogo_cso', kc, 'acel_sotet')

# =====================================================================  EXPORT
def to_car(m):
    m = m.copy(); m.vertices = m.vertices * S + T; return m

sc = trimesh.Scene()
mats = {}
def pbr(name, double):
    key = (name, double)
    if key not in mats:
        c, r, me = MAT[name]
        mats[key] = trimesh.visual.material.PBRMaterial(name=name + ('_2o' if double else ''), baseColorFactor=lin(c) + [1.0],
                                                        roughnessFactor=r, metallicFactor=me, doubleSided=(double and DS))
    return mats[key]
tri_total = 0
for (name, m, mat, double) in NODES:
    mc = to_car(m); mc.fix_normals() if False else None; _ = mc.vertex_normals
    mc.visual = trimesh.visual.TextureVisuals(material=pbr(mat, double))
    sc.add_geometry(mc, node_name='motor_' + name, geom_name='motor_' + name)
    tri_total += len(mc.faces)

# ütköző hálók a nagy, üreges részekhez (concave), és a pivotok
groups = {}
for (name, m, mat, double) in NODES:
    pid = name.split('__')[0]
    groups.setdefault(pid, []).append(m)
for pid, p in PARTS.items():
    if pid not in groups:
        print('NINCS MESH', pid); continue
    allm = cat(groups[pid])
    b = allm.bounds
    p['aabb'] = [car(b[0]), car(b[1])]
    if p['pivot'] is None:
        p['pivot'] = car((b[0] + b[1]) / 2)
    if p['utkozo'] == 'mesh':
        lo = dec(allm.vertices, allm.faces, {'blokk': 5000, 'hengerfej': 3500}.get(pid, 1800))
        lo = to_car(lo)
        lo.visual = trimesh.visual.TextureVisuals(material=pbr('fekete', False))
        sc.add_geometry(lo, node_name='motor_' + pid + '__utkozo', geom_name='motor_' + pid + '__utkozo')
for (name, mc, mat) in STATIC:
    mc = mc.copy(); _ = mc.vertex_normals
    mc.visual = trimesh.visual.TextureVisuals(material=pbr(mat, False))
    sc.add_geometry(mc, node_name='statikus_' + name, geom_name='statikus_' + name)
print('háromszögek', tri_total, 'alkatrész', len(PARTS))
import os
os.makedirs(OUT, exist_ok=True)
sc.export(os.path.join(OUT, 'motor.glb'), include_normals=True)
json.dump(dict(skala=S, eltolas=T.tolist(), fotengely=car([0, CR_Y, CR_Z]), hengerek=[car([x, YDECK, BZ]) for x in CYL_X],
               vezermu=car([0, CAM_Y, CAM_Z]), lecso_teteje=car(DOWN_TOP), diff=car(DIFF),
               alkatreszek=list(PARTS.values())), open(os.path.join(OUT, 'motor_helyek.json'), 'w'), ensure_ascii=False, indent=1)
print('kész', OUT)
# a szerelési adatok GDScript-konstansként is (exportált játékban is benne van)
with open(os.path.join(OUT, 'motor_adatok.gd'), 'w') as f:
    f.write('class_name MotorAdatok\n# Generált fájl (tools/motor/build.py) - ne szerkeszd kézzel.\n')
    f.write('const ADAT := ' + json.dumps(dict(fotengely=car([0, CR_Y, CR_Z]), hengerek=[car([x, YDECK, BZ]) for x in CYL_X],
               vezermu=car([0, CAM_Y, CAM_Z]), gyertyak=[car([x, 205, BZ]) for x in CYL_X], eloszto=car([-8, CAM_Y, CAM_Z]),
               alkatreszek=list(PARTS.values())), ensure_ascii=False, indent=1) + '\n')
print('motor_adatok.gd kész')

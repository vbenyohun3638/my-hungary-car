# Suzuki Swift (2. generáció, 5 ajtós, ~2000, GL) – karosszéria a fotók alapján.
# Koordináták: x = jobbra, y = fel, z = hátra (az orr -z felé). 1 egység = 1 m.
# A profilokat az oldalfotóról mértem (vágott kép px: cx, cy), skála S m/px.
import sys, os, numpy as np, trimesh
from trimesh.visual.material import PBRMaterial
from shapely.geometry import Polygon
from scipy.interpolate import PchipInterpolator
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
S = 0.00354
CX0, CY0 = 554.0, 420.0
def Z(cx): return (cx - CX0) * S
def Y(cy): return (CY0 - cy) * S * 0.985
def P(cx, cy): return (Z(cx), Y(cy))
def curve(pts):
    zs = np.array([Z(a) for a, _ in pts]); ys = np.array([Y(b) for _, b in pts])
    f = PchipInterpolator(zs, ys, extrapolate=True)
    return lambda z: float(f(z))

TOP = curve([(25,258),(30,247),(40,232),(50,216),(60,203),(80,195),(120,186),(170,174),(220,162),(270,150),(304,139),
             (330,124),(380,96),(430,67),(475,42),(505,28),(540,21),(600,18),(700,17),(800,18),(860,22),(895,30),
             (920,40),(938,52),(965,84),(992,120),(1012,152),(1024,175),(1031,200),(1035,228),(1037,250),
             (1043,255),(1050,262)])
BOT = curve([(25,326),(35,338),(60,346),(130,348),(300,344),(800,344),(965,342),(1030,341),(1044,336),(1050,326)])
ZF, ZR = Z(25), Z(1050)
def BELT(z): return float(np.interp(z, [Z(380), Z(1012)], [Y(172), Y(164)]))
Z_COWL, Z_ROOF_F, Z_ROOF_R, Z_RGLASS = Z(306), Z(505), Z(935), Z(1014)
def W(z):
    f = np.interp(z, [ZF, ZF+0.03, ZF+0.08, ZF+0.16, ZF+0.28, ZR-0.25, ZR-0.12, ZR-0.05, ZR-0.015, ZR],
                     [0.60, 0.69, 0.745, 0.775, 0.792, 0.795, 0.789, 0.765, 0.715, 0.66])
    return float(f)
def WT(z):  # a felső sarok (tető/ablakoszlop) fél-szélessége
    return float(np.interp(z, [ZF, Z_COWL, Z_ROOF_F, Z_ROOF_R, Z_RGLASS, ZR],
                              [W(ZF)-0.12, 0.665, 0.565, 0.575, 0.625, W(ZR)-0.10]))
def CROWN(z):
    return float(np.interp(z, [ZF, Z_COWL, Z_ROOF_F, Z_ROOF_R, ZR], [0.012, 0.03, 0.045, 0.045, 0.02]))

def arc(cx, cy, r, a0, a1, n):
    t = np.linspace(a0, a1, n); return [(cx + r*np.cos(a), cy + r*np.sin(a)) for a in t]
def qbez(p0, p1, p2, n):
    t = np.linspace(0, 1, n)[:, None]; p0, p1, p2 = map(np.array, (p0, p1, p2))
    return [tuple(v) for v in (1-t)**2*p0 + 2*(1-t)*t*p1 + t**2*p2]

LEAN = 0.36   # az oldalüvegek/oszlopok befelé dőlése (~20°), hátul is ugyanennyi
def corner_k(z):  # tetősarok lekerekítés (vízszintes, függőleges); hátul feszesebb
    kx = float(np.interp(z, [Z_ROOF_F, Z_ROOF_F+0.15, Z_ROOF_R-0.05, Z_ROOF_R+0.12], [0.085, 0.08, 0.08, 0.05]))
    ky = float(np.interp(z, [Z_ROOF_R-0.05, Z_ROOF_R+0.12], [0.068, 0.05]))
    return kx, ky
def XA(z):        # az üvegház felső széle (oldalfal teteje), t=0-ra
    w, yt = W(z), TOP(z)
    ysh = min(BELT(z), yt-0.06); kx, ky = corner_k(z)
    ya = max(yt-ky, ysh+0.04)
    lean = (w-0.04) - (ya-ysh)*LEAN
    b = float(np.clip((z+0.25)/0.4, 0, 1))
    xa = (WT(z)+0.025)*(1-b) + lean*b
    return min(xa, w-0.05)
def section(z, t=0.0):
    yb, yt, w = BOT(z)+t, TOP(z)-t, W(z)-t
    ysh = min(BELT(z), TOP(z)-0.06) - t          # a belső héj válla is lejjebb kerül (különben átdöf)
    kx, ky = corner_k(z)
    rc = 0.06
    pts = [(0.0, yb), ((w-rc)*0.5, yb)]
    pts += arc(w-rc, yb+rc, rc, -np.pi/2, -0.25, 4)              # alsó sarok
    x0 = pts[-1][0]
    ys = np.linspace(yb+rc*0.95, ysh-0.03, 7)[1:]
    for k, yy in enumerate(ys):                                   # oldal, enyhe kidomborodás
        u = (yy - ys[0]) / max(ys[-1]-ys[0], 1e-6)
        pts.append((x0 + (w - x0)*np.sin(np.pi*min(1.0, 0.25 + u*0.75))*0.9 + (w-x0)*0.1*u, yy))
    pts += qbez((pts[-1][0], ysh-0.03), (w-0.012, ysh+0.01), (w-0.04, ysh+0.03), 4)[1:]   # váll
    ya = max(yt-ky, ysh+0.04)
    xa = min(XA(z)-t, w-0.05)
    pts += [((pts[-1][0]+xa)/2, (pts[-1][1]+ya)/2), (xa, ya)]     # üvegház dőlése
    xt = xa - kx
    pts += qbez((xa, ya), (xa-0.004, yt), (xt, yt), 6)[1:]        # tetősarok
    cr = CROWN(z)
    pts = [(x, y - (cr if y > ysh + 0.02 and x > 0 else 0.0)) if i > 0 else (x, y) for i, (x, y) in enumerate(pts)]
    for u in (0.75, 0.5, 0.25):
        xx = xt*u; pts.append((xx, yt - cr*u*u))
    pts.append((0.0, yt))
    right = pts
    left = [(-x, y) for x, y in reversed(right[1:-1])]
    return right + left

def zs_list(t=0.0):
    a, b = ZF+t, ZR-t
    zs = list(np.arange(a, b, 0.01)) + [b]
    zs += list(np.linspace(a, a+0.08, 9)) + list(np.linspace(b-0.06, b, 7))
    return sorted(set(round(v, 5) for v in zs if a <= v <= b))
def loft(t=0.0):
    zs = zs_list(t); rings = [section(z, t) for z in zs]; n = len(rings[0])
    V, F = [], []
    for z, r in zip(zs, rings):
        V += [(x, y, z) for x, y in r]
    for i in range(len(zs)-1):
        for j in range(n):
            a = i*n+j; b = i*n+(j+1) % n; c = (i+1)*n+(j+1) % n; d = (i+1)*n+j
            F += [(a, b, c), (a, c, d)]
    for k, flip in ((0, True), (len(zs)-1, False)):
        r = np.array(rings[k]); ci = len(V); V.append((r[:, 0].mean(), r[:, 1].mean(), zs[k]))
        for j in range(n):
            tri = (ci, k*n+j, k*n+(j+1) % n); F.append(tri if flip else (tri[0], tri[2], tri[1]))
    m = trimesh.Trimesh(V, F, process=True); m.fix_normals()
    assert m.is_volume, 'a loft nem zárt test'
    return m

# ---------- segédek ----------
def _ext(poly, d0, d1, T):
    m = trimesh.creation.extrude_polygon(Polygon(poly).buffer(0), d1-d0)
    m.apply_translation([0, 0, d0]); m.apply_transform(T); return m
def prism_zy(poly, x0, x1):   # oldalnézeti sokszög, x irányban kihúzva
    return _ext(poly, x0, x1, np.array([[0,0,1,0],[0,1,0,0],[1,0,0,0],[0,0,0,1]], float))
def prism_xy(poly, z0, z1):   # elölnézeti sokszög, z irányban
    return _ext(poly, z0, z1, np.eye(4))
def prism_xz(poly, y0, y1):   # felülnézeti sokszög (x,z), y irányban
    return _ext(poly, y0, y1, np.array([[1,0,0,0],[0,0,1,0],[0,1,0,0],[0,0,0,1]], float))
def box(x0, x1, y0, y1, z0, z1): return trimesh.creation.box(bounds=[[x0, y0, z0], [x1, y1, z1]])
def cyl_x(r, y, z, x0, x1, sec=64):
    c = trimesh.creation.cylinder(radius=r, height=x1-x0, sections=sec)
    c.apply_transform(trimesh.transformations.rotation_matrix(np.pi/2, [0, 1, 0]))
    c.apply_translation([(x0+x1)/2, y, z]); return c
def ok(m): return m is not None and len(m.faces) > 0
def U(*ms):
    ms = [m for m in ms if ok(m)]
    return ms[0] if len(ms) == 1 else trimesh.boolean.union(ms, engine='manifold')
def D(a, *b):
    b = [m for m in b if ok(m)]
    return a if not b or not ok(a) else trimesh.boolean.difference([a, *b], engine='manifold')
def I(a, b):
    if not ok(a) or not ok(b): return trimesh.Trimesh()
    return trimesh.boolean.intersection([a, b], engine='manifold')
def xr(s, a, b): return (a, b) if s > 0 else (-b, -a)
def mirror_poly(poly, s): return [(x*s, y) for x, y in poly]
def pz(pts): return [P(a, b) for a, b in pts]
def buf(poly, d): return list(Polygon(poly).buffer(d, join_style=2).exterior.coords)[:-1]

# ---------- alap héj ----------
AX, WY, ARCH_R = 1.1825, 0.283, 0.318
outer = loft(); inner = loft(0.03)
arch_o, arch_i = [], []
for zc in (-AX, AX):
    for s in (1, -1):
        arch_o.append(cyl_x(ARCH_R, WY+0.012, zc, *xr(s, 0.48, 1.0)))
        arch_i.append(cyl_x(ARCH_R+0.03, WY+0.012, zc, *xr(s, 0.45, 1.0)))
shell = D(D(outer, *arch_o), D(inner, *arch_i))

pieces = {}   # név -> [(mesh, anyag)]
def put(name, mesh, mat):
    if ok(mesh): pieces.setdefault(name, []).append((mesh, mat))
def take(tool, gap_tool=None):
    """kivág egy darabot a héjból; gap_tool: a test-ből ennyivel nagyobbat vesz el (rés)."""
    global shell
    part = I(shell, tool); shell = D(shell, gap_tool if gap_tool is not None else tool); return part

GAP = 0.0035
# ---------- ajtók ----------
FD = pz([(338,338),(642,338),(642,45),(529,44),(424,121),(378,155),(360,172),(338,176)])
RD = pz([(646,338),(793,338),(797,312),(808,290),(828,270),(855,256),(885,251),(885,166),(880,166),(852,40),(646,40)])
doors = {}
for s, side in ((1, 'jobb'), (-1, 'bal')):
    for nm, poly in ((f'ajto_{side}', FD), (f'ajto_hatso_{side}', RD)):
        keep_floor = box(-0.70, 0.70, -1, 0.40, -3, 3)
        doors[nm] = (take(D(prism_zy(buf(poly, -GAP), *xr(s, 0.4, 1.1)), keep_floor),
                          D(prism_zy(poly, *xr(s, 0.4, 1.1)), keep_floor)), poly, s)
# ---------- motorháztető ----------
hood_xz = [(-0.70, ZF-0.1), (0.70, ZF-0.1), (0.70, Z_COWL-0.25), (0.655, Z_COWL-0.012), (-0.655, Z_COWL-0.012), (-0.70, Z_COWL-0.25)]
def HOOD_EDGE(x):   # a motorháztető első éle elölnézetben: középen a rács fölött lejjebb, ívesen
    ax = abs(x)
    return 0.712 + 0.033 * min(ax / 0.70, 1.0) ** 1.6 + max(ax - 0.70, 0.0) * 0.1
hood_xy = [(x, HOOD_EDGE(x)) for x in np.linspace(-1.2, 1.2, 61)] + [(1.2, 2.0), (-1.2, 2.0)]
hood_tool = I(prism_xz(hood_xz, 0.5, 1.6), prism_xy(hood_xy, -3, 3))
hood_gap = I(prism_xz(buf(hood_xz, GAP), 0.5, 1.6), prism_xy([(x, y-GAP) for x, y in hood_xy], -3, 3))
hood = take(I(prism_xz(buf(hood_xz, -GAP), 0.5, 1.6), prism_xy(hood_xy, -3, 3)), hood_gap)
# ---------- csomagtérajtó (üveges felső + keskenyebb alsó rész a lámpák között) ----------
TGP = [(-0.545, Z(925)), (0.545, Z(925)), (0.655, 1.64), (0.655, ZR+0.2), (-0.655, ZR+0.2), (-0.655, 1.64)]
tg_upper = I(prism_xz(TGP, 0.735, 1.6), box(-2, 2, 0, 3, -3, 3))
tg_lower = prism_xz([(-0.405, Z(990)), (0.405, Z(990)), (0.405, ZR+0.2), (-0.405, ZR+0.2)], 0.598, 0.736)
tg_tool = U(tg_upper, tg_lower)
tg_shrink = U(prism_xz(buf(TGP, -GAP), 0.735+GAP, 1.6),
              prism_xz([(-0.405+GAP, Z(990)), (0.405-GAP, Z(990)), (0.405-GAP, ZR+0.2), (-0.405+GAP, ZR+0.2)], 0.598+GAP, 0.74))
tailgate = take(tg_shrink, tg_tool)
# ---------- lökhárítók ----------
fb_tool = prism_zy(pz([(0,252),(126,252),(132,262),(140,300),(140,380),(0,380)]), -1.2, 1.2)
front_bumper = take(D(fb_tool, prism_zy(pz([(0,252),(400,252),(400,256),(0,256)]), -1.2, 1.2)), fb_tool)
rb_tool = prism_zy(pz([(980,251),(1100,251),(1100,380),(968,380),(968,300),(975,262)]), -1.2, 1.2)
rear_bumper = take(rb_tool)
sill_tool = prism_zy(pz([(300,333),(800,333),(800,380),(300,380)]), -1.2, 1.2)
sill = take(sill_tool)

# ---------- ablakok ----------
def window_cut(src, poly_tool, ring_tool):
    g = I(src, poly_tool); rest = D(src, ring_tool); ring = D(I(src, ring_tool), poly_tool)
    return g, ring, rest
RUB = 0.011
W_FD = pz([(432,167),(632,167),(632,53),(533,51),(428,127)])
W_RD = pz([(656,166),(786,166),(786,54),(656,54)])
DIV  = pz([(786,166),(800,166),(800,54),(786,54)])
W_RV = pz([(800,166),(867,166),(845,54),(800,54)])
W_Q  = pz([(893,163),(1008,159),(927,56),(893,56)])
for nm, (part, poly, s) in list(doors.items()):
    xs = xr(s, 0.3, 1.2)
    wins = [W_FD] if 'hatso' not in nm else [W_RD, W_RV]
    glass_all, rubber_all = [], []
    rest = part
    for wpoly in wins:
        g, ring, rest = window_cut(rest, prism_zy(wpoly, *xs), prism_zy(buf(wpoly, RUB), *xs))
        glass_all.append(g); rubber_all.append(ring)
    if 'hatso' in nm:
        dv = I(rest, prism_zy(DIV, *xs)); rest = D(rest, prism_zy(DIV, *xs)); rubber_all.append(dv)
    put(nm, rest, 'paint'); put(nm, U(*rubber_all), 'black')
    put(f'{nm}__{nm}_uveg', U(*glass_all), 'glass')
# szélvédő
ws_band = prism_zy([(Z(304), Y(150)), (Z(316), Y(128)), (Z(497), Y(27)), (Z(503), Y(30)), (Z(503), Y(260)), (Z(304), Y(260))], -1.2, 1.2)
ws_band = D(ws_band, box(-2, 2, -1, 0.925, -3, 3))
def ws_plan(d):
    zs = np.linspace(Z_COWL-0.05, Z_ROOF_F+0.05, 40); R_ = []
    for z in zs:
        kx, _ = corner_k(z)
        x = XA(z) - 0.018                                   # az oszlop ~6 cm marad
        r = float(np.clip((z - (Z_ROOF_F-0.10)) / 0.15, 0, 1))
        x -= 0.06 * r * r                                   # lekerekített felső sarok
        rb = float(np.clip((Z_COWL + 0.06 - z) / 0.11, 0, 1))
        x -= 0.03 * rb * rb                                 # alsó sarok: ne fusson rá a sárvédő vállára
        R_.append((x - d, z))
    return R_ + [(-x, z) for x, z in reversed(R_)]
ws_tool = I(prism_xz(ws_plan(0), 0.8, 1.6), ws_band)
ws_ring = I(prism_xz(ws_plan(-RUB*1.5), 0.8, 1.6), ws_band)
g, ring, shell = window_cut(shell, ws_tool, ws_ring)
put('szelvedo__szelvedo_uveg', g, 'glass'); put('szelvedo__szelvedo_keret', ring, 'black')
# hátsó üveg (a csomagtérajtón)
rg_band = prism_zy(pz([(941,40),(1100,40),(1100,158),(941,158)]), -1.2, 1.2)
def rg_plan(d): return [(-0.50+d, Z(930)), (0.50-d, Z(930)), (0.615-d, 1.64), (0.615-d, ZR+0.3), (-0.615+d, ZR+0.3), (-0.615+d, 1.64)]
rg_tool = I(prism_xz(rg_plan(0.0), BELT(Z(1012))+0.018, 1.6), rg_band)
rg_ring = I(prism_xz(rg_plan(-RUB*1.6), BELT(Z(1012))+0.0, 1.6), rg_band)
g, ring, tailgate = window_cut(tailgate, rg_tool, rg_ring)
put('csomagtarto_ajto__csomagtarto_uveg', g, 'glass'); put('csomagtarto_ajto__uveg_keret', ring, 'black')
# hátsó oldalsó fix ablak (negyedüveg)
for s in (1, -1):
    xs = xr(s, 0.45, 1.2)
    g, ring, shell = window_cut(shell, prism_zy(W_Q, *xs), prism_zy(buf(W_Q, RUB*1.3), *xs))
    put('karosszeria__negyedveg', g, 'glass'); put('karosszeria__negyedveg_keret', ring, 'black')

# ---------- lámpák, rács ----------
def deco_from(src_name, tool, name, mat):
    """a megadott darabból (héj/ajtó/…) kivágja a tool részt más anyaggal"""
    global shell, tailgate
    src = shell if src_name == 'shell' else tailgate
    part = I(src, tool); rest = D(src, tool)
    if src_name == 'shell': shell = rest
    else: tailgate = rest
    put(name, part, mat)
# fényszóró: széles, lekerekített, felső éle a motorháztető vonala, kint befordul a sarokra
_hl = [(0.262, 0.604), (0.50, 0.606), (0.655, 0.613), (0.715, 0.627), (0.748, 0.648), (0.762, 0.676), (0.758, 0.712)]
_hl += [(x, HOOD_EDGE(x) - 0.007) for x in np.linspace(0.745, 0.262, 14)]
HL = list(Polygon(_hl).buffer(-0.012, join_style=1).buffer(0.012, join_style=1).simplify(0.0008).exterior.coords)[:-1]
for s, side in ((1, 'jobb'), (-1, 'bal')):
    deco_from('shell', prism_xy(mirror_poly(HL, s), ZF-0.1, ZF+0.20), 'fenyszoro__fenyszoro_uveg', 'lens')
    # oldalsó irányjelző a sárvédőn
    rep = prism_zy(pz([(290,226),(306,226),(306,234),(290,234)]), *xr(s, 0.6, 1.1))
    deco_from('shell', rep, 'fenyszoro__oldal_index', 'amber')
    # hátsó lámpa: piros felső, víztiszta alsó sáv, oldalra is átfordul
    RL_R = [(0.405, 0.672), (0.80, 0.672), (0.80, 0.733), (0.405, 0.733)]
    RL_W = [(0.405, 0.612), (0.80, 0.612), (0.80, 0.672), (0.405, 0.672)]
    deco_from('shell', prism_xy(mirror_poly(RL_R, s), ZR-0.16, ZR+0.2), 'hatso_lampa__hatso_lampa_piros', 'red')
    deco_from('shell', prism_xy(mirror_poly(RL_W, s), ZR-0.16, ZR+0.2), 'hatso_lampa__hatso_lampa_feher', 'lamp_white')
# fekete panel a lámpák között (a csomagtérajtón)
deco_from('tg', prism_xy([(-0.41, 0.605), (0.41, 0.605), (0.41, 0.733), (-0.41, 0.733)], ZR-0.3, ZR+0.2), 'csomagtarto_ajto__fekete_panel', 'trim')
# hűtőrács: egy trapéz nyílás fekete kerettel, méhsejt rács (textúra), krómléc, S embléma
GR = list(Polygon([(-0.216, 0.703), (0.216, 0.703), (0.199, 0.611), (-0.199, 0.611)]).buffer(-0.014, join_style=1).buffer(0.014, join_style=1).exterior.coords)[:-1]
GR_FR = list(Polygon(GR).buffer(0.011, join_style=1).exterior.coords)[:-1]
deco_from('shell', prism_xy(GR, ZF-0.1, ZF+0.25), 'racs__halo', 'black')
pieces['racs__halo'][-1][0].apply_translation([0, 0, 0.018])
deco_from('shell', prism_xy(GR_FR, ZF-0.1, ZF+0.25), 'racs__keret', 'black')
put('karosszeria', shell, 'paint')
put('motorhaztet', hood, 'paint')
put('csomagtarto_ajto', tailgate, 'paint')
put('lokharito_elso', front_bumper, 'bumper')
put('lokharito_hatso', rear_bumper, 'bumper')
put('karosszeria__kuszob', sill, 'sill')

# ---------- felület-kereső (sugárvetés) ----------
def surf(origin, direction):
    loc, _, _ = outer.ray.intersects_location([origin], [direction])
    if len(loc) == 0: return None
    o = np.array(origin); d = np.array(direction)
    return loc[np.argmin(((loc - o) * d).sum(1))]
def side_x(z, y): return surf([2.0, y, z], [-1, 0, 0])[0]
def rear_z(x, y): return surf([x, y, 3.0], [0, 0, -1])[2]
def front_z(x, y): return surf([x, y, -3.0], [0, 0, 1])[2]
def top_y(x, z): return surf([x, 3.0, z], [0, -1, 0])[1]
for a, b in ((-0.196, -0.040), (0.040, 0.196)):     # krómléc a rács felső harmadában, középen az embléma
    yy = 0.672; zf = front_z((a+b)/2, yy)
    put('racs__lec', box(a, b, yy-0.0045, yy+0.0045, zf+0.002, zf+0.014), 'chrome')

# ---------- apró részek ----------
FONT_PATH = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def ellipsoid(c, r, sub=3):
    e = trimesh.creation.icosphere(subdivisions=sub); e.apply_scale(r); e.apply_translation(c); return e
SKIN = D(loft(-0.004), outer)
for s, side in ((1, 'jobb'), (-1, 'bal')):
    # kilincsek (fekete, enyhén kiálló)
    for nm, cx in ((f'ajto_{side}', 593), (f'ajto_hatso_{side}', 838)):
        z, y = Z(cx), Y(214); x = side_x(z, y)
        put(f'{nm}__kilincs', box(*xr(s, x-0.012, x+0.012), y-0.031, y+0.031, z-0.068, z+0.068), 'black')
    # tükör: háromszög tőelem (a felületre simuló fekete lap) + ovális ház
    zt, yt_ = Z(402), Y(160); xt = side_x(zt, yt_)
    sail = I(SKIN, prism_zy(pz([(366,171),(434,171),(431,126),(426,126)]), *xr(s, 0.3, 1.2)))
    put(f'ajto_{side}__tukor_to', sail, 'black')
    hous = ellipsoid([s*(xt+0.105), Y(152), Z(410)], [0.095, 0.058, 0.045])
    put(f'ajto_{side}__tukor', U(hous, box(*xr(s, xt-0.01, xt+0.03), Y(160), Y(146), Z(400), Z(420))), 'black')
    # tanksapka (csak a bal hátsó oldalon): rés-keret
    if side == 'bal':
        z0, z1, y0, y1 = Z(950), Z(988), Y(232), Y(203)
        x = side_x((z0+z1)/2, (y0+y1)/2)
        ringb = D(box(-x-0.02, -x+0.02, y0-0.004, y1+0.004, z0-0.004, z1+0.004), box(-x-0.03, -x+0.03, y0, y1, z0, z1))
        put('karosszeria__tanksapka_res', I(ringb, outer), 'trim')
# ablaktörlők
for x0, x1 in ((-0.60, -0.05), (-0.02, 0.50)):
    wpr = box(x0, x1, -0.008, 0.008, -0.01, 0.01)
    yy = top_y((x0+x1)/2, Z_COWL+0.035) + 0.012
    wpr.apply_translation([0, yy, Z_COWL+0.035]); put('ablaktorlok', wpr, 'black')
# hátsó ablaktörlő (a csomagtérajtón)
rw = box(-0.36, 0.0, -0.007, 0.007, -0.008, 0.008)
zz = rear_z(-0.15, Y(150)); rw.apply_transform(trimesh.transformations.rotation_matrix(np.radians(-34), [1, 0, 0]))
rw.apply_translation([0.10, Y(150), zz+0.012]); put('csomagtarto_ajto__ablaktorlo', rw, 'black')
# antenna (tető eleje, bal oldal)
ant = trimesh.creation.cylinder(radius=0.0025, height=0.42, sections=8)
ant.apply_transform(trimesh.transformations.rotation_matrix(np.radians(-55), [1, 0, 0]))
ya = top_y(-0.42, Z(520)); ant.apply_translation([-0.42, ya + 0.172, Z(520) + 0.120])
put('karosszeria__antenna', U(ant, ellipsoid([-0.42, ya, Z(520)], [0.02, 0.012, 0.03], 2)), 'black')
# Suzuki "S" embléma: két egymásba fordított Z-szerű krómlap (egyszerűsített)
yE = 0.712; zE = front_z(0.0, yE) - 0.004
from shapely.geometry import LineString
S_line = LineString([(0.040, 0.021), (-0.016, 0.021), (-0.038, 0.009), (0.038, -0.009), (0.016, -0.021), (-0.040, -0.021)])
outer_p = S_line.buffer(0.0062, cap_style=2, join_style=2)
cxp, cyp = 0.0, 0.0
emb = prism_xy([(x - cxp, y - cyp + yE) for x, y in outer_p.exterior.coords[:-1]], zE-0.004, zE+0.010)
put('racs__embléma', emb, 'chrome')

# ---------- feliratok (textúrás matricák) ----------
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def text_decal(name, text, sub, cx, cy, h, z_surface, tex_w=512, tex_h=96):
    img = Image.new('RGBA', (tex_w, tex_h), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONT, 64); d.text((8, 10), text, font=f, fill=(225, 228, 232, 255))
    if sub:
        f2 = ImageFont.truetype(FONT, 34); w0 = d.textlength(text, font=f)
        d.text((8 + w0 - d.textlength(sub, font=f2), 66), sub, font=f2, fill=(225, 228, 232, 255))
    bbox = img.getbbox(); img = img.crop(bbox)
    asp = img.width / img.height; w = h * asp
    V = np.array([[cx - w/2, cy - h/2, z_surface], [cx + w/2, cy - h/2, z_surface], [cx + w/2, cy + h/2, z_surface], [cx - w/2, cy + h/2, z_surface]])
    F = np.array([[0, 2, 1], [0, 3, 2]])   # hátrafelé (+z) néző lap
    uv = np.array([[0, 0], [1, 0], [1, 1], [0, 1]], float)
    mat = PBRMaterial(name='felirat_' + name, baseColorTexture=img, metallicFactor=0.9, roughnessFactor=0.25,
                      alphaMode='MASK', alphaCutoff=0.5, doubleSided=True)
    m = trimesh.Trimesh(V, F, process=False); m.visual = trimesh.visual.TextureVisuals(uv=uv, material=mat)
    return m
yb1 = 0.775
z1 = rear_z(-0.30, yb1) + 0.003
decals = {'karosszeria__felirat_suzuki': text_decal('suzuki', 'SUZUKI', None, -0.585, yb1-0.01, 0.024, rear_z(-0.585, yb1-0.01) + 0.003)}
z2 = rear_z(-0.29, yb1 + 0.005) + 0.003
decals['csomagtarto_ajto__felirat_swift'] = text_decal('swift', 'SWIFT', 'GL', 0.36, yb1 + 0.006, 0.042, rear_z(0.36, yb1+0.006) + 0.003)

# ---------- első S embléma (textúra) ----------
def emblem_tex():
    img = Image.new('RGBA', (256, 256), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 230)
    d.text((128, 128), 'S', font=f, fill=(225, 228, 232, 255), anchor='mm')
    return img.transform(img.size, Image.AFFINE, (1, 0.18, -22, 0, 1, 0))
em_img = emblem_tex()
em_mat = PBRMaterial(name='embléma', baseColorTexture=em_img, metallicFactor=1.0, roughnessFactor=0.15, alphaMode='MASK', alphaCutoff=0.5, doubleSided=True)
_ze = front_z(0.0, 0.660) + 0.001
_V = np.array([[-0.033, 0.628, _ze], [0.033, 0.628, _ze], [0.033, 0.696, _ze], [-0.033, 0.696, _ze]])
_em = trimesh.Trimesh(_V, np.array([[0, 2, 1], [0, 3, 2]]), process=False)
_em.visual = trimesh.visual.TextureVisuals(uv=np.array([[1, 0], [0, 0], [0, 1], [1, 1]], float), material=em_mat)
decals['racs__embléma'] = _em
pieces.pop('racs__embléma', None)

# ---------- beltér ----------
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'interior.py'), encoding='utf-8').read())

# ---------- fényszóró: textúrázott lámpabúra (króm reflektor, izzó, bordázat) ----------
def headlamp_tex():
    W_, H_ = 640, 200
    yy, xx = np.mgrid[0:H_, 0:W_].astype(float)
    px = np.zeros((H_, W_, 3))
    px[:] = (196 + 34 * (1 - yy / H_))[..., None]                     # króm háttér, felül világosabb
    px += (np.sin(yy / 2.2) * 5)[..., None]                            # vízszintes búra-bordázat (finom)
    def bowl(cx_, cy_, rx, ry, depth):
        d_ = np.sqrt(((xx - cx_) / rx) ** 2 + ((yy - cy_) / ry) ** 2)
        m_ = d_ < 1
        px[m_] -= (depth * (1 - d_[m_]) ** 0.6)[..., None]              # mélyülő reflektor-tál
        px[m_] += (np.cos(np.arctan2(yy - cy_, xx - cx_) * 8)[m_] * 7)[..., None]   # fazettás
        rim = (d_ > 0.96) & (d_ < 1.0); px[rim] -= 10
        b = np.sqrt((xx - cx_) ** 2 + (yy - cy_) ** 2)
        px[b < 15] = 120; px[b < 9] = 250                               # izzósapka
    bowl(230, 104, 175, 92, 32)        # tompított fényszóró (nagy, belső rész)
    bowl(500, 100, 70, 70, 30)         # távolsági (kisebb, kerek)
    amb = xx > 585                      # irányjelző a külső végén: halvány borostyán
    px[amb] = px[amb] * np.array([1.0, 0.86, 0.62])
    edge = (yy < 6) | (yy > H_ - 7) | (xx < 7) | (xx > W_ - 5)            # sötét ház-perem
    px[edge] *= 0.55
    return Image.fromarray(np.clip(px, 0, 255).astype('uint8'))
_hl_mat = PBRMaterial(name='fenyszoro_bura', baseColorTexture=headlamp_tex(), roughnessFactor=0.08, metallicFactor=0.45, doubleSided=True)
_hx0, _hx1 = 0.262, 0.762; _hy0, _hy1 = 0.604, 0.742
_lens = pieces.pop('fenyszoro__fenyszoro_uveg', [])
for _k, (_m, _mat) in enumerate(_lens):
    _m = trimesh.graph.smooth_shade(_m, angle=np.radians(38))
    _v = _m.vertices
    _u = np.clip((np.abs(_v[:, 0]) - _hx0) / (_hx1 - _hx0), 0, 1)
    _u = np.where(_v[:, 0] > 0, _u, _u)  # mindkét oldalon kifelé nő
    _w = np.clip((_v[:, 1] - _hy0) / (_hy1 - _hy0), 0, 1)  # (v=0 alul)
    _m.visual = trimesh.visual.TextureVisuals(uv=np.c_[_u, _w], material=_hl_mat)
    textured[f'fenyszoro__fenyszoro_bura_{_k}'] = _m

# ---------- hűtőrács: méhsejt textúra ----------
def honeycomb_tex():
    W_, H_ = 512, 128
    img = Image.new('RGB', (W_, H_), (8, 8, 9)); d = ImageDraw.Draw(img)
    r = 7.0
    for j in range(-1, int(H_ / (r * 1.5)) + 2):
        for i in range(-1, int(W_ / (r * 1.732)) + 2):
            cx_ = i * r * 1.732 + (j % 2) * r * 0.866; cy_ = j * r * 1.5
            hexp = [(cx_ + r * 0.9 * np.cos(np.radians(30 + 60 * k)), cy_ + r * 0.9 * np.sin(np.radians(30 + 60 * k))) for k in range(6)]
            d.polygon(hexp, fill=(26, 27, 30), outline=(48, 49, 53))
    return img
_hc_mat = PBRMaterial(name='racs_halo', baseColorTexture=honeycomb_tex(), roughnessFactor=0.55, metallicFactor=0.0, doubleSided=True)
for _k, (_m, _mat) in enumerate(pieces.pop('racs__halo', [])):
    _v = _m.vertices
    _m.visual = trimesh.visual.TextureVisuals(uv=np.c_[(_v[:, 0] + 0.22) / 0.44, (_v[:, 1] - 0.61) / 0.11], material=_hc_mat)
    textured[f'racs__halo_{_k}'] = _m

# ---------- régi modell: belső tér, motor, kerekek ----------
old = trimesh.load(SRC)
DROP = ('karosszeria', 'sarvedo', 'motorhaztet', 'ajto_', 'szelvedo', 'csomagtarto_ajto', 'fenyszoro', 'racs',
        'hatso_lampa', 'lokharito', 'kerekiv', 'tukor', 'ablaktorlok')
FRONT = ('kerek_elso', 'elso_', 'motor', 'huto', 'akkumulator', 'legszuro', 'mosoviz', 'gyujtas', 'valto', 'kormanymu', 'fek')
REAR = ('kerek_hatso', 'hatso_felfuggesztes', 'tank')
CABIN = ('pedalok',)
DROP = DROP + ('padlolemez', 'ules', 'kezifek', 'valto_kar', 'muszerfal', 'belso_tukor')
scene = trimesh.Scene(); mats = {}
for nm in old.graph.nodes_geometry:
    T, gname = old.graph[nm]; base = nm.split('__')[0]
    if base.startswith(DROP) and not base.startswith('kerek_'): continue
    if base == 'kormany' or base.startswith('kormany__'): continue
    g = old.geometry[gname].copy(); g.apply_transform(T)
    m = getattr(g.visual, 'material', None)
    if m is not None and getattr(m, 'name', None): mats[m.name] = m
    dz, dy = 0.0, 0.0
    if base.startswith(CABIN): dz = -0.19
    elif base.startswith(FRONT): dz = -0.05
    elif base.startswith(REAR): dz = 0.05
    if base.startswith('kerek_'): dy = WY - 0.275
    if base == 'rendszam_elso': dz = front_z(0, 0.44) - 0.012 - (-1.855); dy = 0.44 - 0.44
    if base == 'rendszam_hatso': dz = rear_z(0, 0.45) + 0.012 - 1.895; dy = 0.45 - 0.50
    g.apply_translation([0, dy, dz])
    scene.add_geometry(g, node_name=nm, geom_name=nm)

def pbr(name, rgba, rough, metal, blend=False):
    return PBRMaterial(name=name, baseColorFactor=rgba, roughnessFactor=rough, metallicFactor=metal,
                       alphaMode='BLEND' if blend else 'OPAQUE', doubleSided=True)
M = {
    'paint':  pbr('paint', [0.92, 0.925, 0.915, 1.0], 0.30, 0.0),
    'black':  pbr('black', [0.018, 0.018, 0.02, 1.0], 0.6, 0.0),
    'trim':   pbr('trim', [0.035, 0.036, 0.04, 1.0], 0.75, 0.0),
    'bumper': pbr('bumper', [0.03, 0.03, 0.033, 1.0], 0.72, 0.0),
    'sill':   pbr('sill', [0.12, 0.12, 0.13, 1.0], 0.8, 0.0),
    'glass':  pbr('glass', [0.16, 0.20, 0.22, 0.45], 0.04, 0.0, True),
    'lens':   pbr('lens', [0.80, 0.86, 0.92, 0.30], 0.03, 0.0, True),
    'reflector': pbr('reflector', [0.80, 0.81, 0.83, 1.0], 0.12, 1.0),
    'lamp_white': pbr('lamp_white', [0.86, 0.86, 0.86, 1.0], 0.1, 0.2),
    'amber':  pbr('amber', [1.0, 0.50, 0.05, 1.0], 0.15, 0.0),
    'red':    pbr('red', [0.62, 0.02, 0.03, 1.0], 0.15, 0.0),
    'chrome': pbr('chrome', [0.86, 0.87, 0.89, 1.0], 0.15, 1.0),
    'doorinner': pbr('ajto_belso', [0.55, 0.555, 0.56, 1.0], 0.8, 0.0),
    'inner':  pbr('belso_burkolat', [0.13, 0.135, 0.145, 1.0], 0.9, 0.0),
    'headliner': pbr('kárpit_teto', [0.56, 0.565, 0.57, 1.0], 0.95, 0.0),
}
M['headliner'].emissiveFactor = [0.10, 0.10, 0.10]   # lefelé néző lap: ne barnuljon be a környezeti fénytől
from trimesh.proximity import signed_distance
def split_inner(mesh):
    """A héj belső (utastér felőli) lapjait külön anyagra teszi."""
    sd = signed_distance(outer, mesh.vertices)      # >0: a külső felület alatt
    vin = sd > 0.008
    deep = vin[mesh.faces].all(axis=1)
    # a vágási falak (rések, ablakperemek) ne kapjanak belső anyagot: csak azok a lapok,
    # amelyek normálisa mentén haladva mélyebbre jutunk a karosszériában (befelé néznek)
    c = mesh.triangles_center
    sd0 = signed_distance(outer, c); sd1 = signed_distance(outer, c + mesh.face_normals * 0.015)
    facing_in = (sd1 - sd0) > 0.006
    return deep & facing_in
cnt = 0
for nm, parts in pieces.items():
    for k, (mesh, mat) in enumerate(parts):
        if not ok(mesh): continue
        mesh = mesh.copy()
        groups = [(mesh, mat)]
        if mat == 'paint':
            inn = split_inner(mesh)
            if inn.any() and (~inn).any():
                c = mesh.triangles_center
                hi = inn & (c[:, 1] > BELT(0.0))
                lo = inn & ~hi
                groups = [(mesh.submesh([np.where(~inn)[0]], append=True), 'paint')]
                door = nm.startswith('ajto_')
                if hi.any(): groups.append((mesh.submesh([np.where(hi)[0]], append=True), 'doorinner' if door else 'headliner'))
                if lo.any(): groups.append((mesh.submesh([np.where(lo)[0]], append=True), 'doorinner' if door else 'inner'))
        for j, (gm, gmat) in enumerate(groups):
            gm = trimesh.graph.smooth_shade(gm, angle=np.radians(38))
            gm.visual = trimesh.visual.TextureVisuals(material=M[gmat])
            idx = k * 10 + j
            node = nm if idx == 0 else (f'{nm}__{gmat}_{idx}' if '__' not in nm else f'{nm}_{gmat}_{idx}')
            scene.add_geometry(gm, node_name=node, geom_name=node); cnt += 1
for nm, m in list(decals.items()) + list(textured.items()):
    scene.add_geometry(m, node_name=nm, geom_name=nm)
scene.export(OUT, include_normals=True)
print('kész', OUT, 'hossz %.3f' % (ZR - ZF), 'tető %.3f' % (TOP(0.3) + CROWN(0.3)), 'öv %.3f' % BELT(0),
      'motorháztető hátul z %.3f' % Z_COWL, 'részek', cnt)

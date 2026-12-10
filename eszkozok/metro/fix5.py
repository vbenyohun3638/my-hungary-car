# --- v5: padlólemez kerékkivágással, robusztus csomagtér/oldalkárpit, hátfal, hátrébb döntött háttámlák
from shapely.geometry import Point as _Pt

# 1) padlólemez: ne menjen át a hátsó kerekeken (fekete csík)
del sk['karosszeria__padlolemez_nincsarnyek']
sk['karosszeria__padlolemez_nincsarnyek'] = boxm([1.06, 0.015, 2.42], [0, 0.232, 0.40], UNDER)
for sx in (-1, 1):
    s = 'bal' if sx < 0 else 'jobb'
    sk['karosszeria__padlolemez_%s_e_nincsarnyek' % s] = boxm([0.235, 0.015, 1.60], [sx * 0.6475, 0.232, -0.01], UNDER)

ALL5 = [m for v in parts.values() for m in v]
I5 = isect(ALL5)

def hidden_mask(V, sx=None):
    """True, ha a pont kívülről nézve a karosszéria mögött van (oldalról és hátulról is)."""
    ok = np.ones(len(V), bool)
    dirs = []
    if sx is None:
        dirs = [(-1, 0), (1, 0)]
    else:
        dirs = [(sx, 0)]
    for s, _ in dirs:
        O = V.copy(); O[:, 0] = s * 2.5; D = np.zeros_like(O); D[:, 0] = -s
        locs, ri, _ = I5.intersects_location(O, D, multiple_hits=False)
        hx = np.full(len(V), np.nan); hx[ri] = locs[:, 0]
        good = ~np.isnan(hx) & (s * hx >= s * V[:, 0] + 0.004)
        ok &= good | (np.abs(V[:, 0]) < 0.45)
    O = V.copy(); O[:, 2] = 3.0; D = np.zeros_like(O); D[:, 2] = -1
    locs, ri, _ = I5.intersects_location(O, D, multiple_hits=False)
    hz = np.full(len(V), np.nan); hz[ri] = locs[:, 2]
    ok &= ~np.isnan(hz) & (hz >= V[:, 2] + 0.004)
    return ok

def keep_hidden(tm, sx=None):
    ok = hidden_mask(tm.vertices, sx)
    fm = ok[tm.faces].all(axis=1)
    tm.update_faces(fm); tm.remove_unreferenced_vertices()
    return tm

def side_panel5(poly_zy, sx, off, material, uv=False, size=0.015):
    v2, f = poly_mesh(poly_zy, size)
    n = len(v2); O = np.zeros((n, 3)); O[:, 2] = v2[:, 0]; O[:, 1] = v2[:, 1]
    D = np.zeros((n, 3)); D[:, 0] = sx
    locs, ri, _ = I5.intersects_location(O, D, multiple_hits=False)
    h = np.full(n, np.nan); h[ri] = locs[:, 0]
    bad = np.isnan(h) | (np.abs(h) < 0.55) | (np.abs(h) > 0.84)
    h[bad] = sx * 0.6
    P = O.copy(); P[:, 0] = h - sx * off
    tm = trimesh.Trimesh(P, f, process=False)
    tm.update_faces(~bad[f].any(axis=1))
    if (tm.face_normals[:, 0] * (-sx)).mean() < 0: tm.invert()
    if uv:
        tm.visual = trimesh.visual.TextureVisuals(uv=np.c_[v2[:, 0] * 2.5, v2[:, 1] * 2.5], material=material)
    else:
        tm.visual = trimesh.visual.TextureVisuals(material=material)
    tm.remove_unreferenced_vertices()
    return keep_hidden(tm, sx)

arch = _Pt(1.168, 0.292).buffer(0.383, resolution=64)
cab5 = cab.difference(arch)
trunk5 = trunk.difference(arch).intersection(Polygon([(1.10, 0.25), (1.56, 0.25), (1.56, 0.90), (1.10, 0.90)]))
insert5 = insert.intersection(cab5.buffer(-0.03))
for sx in (-1, 1):
    side = 'bal' if sx < 0 else 'jobb'
    sk['belso__oldalkarpit_%s' % side] = side_panel5(cab5, sx, 0.03, GREY)
    sk['belso__oldalkarpit_szovet_%s' % side] = side_panel5(insert5, sx, 0.036, fabric, uv=True)
    sk['belso__csomagter_oldal_%s' % side] = side_panel5(trunk5, sx, 0.03, GREY)

# 3) csomagtér-hátfal: ahol a sugár nem talál, a sor legkisebb szélességét kapja, és ami kilátszana, levágjuk
def clamp_grid5(xs, ys, z, material, off=0.015):
    GX, GY = np.meshgrid(xs, ys); P = np.c_[GX.ravel(), GY.ravel(), np.full(GX.size, z)]
    O = P.copy(); O[:, 0] = 0; D = np.zeros_like(O); D[:, 0] = np.sign(P[:, 0]) + (P[:, 0] == 0)
    locs, ri, _ = I5.intersects_location(O, D, multiple_hits=False)
    lim = np.full(len(P), np.nan)
    if len(ri): lim[ri] = np.abs(locs[:, 0]) - off
    nx = len(xs)
    L = lim.reshape(len(ys), nx)
    for j in range(len(ys)):
        row = L[j]; m = np.nanmin(row) if np.isfinite(row).any() else 0.5
        row[np.isnan(row)] = m
    lim = L.ravel()
    P[:, 0] = np.sign(P[:, 0]) * np.minimum(np.abs(P[:, 0]), lim)
    F = []
    for j in range(len(ys) - 1):
        for i in range(nx - 1):
            q = j * nx + i; F += [[q, q + 1, q + nx + 1], [q, q + nx + 1, q + nx]]
    tm = trimesh.Trimesh(P, np.array(F), process=False)
    tm.visual = trimesh.visual.TextureVisuals(material=material)
    return keep_hidden(tm)
sk['belso__csomagter_hatfal'] = clamp_grid5(np.linspace(-0.82, 0.82, 42), np.linspace(0.30, 0.76, 12), 1.585, GREY)

# 4) háttámlák hátrébb döntése (eddig előre dőltek)
def recline(keys, zy_hinge, ang_deg, y0, band, zmin):
    zh, yh = zy_hinge; t = np.radians(ang_deg)
    for k in keys:
        m = sk[k]; v = m.vertices.copy()
        w = np.clip((v[:, 1] - y0) / band, 0, 1) * (v[:, 2] > zmin)
        a = t * w
        dz = v[:, 2] - zh; dy = v[:, 1] - yh
        v[:, 2] = zh + dz * np.cos(a) + dy * np.sin(a)
        v[:, 1] = yh - dz * np.sin(a) + dy * np.cos(a)
        m.vertices = v
for s in ('bal', 'jobb'):
    recline(['belso__ules_%s_szovet' % s, 'belso__ules_%s_oldal' % s, 'belso__ules_%s_fejtamla' % s,
             'belso__ules_%s_fejtamla_szar' % s], (0.38, 0.52), 24, 0.52, 0.07, 0.12)
recline(['belso__hatso_ules', 'belso__hatso_ules_hat'], (1.10, 0.52), 19, 0.53, 0.07, 0.80)
print('fix5 kész')
# hátsó kerékjárat-dob: fekete, és ne lógjon ki a sárvédő élén
for s in ('bal', 'jobb'):
    k = 'karosszeria__kerekjarat_hatso_%s' % s
    if k in sk:
        m = sk[k]; v = m.vertices.copy()
        v[:, 0] = np.sign(v[:, 0]) * np.minimum(np.abs(v[:, 0]), 0.745); m.vertices = v
# v6: tűzfal ne lógjon ki a szélvédő alsó sarkainál
sk['belso__tuzfal_uj'] = clamp_grid5(np.linspace(-0.82, 0.82, 42), np.linspace(0.24, 0.93, 18), -0.775, DARK)
# v6: a műszerfal teteje hiányzott (z -0.88..-0.64 között felülről át lehetett látni) -> fedőlap
DASHTOP = mat('muszerfal_teto', (149, 151, 152), 0.75, 0.0, True)
xs = np.linspace(-0.80, 0.80, 81); zs = np.linspace(-0.90, -0.645, 18)
GX, GZ = np.meshgrid(xs, zs)
P = np.c_[GX.ravel(), np.full(GX.size, 0.925), GZ.ravel()]
O = P.copy(); O[:, 1] = 0.6; D = np.zeros_like(O); D[:, 1] = 1
IG = isect(parts['karosszeria__uveg'])
locs, ri, _ = IG.intersects_location(O, D, multiple_hits=False)
gl = np.full(len(P), np.nan)
if len(ri): gl[ri] = locs[:, 1]
locs, ri, _ = I5.intersects_location(O, D, multiple_hits=False)
first = np.full(len(P), np.nan)
if len(ri): first[ri] = locs[:, 1]
okg = ~np.isnan(gl) & (np.abs(first - gl) < 0.003) & (gl > 0.86)
okb = ~okg & ~np.isnan(first) & (first > 0.95) & (np.abs(P[:, 0]) > 0.6)
P[:, 1] = np.where(okg, np.minimum(0.925, gl - 0.02), np.where(okb, np.minimum(0.925, first - 0.015), 0.925))
okg = okg | okb
O = P.copy(); O[:, 0] = 0; D = np.zeros_like(O); D[:, 0] = np.sign(P[:, 0]) + (P[:, 0] == 0)
locs, ri, _ = I5.intersects_location(O, D, multiple_hits=False)
lim = np.full(len(P), np.nan)
if len(ri): lim[ri] = np.abs(locs[:, 0]) - 0.015
nx = len(xs); L = lim.reshape(len(zs), nx)
for j in range(len(zs)):
    row = L[j]; row[np.isnan(row)] = np.nanmin(row) if np.isfinite(row).any() else 0.7
P[:, 0] = np.sign(P[:, 0]) * np.minimum(np.abs(P[:, 0]), L.ravel())
F = []
for j in range(len(zs) - 1):
    for i in range(nx - 1):
        q = j * nx + i; F += [[q, q + nx + 1, q + 1], [q, q + nx, q + nx + 1]]
dt = trimesh.Trimesh(P, np.array(F), process=False)
if dt.face_normals[:, 1].mean() < 0: dt.invert()
dt.update_faces(okg[np.array(F)].all(axis=1)); dt.remove_unreferenced_vertices()
dt.visual = trimesh.visual.TextureVisuals(material=DASHTOP)
sk['belso__muszerfal_teto'] = keep_hidden(dt)
print('műszerfal-tető', dt.bounds.round(3).tolist(), len(dt.faces))
# v7: a műszerek mutatói a játékban mozognak, ezért a textúráról lekerül a festett mutató
import re as _re
_src = open('/mnt/project-files/programok/gameszko/my-hungary-car/eszkozok/interior.py').read()
_fn = _re.search(r'def dial_tex\(\):.*?return img\n', _src, _re.S).group(0)
_fn = _fn.replace("        d.line([cx, cy, cx+r*0.75*np.cos(a), cy-r*0.75*np.sin(a)], fill=(240, 90, 30), width=6)\n", "")
_fn = _fn.replace("        d.ellipse([cx-12, cy-12, cx+12, cy+12], fill=(30, 30, 30))\n", "")
from PIL import Image, ImageDraw, ImageFont
_ns = {'Image': Image, 'ImageDraw': ImageDraw, 'ImageFont': ImageFont, 'np': np}
exec(_fn, _ns)
_img = _ns['dial_tex']()
sk['belso__muszeregyseg'].visual.material.baseColorTexture = _img
_img.save('/tmp/dial_v7.png')

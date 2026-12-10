# Suzuki Swift (2. gen.) beltér – a gen2.py névterében fut (exec), a fotó alapján.
# Világosszürke műanyag műszerfal és ajtókárpit, sötétkék pöttyös szövet, fekete szőnyeg.
import numpy as np, trimesh
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from trimesh.visual.material import PBRMaterial
from shapely.geometry import Polygon, box as sbox
rng = np.random.default_rng(7)
R = trimesh.transformations.rotation_matrix

# ---------- textúrák ----------
def fabric_tex(n=512):
    img = Image.new('RGB', (n, n), (34, 36, 78)); px = np.asarray(img).astype(float)
    px += rng.normal(0, 7, px.shape)                       # szövet zaj
    img = Image.fromarray(np.clip(px, 0, 255).astype('uint8')); d = ImageDraw.Draw(img)
    cols = [(54, 150, 160), (64, 170, 175), (200, 80, 95), (120, 80, 190), (90, 100, 200), (150, 60, 150)]
    for _ in range(260):
        x, y = rng.uniform(0, n, 2); r = rng.uniform(4, 11); c = cols[rng.integers(len(cols))]
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d.ellipse([x+ox-r, y+oy-r*0.85, x+ox+r, y+oy+r*0.85], fill=c)
    for _ in range(60):   # csíkozott foltok
        x, y = rng.uniform(0, n, 2); c = cols[rng.integers(len(cols))]
        for k in range(4):
            d.line([x+k*5, y, x+k*5+8, y+14], fill=c, width=2)
    px = np.asarray(img).astype(float)
    px[::2, :, :] *= 0.93                                   # szövésminta
    px[:, ::2, :] *= 0.95
    return Image.fromarray(np.clip(px, 0, 255).astype('uint8'))
def plain_tex(rgb, noise, n=256, blur=0):
    px = np.ones((n, n, 3)) * np.array(rgb, float) + rng.normal(0, noise, (n, n, 1))
    img = Image.fromarray(np.clip(px, 0, 255).astype('uint8'))
    return img.filter(ImageFilter.GaussianBlur(blur)) if blur else img
def dial_tex():
    W_, H_ = 1024, 340
    img = Image.new('RGBA', (W_, H_), (12, 12, 14, 255)); d = ImageDraw.Draw(img)
    fB = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 30)
    fS = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 18)
    def gauge(cx, cy, r, vmax, step, label, sub=None, red=None):
        d.ellipse([cx-r, cy-r, cx+r, cy+r], fill=(8, 8, 10), outline=(70, 70, 75), width=3)
        a0, a1 = np.radians(225), np.radians(-45)
        n = int(vmax/step)
        for i in range(n*2+1):
            v = i*step/2; a = a0 + (a1-a0)*v/vmax; big = i % 2 == 0
            r0 = r*(0.80 if big else 0.86)
            col = (220, 40, 40) if red and v >= red else (235, 235, 235)
            d.line([cx+r0*np.cos(a), cy-r0*np.sin(a), cx+r*0.93*np.cos(a), cy-r*0.93*np.sin(a)], fill=col, width=4 if big else 2)
            if big:
                t = str(int(v)) ; tw = d.textlength(t, font=fS)
                d.text((cx+r*0.63*np.cos(a)-tw/2, cy-r*0.63*np.sin(a)-10), t, font=fS, fill=col)
        d.text((cx-d.textlength(label, font=fS)/2, cy+r*0.35), label, font=fS, fill=(200, 200, 200))
        a = a0 + (a1-a0)*0.02
        d.line([cx, cy, cx+r*0.75*np.cos(a), cy-r*0.75*np.sin(a)], fill=(240, 90, 30), width=6)
        d.ellipse([cx-12, cy-12, cx+12, cy+12], fill=(30, 30, 30))
    gauge(330, 175, 150, 180, 20, 'km/h')
    gauge(690, 175, 150, 8, 1, 'x1000/min', red=6.5)
    for i, (t, x) in enumerate((('F', 90), ('E', 90), ('H', 935), ('C', 935))):
        d.text((x-8, 70 if i % 2 == 0 else 245), t, font=fB, fill=(220, 220, 220))
    d.arc([40, 60, 170, 290], 120, 240, fill=(220, 220, 220), width=4)
    d.arc([860, 60, 990, 290], -60, 60, fill=(220, 220, 220), width=4)
    return img
def vent_tex():
    img = Image.new('RGB', (128, 64), (20, 20, 22)); d = ImageDraw.Draw(img)
    for y in range(4, 64, 10): d.rectangle([4, y, 124, y+4], fill=(55, 55, 58))
    return img
def speaker_tex():
    img = Image.new('RGB', (128, 128), (70, 72, 75)); d = ImageDraw.Draw(img)
    for y in range(6, 128, 9):
        for x in range(6 + (y//9 % 2)*4, 128, 9): d.ellipse([x-2, y-2, x+2, y+2], fill=(25, 25, 27))
    return img
def radio_tex():
    img = Image.new('RGB', (512, 128), (16, 16, 18)); d = ImageDraw.Draw(img)
    d.rectangle([150, 30, 360, 70], fill=(25, 45, 95)); f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 26)
    d.text((165, 34), '88.5 FM', font=f, fill=(120, 200, 255))
    for x in (40, 460): d.ellipse([x-26, 38, x+26, 90], fill=(45, 45, 48), outline=(90, 90, 95), width=3)
    for i in range(6): d.rectangle([150+i*36, 85, 178+i*36, 105], fill=(50, 50, 54))
    d.rectangle([100, 110, 410, 116], fill=(40, 40, 44))
    return img
def heater_tex():
    img = Image.new('RGB', (512, 128), (128, 130, 132)); d = ImageDraw.Draw(img)
    for x in (90, 256, 422):
        d.ellipse([x-45, 19, x+45, 109], fill=(70, 72, 75), outline=(40, 40, 42), width=3)
        d.rectangle([x-5, 22, x+5, 64], fill=(230, 230, 230))
    d.rectangle([80, 8, 100, 14], fill=(60, 110, 230)); d.rectangle([402, 8, 432, 14], fill=(220, 50, 40))
    return img

def tmat(name, img, rough=0.85, metal=0.0, alpha=False):
    return PBRMaterial(name=name, baseColorTexture=img, roughnessFactor=rough, metallicFactor=metal,
                       alphaMode='MASK' if alpha else 'OPAQUE', doubleSided=True)
TX = {
    'fabric': tmat('szovet_ules', fabric_tex(), 0.95),
    'fabric_door': tmat('szovet_ajto', fabric_tex(), 0.95),
    'navy': tmat('szovet_sotetkek', plain_tex((26, 28, 58), 6), 0.95),
    'carpet': tmat('szonyeg', plain_tex((22, 22, 24), 10, blur=0.6), 1.0),
    'dash': tmat('muszerfal_muanyag', plain_tex((150, 152, 153), 3), 0.75),
    'dash_dark': tmat('muszerfal_sotet', plain_tex((92, 94, 96), 3), 0.8),
    'dials': tmat('muszeregyseg', dial_tex(), 0.4),
    'vent': tmat('szellozo', vent_tex(), 0.7),
    'speaker': tmat('hangszoro', speaker_tex(), 0.8),
    'radio': tmat('radio', radio_tex(), 0.5),
    'heater': tmat('futes_panel', heater_tex(), 0.6),
}
def uv_box(mesh, scale=4.0):
    """doboz-vetítéses UV (minden lap a legjobban illeszkedő síkra)."""
    m = mesh.copy(); m.unmerge_vertices()
    n = m.face_normals; ax = np.abs(n).argmax(1)
    uv = np.zeros((len(m.vertices), 2))
    for f, a in enumerate(ax):
        vi = m.faces[f]; v = m.vertices[vi]
        if a == 0: uv[vi] = v[:, [2, 1]]
        elif a == 1: uv[vi] = v[:, [0, 2]]
        else: uv[vi] = v[:, [0, 1]]
    return m, uv * scale
textured = {}
def tput(name, mesh, key, scale=4.0, smooth=True):
    if not ok(mesh): return
    if smooth: mesh = trimesh.graph.smooth_shade(mesh, angle=np.radians(40))
    m, uv = uv_box(mesh, scale)
    m.visual = trimesh.visual.TextureVisuals(uv=uv, material=TX[key])
    k = name; i = 1
    while k in textured: k = f'{name}_{i}'; i += 1
    textured[k] = m
def quad(name, key, c, w, h, normal):
    """képes lap; normal: '+z','-z','+x','-x','+y'"""
    cx, cy, cz = c
    if normal in ('+z', '-z'):
        V = [[cx-w/2, cy-h/2, cz], [cx+w/2, cy-h/2, cz], [cx+w/2, cy+h/2, cz], [cx-w/2, cy+h/2, cz]]
        uv = [[0, 0], [1, 0], [1, 1], [0, 1]] if normal == '+z' else [[1, 0], [0, 0], [0, 1], [1, 1]]
    elif normal in ('+x', '-x'):
        V = [[cx, cy-h/2, cz+w/2], [cx, cy-h/2, cz-w/2], [cx, cy+h/2, cz-w/2], [cx, cy+h/2, cz+w/2]]
        uv = [[0, 0], [1, 0], [1, 1], [0, 1]] if normal == '+x' else [[1, 0], [0, 0], [0, 1], [1, 1]]
    m = trimesh.Trimesh(np.array(V, float), np.array([[0, 1, 2], [0, 2, 3]]), process=False)
    m.visual = trimesh.visual.TextureVisuals(uv=np.array(uv, float), material=TX[key])
    k = name; i = 1
    while k in textured: k = f'{name}_{i}'; i += 1
    textured[k] = m
    return m

def rbox(c, size, r=0.02, sub=1):
    """lekerekített doboz (8 gömb burka)"""
    sx, sy, sz = np.array(size)/2 - r
    sph = trimesh.creation.icosphere(subdivisions=sub, radius=r).vertices
    pts = np.vstack([sph + [dx*sx, dy*sy, dz*sz] for dx in (-1, 1) for dy in (-1, 1) for dz in (-1, 1)])
    m = trimesh.convex.convex_hull(pts); m.apply_translation(c); return m
def rot_about(m, ang, axis, pivot):
    m = m.copy(); m.apply_transform(R(np.radians(ang), axis, pivot)); return m
cabin = loft(0.034)            # a héj belső felülete: ehhez vágjuk a beltéri részeket
def clip(m): return I(m, cabin)

# ---------- padló, tűzfal, csomagtér ----------
floor = clip(box(-0.8, 0.8, 0.0, 0.255, -0.74, 1.20))
tunnel = rbox([0, 0.30, -0.15], [0.26, 0.14, 1.20], 0.05)
tput('belso__szonyeg', U(floor, tunnel), 'carpet', 3.0)
tput('belso__tuzfal', clip(box(-0.8, 0.8, 0.2, 0.86, -0.80, -0.72)), 'carpet', 3.0)
tput('belso__csomagter', clip(U(box(-0.8, 0.8, 0.0, 0.44, 1.18, 2.0), box(-0.8, 0.8, 0.0, 0.62, 1.20, 1.24))), 'carpet', 3.0)

# ---------- műszerfal (oldalnézeti profil, x-ben kihúzva, a belső héjhoz vágva) ----------
dash_prof = [(-0.90, 0.80), (-0.90, 0.97), (-0.80, 0.935), (-0.66, 0.925), (-0.58, 0.915), (-0.535, 0.89),
             (-0.515, 0.84), (-0.52, 0.70), (-0.56, 0.60), (-0.62, 0.52), (-0.74, 0.50), (-0.86, 0.52)]
dash = clip(prism_zy(dash_prof, -0.80, 0.80))
dash = D(dash, box(-0.545, -0.175, 0.795, 0.97, -0.60, -0.40))   # óracsoport mélyedése
tput('belso__muszerfal', dash, 'dash', 4.0)
# óracsoport: ernyő + műszerlap
bin_c = [-0.36, 0.935, -0.585]
hood_m = D(rbox(bin_c, [0.44, 0.11, 0.20], 0.045, 2), box(-0.56, -0.16, 0.80, 0.93, -0.50, -0.49+0.0))
hood_m = D(hood_m, rbox([-0.36, 0.875, -0.53], [0.38, 0.11, 0.16], 0.02))
tput('belso__orahaz', hood_m, 'dash', 4.0)
tput('belso__orafal', box(-0.55, -0.17, 0.79, 0.96, -0.63, -0.598), 'dash_dark', 4.0)
quad('belso__muszeregyseg', 'dials', [-0.36, 0.868, -0.596], 0.33, 0.11, '+z')
tput('belso__orakeret', D(box(-0.55, -0.17, 0.795, 0.95, -0.60, -0.40), box(-0.538, -0.182, 0.80, 0.94, -0.61, -0.39)), 'dash', 4.0)
# középkonzol / középső szellőzők / rádió / fűtéspanel
stack = rbox([0.0, 0.66, -0.555], [0.34, 0.40, 0.10], 0.03)
tput('belso__kozepkonzol', stack, 'dash', 4.0)
for sx in (-0.085, 0.085):
    tput('belso__szellozo_keret', D(rbox([sx, 0.82, -0.505], [0.15, 0.075, 0.03], 0.008), box(sx-0.065, sx+0.065, 0.79, 0.85, -0.52, -0.49)), 'dash_dark', 4.0)
    quad('belso__szellozo', 'vent', [sx, 0.82, -0.507], 0.13, 0.06, '+z')
quad('belso__radio', 'radio', [0.0, 0.705, -0.504], 0.20, 0.052, '+z')
quad('belso__futes', 'heater', [0.0, 0.615, -0.504], 0.24, 0.06, '+z')
for sx in (-0.60, 0.60):     # oldalsó szellőzők
    tput('belso__szellozo_keret', D(rbox([sx, 0.84, -0.53], [0.12, 0.085, 0.04], 0.01), box(sx-0.05, sx+0.05, 0.805, 0.875, -0.52, -0.49)), 'dash_dark', 4.0)
    quad('belso__szellozo', 'vent', [sx, 0.84, -0.512], 0.10, 0.07, '+z')
# kesztyűtartó vonala + kapcsolók a kormány alatt
tput('belso__kesztyutarto', D(rbox([0.36, 0.68, -0.53], [0.40, 0.14, 0.04], 0.015), box(0.15, 0.57, 0.6, 0.76, -0.57, -0.535)), 'dash_dark', 4.0)
tput('belso__kapcsolo', rbox([-0.20, 0.66, -0.515], [0.10, 0.03, 0.02], 0.005), 'dash_dark', 4.0)
tput('belso__kapcsolo', rbox([-0.55, 0.70, -0.515], [0.06, 0.03, 0.02], 0.005), 'dash_dark', 4.0)
# kormányoszlop + kormány (4 küllős, légzsákos agy)
SW_C = np.array([-0.36, 0.86, -0.36]); SW_T = 24.0   # kormány közép, dőlés (fok, hátra)
col = trimesh.creation.cylinder(radius=0.035, segment=[[-0.36, 0.76, -0.56], SW_C + [0, -0.03, -0.06]], sections=20)
tput('belso__kormanyoszlop', U(col, rbox([-0.36, 0.78, -0.48], [0.12, 0.10, 0.12], 0.03)), 'dash_dark', 4.0)
rim = trimesh.creation.torus(major_radius=0.185, minor_radius=0.017, major_sections=64, minor_sections=14)
hub = rbox([0, -0.01, -0.03], [0.145, 0.115, 0.06], 0.045, 2)
spokes = [box(-0.17, -0.06, -0.02, 0.02, -0.03, -0.01), box(0.06, 0.17, -0.02, 0.02, -0.03, -0.01)]
for a in (-115, -65):
    sp = box(-0.012, 0.012, -0.17, -0.05, -0.03, -0.01); sp.apply_transform(R(np.radians(a+90), [0, 0, 1])); spokes.append(sp)
wheel = U(rim, hub, *spokes)
wheel.apply_transform(R(np.radians(180), [0, 1, 0]))         # a sofőr felé néz (+z)
wheel.apply_transform(R(np.radians(-SW_T), [1, 0, 0]))
wheel.apply_translation(SW_C)
tput('belso__kormany', wheel, 'dash', 4.0)
# váltó + porvédő + kézifék
boot = trimesh.creation.cone(radius=0.075, height=0.09, sections=24); boot.apply_translation([0, 0.37, -0.20])
tput('belso__valto_harmonika', boot, 'navy', 6.0)
stick = trimesh.creation.cylinder(radius=0.009, segment=[[0, 0.40, -0.20], [0, 0.56, -0.16]], sections=12)
knob = trimesh.creation.icosphere(subdivisions=2, radius=0.028); knob.apply_translation([0, 0.575, -0.155])
put('belso__valtokar', U(stick, knob), 'black')
hb = rbox([0, 0, 0.09], [0.035, 0.04, 0.24], 0.015); hb.apply_transform(R(np.radians(14), [1, 0, 0])); hb.apply_translation([0, 0.40, 0.08])
put('belso__kezifek', hb, 'black')
tput('belso__kozepalagut', rbox([0, 0.39, 0.12], [0.20, 0.05, 0.42], 0.02), 'dash_dark', 4.0)

# ---------- ülések ----------
def seat(cx, name):
    parts = []
    cush = rbox([cx, 0.43, 0.10], [0.50, 0.13, 0.50], 0.05, 2)
    bol = [rbox([cx+s*0.22, 0.47, 0.12], [0.08, 0.10, 0.46], 0.035, 2) for s in (-1, 1)]
    back = rbox([cx, 0.77, 0.0], [0.50, 0.58, 0.13], 0.05, 2)
    sideb = [rbox([cx+s*0.22, 0.75, -0.02], [0.08, 0.52, 0.14], 0.035, 2) for s in (-1, 1)]
    head = rbox([cx, 1.16, 0.035], [0.25, 0.15, 0.09], 0.04, 2)
    pivot = [cx, 0.48, 0.36]
    # háttámla a csípőpontnál, 14 fokkal hátradöntve
    moved = []
    for m in [back, *sideb, head]:
        m = m.copy(); m.apply_translation([0, 0, 0.40]); m.apply_transform(R(np.radians(-14), [1, 0, 0], pivot)); moved.append(m)
    tput(f'belso__{name}_szovet', U(cush, moved[0]), 'fabric', 3.0)
    tput(f'belso__{name}_oldal', U(*bol, moved[1], moved[2]), 'navy', 3.0)
    tput(f'belso__{name}_fejtamla', moved[3], 'fabric', 3.0)
    stems = []
    for s in (-0.07, 0.07):
        st = trimesh.creation.cylinder(radius=0.006, segment=[[cx+s, 1.04, 0.03], [cx+s, 1.12, 0.03]], sections=8)
        st.apply_translation([0, 0, 0.40]); st.apply_transform(R(np.radians(-14), [1, 0, 0], pivot)); stems.append(st)
    put(f'belso__{name}_fejtamla_szar', U(*stems), 'chrome')
    put(f'belso__{name}_sin', U(box(cx-0.20, cx-0.17, 0.25, 0.37, -0.15, 0.40), box(cx+0.17, cx+0.20, 0.25, 0.37, -0.15, 0.40)), 'black')
seat(-0.36, 'ules_bal'); seat(0.36, 'ules_jobb')
# hátsó pad
rc = rbox([0, 0.445, 0.86], [1.22, 0.14, 0.48], 0.05, 2)
rb = rbox([0, 0.78, 1.10], [1.22, 0.56, 0.11], 0.045, 2); rb.apply_transform(R(np.radians(-18), [1, 0, 0], [0, 0.50, 1.10]))
tput('belso__hatso_ules', clip(U(rc, rb)), 'fabric', 3.0)
tput('belso__hatso_ules_alj', clip(box(-0.7, 0.7, 0.24, 0.38, 0.64, 1.10)), 'navy', 3.0)
# belső tükör, napellenzők
put('belso__belso_tukor', U(rbox([0, 1.265, -0.26], [0.23, 0.065, 0.03], 0.012),
                            trimesh.creation.cylinder(radius=0.007, segment=[[0, 1.30, -0.26], [0, 1.36, -0.24]], sections=8)), 'black')
for sx in (-0.33, 0.33):
    v = rbox([sx, 0.0, 0.0], [0.34, 0.016, 0.15], 0.007); v.apply_transform(R(np.radians(-6), [1, 0, 0])); v.apply_translation([0, 1.315, -0.02])
    tput('belso__napellenzo', I(v, loft(0.045)), 'dash', 4.0)

# ---------- ajtókárpitok (az ajtóval együtt mozognak) ----------
def inner_x(z, y, s):
    loc, _, _ = cabin.ray.intersects_location([[0.0, y, z]], [[s, 0, 0]])
    return float(np.max(np.abs(loc[:, 0]))) if len(loc) else 0.73
for s, side in ((1, 'jobb'), (-1, 'bal')):
    for nm, poly, front in ((f'ajto_{side}', FD, True), (f'ajto_hatso_{side}', RD, False)):
        p = Polygon(poly).intersection(sbox(-3, Y(338) + 0.03, 3, BELT(0) - 0.012)).buffer(-0.018, join_style=2)
        zs_ = [c[0] for c in p.exterior.coords]; zmid = (min(zs_) + max(zs_)) / 2
        xi = min(inner_x(zmid, 0.55, s), inner_x(zmid, 0.80, s)) - 0.004
        card = prism_zy(list(p.exterior.coords)[:-1], *xr(s, xi - 0.022, xi))
        tput(f'{nm}__karpit', card, 'dash', 4.0)
        z0, z1 = min(zs_) + 0.05, max(zs_) - (0.06 if front else 0.10)
        zc = (z0 + z1) / 2
        # szövetbetét (nagy, lekerekített), kissé süllyesztve
        ins_poly = Polygon([(z0 + 0.03, 0.585), (z1 - 0.01, 0.585), (z1 - 0.01, 0.80), (z0 + 0.16, 0.80), (z0 + 0.03, 0.74)]).buffer(-0.02).buffer(0.02)
        ins = prism_zy(list(ins_poly.exterior.coords)[:-1], *xr(s, xi - 0.027, xi - 0.017))
        tput(f'{nm}__karpit_szovet', I(ins, prism_zy(list(p.exterior.coords)[:-1], -2, 2)), 'fabric_door', 3.0)
        # beépített, keskeny kartámasz a betét alsó szélén + behúzó mélyedés benne
        arm = rbox([s * (xi - 0.038), 0.585, zc + 0.03], [0.040, 0.034, (z1 - z0) * 0.80], 0.014, 2)
        tput(f'{nm}__kartamasz', arm, 'dash', 4.0)
        grip = rbox([s * (xi - 0.030), 0.665, zc + 0.04], [0.020, 0.028, 0.20], 0.010, 2)
        tput(f'{nm}__behuzo', grip, 'dash_dark', 4.0)
        # belső kilincs (elöl fent) – mélyedés + kar
        put(f'{nm}__belso_kilincs', rbox([s * (xi - 0.026), 0.835, z0 + 0.10], [0.012, 0.030, 0.10], 0.006), 'chrome')
        tput(f'{nm}__kilincs_melyedes', rbox([s * (xi - 0.020), 0.835, z0 + 0.10], [0.008, 0.055, 0.14], 0.01), 'dash_dark', 4.0)
        # lapos zsebperem alul (alig áll ki) és hangszórórács
        tput(f'{nm}__zseb_perem', rbox([s * (xi - 0.030), 0.455, zc + 0.04], [0.016, 0.022, (z1 - z0) * 0.62], 0.008, 2), 'dash', 4.0)
        if front:
            sw = rbox([s * (xi - 0.052), 0.606, z0 + 0.13], [0.03, 0.014, 0.15], 0.006)
            put(f'{nm}__ablakemelo', sw, 'black')
            quad(f'{nm}__hangszoro', 'speaker', [s * (xi - 0.0225), 0.36, z0 + 0.14], 0.13, 0.13, '-x' if s > 0 else '+x')
        else:
            crank = trimesh.creation.cylinder(radius=0.03, segment=[[s * (xi - 0.022), 0.70, z0 + 0.25], [s * (xi - 0.05), 0.70, z0 + 0.25]], sections=16)
            put(f'{nm}__ablaktekero', crank, 'black')

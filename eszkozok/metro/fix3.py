# --- v3: padló, csomagtér, hátsó ülés, oldalkárpitok, műszerfal-szorítás, felni, embléma
def boxm(ext, ctr, material):
    b = trimesh.creation.box(extents=ext); b.apply_translation(ctr)
    b.visual = trimesh.visual.TextureVisuals(material=material); return b

CARPET = mat('padlo_szonyeg', (24, 24, 26), 1.0)
RUBBER = mat('gumiszonyeg', (14, 14, 15), 0.7)
UNDER = mat('padlolemez', (34, 34, 36), 0.9, 0.0, False)
GREY = mat('karpit_szurke', (118, 120, 123), 0.8, 0.0, True)
GREY_BOX = mat('kuszob_szurke', (110, 112, 115), 0.8, 0.0, False)
NAVY = mat('szovet_sotetkek2', (28, 30, 62), 0.95, 0.0, True)

# régi, széttört darabok ki
for k in list(sk):
    if k.startswith(('belso__csomagter', 'belso__hatso_oldalkarpit', 'belso__sw_kuszob', 'belso__hatso_ules')):
        del sk[k]
m = sk.get('belso__sw_inner_2')
if m is not None:
    keep = m.triangles_center[:, 2] < -0.78
    sk['belso__sw_inner_2'] = m.submesh([np.where(keep)[0]], append=True)

# sötétkék szövet: textúra nélkül (a Forward+ alatt zöldes foltok voltak)
for k, m in sk.items():
    mt = getattr(m.visual, 'material', None)
    if getattr(mt, 'name', '') == 'szovet_sotetkek':
        m.visual = trimesh.visual.TextureVisuals(material=NAVY)

# hátsó ülés: az eredeti Swift ülés keskenyítve, hogy a kerékjáratok közé férjen
for n, sxs in (('belso__hatso_ules', 0.9), ('belso__hatso_ules_alj', 0.78)):
    m = S4(n); m.vertices[:, 0] *= sxs
    if n.endswith('alj'): m.visual = trimesh.visual.TextureVisuals(material=NAVY)
    sk[n] = m
# az üléstámla hátulja fekete kárpit
Iseat = isect([sk['belso__hatso_ules']])
gx = np.linspace(-0.52, 0.52, 22); gy = np.linspace(0.42, 1.01, 16)
GX, GY = np.meshgrid(gx, gy); V2 = np.c_[GX.ravel(), GY.ravel()]
V = project(V2, Iseat, 2, -1, 0.004, (0, 1))
F = []
for j in range(len(gy) - 1):
    for i in range(len(gx) - 1):
        q = j * len(gx) + i; F += [[q, q + 1, q + len(gx) + 1], [q, q + len(gx) + 1, q + len(gx)]]
V = np.array(V); F = np.array(F)
bk = trimesh.Trimesh(V, F, process=False)
bk.visual = trimesh.visual.TextureVisuals(material=mat('ules_hat', (16, 16, 17), 1.0, 0.0, True))
sk['belso__hatso_ules_hat'] = bk

# padlólemez + szőnyeg + gumiszőnyegek + lábtér-fal + küszöbkárpit
sk['karosszeria__padlolemez_nincsarnyek'] = boxm([1.53, 0.015, 2.42], [0, 0.232, 0.40], UNDER)
sk['belso__padlo_szonyeg_nincsarnyek'] = boxm([1.47, 0.02, 1.42], [0, 0.25, -0.08], CARPET)
for i, (x, z) in enumerate([(-0.36, -0.45), (0.36, -0.45), (-0.36, 0.46), (0.36, 0.46)]):
    sk['belso__gumiszonyeg_%d' % i] = boxm([0.40, 0.006, 0.50 if z < 0 else 0.28], [x, 0.263, z], RUBBER)
sk['belso__labter_fal'] = boxm([1.46, 0.26, 0.02], [0, 0.37, -0.79], CARPET)
for sx in (-1, 1):
    sk['belso__kuszob_%s_nincsarnyek' % ('bal' if sx < 0 else 'jobb')] = boxm([0.08, 0.08, 1.26], [sx * 0.705, 0.28, -0.155], GREY_BOX)
# csomagtér padló
sk['belso__csomagter_padlo'] = boxm([1.11, 0.03, 0.46], [0, 0.315, 1.355], CARPET)

# oldalkárpitok a hátsó sárvédők belsejére (a karosszériára vetítve)
def side_panel(poly_zy, sx, off, material, uv=False, size=0.02):
    v2, f = poly_mesh(poly_zy, size)
    n = len(v2); O = np.zeros((n, 3)); O[:, 2] = v2[:, 0]; O[:, 1] = v2[:, 1]
    D = np.zeros((n, 3)); D[:, 0] = sx
    locs, ri, _ = Iq.intersects_location(O, D, multiple_hits=False)
    h = np.full(n, np.nan); h[ri] = locs[:, 0]
    if np.isnan(h).any():
        g = ~np.isnan(h)
        for i in np.where(~g)[0]:
            h[i] = h[g][np.argmin(np.linalg.norm(v2[g] - v2[i], axis=1))]
    P = O.copy(); P[:, 0] = h - sx * off
    tm = trimesh.Trimesh(P, f, process=False)
    if (tm.face_normals[:, 0] * (-sx)).mean() < 0: tm.invert()
    if uv:
        tm.visual = trimesh.visual.TextureVisuals(uv=np.c_[v2[:, 0] * 2.5, v2[:, 1] * 2.5], material=material)
    else:
        tm.visual = trimesh.visual.TextureVisuals(material=material)
    return tm
cab = Polygon([(0.49, 0.27), (0.80, 0.27), (0.84, 0.44), (0.92, 0.57), (1.02, 0.64), (1.10, 0.66), (1.10, 0.87), (0.49, 0.87)])
trunk = Polygon([(1.10, 0.66), (1.28, 0.69), (1.44, 0.62), (1.52, 0.48), (1.55, 0.30), (1.60, 0.30), (1.60, 0.90), (1.10, 0.90)])
insert = Polygon([(0.58, 0.47), (0.98, 0.47), (0.98, 0.78), (0.58, 0.78)])
fabric = sk['ajto_bal__belso_karpit_szovet'].visual.material
for sx in (-1, 1):
    side = 'bal' if sx < 0 else 'jobb'
    sk['belso__oldalkarpit_%s' % side] = side_panel(cab, sx, 0.03, GREY)
    sk['belso__oldalkarpit_szovet_%s' % side] = side_panel(insert, sx, 0.036, fabric, uv=True)
    sk['belso__csomagter_oldal_%s' % side] = side_panel(trunk, sx, 0.03, GREY)

# műszerfal és társai ne lógjanak ki oldalt a karosszérián (szélességük a karosszériához szorítva)
Iall = isect(parts['karosszeria'] + parts['ajto_bal'] + parts['ajto_jobb'] + parts['motorhaztet'] + parts['karosszeria__teto'])
for k in list(sk):
    if not k.startswith('belso__') or k.startswith(('belso__tetokarpit', 'belso__oldalkarpit', 'belso__csomagter_oldal', 'belso__padlo', 'belso__gumi', 'belso__kuszob', 'belso__labter')):
        continue
    m = sk[k]; v = m.vertices.copy()
    sel = np.abs(v[:, 0]) > 0.35
    if not sel.any(): continue
    O = v[sel].copy(); O[:, 0] = 0; D = np.zeros_like(O); D[:, 0] = np.sign(v[sel][:, 0])
    locs, ri, _ = Iall.intersects_location(O, D, multiple_hits=False)
    lim = np.full(len(O), np.inf)
    if len(ri): lim[ri] = np.abs(locs[:, 0]) - 0.015
    ax = np.abs(v[sel][:, 0]); nx = np.minimum(ax, lim)
    if (nx < ax - 1e-4).any():
        vv = v[sel]; vv[:, 0] = np.sign(vv[:, 0]) * nx; v[sel] = vv; m.vertices = v
        print('szorítva', k, int((nx < ax - 1e-4).sum()))

# fekete vasfelni (dísztárcsa nélkül)
BLK = mat('vasfelni_fekete', (16, 16, 18), 0.45, 0.3)
for k in [k for k in sk if k.startswith('kerek_')]:
    nm = getattr(sk[k].visual.material, 'name', '')
    if nm in ('steel', 'alu', 'iron'):
        sk[k].visual = trimesh.visual.TextureVisuals(material=BLK)
    elif nm == 'chrome':
        sk[k].visual = trimesh.visual.TextureVisuals(material=mat('kerekcsavar', (95, 95, 100), 0.4, 0.8))

# króm S embléma
e = sk['motorhaztet__racs_embléma']
em_mat = PBRMaterial(name='embléma_krom', baseColorTexture=e.visual.material.baseColorTexture, baseColorFactor=[255, 255, 255, 255],
                     metallicFactor=0.7, roughnessFactor=0.2, alphaMode='MASK', alphaCutoff=0.5)
e.visual = trimesh.visual.TextureVisuals(uv=e.visual.uv, material=em_mat)

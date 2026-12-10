# --- v4: ülésszövet = ajtókárpit, fekete kormány, sötétebb üvegek, tűzfal, csomagtér-hátfal, új vasfelni
fab = sk['ajto_bal__belso_karpit_szovet'].visual.material
for k in list(sk):
    if k.startswith(('belso__ules_bal_szovet', 'belso__ules_jobb_szovet', 'belso__ules_bal_fejtamla', 'belso__ules_jobb_fejtamla', 'belso__hatso_ules')) \
            and not k.endswith(('_szar', '_hat', '_alj')):
        m = sk[k]
        if getattr(m.visual, 'uv', None) is not None:
            m.visual = trimesh.visual.TextureVisuals(uv=m.visual.uv, material=fab)

KBLACK = mat('kormany_fekete', (22, 22, 24), 0.6)
for k in ('belso__kormany', 'belso__kormanyoszlop'):
    sk[k].visual = trimesh.visual.TextureVisuals(material=KBLACK)

for k in list(parts):
    for m in parts[k]:
        mt = m.visual.material
        if getattr(mt, 'name', '') == 'Ventanas_FSF':
            mt.baseColorFactor = [6, 8, 10, 165]

def clamp_grid(xs, ys, z, material, off=0.012, axis_plane='z'):
    GX, GY = np.meshgrid(xs, ys); P = np.c_[GX.ravel(), GY.ravel(), np.full(GX.size, z)]
    O = P.copy(); O[:, 0] = 0; D = np.zeros_like(O); D[:, 0] = np.sign(P[:, 0]) + (P[:, 0] == 0)
    locs, ri, _ = Iall.intersects_location(O, D, multiple_hits=False)
    lim = np.full(len(P), np.inf)
    if len(ri): lim[ri] = np.abs(locs[:, 0]) - off
    P[:, 0] = np.sign(P[:, 0]) * np.minimum(np.abs(P[:, 0]), lim)
    F = []
    nx = len(xs)
    for j in range(len(ys) - 1):
        for i in range(nx - 1):
            q = j * nx + i; F += [[q, q + 1, q + nx + 1], [q, q + nx + 1, q + nx]]
    tm = trimesh.Trimesh(P, np.array(F), process=False)
    tm.visual = trimesh.visual.TextureVisuals(material=material); return tm

DARK = mat('tuzfal_sotet', (40, 40, 42), 0.9, 0.0, True)
sk['belso__tuzfal_uj'] = clamp_grid(np.linspace(-0.82, 0.82, 42), np.linspace(0.24, 0.93, 16), -0.775, DARK)
sk['belso__csomagter_hatfal'] = clamp_grid(np.linspace(-0.82, 0.82, 42), np.linspace(0.30, 0.76, 10), 1.585, GREY)

# ---- új, fekete vasfelni (préselt acél, 12 szellőzőlyuk, 4 csavar, középfurat)
for k in [k for k in sk if k.startswith('kerek_')]:
    if any(t in k for t in ('_felni', '_tarcsa', '_nyilas', '_kupak', '_csavar', '_agy')):
        del sk[k]
PAINT_W = mat('vasfelni_fekete', (14, 14, 15), 0.38, 0.25, True)
NUT = mat('kerekanya', (70, 70, 74), 0.35, 0.8)
HOLE = mat('felni_lyuk', (2, 2, 2), 1.0)
prof = [(0.150, -0.085), (0.178, -0.088), (0.181, -0.080), (0.178, -0.070), (0.172, 0.040), (0.180, 0.066), (0.192, 0.074),
        (0.193, 0.080), (0.186, 0.084), (0.176, 0.078), (0.168, 0.062), (0.150, 0.052), (0.120, 0.048), (0.108, 0.052),
        (0.096, 0.064), (0.080, 0.070), (0.034, 0.070), (0.030, 0.064), (0.030, 0.040)]
prof = np.array(prof)
def to_wheel(P, c, sx):
    # helyi (u, v, a): a = kifelé az x tengely mentén
    out = np.zeros((len(P), 3)); out[:, 0] = c[0] + sx * P[:, 2]; out[:, 1] = c[1] + P[:, 1]; out[:, 2] = c[2] + P[:, 0]; return out
for pos in ('elso', 'hatso'):
    for side in ('bal', 'jobb'):
        g = 'kerek_%s_%s' % (pos, side)
        gum = sk[g + '__' + g + '_gumi']; c = gum.bounds.mean(0); sx = 1 if c[0] > 0 else -1
        rv = trimesh.creation.revolve(prof, sections=72)   # z tengely körül, (r, z)
        V = rv.vertices.copy(); P = np.c_[V[:, 0], V[:, 1], V[:, 2]]
        W = to_wheel(P, c, sx); rm = trimesh.Trimesh(W, rv.faces, process=False)
        if sx < 0: rm.invert()
        rm.visual = trimesh.visual.TextureVisuals(material=PAINT_W)
        sk[g + '__vasfelni'] = rm
        # szellőzőlyukak
        slots = []
        for i in range(12):
            ang = i * np.pi * 2 / 12 + np.pi / 12
            sl = affinity.rotate(affinity.scale(Point(0, 0).buffer(1, resolution=10), 0.019, 0.010), np.degrees(ang) + 90, origin=(0, 0))
            sl = affinity.translate(sl, 0.134 * np.cos(ang), 0.134 * np.sin(ang))
            slots.append(sl)
        v2, f = poly_mesh(unary_union(slots), 0.01)
        P = np.c_[v2[:, 0], v2[:, 1], np.full(len(v2), 0.0515)]
        sm = trimesh.Trimesh(to_wheel(P, c, sx), f, process=False)
        if (sm.face_normals[:, 0] * sx).mean() < 0: sm.invert()
        sm.visual = trimesh.visual.TextureVisuals(material=HOLE); sk[g + '__vasfelni_lyukak'] = sm
        # középfurat
        v2, f = poly_mesh(Point(0, 0).buffer(0.030, resolution=12), 0.01)
        P = np.c_[v2[:, 0], v2[:, 1], np.full(len(v2), 0.041)]
        hm = trimesh.Trimesh(to_wheel(P, c, sx), f, process=False)
        if (hm.face_normals[:, 0] * sx).mean() < 0: hm.invert()
        hm.visual = trimesh.visual.TextureVisuals(material=HOLE); sk[g + '__vasfelni_kozep'] = hm
        # 4 kerékanya
        for i in range(4):
            ang = i * np.pi / 2 + np.pi / 4
            nut = trimesh.creation.cylinder(radius=0.0105, height=0.016, sections=6)
            nut.apply_translation([0, 0, 0.078])
            P = nut.vertices.copy(); P[:, 0] += 0.05 * np.cos(ang); P[:, 1] += 0.05 * np.sin(ang)
            nm_ = trimesh.Trimesh(to_wheel(P, c, sx), nut.faces, process=False)
            if sx < 0: nm_.invert()
            nm_.visual = trimesh.visual.TextureVisuals(material=NUT); sk[g + '__vasfelni_anya_%d' % i] = nm_

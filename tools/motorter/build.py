# Saját, tiszta motortér (v2): belső sárvédő-falak rugótoronnyal, felső perem, fekete kerékjárati
# ív, hűtőtartó keret. A JZX100 szkenn csak minta volt, ebben nincs belőle semmi.
# Futtatás: python build.py <projekt mappa>   (venv: trimesh, manifold3d, numpy)
# Kimenet: models/motorter/motorter.glb  (mesh-ek: motorter__festek, motorter__alvazvedo)
import sys, os
import numpy as np
import trimesh
import manifold3d as mf

M = mf.Manifold
SEG = 48

def box(lo, hi):
    lo = np.array(lo, float); hi = np.array(hi, float)
    return M.cube(tuple(hi - lo)).translate(tuple(lo))

def henger_ax(p0, d, hossz, r, seg=SEG):
    """henger p0-tól d irányba, hossz hosszan"""
    d = np.array(d, float); d /= np.linalg.norm(d)
    c = M.cylinder(hossz, r, r, seg)
    z = np.array([0, 0, 1.0])
    v = np.cross(z, d); s = np.linalg.norm(v); cth = float(np.dot(z, d))
    if s < 1e-9:
        R = np.eye(3) if cth > 0 else np.diag([1, -1, -1])
    else:
        vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
        R = np.eye(3) + vx + vx @ vx * ((1 - cth) / s ** 2)
    T = np.hstack([R, np.array(p0, float).reshape(3, 1)])
    return c.transform(T.tolist())

def henger_x(x0, x1, y, z, r, seg=96):
    return henger_ax((x0, y, z), (1, 0, 0), x1 - x0, r, seg)

# --- az autó méretei (autó-koordináta, m; az orr a -Z felé) ---
KY, KZ = 0.292, -1.171                  # első kerék közepe
TORONY = np.array([0.479, 0.592, -1.204])   # a toronycsapágy közepe (jobb oldal)
TD = np.array([-0.2588, 0.9659, 0.0])        # a gólyaláb tengelye felfelé (jobb oldal)
FZ = [-1.62, -1.55, -1.30, -1.00, -0.88, -0.78]
FY = [0.69, 0.71, 0.79, 0.84, 0.86, 0.87]    # a sárvédő felső éle
def perem_y(z):
    return float(np.interp(z, FZ, FY)) - 0.05

FAL_X = 0.570      # a belső sárvédőfal (motortér felőli lap)
FAL_V = 0.006
ELO_X = 0.646      # elöl (az akku mellett) kijjebb lép a fal
UGRAS_Z = -1.36
FAL_Z0, FAL_Z1 = -1.545, -0.80
FAL_ALJ = 0.30     # a fal alja (a hossztartón); a gólyaláb körül ívben nyitott
ELO_ALJ = 0.52
PEREM_X1 = 0.735
IV_R = 0.42
IV_Z0, IV_Z1 = -1.50, -0.81
IV_X1 = 0.745
IV_ALJ = 0.40
AKKU = ((0.397, 0.40, -1.573), (0.643, 0.70, -1.367))

def profil_x(z0, z1, alj, x0, x1, n=24, felso=None, vast=None):
    """függőleges lap / sáv, ami a perem magasságát követi; x0..x1 között kihúzva"""
    zs = np.linspace(z0, z1, n)
    if vast is None:
        top = [(perem_y(z), z) for z in zs]
        pts = [(alj, z0), (alj, z1)] + [(y, z) for (y, z) in reversed(top)]
    else:
        top = [(perem_y(z), z) for z in zs]
        bot = [(perem_y(z) - vast, z) for z in zs]
        pts = bot + list(reversed(top))
    # (y, z) sokszög, x mentén kihúzva: x=w, y=u, z=v
    P = np.array(pts, float)
    ter = 0.5 * np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1])
    if ter < 0:
        P = P[::-1]
    cs = mf.CrossSection([P])
    e = M.extrude(cs, x1 - x0)
    T = [[0, 0, 1, x0], [1, 0, 0, 0], [0, 1, 0, 0]]
    return e.transform(T)

POLC_Y = 0.42      # elöl, az akku alatt a fal itt lép ki (polc)
HUP_R = 0.19       # a gólyaláb / féltengely körüli ív a fal alján
HUP_Y = 0.29
RAIL = (0.508, 0.30, 0.37)   # hossztartó: belső x, alja, teteje

def alj(z):
    """a fal alsó éle: lent a hossztartón, a gólyaláb körül ívben fel"""
    dz = z - KZ
    if abs(dz) < HUP_R:
        return max(FAL_ALJ, HUP_Y + float(np.sqrt(HUP_R ** 2 - dz ** 2)))
    return FAL_ALJ

def teto(z):
    return perem_y(z) if z >= UGRAS_Z else POLC_Y

def lap_x(pts, x0, x1):
    """(y, z) sokszög, x0..x1 között kihúzva"""
    P = np.array(pts, float)
    ter = 0.5 * np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1])
    if ter < 0:
        P = P[::-1]
    e = M.extrude(mf.CrossSection([P]), x1 - x0)
    return e.transform([[0, 0, 1, x0], [1, 0, 0, 0], [0, 1, 0, 0]])

def fal_pts(z0, z1):
    zs = sorted(set(np.round(np.concatenate([np.linspace(z0, z1, 60), np.linspace(KZ - HUP_R, KZ + HUP_R, 41)]), 5)))
    zs = [z for z in zs if z0 <= z <= z1]
    also = [(alj(z), z) for z in zs]
    felso = []
    for z in reversed(zs):
        if z < UGRAS_Z and (not felso or felso[-1][1] >= UGRAS_Z):
            felso.append((perem_y(UGRAS_Z), UGRAS_Z))
            felso.append((POLC_Y, UGRAS_Z))
        felso.append((teto(z), z))
    return also + felso

def oldal():
    """a jobb oldali belső sárvédő: (festett, fekete)"""
    # alsó fal végig (alja a hossztartón, a gólyaláb körül ívben), elöl az akku alatt csak a polcig
    fal = lap_x(fal_pts(FAL_Z0, FAL_Z1), FAL_X, FAL_X + FAL_V)
    # elöl az akku mellett kijjebb lépő felső fal + a polc + a lépcső
    polc = box((FAL_X, POLC_Y - 0.004, FAL_Z0), (ELO_X + FAL_V, POLC_Y, UGRAS_Z + 0.006))
    fal_e = profil_x(FAL_Z0, UGRAS_Z + 0.006, POLC_Y, ELO_X, ELO_X + FAL_V)
    ugras = profil_x(UGRAS_Z, UGRAS_Z + 0.006, POLC_Y, FAL_X, ELO_X + FAL_V)
    # felső perem a sárvédő alá
    perem = profil_x(UGRAS_Z, FAL_Z1, 0, FAL_X, PEREM_X1, vast=0.004)
    perem_e = profil_x(FAL_Z0, UGRAS_Z + 0.006, 0, ELO_X, PEREM_X1, vast=0.004)
    homlok = profil_x(FAL_Z0, FAL_Z0 + 0.006, POLC_Y, ELO_X, PEREM_X1)
    # hossztartó a fal alján (zárt szelvény), a gólyaláb előtt és mögött; elöl a hűtőtartóig
    rx, ry0, ry1 = RAIL
    tartok = [box((rx, ry0, -1.735), (FAL_X + FAL_V, ry1, KZ - HUP_R - 0.004)),
              box((rx, ry0, KZ + HUP_R + 0.004), (FAL_X + FAL_V, ry1, FAL_Z1)),
              box((0.300, ry0, -1.735), (rx + 0.002, ry1, -1.700)),               # a hűtőtartó felé
              box((0.326, ry0, -1.600), (FAL_X + FAL_V, 0.49, -1.594))]           # a lámpa mögötti zárólemez
    festett = M.batch_boolean([fal, polc, fal_e, ugras, perem, perem_e, homlok] + tartok, mf.OpType.Add)

    # rugótorony: cső a gólyaláb tengelye körül, tetején a csapágyfedél
    teto_p = TORONY - TD * 0.003
    alj_p = TORONY - TD * 0.175
    hossz = 0.172
    cso = henger_ax(alj_p, TD, hossz, 0.074) - henger_ax(alj_p - TD * 0.01, TD, hossz + 0.02, 0.070)
    fedel = henger_ax(teto_p - TD * 0.004, TD, 0.004, 0.074) - henger_ax(teto_p - TD * 0.01, TD, 0.02, 0.027)
    gal = henger_ax(teto_p - TD * 0.016, TD, 0.012, 0.080) - henger_ax(teto_p - TD * 0.03, TD, 0.05, 0.072)
    torony = cso + fedel + gal
    belso = henger_ax(alj_p - TD * 0.05, TD, 0.3, 0.070)
    festett = festett - belso + torony
    festett = festett - box((FAL_X + FAL_V, 0.30, -1.32), (0.70, 0.65, -1.09))

    # fekete kerékjárati ív + a fal kerék felőli oldalán bélés
    iv = henger_x(FAL_X + FAL_V + 0.002, IV_X1, KY, KZ, IV_R + 0.003) - henger_x(FAL_X, IV_X1 + 0.01, KY, KZ, IV_R)
    iv = iv - box((0.0, -1.0, -3.0), (1.0, IV_ALJ, 0.0))
    iv = iv - box((0.0, -1.0, -3.0), (1.0, 2.0, IV_Z0)) - box((0.0, -1.0, IV_Z1), (1.0, 2.0, 0.0))
    iv = iv - box((FAL_X, 0.0, -2.0), (ELO_X + FAL_V + 0.002, 1.0, UGRAS_Z + 0.006))
    vegek = []
    for zv, x0 in [(IV_Z0 + 0.002, ELO_X + FAL_V + 0.002), (IV_Z1 - 0.002, FAL_X + FAL_V + 0.002)]:
        dy = float(np.sqrt(max(IV_R ** 2 - (zv - KZ) ** 2, 0.0)))
        lap = profil_x(zv - 0.002, zv + 0.002, KY + dy, x0, IV_X1)
        vegek.append(lap)
    beles = lap_x(fal_pts(FAL_Z0, FAL_Z1), FAL_X + FAL_V + 0.002, FAL_X + FAL_V + 0.004)
    beles = beles - henger_ax(alj_p - TD * 0.05, TD, 0.3, 0.075)
    fekete = M.batch_boolean([iv, beles] + vegek, mf.OpType.Add)
    fekete = fekete - box((0.0, perem_y(-1.17) - 0.004, -3), (1.0, 2.0, 0.0))
    return festett, fekete

def tuzfal():
    """a torpedófal motortér felőli lemeze (festett) és mögötte fekete hátlap: a régi fal csak az
    utastér felől látszott, és rés volt rajta"""
    f = box((-FAL_X - FAL_V, 0.235, -0.812), (FAL_X + FAL_V, 0.855, -0.804))
    k = box((-FAL_X - FAL_V, 0.235, -0.802), (FAL_X + FAL_V, 0.855, -0.7995))
    return f, k

def hutotarto():
    """hűtőtartó keret a hűtő előtt (a lámpák között)"""
    z0, z1 = -1.735, -1.700
    l = [box((-0.326, 0.600, z0), (0.326, 0.632, z1)),        # felső híd
         box((-0.326, 0.214, z0), (0.326, 0.246, z1)),        # alsó híd
         box((0.300, 0.214, z0), (0.326, 0.632, z1)),         # oszlopok
         box((-0.326, 0.214, z0), (-0.300, 0.632, z1)),
         box((-0.326, 0.628, z0 + 0.0), (0.326, 0.632, z1 + 0.035))]  # a felső híd hátrahajló pereme
    return M.batch_boolean(l, mf.OpType.Add)

def tm(m):
    mesh = m.to_mesh()
    t = trimesh.Trimesh(np.array(mesh.vert_properties)[:, :3], np.array(mesh.tri_verts), process=True)
    return t

def main():
    proj = sys.argv[1]
    f, k = oldal()
    akku = box(*AKKU)
    f_j = f - akku
    k_j = k - akku
    tukor = [[-1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0]]
    f_b = f.transform(tukor)
    k_b = k.transform(tukor)
    tf, tk = tuzfal()
    festek = M.batch_boolean([f_j, f_b, hutotarto(), tf], mf.OpType.Add)
    fekete = M.batch_boolean([k_j, k_b, tk], mf.OpType.Add)
    meshes = {}
    for nev, m in [("motorter__festek", festek), ("motorter__alvazvedo", fekete)]:
        t = tm(m)
        # éles élek: a normálok szögfüggőek legyenek (lapos lemez, kerek cső)
        t = trimesh.graph.smooth_shade(t, angle=np.radians(35))
        meshes[nev] = t
        print(nev, len(t.faces), np.round(t.bounds, 3).tolist())
    sc = trimesh.Scene()
    for nev, t in meshes.items():
        sc.add_geometry(t, node_name=nev, geom_name=nev)
    out = os.path.join(proj, "models", "motorter", "motorter.glb")
    sc.export(out)
    print("kész:", out)

if __name__ == "__main__":
    main()

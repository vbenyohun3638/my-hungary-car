import trimesh, numpy as np, pickle
parts,sk=pickle.load(open('parts.pkl','rb'))
ext=trimesh.util.concatenate([trimesh.Trimesh(m.vertices,m.faces,process=False) for k,v in parts.items() if not k.startswith('kerekek') for m in v])
I=trimesh.ray.ray_triangle.RayMeshIntersector(ext)
def inside(P, centers=None):
    ok=np.ones(len(P),bool)
    for cy in (0.75, None, 1.0):
        C=np.zeros_like(P); C[:,2]=np.clip(P[:,2],-1.6,1.45)
        if cy is None: C[:,1]=P[:,1]
        else: C[:,1]=np.where(P[:,2]<-0.85,0.5,cy)
        D=P-C; L=np.linalg.norm(D,axis=1); D=D/np.maximum(L,1e-9)[:,None]
        good=L>1e-6
        locs,ri,_=I.intersects_location(C[good],D[good],multiple_hits=False)
        idx=np.where(good)[0]
        if len(ri):
            dh=np.linalg.norm(locs-C[good][ri],axis=1)
            ok[idx[ri[dh<L[idx[ri]]-0.004]]]=False
        if cy is None: break_after=True
    return ok
CLIP=('elso_felfuggesztes','hatso_felfuggesztes','tank__tank_toltocso','belso__sw_inner_2','belso__csomagter','belso__muszerfal','belso__tuzfal','belso__hatso_ules','belso__hatso_oldalkarpit','belso__belso_tukor','belso__sw_kuszob')
del sk['belso__sw_headliner_1']
for k in list(sk):
    if not k.startswith(CLIP): continue
    m=sk[k]
    # a face is kept when all 3 vertices (pulled 1cm toward center) are inside
    ins=inside(m.vertices.copy())
    keep=ins[m.faces].all(1)
    print(k,len(m.faces),'->',keep.sum())
    if keep.sum()==0: del sk[k]; continue
    sk[k]=m.submesh([np.where(keep)[0]],append=True)
for k in list(sk):
    if k in ('kipufogo__kipufogo_dob','kipufogo__kipufogo_vegcso'):
        sk[k].apply_translation([0,0,-0.2])
# headliner from Metro roof
roof=parts['karosszeria__teto'][0]
n=roof.face_normals; sel=np.where(n[:,1]>0.25)[0]
h=roof.submesh([sel],append=True); h=trimesh.Trimesh(h.vertices,h.faces,process=True)
h.vertices=h.vertices-h.vertex_normals*0.025; h.invert()
h.visual=trimesh.visual.ColorVisuals(h,face_colors=[200,198,190,255])
h.visual=trimesh.visual.TextureVisuals(material=trimesh.visual.material.PBRMaterial(name='karpit_teto',baseColorFactor=[205,202,194,255],roughnessFactor=0.95,metallicFactor=0.0,doubleSided=True,emissiveFactor=[0.22,0.22,0.21]))
sk['belso__tetokarpit']=h
print('headliner',h.bounds.round(2).tolist())
s4=trimesh.load('/tmp/work/s4.glb')
for n in s4.graph.nodes_geometry:
    if n.startswith('rendszam'):
        T,g=s4.graph[n]; m=s4.geometry[g].copy(); m.apply_transform(T)
        m.apply_translation([0,0,-0.035 if 'elso' in n else -0.095]); sk[n]=m
pickle.dump((parts,sk),open('parts2.pkl','wb'))

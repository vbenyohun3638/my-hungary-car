import trimesh, numpy as np, pickle
from shapely.geometry import box, Point
from shapely.geometry import Polygon
from trimesh.visual.material import PBRMaterial
parts,sk=pickle.load(open('parts2.pkl','rb'))
s4=trimesh.load('/tmp/work/s4.glb')
def S4(n):
    T,g=s4.graph[n]; m=s4.geometry[g].copy(); m.apply_transform(T); return m
def mat(name,col,rough=0.5,metal=0.0,ds=False,alpha=None):
    col=[int(round(((c/255.0)**2.2)*255)) for c in col]  # sRGB -> lineáris (glTF)
    return PBRMaterial(name=name,baseColorFactor=list(col)+[255 if alpha is None else alpha],roughnessFactor=rough,metallicFactor=metal,doubleSided=ds,alphaMode='BLEND' if alpha else None)
def isect(meshes):
    return trimesh.ray.ray_triangle.RayMeshIntersector(trimesh.util.concatenate([trimesh.Trimesh(m.vertices,m.faces,process=False) for m in meshes]))
def project(V2, I, axis, sign, off, plane_axes):
    # V2: (n,2) coords in plane_axes; ray from far along `sign` direction on `axis`
    n=len(V2); O=np.zeros((n,3)); O[:,plane_axes[0]]=V2[:,0]; O[:,plane_axes[1]]=V2[:,1]; O[:,axis]=-3*sign
    D=np.zeros((n,3)); D[:,axis]=sign
    locs,ri,_=I.intersects_location(O,D,multiple_hits=False)
    h=np.full(n,np.nan); h[ri]=locs[:,axis]
    if np.isnan(h).any():
        good=~np.isnan(h)
        for i in np.where(~good)[0]:
            j=np.argmin(np.linalg.norm(V2[good]-V2[i],axis=1)); h[i]=h[good][j]
    out=O.copy(); out[:,axis]=h-sign*off; return out
def poly_mesh(poly, size=0.006):
    if poly.geom_type=='MultiPolygon':
        vs=[];fs=[];o=0
        for g in poly.geoms:
            v,f=poly_mesh(g,size); vs.append(v); fs.append(f+o); o+=len(v)
        return np.vstack(vs),np.vstack(fs)
    v,f=trimesh.creation.triangulate_polygon(poly,engine='earcut')
    v3=np.c_[v,np.zeros(len(v))]
    v3,f=trimesh.remesh.subdivide_to_size(v3,f,size)
    return v3[:,:2],f
def rrect(x0,y0,x1,y1,r):
    return box(x0+r,y0+r,x1-r,y1-r).buffer(r,resolution=8)
def surf_piece(poly,I,axis,sign,off,plane_axes,material,flip=False,size=0.006):
    v2,f=poly_mesh(poly,size)
    V=project(v2,I,axis,sign,off,plane_axes)
    m=trimesh.Trimesh(V,f,process=False)
    # orient faces toward the viewer (-sign along axis)
    if (m.face_normals[:,axis]*(-sign)).mean()<0: m.invert()
    m.visual=trimesh.visual.TextureVisuals(material=material); return m
def tex_quad(src,center,w,h,I,axis,sign,off,plane_axes,nx=10,ny=3):
    # src: s4 badge quad; rebuild as grid using its uv corners (bilinear from bounds)
    sv=src.vertices; uv=src.visual.uv
    a,b=plane_axes
    lo=sv.min(0); hi=sv.max(0)
    cA=[(0,0),(1,0),(1,1),(0,1)]; cuv={}
    for (ia,ib) in cA:
        P=np.array([lo[a] if ia==0 else hi[a], lo[b] if ib==0 else hi[b]])
        cuv[(ia,ib)]=uv[np.argmin(np.linalg.norm(sv[:,[a,b]]-P,axis=1))]
    def uv_at(s,t):
        return (cuv[(0,0)]*(1-s)*(1-t)+cuv[(1,0)]*s*(1-t)+cuv[(1,1)]*s*t+cuv[(0,1)]*(1-s)*t)
    gs,gt=np.meshgrid(np.linspace(0,1,nx+1),np.linspace(0,1,ny+1))
    gs=gs.ravel(); gt=gt.ravel()
    V2=np.c_[center[0]-w/2+gs*w, center[1]-h/2+gt*h]
    # source s along axis a: if src had a reversed (mirrored) we still sample src space consistently
    UV=np.array([uv_at(s,t) for s,t in zip(gs,gt)])
    F=[]
    for j in range(ny):
        for i in range(nx):
            q=j*(nx+1)+i; F+= [[q,q+1,q+nx+2],[q,q+nx+2,q+nx+1]]
    V=project(V2,I,axis,sign,off,plane_axes)
    m=trimesh.Trimesh(V,np.array(F),process=False)
    if (m.face_normals[:,axis]*(-sign)).mean()<0: m.invert()
    m.visual=trimesh.visual.TextureVisuals(uv=UV,material=src.visual.material); return m

new={}
# ---------- 1) üvegek repedés nélkül
for k in list(parts):
    for m in parts[k]:
        mt=m.visual.material
        if getattr(mt,'name','')=='Ventanas_FSF':
            mt.baseColorTexture=None; mt.metallicRoughnessTexture=None
            mt.baseColorFactor=[38,48,54,85]; mt.roughnessFactor=0.05; mt.metallicFactor=0.0; mt.alphaMode='BLEND'
# ---------- 2) Swift kerekek (egyenes, acélfelni) a Metro kerekek helyett
for k in [k for k in parts if k.startswith('kerekek')]: del parts[k]
MZ={'elso':-1.171,'hatso':1.168}
for pos in ('elso','hatso'):
    for side in ('bal','jobb'):
        g='kerek_%s_%s'%(pos,side)
        names=[n for n in sk if n==g or n.startswith(g+'__')]
        c=sk[g+'__'+g+'_gumi'].bounds.mean(0)
        tgt=np.array([0.675*np.sign(c[0]),0.292,MZ[pos]])
        T=trimesh.transformations.translation_matrix(tgt)@np.diag([1.045,1.045,1.045,1])@trimesh.transformations.translation_matrix(-c)
        for n in names: sk[n].apply_transform(T)
WC={(sx,pos):np.array([0.0,0.292,MZ[pos]]) for sx in (-1,1) for pos in ('elso','hatso')}
sk.pop('tank__tank_toltocso',None)
def in_tub(P,R=0.38):
    r=np.zeros(len(P),bool)
    for pos in ('elso','hatso'):
        d=np.hypot(P[:,1]-0.292,P[:,2]-MZ[pos]); r|=(np.abs(P[:,0])>0.50)&(d<R)
    return r
for k in list(sk):
    if k.startswith(('belso__hatso_ules','belso__csomagter','belso__sw_inner_2','belso__hatso_oldalkarpit','belso__sw_kuszob','belso__tuzfal','belso__muszerfal')):
        m=sk[k]; keep=~in_tub(m.vertices)[m.faces].any(1)
        if keep.all(): continue
        if keep.sum()==0: del sk[k]; continue
        sk[k]=m.submesh([np.where(keep)[0]],append=True)
for k in [k for k in sk if k.startswith(('hatso_felfuggesztes_bal__hatso_rugo','hatso_felfuggesztes_jobb__hatso_rugo','hatso_felfuggesztes_bal__hatso_lengescsillapito','hatso_felfuggesztes_jobb__hatso_lengescsillapito'))]:
    c=sk[k].bounds.mean(0); sk[k].apply_translation([-np.sign(c[0])*0.07,0,0])
TUB=mat('kerekjarat',(18,18,18),0.95,0.0,True)
for pos in ('elso','hatso'):
    for sx in (-1,1):
        R=0.375; ang=np.linspace(np.radians(-15),np.radians(195),36)
        x0,x1=0.56*sx,0.78*sx
        V=[];F=[]
        for a_ in ang:
            y=0.292+R*np.sin(a_); z=MZ[pos]+R*np.cos(a_)
            V+=[[x0,y,z],[x1,y,z]]
        for i in range(len(ang)-1):
            q=2*i; F+=[[q,q+1,q+3],[q,q+3,q+2]]
        # belső oldalfal (félkör lap)
        c0=len(V); V.append([x0,0.292,MZ[pos]])
        for i in range(len(ang)-1): F.append([c0,2*i,2*i+2])
        tm=trimesh.Trimesh(np.array(V),np.array(F),process=False)
        tm.visual=trimesh.visual.TextureVisuals(material=TUB if pos=='elso' else mat('kerekjarat_csomagter',(66,68,71),0.85,0.0,True))
        sk['karosszeria__kerekjarat_%s_%s'%(pos,'bal' if sx<0 else 'jobb')]=tm
# ---------- 3) hűtő hátrébb (ne lógjon ki a motorháztető elején)
for n in [n for n in sk if n.startswith('huto')]:
    sk[n].apply_translation([0,-0.03,0.12])
# ---------- 4) hűtőrács + Suzuki embléma a lámpák közé (a motorháztetővel nyílik)
hood=parts['motorhaztet']; Ih=isect(hood)
BLACK=mat('racs_fekete',(8,8,9),0.9); MATT=mat('racs_belso',(4,4,5),0.95)
CHROME=mat('krom',(245,245,248),0.22,0.75)
outer=rrect(-0.275,0.556,0.275,0.632,0.009)
inner=rrect(-0.262,0.563,0.262,0.625,0.006)
new['motorhaztet__racs_keret']=surf_piece(outer.difference(inner),Ih,2,1,0.008,(0,1),BLACK)
new['motorhaztet__racs_belso']=surf_piece(inner,Ih,2,1,0.004,(0,1),MATT)
lam=[]
for yy in np.arange(0.570,0.622,0.0105):
    lam.append(box(-0.255,yy-0.0022,0.255,yy+0.0022))
from shapely.ops import unary_union
new['motorhaztet__racs_lamellak']=surf_piece(unary_union(lam),Ih,2,1,0.006,(0,1),BLACK,size=0.004)
bars=unary_union([box(-0.258,0.5895,0.258,0.5985),box(-0.258,0.6145,0.258,0.6185)])
new['motorhaztet__racs_krom']=surf_piece(bars,Ih,2,1,0.010,(0,1),CHROME,size=0.004)
from shapely import affinity
new['motorhaztet__racs_embl_keret']=surf_piece(affinity.scale(Point(0,0.594).buffer(0.036,resolution=20),1.15,1.0),Ih,2,1,0.0095,(0,1),CHROME,size=0.004)
new['motorhaztet__racs_embl_hatter']=surf_piece(affinity.scale(Point(0,0.594).buffer(0.031,resolution=20),1.15,1.0),Ih,2,1,0.0105,(0,1),BLACK,size=0.004)
em=S4('racs__embléma')
new['motorhaztet__racs_embléma']=tex_quad(em,(0,0.594),0.058,0.058,Ih,2,1,0.0125,(0,1),nx=6,ny=6)
# ---------- 5) SUZUKI / SWIFT felirat a csomagtérajtón
Ik=isect(parts['csomagtarto_ajto__keret'])
sz=S4('karosszeria__felirat_suzuki'); sw=S4('csomagtarto_ajto__felirat_swift')
new['csomagtarto_ajto__felirat_suzuki']=tex_quad(sz,(-0.42,0.80),0.15,0.028,Ik,2,-1,0.003,(0,1))
new['csomagtarto_ajto__felirat_swift']=tex_quad(sw,(0.42,0.805),0.12,0.040,Ik,2,-1,0.003,(0,1))
# ---------- 6) nyitható tanksapka a bal hátsó sárvédőn
Iq=isect(parts['karosszeria'])
PAINT=mat('tanksapka_festek',(226,226,222),0.42,0.0,True)
z0,z1,y0,y1=1.155,1.265,0.745,0.845
door=rrect(z0,y0,z1,y1,0.022)   # plane axes (z,y)
new['karosszeria__tanksapka_rés']=surf_piece(rrect(z0-0.0025,y0-0.0025,z1+0.0025,y1+0.0025,0.0245).difference(door),Iq,0,1,0.0012,(2,1),mat('tank_res',(30,30,30),0.9),size=0.004)
new['tanksapka__fedel']=surf_piece(door,Iq,0,1,0.006,(2,1),PAINT,size=0.008)
new['karosszeria__tanksapka_mely']=surf_piece(rrect(z0+0.006,y0+0.006,z1-0.006,y1-0.006,0.017),Iq,0,1,0.0015,(2,1),mat('tank_mely',(22,22,22),0.9))
cz,cy=(z0+z1)/2,(y0+y1)/2
new['karosszeria__tanksapka_kupak']=surf_piece(Point(cz,cy).buffer(0.032,resolution=16),Iq,0,1,0.0025,(2,1),mat('tank_kupak',(45,45,47),0.6))
new['karosszeria__tanksapka_fogo']=surf_piece(box(cz-0.026,cy-0.005,cz+0.026,cy+0.005),Iq,0,1,0.0038,(2,1),mat('tank_kupak2',(60,60,62),0.5))
hx=project(np.array([[z0,cy]]),Iq,0,1,0.006,(2,1))[0]
print('tanksapka zsanér', hx.round(3))
sk.update(new)
exec(open('/tmp/mw/fix3.py').read())
exec(open('/tmp/mw/fix4.py').read())
exec(open('/tmp/mw/fix5.py').read())
pickle.dump((parts,sk),open('parts3.pkl','wb'))

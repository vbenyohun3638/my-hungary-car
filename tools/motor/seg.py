# 1. lépés: a Toyota 1ZZ-FE scan darabolása (scan koordináták, mm)
import trimesh, numpy as np, fast_simplification as fs, scipy.sparse as sp
from scipy.sparse.csgraph import connected_components
import pickle, time
V=np.load('/tmp/eng/toyota_full_v.npy'); F=np.load('/tmp/eng/toyota_full_f.npy')
m=trimesh.Trimesh(V,F,process=False)
m.merge_vertices()
# apró lebegő darabok eltávolítása
n=len(m.vertices)
e=m.edges_unique
g=sp.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n))
nc,lab=connected_components(g,directed=False)
cnt=np.bincount(lab)
keep_v=cnt[lab]>2000
fk=keep_v[m.faces].all(1)
print('components',nc,'kept faces',fk.sum(),'/',len(fk))
m.update_faces(fk); m.remove_unreferenced_vertices()

YDECK, YCOV, YPAN = 44.0, 162.0, -258.0
def slab(mesh, lo, hi):
    r=mesh
    if lo is not None: r=trimesh.intersections.slice_mesh_plane(r,[0,1,0],[0,lo,0])
    if hi is not None: r=trimesh.intersections.slice_mesh_plane(r,[0,-1,0],[0,hi,0])
    return r
S={'cover':slab(m,YCOV,None),'head':slab(m,YDECK,YCOV),'block':slab(m,YPAN,YDECK),'pan':slab(m,None,YPAN)}
CR=np.array([-183.0,5.0])   # főtengely tengely (y,z)
PUMP=np.array([-50.0,-15.0])
parts={}
def add(name,mesh,mask):
    if mask.sum()==0: return
    sub=mesh.submesh([np.nonzero(mask)[0]],append=True)
    parts.setdefault(name,[]).append(sub)
for sname,mesh in S.items():
    c=mesh.triangles_center; x,y,z=c[:,0],c[:,1],c[:,2]
    rcr=np.hypot(y-CR[0],z-CR[1]); rpm=np.hypot(y-PUMP[0],z-PUMP[1])
    lab=np.full(len(c),'',dtype=object)
    def setm(mask,name):
        free=(lab=='')&mask; lab[free]=name
    setm((x<-2)&(rcr<152),'lendkerek')
    setm(x<-8,'_szemet')
    setm((x>436)&(rcr<90),'fotengely_tarcsa')
    setm((x>436)&(rpm<46),'vizpumpa_tarcsa')
    setm((x>418)&(rpm<58),'vizpumpa')
    setm((x>165)&(x<245)&(y<-226)&(y>-312)&(z<-80),'olajszuro')
    if sname=='cover': setm(np.ones(len(c),bool),'szelepfedel')
    setm(x>418,'vezerlesfedel')
    default={'head':'hengerfej','block':'blokk','pan':'olajtekno','cover':'szelepfedel'}[sname]
    setm(np.ones(len(c),bool),default)
    for nm in set(lab):
        add(nm,mesh,lab==nm)
out={}
for k,L in parts.items():
    mm=trimesh.util.concatenate(L)
    print(k,len(mm.faces),np.round(mm.bounds,0).tolist())
    out[k]=(np.asarray(mm.vertices),np.asarray(mm.faces))
pickle.dump(out,open('/tmp/mg/scan_parts.pkl','wb'))

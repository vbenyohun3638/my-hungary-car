import pickle,numpy as np,trimesh
from shapely.geometry import Polygon, MultiLineString
from shapely.ops import unary_union
P=pickle.load(open('/tmp/mg/scan_parts.pkl','rb'))
def M(k): v,f=P[k]; return trimesh.Trimesh(v,f,process=False)
def outline(mesh, origin, normal, keep):
    lines,_=trimesh.intersections.mesh_plane(mesh, normal, origin, return_faces=True)
    if len(lines)==0: return None
    segs=lines[:,:,keep]
    import shapely
    pts=shapely.MultiPoint(segs.reshape(-1,2)[::2]); outline.last=segs.reshape(-1,2)
    h=pts.convex_hull
    if h.geom_type!='Polygon': h=h.buffer(0)
    return h.buffer(1.0).buffer(-1.0).simplify(0.8)
RATIO=0.25
res={}
ALLPTS={}
blk=M('blokk'); hd=M('hengerfej'); tk=M('olajtekno')
for name,mesh,o,n,keep in [('deck_blokk',blk,[0,42.5,0],[0,1,0],[0,2]),('deck_fej',hd,[0,45.5,0],[0,1,0],[0,2]),('fej_teteje',hd,[0,158,0],[0,1,0],[0,2]),('fej_belso',hd,[0,110,0],[0,1,0],[0,2]),('blokk_hatso',blk,[2,0,0],[1,0,0],[2,1]),('blokk_elso',blk,[414,0,0],[1,0,0],[2,1]),('fej_elso',hd,[414,0,0],[1,0,0],[2,1]),('tekno_teteje',tk,[0,-262,0],[0,1,0],[0,2]),('blokk_also',blk,[0,-254,0],[0,1,0],[0,2])]:
    u=outline(mesh,o,n,keep)
    if u is None: print(name,'none'); continue
    print(name,'area',round(u.area),'bounds',np.round(u.bounds,0))
    res[name]=u; ALLPTS[name]=outline.last
pickle.dump(res,open('/tmp/mg/outlines.pkl','wb'))
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
fig,axs=plt.subplots(3,3,figsize=(15,12))
for ax,(k,u) in zip(axs.flat,res.items()):
    p=ALLPTS[k]; ax.plot(p[:,0],p[:,1],',k')
    x,y=u.exterior.xy if u.geom_type=='Polygon' else max(u.geoms,key=lambda g:g.area).exterior.xy
    ax.plot(x,y,'r-'); ax.set_title(k); ax.set_aspect('equal')
plt.savefig('/tmp/shots/outl.png',dpi=60)

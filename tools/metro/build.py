import trimesh, numpy as np, json, sys
from PIL import Image
sc=trimesh.load('metro_t.glb')
G={n:g.copy() for n,g in sc.geometry.items()}
def comps(m):
    m=m.copy(); m.merge_vertices(merge_tex=True,merge_norm=True)
    return sorted(m.split(only_watertight=False),key=lambda c:-len(c.faces))
parts={}   # name -> list of meshes
def add(name,m): parts.setdefault(name,[]).append(m)
body=G['metro_geometro_Ok_Object_3']; small=G['metro_geometro_Ok_Object_2']
glass=G['metro_Ventanas_FSF_Object_0']
for c in comps(body):
    lo,hi=c.bounds; ce=c.bounds.mean(0); n=len(c.faces)
    side='jobb' if ce[0]>0 else 'bal'
    if n==670: add('ajto_'+side,c)
    elif n==656: add('motorhaztet',c)
    elif abs(ce[0])>0.4 and lo[2]>=-0.80 and hi[2]<=0.48 and n!=1288:
        add('ajto_'+side+'__reszlet',c)      # kilincs, tükör, díszlécek
    elif n==1040:
        fc=c.triangles_center; sel=fc[:,2]>1.06
        add('csomagtarto_ajto__keret',c.submesh([np.where(sel)[0]],append=True))
        add('karosszeria__teto',c.submesh([np.where(~sel)[0]],append=True))
    else:
        if n==1288:
            fc=c.triangles_center; rm=(np.abs(fc[:,0])<0.66)&(fc[:,2]>0.8)&(fc[:,2]<1.45)&(fc[:,1]<0.66)
            print('removed metro rear floor faces',rm.sum())
            c=c.submesh([np.where(~rm)[0]],append=True)
        add('karosszeria',c)
for c in comps(glass):
    lo,hi=c.bounds; ce=c.bounds.mean(0)
    if hi[2]<0.4 and lo[2]>-0.5: add('ajto_'+('jobb' if ce[0]>0 else 'bal')+'__uveg',c)
    elif lo[2]>1.0 and abs(ce[0])<0.1: add('csomagtarto_ajto__uveg',c)
    else: add('karosszeria__uveg',c)
add('karosszeria__apro',small)
# rims silver, tires
rim=G['metro_material_Object_1']; rim.visual.material.baseColorFactor=[190,192,196,255]
add('kerekek__felni',rim); add('kerekek__gumi',G['metro_llanta_Object_4'])
for k,v in parts.items(): print(k,[len(m.faces) for m in v])
# ---- Swift belső + motortér
s=trimesh.load('/tmp/work/s4.glb')
SKIP_PREFIX=('karosszeria','szelvedo','ajto_','csomagtarto_ajto','motorhaztet','fenyszoro','hatso_lampa','racs',
  'lokharito','ablaktorlok','rendszam')
KEEP_KAROS=('karosszeria__inner_2','karosszeria__headliner_1','karosszeria__kuszob')
sw={}
for n in s.graph.nodes_geometry:
    T,g=s.graph[n]; m=s.geometry[g].copy(); m.apply_transform(T); sw[n]=m
def door_card(src_side, dst_side):
    out=[]
    for item in ['karpit','karpit_szovet','kartamasz','zseb_perem','behuzo','kilincs_melyedes','belso_kilincs','ablakemelo','hangszoro']:
        n='ajto_%s__%s'%(src_side,item)
        if n not in sw: continue
        m=sw[n].copy(); v=m.vertices.copy()
        v[:,2]=-0.785+(v[:,2]+0.76)*(1.25/1.07)
        v[:,0]=np.sign(v[:,0])*(np.abs(v[:,0])-0.025)
        m.vertices=v; out.append(('ajto_%s__belso_%s'%(dst_side,item),m))
    return out
def rear_card(side):
    out=[]
    for item in ['karpit','karpit_szovet','kartamasz','zseb_perem']:
        n='ajto_hatso_%s__%s'%(side,item)
        if n not in sw: continue
        m=sw[n].copy(); v=m.vertices.copy()
        v[:,2]=0.52+(v[:,2]-0.34)*(0.62/0.81)
        v[:,0]=np.sign(v[:,0])*(np.abs(v[:,0])-0.04)
        m.vertices=v; out.append(('belso__hatso_oldalkarpit_%s_%s'%(side,item),m))
    return out
swift_keep={}
for n,m in sw.items():
    if n.startswith(SKIP_PREFIX) and n not in KEEP_KAROS: continue
    if n=='karosszeria__antenna': continue
    swift_keep['belso__'+n.replace('karosszeria__','sw_') if n.startswith('karosszeria') else n]=m
for side in ('jobb','bal'):
    for nm,m in door_card(side,side): swift_keep[nm]=m
    for nm,m in rear_card(side): swift_keep[nm]=m
import pickle
pickle.dump((parts,swift_keep),open('parts.pkl','wb'))

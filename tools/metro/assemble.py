import trimesh, numpy as np, pickle, sys, json
parts,sk=pickle.load(open('parts3.pkl','rb'))
opened=len(sys.argv)>2 and sys.argv[2]=='open'
excl=set(json.loads(sys.argv[3])) if len(sys.argv)>3 else set()
H={'ajto_jobb':((0.79,0.6,-0.79),'y',70),'ajto_bal':((-0.79,0.6,-0.79),'y',-70),
   'motorhaztet':((0,0.885,-0.80),'x',62),'csomagtarto_ajto':((0,1.36,1.06),'x',-80)}
def grp(n): return n.split('__')[0]
def rot(m,g):
    if not opened or g not in H: return m
    p,a,ang=H[g]; ax=[0,1,0] if a=='y' else [1,0,0]
    m=m.copy(); m.apply_transform(trimesh.transformations.rotation_matrix(np.radians(ang),ax,p)); return m
def inner_shell(m):
    mat=m.visual.material
    if getattr(mat,'name','')!='geometro_Ok': return None
    t=trimesh.Trimesh(m.vertices.copy(),m.faces.copy(),process=False)
    key=np.round(m.vertices,4); _,inv=np.unique(key,axis=0,return_inverse=True); inv=inv.ravel()
    fn=t.face_normals*t.area_faces[:,None]
    acc=np.zeros((inv.max()+1,3))
    for k in range(3): np.add.at(acc,inv[m.faces[:,k]],fn)
    vn=acc[inv]; vn/=np.maximum(np.linalg.norm(vn,axis=1,keepdims=True),1e-9)
    mat2=mat.copy(); mat2.doubleSided=False; mat2.metallicRoughnessTexture=None; mat2.metallicFactor=0.0; mat2.roughnessFactor=0.6
    inner=trimesh.Trimesh(m.vertices-vn*0.008,m.faces[:,::-1],visual=trimesh.visual.TextureVisuals(uv=m.visual.uv.copy(),material=mat2),process=False)
    sh=trimesh.Trimesh(m.vertices-vn*0.035,m.faces.copy(),process=False)
    sh.visual=trimesh.visual.TextureVisuals(material=trimesh.visual.material.PBRMaterial(name='arnyek',baseColorFactor=[0,0,0,255],doubleSided=True))
    return inner,sh
inner={}; shadow={}
for k,v in parts.items():
    for i,m in enumerate(v):
        r=inner_shell(m)
        if r is not None: inner.setdefault(k,[]).append(r[0]); shadow.setdefault(k,[]).append(r[1])
        mat=m.visual.material
        if getattr(mat,'name','')=='geometro_Ok':
            mat.doubleSided=False; mat.metallicRoughnessTexture=None; mat.metallicFactor=0.0; mat.roughnessFactor=0.42
for k,v in inner.items():
    base=(k if '__' in k else k+'__lemez')
    parts[base+'_belsolemez']=v
    parts[base+'_arnyek']=shadow[k]
    parts[base+'_kulsolemez']=parts.pop(k)
for m in parts.get('kerekek__felni',[]):
    m.visual.material.metallicFactor=0.25; m.visual.material.roughnessFactor=0.45; m.visual.material.metallicRoughnessTexture=None
out=trimesh.Scene()
for k,v in parts.items():
    for i,m in enumerate(v):
        nm=k if i==0 else '%s__%d'%(k,i) if '__' not in k else '%s_%d'%(k,i)
        out.add_geometry(rot(m,grp(k)),node_name=nm,geom_name=nm)
for k,m in sk.items():
    if k in excl or any(k.startswith(e) for e in excl): continue
    out.add_geometry(rot(m,grp(k)),node_name=k,geom_name=k)
out.export(sys.argv[1])
# képek egyedi neve: a Godot így új fájlba (auto_v5_*.png) bontja ki őket, nem a régi import-beállításokkal
import struct
d=open(sys.argv[1],'rb').read()
jl=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+jl]); rest=d[20+jl:]
mn={}
for m in j.get('materials',[]):
    t=m.get('pbrMetallicRoughness',{}).get('baseColorTexture')
    if t: mn.setdefault(j['textures'][t['index']]['source'],m.get('name','tex'))
import unicodedata,re
for i,im in enumerate(j.get('images',[])):
    nm=unicodedata.normalize('NFKD',mn.get(i,'tex')).encode('ascii','ignore').decode()
    im['name']='v5_%02d_%s'%(i,re.sub('[^A-Za-z0-9_]','_',nm))
js=json.dumps(j,separators=(',',':')).encode()
js+=b' '*((4-len(js)%4)%4)
out=d[:12]+struct.pack('<I',len(js))+b'JSON'+js+rest
out=out[:8]+struct.pack('<I',len(out))+out[12:]
open(sys.argv[1],'wb').write(out)

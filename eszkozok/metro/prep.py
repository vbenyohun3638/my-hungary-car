import trimesh, numpy as np
from PIL import Image
sc=trimesh.load('/tmp/metro/metro.glb')
S=np.diag([1.392*1.07,1.392,1.392,1.0])
R=np.diag([-1,1,-1,1.0])
C=np.eye(4); C[:3,3]=[-0.257,0.524,0.2675]
T=S@R@C
# textures
base=np.array(Image.open('/tmp/metro/z/textures/geometro_Ok_baseColor.png').convert('RGB')).astype(float)
r,g,b=base[...,0],base[...,1],base[...,2]
blue=(b>r+25)&(b>g+15)
f=np.clip(b/125.0,0,1.15)
white=np.stack([236*f,236*f,232*f],-1)
white=0.7*np.array([238,238,234])+0.3*white
out=base.copy(); out[blue]=np.clip(white[blue],0,255)
Image.fromarray(out.astype(np.uint8)).save('tex/body_white.png')
win=np.array(Image.open('/tmp/metro/z/textures/Ventanas_FSF_baseColor.png').convert('L')).astype(float)
rgba=np.zeros(win.shape+(4,),np.uint8)
rgba[...,0:3]=np.clip(25+win*0.8,0,255)[...,None].astype(np.uint8)
rgba[...,3]=np.clip(85+win*0.6,0,255).astype(np.uint8)
Image.fromarray(rgba,'RGBA').save('tex/glass.png')
names={}
out_sc=trimesh.Scene()
for node in sc.graph.nodes_geometry:
    M,gn=sc.graph[node]; m=sc.geometry[gn].copy(); m.apply_transform(T@M)
    mat=m.visual.material
    print(node,gn,mat.name)
    if mat.name=='geometro_Ok':
        mat.baseColorTexture=Image.open('tex/body_white.png'); mat.emissiveTexture=None; mat.emissiveFactor=None
    if mat.name=='Ventanas_FSF':
        mat.baseColorTexture=Image.open('tex/glass.png'); mat.alphaMode='BLEND'
    out_sc.add_geometry(m,node_name='metro_'+mat.name+'_'+gn,geom_name='metro_'+mat.name+'_'+gn)
out_sc.export('metro_t.glb')
print(out_sc.bounds)

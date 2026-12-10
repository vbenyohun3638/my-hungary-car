import sys, os, numpy as np
os.environ['PYOPENGL_PLATFORM']='egl'
import trimesh, pyrender
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
sc = trimesh.load(src)
ps = pyrender.Scene.from_trimesh_scene(sc, bg_color=[0.75,0.82,0.9,1], ambient_light=[0.35,0.35,0.35])
def look(eye, tgt):
    eye=np.array(eye,float); tgt=np.array(tgt,float)
    f=tgt-eye; f/=np.linalg.norm(f); up=np.array([0,1,0.])
    r=np.cross(f,up); r/=np.linalg.norm(r); u=np.cross(r,f)
    m=np.eye(4); m[:3,0]=r; m[:3,1]=u; m[:3,2]=-f; m[:3,3]=eye; return m
views = {'side':([-8,0.75,0.0],[0,0.72,-0.05]), 'front':([0,0.95,-8],[0,0.62,0]), 'front34':([-3.6,1.5,-4.6],[0,0.6,-0.2]),
 'rear34':([-3.0,1.6,4.6],[0,0.6,0.4]), 'frontclose':([-1.3,1.05,-3.4],[0,0.66,-1.6]), 'rearclose':([1.2,1.1,3.4],[0,0.7,1.6])}
r = pyrender.OffscreenRenderer(900,600)
imgs=[]
for k,(e,t) in views.items():
    cam=pyrender.PerspectiveCamera(yfov=0.36)
    cn=ps.add(cam, pose=look(e,t))
    ln=ps.add(pyrender.DirectionalLight(intensity=3.5), pose=look([e[0]*0.5+2,6,e[2]*0.5-2],[0,0,0]))
    c,_=r.render(ps); imgs.append(Image.fromarray(c))
    ps.remove_node(cn); ps.remove_node(ln)
W=Image.new('RGB',(1800,600*((len(imgs)+1)//2)))
for i,im in enumerate(imgs): W.paste(im,((i%2)*900,(i//2)*600))
W.save(out)

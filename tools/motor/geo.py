# geometriai segédek a motorgenerátorhoz (scan koordináták, mm)
import numpy as np, trimesh
from trimesh.creation import cylinder, box, annulus
from shapely.geometry import Polygon, Point
from shapely import affinity
import shapely.ops

def _axis_T(p0, p1):
    p0=np.asarray(p0,float); p1=np.asarray(p1,float)
    d=p1-p0; L=np.linalg.norm(d)
    T=trimesh.geometry.align_vectors([0,0,1], d/L)
    T[:3,3]=(p0+p1)/2
    return T,L

def cyl(p0,p1,r,sec=24):
    T,L=_axis_T(p0,p1)
    return cylinder(radius=r,height=L,sections=sec,transform=T)

def tube(p0,p1,ro,ri,sec=24):
    T,L=_axis_T(p0,p1)
    return annulus(r_min=ri,r_max=ro,height=L,sections=sec,transform=T)

def bx(c,s,rot=None):
    T=np.eye(4); T[:3,3]=c
    if rot is not None: T[:3,:3]=rot
    return box(extents=s,transform=T)

def hexa(p0,p1,s):
    # hatlapú fej: s = kulcsméret (laptáv)
    return cyl(p0,p1,s/2/np.cos(np.pi/6),6)

def extrude(poly, h, T):
    # shapely poly a helyi XY síkon, Z irányban h vastag, majd T
    m=trimesh.creation.extrude_polygon(poly,h)
    m.apply_transform(T)
    return m

def frame(origin, axis):
    # helyi Z = axis, a többi tetszőleges merőleges
    a=np.asarray(axis,float); a/=np.linalg.norm(a)
    T=trimesh.geometry.align_vectors([0,0,1],a)
    T[:3,3]=origin
    return T

def gear_poly(r, teeth, depth, holes=()):
    pts=[]
    n=teeth*4
    for i in range(n):
        a=2*np.pi*i/n
        k=i%4
        rr = r if k in (1,2) else r-depth
        pts.append((rr*np.cos(a), rr*np.sin(a)))
    p=Polygon(pts)
    for (hx,hy,hr) in holes:
        p=p.difference(Point(hx,hy).buffer(hr,16))
    return p

def ring_poly(ro, ri, sec=48):
    return Point(0,0).buffer(ro,sec//4).difference(Point(0,0).buffer(ri,sec//4))

def sweep_tube(path, r, sec=14):
    # cső egy pontsorozat mentén (sima kör keresztmetszet)
    path=np.asarray(path,float)
    circ=Point(0,0).buffer(r, max(3,sec//4))
    return trimesh.creation.sweep_polygon(circ, path)

def smooth_path(pts, n=8):
    # Catmull-Rom görbe a megadott pontokon át
    P=np.asarray(pts,float); out=[]
    P2=np.vstack([P[0]*2-P[1],P,P[-1]*2-P[-2]])
    for i in range(1,len(P2)-2):
        p0,p1,p2,p3=P2[i-1],P2[i],P2[i+1],P2[i+2]
        for t in np.linspace(0,1,n,endpoint=False):
            t2,t3=t*t,t*t*t
            out.append(0.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t2+(-p0+3*p1-3*p2+p3)*t3))
    out.append(P[-1])
    return np.array(out)

def belt_loop(circles, n=120):
    # külső érintő hurok körök körül (2D): konvex burok mintavételezve
    pts=[]
    for (cx,cy,r) in circles:
        for a in np.linspace(0,2*np.pi,90,endpoint=False):
            pts.append((cx+r*np.cos(a), cy+r*np.sin(a)))
    from scipy.spatial import ConvexHull
    pts=np.array(pts); h=ConvexHull(pts)
    return pts[h.vertices]

def cat(L):
    L=[m for m in L if m is not None and len(m.faces)]
    return trimesh.util.concatenate(L)

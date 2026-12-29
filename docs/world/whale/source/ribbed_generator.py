# The whale: one skin over a height map (ribs under it, folds, throat pleats),
# with bare metal parts only where the skin is worn through.
import sys
import numpy as np,math
NAME=sys.argv[1];ALL=NAME=='whole'
from scipy.ndimage import gaussian_filter as GF, map_coordinates
src=open('/tmp/whale/ribs.py').read()
T=1600;ip0=lambda R,x:R[int(x*(T-1))];gf=lambda a,k:GF(a,k,mode='nearest')
exec(src.split("bays=[")[0].replace('np.sqrt(np.clip(t/.025,.02,1))','1').replace('r=R*(1-sag)','R=np.maximum(R,0);R=np.where(t<.13,np.interp(t,[0,.02,.05,.13],[112,108,116,ip0(R,.13)]),R);R=np.where(t<.2,gf(R,22),R);r=R*(1-sag)'),dict(globals(),ip0=lambda R,x:R[int(x*(T-1))],gf=lambda a,k:GF(a,k,mode='nearest')) if 0 else globals())                 # body, ribs, at(), strip(), add()
parts.clear();rng=np.random.default_rng(4)
NU,NV=1300,220
uu=np.linspace(0,1,NU);vv=np.sin(np.linspace(-np.pi/2,np.pi/2,NV))*.999
Ug,Vg=np.meshgrid(uu,vv,indexing='ij')
i=uu*(T-1);f=lambda a:np.interp(i,range(T),a)
Px,Py,Nx,Ny,Rr=f(P[:,0]),f(P[:,1]),f(n[:,0]),f(n[:,1]),f(r)
X=Px[:,None]+Nx[:,None]*Vg*Rr[:,None];Y=Py[:,None]+Ny[:,None]*Vg*Rr[:,None]
W=Rr[:,None];L=LEN
def noise(su,sv):
    a=GF(rng.normal(size=(NU,NV)),(su,sv),mode='nearest');return a/a.std()
ss=lambda a,b,x:np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1))
# round body
H=W*.44*np.sqrt(np.clip(1-Vg**2,0,1))
# ribs under the skin: soft ridges, the skin hollow between them
rel=Ug-LEAN*np.abs(Vg)**1.5
ridge=np.zeros_like(H);near=np.zeros_like(H)
for a in RIBS:
    x=(rel-a)*L;w=13+5*np.interp(a,t,R)/200
    ridge=np.maximum(ridge,np.exp(-(x/w)**2)+.35*np.exp(-np.abs(x)/(w*2.6)))
inribs=ss(RIBS[0]-.03,RIBS[0]+.01,rel)*(1-ss(RIBS[-1]+.01,RIBS[-1]+.05,rel))
H+=W*.19*ridge*ss(.02,.14,np.abs(Vg))
# backbone, the same way
H+=W*.10*np.exp(-(Vg*W/(W*.05+3))**2)*ss(.14,.26,Ug)*(1-ss(.93,.98,Ug))
# folds: skin gone slack, strung from rib to rib, crossing and forking
warp=noise(46,14)*.55+noise(16,8)*.18
q=Vg*7.5+warp*1.3+np.sin(Ug*60)*.15
fold=np.abs(np.sin(q*np.pi/2*1.0))**.55
patch=np.clip(.65+.45*noise(40,16),.1,1.2)
between=1-np.clip(ridge,0,1)*.85
if ALL:throat=np.ones_like(H)*(1-ss(.90,.97,Ug))*(1-.25*ss(.4,.8,Ug))
else:throat=ss(.02,.22,Vg+.75*(1-ss(.02,.17,Ug)))*(1-ss(.86,.95,Ug))
H+=W*.050*(fold-1)*patch*between*inribs*(1-throat)
mline0=np.interp(Ug,np.linspace(0,.215,40),.02+.20*np.linspace(0,1,40)**1.6+.10*ss(.15,.215,np.linspace(0,.215,40)))
# fine crazing everywhere, like dried hide
g1=noise(5,2.6);g2=noise(2.4,1.6);cr=np.abs(noise(9,4.5))
H+=(1.5*g1+.55*g2)*np.clip(W/160,.2,1)*(1-.5*throat)
hq=Vg*11+noise(70,16)*1.1+noise(20,7)*.25;hf=np.abs(np.sin(hq*np.pi/2))**.5;hp=np.clip(.45+.5*noise(45,12),0,1)
head=(1-inribs)*(1-throat)*(Vg<mline0-.10)
H+=W*.030*(hf-1)*hp*head
# throat pleats: long round folds with sharp grooves, chin to chest
NP=11
th=np.arcsin(np.clip(Vg,-1,1))/np.pi          # evenly round the body, so they crowd at the edges
pv=th*2*NP+.5+.10*np.sin(Ug*38+Vg*3)+.13*noise(60,12)
pleat=np.abs(np.sin(np.pi*pv))**.5
H+=W*.085*(pleat-1)*throat
# colour: old hide, the same all over; darker down in the folds
skin=np.array([.47,.405,.365]);slate=np.array([.36,.385,.41])
mot=np.clip(.35+.30*noise(26,12)+.12*g1,0,1)[...,None]
C=skin*(1-mot)+slate*mot
occ=1-.55*(1-fold)*patch*between*inribs*(1-throat)-.62*(1-pleat)*throat-.45*(1-hf)*hp*head
C=C*np.clip(occ,.18,1)[...,None]
# where the skin is thin over a rib it is paler, stretched
# and worn through along the crest, where the metal of the rib shows
crest=np.zeros_like(H)
for a in RIBS:
    x=(rel-a)*L;w=(13+5*np.interp(a,t,R)/200)*.62;crest=np.maximum(crest,1-ss(.55,1.1,np.abs(x/w)+.16*g1))
wear=.8*ss(-.35,.55,noise(9,12)+.3*g1)
M=crest*wear*ss(.05,.12,np.abs(Vg))*(1-ss(.99,1,np.abs(Vg)))
C=C*(1-M[...,None])+np.array([.52,.56,.60])*M[...,None]
def grid(A):return A
dxu,dyu,dzu=[np.gradient(A,axis=0) for A in(X,Y,H)];dxv,dyv,dzv=[np.gradient(A,axis=1) for A in(X,Y,H)]
nx=dyu*dzv-dzu*dyv;ny=dzu*dxv-dxu*dzv;nz=dxu*dyv-dyu*dxv
sg=np.sign(nz+1e-9);l=np.sqrt(nx**2+ny**2+nz**2)+1e-9;N=np.stack([nx*sg/l,ny*sg/l,nz*sg/l],-1)

# ---- the parts drawn over it
metal=[]
def cut():
    out=list(parts);parts.clear();return out
# the tear, ragged and stretched between two ribs
def hole(u0,u1,v0,v1,seed,cols,jag=.16,m=30):
    rg=np.random.default_rng(seed);w=np.linspace(0,2*np.pi,m+1)[:-1];z=1+GF(rg.normal(size=m),.8,mode='wrap')*jag*1.6
    for q,c in enumerate(cols):
        k=1-.17*q;pts=[]
        for x,zz in zip(w,z*(1+.03*q*np.sin(w*7))):
            cx=np.sign(math.cos(x))*abs(math.cos(x))**.75;cy=np.sign(math.sin(x))*abs(math.sin(x))**.75
            v=(v0+v1)/2+(v1-v0)/2*k*zz*cy;pts.append(at(lean((u0+u1)/2+(u1-u0)/2*k*zz*cx,v),v))
        add(pts,c)
0 and hole(RIBS[2]+.012,RIBS[4]-.012,.16,.80,3,[(.46,.25,.18),(.33,.15,.11),(.17,.07,.06),(.07,.03,.03)])
torn=cut()
def bone_(k,s,V,w0,w1,point=False):
    rad=ip(RIBS[k]*(T-1),R);w=rad*.042+1.5;h=np.interp(V,[V[0],(V[0]+V[-1])/2,V[-1]],[w*w0,w,w*w1])
    if point:h=np.interp(V,[V[0],1,V[-1]],[w*w0,w,1])
    strip([at(lean(RIBS[k],v)+.005*max(0,v-1),s*v) for v in V],h,(0,0,0))
0 and bone_(3,1,np.linspace(.165,.79,9),.7,.7)
grade=np.sin(np.linspace(.55,2.75,len(RIBS)))
for k,g in enumerate(grade):
    for s in(-1,1):bone_(k,s,np.concatenate([[.985],np.linspace(1,1+(.27 if s<0 else .13)*g+.03,5)]),.75,.1,True)
metal=cut()
sleeve=cut()
sil=[at(u,-1) for u in np.linspace(.0005,1,420)]+[at(u,1) for u in np.linspace(1,.0005,420)]
Re=ip(0,r);C0=np.array([*P[0],0]);dv=np.array([*d[0],0]);nv=np.array([*n[0],0]);zv=np.array([0,0,1.])
TI=.50;ax=-dv*math.sqrt(1-TI**2)+zv*TI;bv=dv*TI+zv*math.sqrt(1-TI**2)
ro=np.linspace(1,0.02,150);an=np.linspace(0,2*np.pi,361);Ro,An=np.meshgrid(ro,an,indexing='ij')
wob=1+.05*np.sin(An*2+.6)+.035*np.sin(An*3+2)
Q=Ro/(1+(wob-1)*np.sin(np.pi*np.clip(Ro,0,1)))
puck=np.abs(np.sin(An*NP+.35*np.sin(An*3)))**.5
h=.17*np.exp(-((Q-.80)/.13)**2)-.15*(1-ss(.40,.70,Q))-.15*(1-ss(.08,.36,Q))
h+=.075*(puck-1)*ss(.50,.62,Q)*(1-.5*ss(.9,1,Q))
ring=ss(.44,.47,Q)*(1-ss(.565,.60,Q))           # a metal ring in the flesh, in worn segments
seg=np.abs(np.sin(An*NP));gap=1-ss(.10,.26,seg)
ring2=ss(.25,.27,Q)*(1-ss(.35,.38,Q));seg2=1-ss(.12,.3,np.abs(np.sin(An*NP+np.pi/2)))
# no two segments alike, and flesh has crept over some of them
kk=np.floor(An*NP/np.pi+.0).astype(int)%(2*NP);cover=np.random.default_rng(8).uniform(0,1,2*NP)[kk]
ring=ring*np.where(cover<.32,0,1)*(1-ss(.50+.05*np.cos(cover*40),.56+.05*np.cos(cover*40),Q));ring2=ring2*np.where(cover[::1]>.75,0,1)
h+=.05*ring*(1-gap)+.035*ring2*(1-seg2)
E3=C0+(nv*(Ro*np.cos(An))[...,None]+bv*(Ro*np.sin(An))[...,None]+ax*h[...,None])*Re
nn=np.cross(np.gradient(E3,axis=0),np.gradient(E3,axis=1));nn/=np.linalg.norm(nn,axis=-1)[...,None]+1e-9
if (nn@ax).mean()<0:nn=-nn
oc=np.interp(Q,[0,.2,.36,.46,.62,.8,1],[0,.03,.12,.30,.55,1,.95])*(1-.5*(1-puck)*ss(.5,.62,Q))
fl=np.array([.47,.36,.33])*(1-ss(.6,.95,Q))[...,None]+(np.array([.42,.395,.385]))*ss(.6,.95,Q)[...,None]
EC=fl*oc[...,None]
EM=.85*np.clip(ring*(1-gap),0,1)+.8*ring2*(1-seg2)
hue=ss(.45,.59,Q)[...,None];mc=(np.array([.40,.47,.60])*(1-hue)+np.array([.60,.52,.42])*hue)   # heat-stained, or just old
mc=mc*(np.where(Q<.42,.35,.62)*(.75+.4*cover))[...,None]
EC=EC*(1-EM[...,None])+mc*EM[...,None]
rim=[C0[:2]+(nv*math.cos(x)+bv*math.sin(x))[:2]*Re for x in np.linspace(0,-np.pi,60)]   # its front edge is the end of the head
fr=[C0[:2]+(nv*math.cos(x)+bv*math.sin(x))[:2]*Re*1.0 for x in np.linspace(0,-np.pi,60)]
sil=[at(u,-1) for u in np.linspace(.0005,1,420)]+[at(u,1) for u in np.linspace(1,.0005,420)]+fr
allp=np.array(sil+[p for q in metal for p in q[0]]);c0=(allp.max(0)+allp.min(0))/2
print(len(torn),len(metal),(allp.max(0)-allp.min(0))*S)
V8=np.concatenate([((X-c0[0])*S)[...,None],((Y-c0[1])*S)[...,None],N,C,M[...,None]],-1).astype('<f4')
a,b,c,d_=V8[:-1,:-1],V8[1:,:-1],V8[1:,1:],V8[:-1,1:]
b1=np.stack([a,b,c,a,c,d_],2).ravel()
V9=np.concatenate([((E3[...,:2]-c0)*S),nn,EC,EM[...,None]],-1).astype('<f4')
a,b,c,d_=V9[:-1,:-1],V9[1:,:-1],V9[1:,1:],V9[:-1,1:]
np.concatenate([b1,np.stack([a,b,c,a,c,d_],2).ravel()]).tofile(f'/tmp/whale/{NAME}.bin')
def lua(ps,col=True):return "{"+",".join("{name='p',shape={%s}%s%s}"%(",".join("%.0f"%v for v in((p-c0)*S).ravel()),",color={%.3f,%.3f,%.3f}"%tuple(c) if col else "",",layer='detail'" if ly else "") for p,c,ly in ps)+"}"
lines=[]
open(f'/tmp/whale/{NAME}.lua','w').write("return {torn=%s,metal=%s,sleeve=%s,outline={%s},lines={%s}}"%(lua(torn),lua(metal,False),lua(sleeve),
  ",".join("%.0f"%v for v in((np.array(sil)-c0)*S).ravel()),",".join("{"+",".join("%.0f"%v for v in((np.array(q)-c0)*S).ravel())+"}" for q in lines)))

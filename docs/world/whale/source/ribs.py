import numpy as np,math
exec(open('/tmp/whale/trace.py').read().split('def build(')[0])   # sketch A's body
def bent(total,start):
    k=np.interp(t,[0,.2,.5,.8,1],[.35,.7,1,1.25,1.5]);a=np.cumsum(k);a=a/a[-1]*total+start
    return np.cumsum(np.c_[np.cos(a),np.sin(a)],axis=0)*LEN/T
R=R*1.12
P=bent(math.radians(165),math.radians(-75));d,n=frame(P)
RIBS=np.array([.25,.335,.42,.505,.59,.672,.75,.82])      # evenly spaced, closing up to the tail
LEAN=.030
ends=RIBS+LEAN
# the skin hangs on the ribs: full width at each rib, sunk in between them
sag=np.zeros(T)
for a,b in zip(ends,ends[1:]):
    m=(t>=a)&(t<=b);x=(t[m]-a)/(b-a);sag[m]=.15*np.sin(np.pi*x)**.8
m=(t>.10)&(t<ends[0]);sag[m]=.09*np.sin(np.pi*(t[m]-.10)/(ends[0]-.10))   # the neck, behind a solid skull
m=t>ends[-1];sag[m]=.10*np.sin(np.pi*np.clip((t[m]-ends[-1])/.10,0,1))
r=R*(1-sag)*np.sqrt(np.clip(t/.025,.02,1))*np.clip((1-t)/.06,.05,1)
ip=lambda i,a:np.interp(i,range(T),a)
def at(u,v):
    i=np.clip(u,0,1)*(T-1);f=lambda a:np.array([ip(i,a[:,0]),ip(i,a[:,1])]);return f(P)+f(n)*v*ip(i,r)
parts=[]
def add(p,c,ly=None):
    k=[np.array(p[0])]
    for q in p[1:]:
        if np.hypot(*(q-k[-1]))>2.5:k.append(q)
    if np.hypot(*(k[0]-k[-1]))<2.5:k.pop()
    if len(k)>2:parts.append((np.array(k),tuple(c),ly))
def strip(c,h,col,ly=None):
    c=np.array(c);g=np.gradient(c,axis=0);g/=np.hypot(g[:,0],g[:,1])[:,None];z=np.c_[-g[:,1],g[:,0]]*np.array(h)[:,None];add(list(c+z)+list((c-z)[::-1]),col,ly)
skin=np.array([.50,.49,.47]);bone=np.array([.64,.61,.55])
lean=lambda a,v:a+LEAN*abs(v)**1.5
U=np.linspace(0,1,150)
for a,b in ((0,.12),(.12,.72),(.72,.86),(.86,.94),(.94,.975),(.975,1)):
    w=[a]+[u for u in U if a<u<b]+[b];add([at(u,-1) for u in w]+[at(u,1) for u in w[::-1]],skin*.8)
bays=[(None,RIBS[0])]+list(zip(RIBS,RIBS[1:]))+[(RIBS[-1],.905)]
TORN=(3,4)
for s in (-1,1):
    for k,(a,b) in enumerate(bays):
        V=np.linspace(.03,.95,8);c=skin*(1+.03*(-1)**k)          # the same skin on both sides
        if a is None:                                             # skull and neck: one smooth piece
            Y=np.linspace(-.95,.95,15);X=np.linspace(lean(b,.95),.006,26)[1:]
            if s==1:add([at(lean(b,v),v) for v in Y]+[at(u,.95) for u in X]+[at(u,-.95) for u in X[::-1]],c,"detail")
            continue
        add([at(lean(a,v),s*v) for v in V]+[at(u,s*.95) for u in np.linspace(lean(a,.95),lean(b,.95),8)[1:-1]]+[at(lean(b,v),s*v) for v in V[::-1]],c,"detail")
        # skin pulled tight between two ribs: shallow folds running from rib to rib
        if s==1 and k in TORN:continue
        for j,v in enumerate((.42,.70)):
            x=np.linspace(.16,.84,7);z=.07*np.sin(np.pi*x)
            strip([at(lean(a,v)+(b-a)*q,s*(v-w+.03*math.sin(k*2+j))) for q,w in zip(x,z)],6*np.sin(np.linspace(.1,3.04,7))*min(1,ip(a*(T-1),R)/150),c*.45,"detail")
# the tear is where the skin between ribs has gone; the rib in it still stands
a,b,c_=RIBS[2],RIBS[3],RIBS[4]
for q,c in enumerate([(.40,.20,.14),(.30,.135,.10),(.15,.065,.055)]):
    e=.010*q;lo=.14+.06*q;hi=.86-.07*q;x0=a+.010+e;x1=c_-.010-e
    V=np.linspace(lo,hi,6);J=[0,.012,.002,.014,.004,.010]
    add([at(lean(x0+J[i],v),v) for i,v in enumerate(V)]+[at(lean(x1-J[5-i],v),v) for i,v in list(enumerate(V))[::-1]],c)
# ribs: one piece each side, from the backbone out, ending just past the skin
grade=np.sin(np.linspace(.55,2.75,len(RIBS)))
for a,g in zip(RIBS,grade):
    rad=ip(a*(T-1),R)
    for s in (-1,1):
        tip=1+(.26 if s<0 else .12)*g+.03
        V=np.concatenate([np.linspace(.03,.95,8),np.linspace(1,tip,4)])
        c=[at(lean(a,v)+.005*max(0,v-1),s*v) for v in V]
        w=(rad*.040+2)*np.interp(V,[0,.15,.6,1,tip],[.7,1,1,1.0,.08])
        strip(c,w,bone*.88)
# backbone, from the skull to the tail
u=np.linspace(.17,.955,34);h=np.interp(u,t,R)*.030+2;h[0]=h[-1]=1.5;strip([at(x,0) for x in u],h,bone*.88)
A=np.concatenate([p[0] for p in parts]);c0=(A.max(0)+A.min(0))/2;print(len(parts),(A.max(0)-A.min(0))*S)
with open("/tmp/whale/ribs.lua","w") as f:
    f.write("return {\n")
    for p,c,ly in parts:f.write("{name='p',shape={%s},color={%.3f,%.3f,%.3f}%s},\n"%(",".join("%.0f"%v for v in ((p-c0)*S).ravel()),*c,",layer='detail'" if ly else ""))
    f.write("}\n")

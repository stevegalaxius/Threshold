import numpy as np,math
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter as G
S=3.7;T=1600;t=np.linspace(0,1,T)
# sketch A's own numbers (body.py, husk)
pts=np.array([(130,900),(420,790),(850,720),(1300,770),(1750,830),(2060,760),(2300,610)],float)
R=G(np.interp(t,np.linspace(0,1,10),[60,150,215,250,238,190,150,96,50,10]),25)
P0=CubicSpline(np.linspace(0,1,7),pts)(t);LEN=np.hypot(*np.diff(P0,axis=0).T).sum()
limbs=[]
for i in range(9):
    x=520+i*165;up=i%2==0 or i>5;y=760+60*np.sin(i);s=-1 if up else 1;l=260+110*np.sin(i*2.1)+120
    limbs.append((s,CubicSpline(np.linspace(0,1,4),np.array([(x,y),(x+60,y+s*l*.45),(x+175,y+s*l*.8),(x+300,y+s*l*(.93+.05*(i%3)))]))(np.linspace(0,1,15)),np.interp(np.linspace(0,1,15),np.linspace(0,1,5),[46,36,22,13,1])))
def frame(P):
    d=np.gradient(P,axis=0);d/=np.hypot(d[:,0],d[:,1])[:,None];return d,np.c_[-d[:,1],d[:,0]]   # n: toward the belly (down)
def build(name,P):
    d0,n0=frame(P0);d,n=frame(P)
    r=R*(1+.07*np.sin(t*31)+.065*np.sin(t*53+1))*np.sqrt(np.clip(t/.025,0.02,1))*np.clip((1-t)/.06,.05,1)
    def at(u,v):
        i=np.clip(u,0,1)*(T-1);f=lambda a:np.array([np.interp(i,range(T),a[:,0]),np.interp(i,range(T),a[:,1])]);return f(P)+f(n)*v*np.interp(i,range(T),r)
    parts=[]
    def add(p,c,ly=None):
        k=[np.array(p[0])]
        for q in p[1:]:
            if np.hypot(*(q-k[-1]))>2.5:k.append(q)
        if np.hypot(*(k[0]-k[-1]))<2.5:k.pop()
        if len(k)>2:parts.append((np.array(k),c,ly))
    def strip(c,h,col,ly=None):
        c=np.array(c);g=np.gradient(c,axis=0);g/=np.hypot(g[:,0],g[:,1])[:,None];z=np.c_[-g[:,1],g[:,0]]*np.array(h)[:,None];add(list(c+z)+list((c-z)[::-1]),col,ly)
    bone=(.66,.63,.57);skin=np.array([.47,.45,.42]);roots=[]
    for s,c,h in limbs:           # behind the body, as in the sketch
        # where it leaves the body, and carry it over rigidly
        q=[]
        for p in c:
            i=np.argmin(((P0-p)**2).sum(1));q.append((i,abs((p-P0[i])@n0[i])/R[i]))
        j=next((k for k,(i,v) in enumerate(q) if v>.9),4);i=q[j][0];M0=np.c_[d0[i],n0[i]];M=np.c_[d[i],n[i]]
        c2=(c-P0[i])@M0@M.T+P[i];strip(c2,h,bone);roots.append((s,i/(T-1)))
    U=np.concatenate([[0,.004,.012],np.linspace(.025,1,76)])
    for a,b in ((0,.12),(.12,.72),(.72,.86),(.86,.94),(.94,.975),(.975,1)):
        w=[a]+[u for u in U if a<u<b]+[b];add([at(u,-1) for u in w]+[at(u,1) for u in w[::-1]],tuple(skin*.9))
    # skin between the ribs; ribs lean back along the body, as the sketch's do
    lean=lambda u,v:u+.055*abs(v)**1.3*min(1,(1-u)*4)*min(1,.35+u*3)
    for s in (-1,1):
        rs=sorted(u for q,u in roots if q==s)
        rr=[]                      # every spine's root is a rib; fill the gaps evenly
        for a,b in zip([.0]+rs,rs+[1.0]):
            m=max(1,round((b-a)/.07));rr+=[a+(b-a)*k/m for k in range(m)]
        rr=[max(0,x-(.055*min(1,.35+x*3)*min(1,(1-x)*4) if x>0 else 0)) for x in rr]+[.93];rr=sorted(x for x in set(rr) if x==0 or .03<x<=.93)
        for k,(a,b) in enumerate(zip(rr,rr[1:])):
            if b-a<.02:continue
            V=np.linspace(.03,.95,7);c=skin*(1.42 if s<0 else .55)*np.array([(1.03,1,.95),(.96,1.0,1.03),(1,.99,.99)][k%3])
            add([at(lean(a,v),s*v) for v in V]+[at(lean((a+b)/2,.9),s*.90)]+[at(lean(b,v),s*v) for v in V[::-1]],tuple(c),"detail")
            # folds in the dried skin, following the ribs
            for m,(x,v0,v1) in enumerate([(.36,.12,.62),(.68,.38,.90)]):
                V=np.linspace(v0,v1,7);strip([at(lean(a+(b-a)*(x+.05*math.sin(j*.9+k*2)),v),s*v) for j,v in enumerate(V)],7*np.sin(np.linspace(.1,3.04,7))*min(1,np.interp(a,t,R)/150),tuple(c*.38),"detail")
        for a in rr[1:-1]:
            sp=min([abs(lean(a,1)-u) for u in rs]+[9])<.012
            V=np.linspace(.04,.99 if sp else .90,9);rad=np.interp(a,t,R)
            strip([at(lean(a,v),s*v) for v in V],rad*.052*np.interp(np.linspace(0,1,9),[0,.2,.7,1],[.5,1,1,1.15 if sp else .25])+1.5,tuple(np.array(bone)*(.92 if s<0 else .74)),"detail")
    # the tear, across the backbone and the flank under it
    cu,cv=.40,.32
    for q,(k,c) in enumerate([(1,(.40,.20,.14)),(.76,(.30,.135,.10)),(.50,(.15,.065,.055))]):
        w=np.linspace(0,2*np.pi,17)[:-1];z=1+.13*np.sin(w*3+1)+.10*np.sin(w*5+q*.6)
        add([at(cu+.082*k*z[i]*math.cos(x),cv+.46*k*z[i]*math.sin(x)) for i,x in enumerate(w)],c)
    # the backbone's ridge, broken by the tear
    for a,b in ((.01,.325),(.475,.95)):
        u=np.linspace(a,b,16);h=np.interp(u,t,R)*.035+2;h[0]=h[-1]=1.5;strip([at(x,0) for x in u],h,bone)
    A=np.concatenate([p[0] for p in parts]);c0=(A.max(0)+A.min(0))/2;print(name,len(parts),(A.max(0)-A.min(0))*S)
    with open(f"/tmp/whale/{name}.lua","w") as f:
        f.write("return {\n")
        for p,c,ly in parts:f.write("{name='p',shape={%s},color={%.3f,%.3f,%.3f}%s},\n"%(",".join("%.0f"%v for v in ((p-c0)*S).ravel()),*c,",layer='detail'" if ly else ""))
        f.write("}\n")
build("traceA",P0)
def bent(total,start):
    k=np.interp(t,[0,.2,.5,.8,1],[.35,.7,1,1.25,1.5]);a=np.cumsum(k);a=a/a[-1]*total+start
    # drawn head left, belly down: heading right and turning down
    return np.cumsum(np.c_[np.cos(a),np.sin(a)],axis=0)*LEN/T
build("traceAB",bent(math.radians(165),math.radians(-75)))

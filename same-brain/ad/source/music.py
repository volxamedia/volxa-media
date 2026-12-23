import numpy as np, wave
from scipy.signal import butter,sosfilt
SR=44100;N=SR*30;B=.5;rng=np.random.default_rng(4)
L=np.zeros(N+SR*3);Rr=np.zeros(N+SR*3);send=np.zeros(N+SR*3)
def f(m):return 440*2**((m-69)/12)
def add(x,t,g=1,pan=0,rev=0):
    i=int(t*SR); 
    if i<0: x=x[-i:];i=0
    j=min(len(L),i+len(x));x=x[:j-i]*g;L[i:j]+=x*(1-max(0,pan));Rr[i:j]+=x*(1+min(0,pan));send[i:j]+=x*rev
def T(d):return np.arange(int(d*SR))/SR
def filt(x,k,fc):return sosfilt(butter(2,np.array(fc)/(SR/2),k,output='sos'),x)
def kick():t=T(.28);return np.sin(2*np.pi*(48*t+ 9*(1-np.exp(-t*32))))*np.exp(-t*11)
def clap():
    t=T(.2);n=filt(rng.normal(size=len(t)),'band',[900,4500]);e=sum(np.exp(-np.maximum(t-d,0)*45)*(t>=d) for d in(0,.011,.022));return n*e*.6
def hat(d=.05):t=T(d);return filt(rng.normal(size=len(t)),'high',7000)*np.exp(-t*(3.5/d))*.5
def bass(m,d):t=T(d);p=f(m)*t;x=np.sin(2*np.pi*p)+.35*np.sin(4*np.pi*p)*np.exp(-t*9);return x*np.minimum(1,t*200)*np.exp(-t*3.5)*np.minimum(1,(d-t)*60)
def mar(m,d=.5):t=T(d);w=f(m)*2*np.pi*t;return (np.sin(w)+.28*np.sin(4*w)*np.exp(-t*22)+.12*np.sin(9.2*w)*np.exp(-t*50))*np.exp(-t*7)*np.minimum(1,t*400)
def pluck(m,d=.35):
    t=T(d);w=f(m)*2*np.pi*t;return sum(np.sin(k*w)/k*np.exp(-t*(5+3*k)) for k in range(1,6))*np.minimum(1,t*300)*np.minimum(1,(d-t)*50)
def pad(ms,d):t=T(d);e=np.minimum(1,t*6)*np.minimum(1,(d-t)*6);return sum(np.sin(2*np.pi*f(m)*t*(1+q))/3 for m in ms for q in(0,.003))*e/2
def noise(d,a,b,up=True):
    t=T(d);n=rng.normal(size=len(t));lo=filt(n,'band',[300,1200]);hi=filt(n,'band',[1500,7000]);k=t/d;k=k if up else 1-k;return (lo*(1-k)+hi*k)*np.sin(np.pi*np.minimum(t/d,1))**1.5
# chords: C  Am  F  G (happy), 1 bar=2s
CH=[(48,[60,64,67]),(45,[57,60,64]),(41,[57,60,65]),(43,[59,62,67])]
MEL=[[76,None,79,76,None,72,74,None],[72,None,76,72,None,69,71,72],[69,None,72,77,None,76,72,None],[74,None,74,79,None,77,74,71]]
for bar in range(15):
    t0=bar*2;root,ch=CH[bar%4];last=bar==14;intro=bar==0
    if bar==14: root,ch=CH[0]
    dark= t0 in(16,)
    for b in range(4):
        t=t0+b*.5
        if last and b>1:break
        if not(bar==0): add(kick(),t,.62)
        if b%2==1 and not intro:add(clap(),t,.42,0,.25)
        if not intro:
            add(hat(),t+.25,.22,.3);add(hat(.03),t+.125,.09,-.3);add(hat(.03),t+.375,.09,-.3)
        if not intro:
            add(bass(root-12+12*(b%2),.24),t,.36);add(bass(root,.2),t+.25+.0,.26)
        else: add(hat(.03),t,.25)
    for b in range(8):
        t=t0+b*.25
        if last and b>3:break
        if b%2==1 or intro:
            for q,m in enumerate(ch):add(pluck(m+(12 if intro else 0),.22),t,.075 if not intro else .05,(q-1)*.4,.2)
        m=MEL[bar%4][b]
        if m and not intro:
            if last:continue
            add(mar(m),t,.2 if bar%8<4 or bar>10 else .15,-.15,.3)
            if bar>=10:add(mar(m+12,.3),t,.06,.3,.3)
    add(pad([c for c in ch],2.05),t0,.05,0,.3)
for i,m in enumerate([72,76,79,84]):add(mar(m,1.6),28+i*.125,.2,0,.5)
for m in[48,60,64,67,72]:add(mar(m,2)+.0,28.5,.14,0,.5)
add(kick(),28.5,.6)
music=np.stack([L,Rr]).copy();ms=send.copy();L[:]=0;Rr[:]=0;send[:]=0
# sfx
def tick(p=1):t=T(.09);return np.sin(2*np.pi*900*p*t)*np.exp(-t*55)
def pp(m=84):t=T(.14);return np.sin(2*np.pi*np.cumsum(f(m-10)+(f(m)-f(m-10))*np.minimum(1,t*16))/SR)*np.exp(-t*22)
def ding(t,g=.2):
    for i,m in enumerate([84,88,91,96]):add(mar(m,.9),t+i*.055,g,0,.5)
def cheer(d,g,t):
    x=np.zeros(int(d*SR));tt=T(d)
    for k in range(26):
        p=rng.uniform(260,620);vib=np.cumsum(p*(1+.03*np.sin(2*np.pi*rng.uniform(4,7)*tt+rng.uniform(0,6))+.12*np.sin(np.pi*tt/d)))/SR;s=sum(np.sin(2*np.pi*h*vib)*a for h,a in((1,.5),(2,1),(3,.7),(4,.35)));x+=s*np.minimum(1,np.maximum(0,tt-rng.uniform(0,.15))*12)*rng.uniform(.4,1)
    x=filt(x,'band',[500,2600])/14+filt(rng.normal(size=len(tt)),'band',[800,3500])*.25
    add(x*np.minimum(1,tt*15)*np.exp(-tt*2.2)*np.minimum(1,(d-tt)*8),t,g,0,.35)
def splat(t):
    x=T(.6);n=filt(rng.normal(size=len(x)),'low',900)*np.exp(-x*9)*1.6;b=np.sin(2*np.pi*np.cumsum(90+220*np.exp(-x*14))/SR)*np.exp(-x*8);add(n+b,t,.4,0,.25)
    for k in range(7):add(pp(60+rng.integers(0,14)),t+.12+k*.07,.12,rng.uniform(-.5,.5))
def drum(t,d):
    k=0
    while k<d:add(filt(rng.normal(size=1800),'band',[200,2500])*np.exp(-np.arange(1800)/420),t+k,.1+.22*k/d);k+=.042
def boom(t,g=.5):x=T(.5);add(np.sin(2*np.pi*(45*x+6*(1-np.exp(-x*20))))*np.exp(-x*7),t,g,0,.2)
for c in[4,6,9,13,15.5,18.5,20.5,23.5,25.5,27.5]:add(noise(.34,0,0),c-.2,.2,0,.15)
for i in range(3):add(tick([1,1,1.25][i]),i*.66,.35);add(pp(76+i*2),.18+i*.05,.1)
drum(1.3,.68)
for h,g in((2,.5),(7.7,.34),(14.55,.36),(19.75,.36)):ding(h,.17);cheer(1.5,g,h+.04)
boom(2,.55);cheer(1.7,.3,4.1);cheer(1.9,.5,23.6);cheer(2,.4,28.5)
for k in range(3):add(pp(74+2*k),6.5+k*.12,.16)
drum(7.1,.55)
for i,k in enumerate((9.35,10.35,11.0)):add(tick(1+.12*i),k,.35)
boom(11.35,.5)
x=T(.55);add(np.sin(2*np.pi*np.cumsum(1250*np.exp(-x*2.4))/SR)*np.minimum(1,x*20)*np.minimum(1,(.55-x)*8),11.65,.11,0,.2);splat(12.2)
for i in range(4):add(noise(.16,0,0),13.55+i*.12,.12);add(pp(72+3*i),14.55+.09*i,.18)
for k in range(5):add(pp(70+[0,3,-5,5,7][k]),15.6+k*.14,.14)
for i,m in enumerate((56,55)):add(pluck(m,.5),16.62+i*.2,.22,0,.4)
boom(17.25,.6)
for i,m in enumerate((67,66,65,61)):add(pluck(m,.35)+.5*pluck(m-12,.35),17.27+i*.13,.17,0,.3)
for i,k in enumerate((18.9,19.12,19.34)):add(pp(80+3*i),k,.24)
for i in range(4):add(mar(84+2*i,.4),20.86+i*.72,.17,0,.3);add(mar(91+2*i,.4),20.92+i*.72,.12,0,.3)
for i in range(8):add(mar([60,62,64,67,69,72,74,76][i],.3),20.62+i*.3,.12,.2,.2)
boom(25.62,.75);add(filt(rng.normal(size=int(.5*SR)),'low',1800)*np.exp(-T(.5)*9),25.62,.35,0,.4)
for k in(26.27,26.5,26.75):
    x=T(.3);add(np.sin(2*np.pi*np.cumsum(170+520*x/.3+60*np.sin(2*np.pi*22*x))/SR)*np.exp(-x*9),k,.26)
add(pp(88),27.92,.25)
def rv(x):
    out=np.zeros((2,len(x)))
    for c,ds in enumerate(((.0297,.0371,.0411,.0437),(.0313,.0353,.0423,.0461))):
        for d in ds:
            n=int(d*SR);y=x.copy()
            for i in range(n,len(y),n):
                e=min(i+n,len(y));y[i:e]+=.72*y[i-n:i-n+e-i]
            out[c]+=y*.22
    return out
sx=np.stack([L,Rr])+rv(send)*.35;mu=music+rv(ms)*.35
env=np.convolve(np.abs(sx).max(0),np.ones(4000)/4000,'same');duck=1-.35*np.clip(env/.12,0,1)
mix=(mu*duck*.95+sx)[:,:N];mix[:,-int(.35*SR):]*=np.linspace(1,0,int(.35*SR));mix=np.tanh(mix*1.25)*.9/np.tanh(1.25)
mix=np.stack([filt(m,'high',32) for m in mix]);print('peak',abs(mix).max());mix*=.89/abs(mix).max()
w=wave.open('ad.wav','wb');w.setnchannels(2);w.setsampwidth(2);w.setframerate(SR);w.writeframes((mix.T*32767).astype('<i2').tobytes())

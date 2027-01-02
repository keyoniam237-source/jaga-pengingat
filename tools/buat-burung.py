# Kicau burung buatan (sintesis, tanpa rekaman orang lain): python3 tools/buat-burung.py <folder wav>
import numpy as np,wave,sys
R=44100;rg=np.random.default_rng(11)
def nada(f,d,a=1,h=.06,getar=0,gf=28,naik=.012,turun=.03):
    """f = titik-titik frekuensi (Hz) sepanjang nada"""
    n=int(d*R);t=np.arange(n)/R;x=np.linspace(0,1,len(f));F=np.interp(np.linspace(0,1,n),x,f);k=max(3,int(.006*R));F=np.convolve(np.pad(F,k,'edge'),np.ones(2*k+1)/(2*k+1),'same')[k:-k]
    F=F*(1+getar*np.sin(2*np.pi*gf*t))*(1+.0025*np.convolve(rg.standard_normal(n),np.ones(300)/300,'same')*17);p=2*np.pi*np.cumsum(F)/R
    e=np.minimum(1,t/naik)*np.minimum(1,(d-t)/turun);e=np.sin(np.clip(e,0,1)*np.pi/2)**2*(.8+.2*np.sin(np.pi*t/d));return a*e*(np.sin(p)+h*np.sin(2*p+.4)+h*.35*np.sin(3*p))
class L:
    def __init__(s,d): s.n=int(d*R);s.k=np.zeros(s.n);s.r=np.zeros(s.n);s.j=np.zeros(s.n)
    def taruh(s,t,y,pan=0,jauh=0):
        i=int(t*R);y=y[:max(0,s.n-i)]
        if jauh>.3: m=int(2+jauh*5);y=np.convolve(y,np.hanning(m+2)[1:-1]/np.hanning(m+2)[1:-1].sum(),'same')
        g=10**(-jauh*13/20);a=(pan+1)*np.pi/4;s.k[i:i+len(y)]+=g*np.cos(a)*y;s.r[i:i+len(y)]+=g*np.sin(a)*y;s.j[i:i+len(y)]+=y*g*(.35+.9*jauh)
def kutilang(l,t,pan,j,b=1):
    m=[[2100,2750,2400],[2700,2250],[1950,2500,3050],[2900,2350,2100],[2300,2850,2500]];n=rg.integers(4,7)
    for i in range(n):
        f=np.array(m[rg.integers(len(m))])*b*rg.uniform(.96,1.05);d=rg.uniform(.09,.17);l.taruh(t,nada(f,d,rg.uniform(.6,.95),.09),pan,j);t+=d+rg.uniform(.035,.09)
def gereja(l,t,pan,j):
    for i in range(rg.integers(3,8)): l.taruh(t,nada([3300,5300*rg.uniform(.94,1.06),4100,3100],rg.uniform(.055,.085),rg.uniform(.4,.7),.16,.018,95),pan,j);t+=rg.uniform(.19,.42)
def prenjak(l,t,pan,j):
    f=rg.uniform(3900,4600);n=rg.integers(9,17)
    for i in range(n): l.taruh(t,nada([f*.9,f*1.16,f*.97],.046,.55*min(1,.45+i/5),.05),pan,j);t+=.103
def murai(l,t,pan,j):
    s=rg.uniform(.9,1.08)
    for i in range(rg.integers(5,8)):
        q=rg.integers(4);d=rg.uniform(.13,.30);f0=rg.uniform(1900,3500)*s
        f=[[f0,f0*1.02,f0],[f0,f0*1.35],[f0*1.3,f0],[f0,f0*1.22,f0*.92,f0*1.15]][q];l.taruh(t,nada(f,d,rg.uniform(.55,.9),.05,.02 if q==0 and i%2 else 0,24),pan,j);t+=d+rg.uniform(.05,.16)
def tekukur(l,t,pan,j):
    f=rg.uniform(560,640)
    for d,g,a,tr in ((.17,.10,.6,0),(.24,.13,.85,0),(.62,0,1,.05)): l.taruh(t,nada([f*.94,f*1.05,f*.99],d,a,.10,tr,21,.04,.09),pan,j);t+=d+g
def gema(x):
    n=int(1.1*R);t=np.arange(n)/R;h=rg.standard_normal(n)*np.exp(-t*6.2)*(1-np.exp(-t*60));h=np.convolve(h,np.ones(5)/5,'same');h/=np.sqrt((h**2).sum());m=len(x)+n;return np.fft.irfft(np.fft.rfft(x,m)*np.fft.rfft(h,m),m)[:len(x)]
S=[[(kutilang,.2,-.5,.15),(kutilang,2.1,.5,.55),(gereja,1.2,.7,.8),(kutilang,4.0,-.45,.2)],[(murai,.2,.35,.1),(tekukur,2.6,-.7,.6),(murai,4.3,.35,.15)],[(gereja,.1,-.3,.25),(gereja,1.5,.5,.5),(prenjak,2.9,.8,.6),(gereja,4.1,-.3,.25)],
   [(tekukur,.2,-.4,.2),(kutilang,1.9,.6,.6),(tekukur,3.3,-.4,.2),(gereja,4.6,.3,.7)],[(prenjak,.2,.4,.3),(murai,2.1,-.5,.45),(prenjak,4.2,.4,.35)],[(kutilang,.1,.5,.25),(murai,1.6,-.6,.5),(kutilang,3.5,.45,.2),(tekukur,4.6,-.1,.8)],
   [(gereja,.2,.6,.55),(tekukur,1.2,-.5,.35),(prenjak,3.2,.1,.5)],[(murai,.1,-.2,.2),(kutilang,2.6,.7,.5),(gereja,3.8,-.7,.6),(kutilang,4.9,.6,.5)]]
for i,a in enumerate(S,1):
    l=L(8);[f(l,t,p,j) for f,t,p,j in a];x=np.stack([l.k+.50*gema(l.j),l.r+.50*gema(l.j)],1);n=int(1.2*R);x[-n:]*=np.linspace(1,0,n)[:,None]**2;x*=.5/np.abs(x).max()
    w=wave.open(f'{sys.argv[1]}/{i}.wav','wb');w.setparams((2,2,R,0,'NONE',''));w.writeframes((x*32767).astype('<i2').tobytes());w.close()

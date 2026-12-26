# Membuat efek suara mesin ala HUD (asli buatan sendiri, disintesis; tanpa rekaman dan tanpa suara orang).
import numpy as np, wave, sys
R=44100; rng=np.random.default_rng(4)
t=lambda d: np.arange(int(R*d))/R
def sapu(f0,f1,d,k=1.0): x=t(d); f=f0*(f1/f0)**((x/d)**k); return np.sin(2*np.pi*np.cumsum(f)/R), f
def amp(n,a,r,c=3.0): x=np.arange(n)/R; d=n/R; return np.clip(x/a,0,1)*np.exp(-c*x/d)*np.clip((d-x)/r,0,1)
def tapis(x,fc,q=1.2,jenis='bp'):
    y=np.zeros_like(x); lo=bp=0.0; fc=np.broadcast_to(fc,x.shape)
    for i in range(len(x)):
        g=2*np.sin(np.pi*min(fc[i],9000)/R); lo+=g*bp; hi=x[i]-lo-bp/q; bp+=g*hi; y[i]=bp if jenis=='bp' else lo
    return y
def taruh(o,x,s,g=1): i=int(s*R); o[i:i+len(x)]+=g*x[:max(0,len(o)-i)]
def ruang(x,d=.9,mix=.22):
    n=int(R*d); out=[]
    for k in range(2):
        ir=rng.normal(size=n)*np.exp(-np.arange(n)/R*7.5); ir=np.convolve(ir,np.ones(6)/6,'same'); ir[:int(R*.008)]=0; ir/=np.sqrt((ir**2).sum())
        m=len(x)+n; w=np.fft.irfft(np.fft.rfft(x,m)*np.fft.rfft(ir,m),m); out.append(np.pad(x,(0,n))+mix*w)
    return np.stack(out,1)
def nada(f,d,a=.004,c=5,fm=0): x=t(d); m=fm*np.sin(2*np.pi*f*2.01*x)*np.exp(-9*x/d); return np.sin(2*np.pi*f*x+m)*amp(len(x),a,.02,c)
def simpan(n,x,p=.32,ekor=None):
    y=ruang(x) if ekor is None else ruang(x,ekor[0],ekor[1]); h=np.abs(y).max(); y=y/h*p
    k=np.where(np.abs(y).max(1)>p*.004)[0][-1]+1; y=y[:k]; f=min(len(y),int(R*.03)); y[-f:]*=np.linspace(1,0,f)[:,None]
    w=wave.open(f'{sys.argv[1]}/{n}.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes()); w.close(); print(n,round(len(y)/R,2),'dtk')
# panggil: sistem menyala
o=np.zeros(int(R*.75)); a,f=sapu(180,920,.42,.8); s=sum(np.sin(k*np.cumsum(2*np.pi*f)/R)/k for k in (1,2,3,4)); taruh(o,tapis(s,f*2.2,2.2)*amp(len(s),.05,.1,1.2),0,.55)
nz=rng.normal(size=int(R*.42)); taruh(o,tapis(nz,np.linspace(700,5200,len(nz)),3)*np.linspace(0,1,len(nz))**2*amp(len(nz),.01,.04,.2),0,.05)
for k,fr in enumerate((1174.7,1760,2349.3)): taruh(o,nada(fr,.34,fm=.8),.36+.035*k,.34/(1+k*.45))
b=t(.3); taruh(o,np.sin(2*np.pi*(78+40*np.exp(-b*22))*b)*np.exp(-b*13),.36,.7); simpan('panggil',o,.36)
# pindah: desis halus melintas
o=np.zeros(int(R*.4)); nz=rng.normal(size=int(R*.32)); x=np.linspace(0,1,len(nz)); taruh(o,tapis(nz,500+3300*np.sin(np.pi*x)**1.4,2.6)*np.sin(np.pi*x)**1.6,0,.32); a,f=sapu(420,1250,.2); taruh(o,a*amp(len(a),.02,.05,2),.05,.16)
taruh(o,nada(2637,.07,.001,6),.24,.22); simpan('pindah',o,.26)
# slide: data termuat
o=np.zeros(int(R*.55))
for k,fr in enumerate((1760,2093,1760,2637,3136)): taruh(o,nada(fr,.06,.0015,5,fm=.5),.03+.048*k,.5-.05*k)
nz=rng.normal(size=int(R*.24)); taruh(o,tapis(nz,np.linspace(1500,4200,len(nz)),4)*amp(len(nz),.03,.1,2),0,.10); b=t(.2); taruh(o,np.sin(2*np.pi*98*b)*np.exp(-b*18),.0,.45); taruh(o,nada(1318.5,.22,fm=.3),.27,.3); simpan('slide',o,.28)
# selesai: konfirmasi dua nada
o=np.zeros(int(R*.5)); taruh(o,nada(987.8,.13,fm=.7),0,.6); taruh(o,nada(1480,.3,fm=.7),.09,.6); taruh(o,nada(2960,.2,fm=.2),.09,.12); simpan('selesai',o,.28)
# proses: mesin berpikir
o=np.zeros(int(R*.95)); x=t(.9); h=np.sin(2*np.pi*98*x)+.5*np.sin(2*np.pi*196.5*x)+.3*np.sin(2*np.pi*294*x); taruh(o,h*(.5+.5*np.sin(2*np.pi*7*x-1.5))*np.sin(np.pi*x/.9)**.8,0,.4)
for k in range(5): taruh(o,nada([1568,1318,1760,1318,1975][k],.05,.002,5),.08+.15*k,.16)
simpan('proses',o,.24)
# tutup: sistem kembali siaga
o=np.zeros(int(R*.55)); a,f=sapu(980,210,.38,1.2); s=sum(np.sin(k*np.cumsum(2*np.pi*f)/R)/k for k in (1,2,3)); taruh(o,tapis(s,f*2,2)*amp(len(s),.01,.12,2),0,.55); taruh(o,nada(1174.7,.1,fm=.6),0,.3); simpan('tutup',o,.26)
# galat: dengung rendah pendek
o=np.zeros(int(R*.45)); x=t(.14); z=np.tanh(3*(np.sin(2*np.pi*174*x)+np.sin(2*np.pi*183*x)))*amp(len(x),.005,.03,1.5); taruh(o,z,0,.4); taruh(o,z*.9,.17,.4); simpan('galat',o,.24,(.5,.12))
# klik
o=np.zeros(int(R*.08)); taruh(o,nada(2349,.05,.001,7,fm=.4),0,.6); taruh(o,nada(1174,.04,.001,7),.012,.3); simpan('klik',o,.22,(.35,.12))
# tek: ketukan mesin sangat pendek dan kering (supaya tidak dikira orang bicara)
def kering(n,x,p):
    y=np.stack([x,x],1)/np.abs(x).max()*p; w=wave.open(f'{sys.argv[1]}/{n}.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes()); w.close(); print(n,round(len(y)/R,3),'dtk')
x=t(.022); kering('tek',(np.sin(2*np.pi*3150*x)*np.exp(-x*420)+.6*np.sin(2*np.pi*1480*x)*np.exp(-x*300)+.25*rng.normal(size=len(x))*np.exp(-x*900))*np.clip((.022-x)/.004,0,1),.17)
o=np.zeros(int(R*.12)); a,f=sapu(620,1500,.06); taruh(o,a*amp(len(a),.003,.02,2),0,.5); taruh(o,nada(2093,.06,.001,6),.03,.45); kering('kolom',o,.16)
o=np.zeros(int(R*.14)); a,f=sapu(1700,420,.1); taruh(o,a*amp(len(a),.002,.03,2.5),0,.6); nz=rng.normal(size=int(R*.1)); taruh(o,tapis(nz,np.linspace(4200,900,len(nz)),3)*amp(len(nz),.004,.04,2),0,.08); kering('hilang',o,.13)
# alarm: timer habis. Tiga lonceng mesin menaik, diulang, lalu jeda (supaya "Hai Jaga" tetap terdengar)
o=np.zeros(int(R*2.6))
for u in range(2):
    for k,fr in enumerate((1046.5,1318.5,1760)): taruh(o,nada(fr,.42,.003,4,fm=1.1),.62*u+.13*k,.6); taruh(o,nada(fr*2,.2,.002,6,fm=.3),.62*u+.13*k,.16)
b=t(.3); taruh(o,np.sin(2*np.pi*110*b)*np.exp(-b*11),0,.35); taruh(o,np.sin(2*np.pi*110*b)*np.exp(-b*11),.62,.35)
kering('alarm',o,.62)

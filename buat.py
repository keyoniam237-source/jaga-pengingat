import json,math,sys,time,io,base64,urllib.request,urllib.parse,re,os
import numpy as np
from PIL import Image
UA={'User-Agent':'Jagaku/1.0 (personal weather map; github.com/keyoniam237-source/jaga-pengingat)'}
O=sys.argv[1]; KOTA=[a.split('|') for a in sys.argv[2:]]
def ambil(u,d=None,n=4,t=200):
    for i in range(n):
        try: return urllib.request.urlopen(urllib.request.Request(u,d,UA),timeout=t).read()
        except Exception as e: print('  ulang',u[:90],e,flush=True); time.sleep(6*(i+1))
    return None
cache={}
def ubin(z,x,y):
    k=(z,x,y)
    if k not in cache:
        b=ambil(f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png')
        a=np.asarray(Image.open(io.BytesIO(b)).convert('RGB')).astype(np.float32) if b else np.zeros((256,256,3),np.float32)+np.array([128,0,0])
        cache[k]=a[...,0]*256+a[...,1]+a[...,2]/256-32768
    return cache[k]
def tinggi(lon,lat,z):   # larik lon/lat 2D -> meter
    n=2**z; X=(lon+180)/360*n*256-.5; r=np.radians(lat); Y=(1-np.arcsinh(np.tan(r))/np.pi)/2*n*256-.5
    x0,x1=int(X.min()//256),int((X.max()+1)//256); y0,y1=int(Y.min()//256),int((Y.max()+1)//256)
    M=np.concatenate([np.concatenate([ubin(z,x,y) for x in range(x0,x1+1)],1) for y in range(y0,y1+1)],0)
    X=np.clip(X-x0*256,0,M.shape[1]-1.001);Y=np.clip(Y-y0*256,0,M.shape[0]-1.001);i=X.astype(int);j=Y.astype(int);u=X-i;v=Y-j
    return (M[j,i]*(1-u)+M[j,i+1]*u)*(1-v)+(M[j+1,i]*(1-u)+M[j+1,i+1]*u)*v
def gambar(h,m):   # kiri = ketinggian (akar), kanan = bayangan lereng
    h=np.maximum(h,0); gy,gx=np.gradient(h,m); k=2.2; nz=1/np.sqrt(1+(gx*k)**2+(gy*k)**2); s=(-gx*k*-.62+gy*k*.0-gy*k*-.62*-1)*nz
    lt=np.clip((gx*k*.60+gy*k*.60)*nz*1.0+nz*.52,0,1)   # cahaya dari barat laut
    a=np.concatenate([np.sqrt(np.clip(h/4000,0,1)),lt],1); b=io.BytesIO(); Image.fromarray((a*255+.5).astype(np.uint8),'L').save(b,'JPEG',quality=84,optimize=True); return b.getvalue()
def dp(p,t):
    if len(p)<3: return p
    a,b=np.array(p[0]),np.array(p[-1]); q=np.array(p); d=b-a; L=np.hypot(*d)
    e=np.abs(d[0]*(q[:,1]-a[1])-d[1]*(q[:,0]-a[0]))/L if L>0 else np.hypot(q[:,0]-a[0],q[:,1]-a[1])
    i=int(e.argmax()); return dp(p[:i+1],t)[:-1]+dp(p[i:],t) if e[i]>t else [p[0],p[-1]]
def kode(p,t,u=5):
    p=dp(p,t); o=[];a=b=0
    for x,y in p:
        X,Y=round(x/u),round(y/u)
        if o and X==a and Y==b: continue
        o+=[X-a,Y-b];a,b=X,Y
    return o if len(o)>=4 else None
def sambung(W):
    W=[w[:] for w in W if len(w)>1]; o=[]
    while W:
        c=W.pop()
        while c[0]!=c[-1]:
            for i,w in enumerate(W):
                if w[0]==c[-1]: c+=w[1:];W.pop(i);break
                if w[-1]==c[-1]: c+=w[::-1][1:];W.pop(i);break
            else: break
        if len(c)>3: o.append(c)
    return o
def kota(slug,nama,la,lo):
    kx,ky=111320*math.cos(math.radians(la)),110574; S=9000; dl,dk=S*1.08/ky,S*1.08/kx; bb=f'{la-dl:.5f},{lo-dk:.5f},{la+dl:.5f},{lo+dk:.5f}'; db,dc=80000/ky,80000/kx; bw=f'{la-db:.4f},{lo-dc:.4f},{la+db:.4f},{lo+dc:.4f}'
    q=f'''[out:json][timeout:170];
(way[highway~"^(motorway|trunk|primary|secondary|tertiary|motorway_link|trunk_link|primary_link|secondary_link|unclassified|residential|living_street)$"]({bb});way[railway=rail]({bb});way[waterway~"^(river|canal)$"]({bb});way[natural=water]({bb});relation[natural=water]({bb});way[leisure~"^(park|stadium)$"]({bb});way[aeroway=runway]({bb}););out tags geom qt;
(node[place~"^(city|town|suburb|village|quarter)$"]({bb});nwr[railway=station][name]({bb});nwr[aeroway=aerodrome][name]({bb});nwr[leisure=stadium][name]({bb});nwr[tourism~"^(attraction|museum)$"][wikidata][name]({bb});nwr[historic][wikidata][name]({bb});nwr[amenity=university][wikidata][name]({bb}););out tags center qt;
(node[place~"^(city|town)$"]({bw});node[natural~"^(peak|volcano)$"][name][ele]({bw}););out tags center qt;
is_in({la},{lo})->.a;relation(pivot.a)[boundary=administrative][admin_level=5];out tags geom;'''
    J=None
    for h in ('https://overpass-api.de/api/interpreter','https://overpass.private.coffee/api/interpreter'):
        b=ambil(h,urllib.parse.urlencode({'data':q}).encode(),2)
        try:
            J=json.loads(b)['elements']
            if len(J)>50: break
        except Exception as e: print('  overpass',h,e,(b or b'')[:200])
    if not J: print('GAGAL',slug); return
    P=lambda g:[((n['lon']-lo)*kx,(n['lat']-la)*ky) for n in g if n]
    R={'b':[],'s':[],'k':[],'rel':[],'sungai':[],'air':[],'taman':[],'landas':[],'batas':[]}; T=[];lihat=set()
    def tmp(e,j):
        t=e['tags'];n=t.get('name');c=e.get('center') or e
        if not n or 'lat' not in c or (n,j) in lihat: return
        lihat.add((n,j));T.append([n,round((c['lon']-lo)*kx),round((c['lat']-la)*ky),j]+([int(float(re.sub(r'[^0-9.]','',t['ele']) or 0))] if j=='gunung' else []))
    for e in J:
        t=e.get('tags',{});g=e.get('geometry');hw=t.get('highway')
        if e['type']=='relation' and 'members' in e:
            W=sambung([P(m['geometry']) for m in e['members'] if m.get('geometry') and m.get('role') in ('outer','')])
            for c in W:
                k=kode(c,10 if t.get('boundary') else 6)
                if k: R['batas' if t.get('boundary') else 'air'].append(k)
            continue
        if g:
            p=P(g); 
            if hw: k=kode(p,4 if hw not in('residential','living_street','unclassified') else 7); j='b' if re.match('motorway|trunk|primary',hw) else 's' if re.match('secondary|tertiary',hw) else 'k'
            elif t.get('railway'): k=kode(p,5);j='rel'
            elif t.get('waterway'): k=kode(p,8);j='sungai'; k=k and [2 if t['waterway']=='river' else 1]+k
            elif t.get('natural')=='water': k=kode(p,5);j='air'
            elif t.get('aeroway'): k=kode(p,5);j='landas'
            elif t.get('leisure'): k=kode(p,6);j='taman'
            else: continue
            if k: R[j].append(k)
            if not (t.get('leisure')=='stadium'): continue
        if t.get('natural'): tmp(e,'gunung')
        elif t.get('place'): tmp(e,t['place'])
        elif t.get('railway'): tmp(e,'stasiun')
        elif t.get('aeroway')=='aerodrome': tmp(e,'bandara')
        elif t.get('leisure')=='stadium' and not g: tmp(e,'stadion')
        elif t.get('historic') or t.get('tourism'): tmp(e,'tempat')
        elif t.get('amenity'): tmp(e,'kampus')
    n=1024; a=(np.arange(n)+.5)/n*2-1; X,Y=np.meshgrid(a*80000,-a*80000); H=tinggi(lo+X/kx,la+Y/ky,10)
    D=dict(v=1,nama=nama,lat=la,lon=lo,setengah=S,satuan=5,tempat=T,relief='data:image/jpeg;base64,'+base64.b64encode(gambar(H,160000/n)).decode(),**R)
    s=json.dumps(D,ensure_ascii=False,separators=(',',':'));open(f'{O}/{slug}.json','w').write(s)
    print(slug,len(s)//1024,'KB',{k:len(v) for k,v in R.items()},len(T),'tempat','puncak',float(H.max()),flush=True)
if os.environ.get('NUSANTARA'):
    w,h=4096,1707; LO=94+(np.arange(w)+.5)/w*48; LA=8-(np.arange(h)+.5)/h*20; X,Y=np.meshgrid(LO,LA); H=tinggi(X,Y,7); b=gambar(H,48/w*110000); open(f'{O}/nusantara.jpg','wb').write(b); print('nusantara',len(b)//1024,'KB'); cache.clear()
for i,(s,n,a,b) in enumerate(KOTA):
    kota(s,n,float(a),float(b)); cache.clear(); time.sleep(8)

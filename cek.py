import urllib.request,json,time
def g(u,data=None):
    t=time.time()
    try:
        r=urllib.request.urlopen(urllib.request.Request(u,data=data,headers={'User-Agent':'Jagaku/1.0 (Mac; jagapatner.my.id)','Content-Type':'application/json'}),timeout=25);b=r.read();return r.status,b,r.headers.get('access-control-allow-origin'),round(time.time()-t,1)
    except Exception as e:
        return getattr(e,'code',str(e)),b'',None,round(time.time()-t,1)
K={'Solo':(-7.55,110.82),'Jakarta':(-6.2,106.8),'Makassar':(-5.1,119.5),'Pekanbaru':(.5,101.4),'Bali':(-8.7,115.2)};cs=set()
for h in ['https://api.adsb.lol/v2/point/%s/%s/250','https://api.airplanes.live/v2/point/%s/%s/250','https://opendata.adsb.fi/api/v3/lat/%s/lon/%s/dist/250']:
    for n,p in K.items():
        s,b,c,t=g(h%p)
        try: a=json.loads(b); a=a.get('ac') or a.get('aircraft') or []
        except Exception: a=[]
        print('CEK',h[8:25],n,s,c,t,'jumlah',len(a))
        for x in a[:3]: print('CEK   ',{k:x.get(k) for k in ['hex','flight','r','t','lat','lon','alt_baro','gs','track','seen_pos']})
        cs|={(x.get('flight') or '').strip() for x in a}; time.sleep(1.3)
s,b,c,t=g('https://opensky-network.org/api/states/all?lamin=-11&lomin=95&lamax=6&lomax=141')
try: z=json.loads(b).get('states') or []
except Exception: z=[]
print('CEK opensky',s,c,t,len(z),z[:3]); cs|={(x[1] or '').strip() for x in z}
cs=sorted(x for x in cs if len(x)>4);print('CEK callsign',len(cs),cs[:40]);ada=0;utama=[x for x in cs if x[:3] in('GIA','CTV','LNI','BTK','WON','AWQ','SJV','TNU','LKN','SJY')]
print('CEK indonesia',len(utama),utama)
for c in utama[:25]:
    s,b,_,t=g('https://api.adsbdb.com/v0/callsign/'+c)
    try: r=json.loads(b)['response']['flightroute'];ada+=1;print('CEK rute',c,r['callsign_iata'],r['origin']['municipality'],r['origin']['iata_code'],'->',r['destination']['municipality'],r['destination']['iata_code'],r['airline']['name'])
    except Exception: print('CEK rute',c,'tidak ada',s)
print('CEK rute ada',ada,'dari',len(utama[:25]))
for u in ['https://api.adsb.lol/api/0/routeset','https://adsb.im/api/0/routeset']:
    s,b,c,t=g(u,json.dumps({'planes':[{'callsign':x,'lat':-6,'lng':107} for x in (utama[:25] or ['GIA205'])]}).encode());print('CEK routeset',u,s,c,t,b[:1500])

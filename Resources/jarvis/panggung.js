'use strict';
// Panggung jawaban: isi Jagaku tampil sebagai kolom data yang muncul, hilang, lalu berganti, ditambah grafik.
// Semuanya fungsi dari waktu, jadi gerakannya halus di kecepatan layar berapa pun.
const Panggung=(()=>{
const kv=document.createElement('canvas'),c=kv.getContext('2d');kv.id='p';
const cl=(v,a=0,b=1)=>Math.max(a,Math.min(b,v)),eo=v=>1-Math.pow(1-cl(v),3),eb=v=>{v=cl(v);return v<.5?4*v*v*v:1-Math.pow(-2*v+2,3)/2};
const PUTIH='243,249,252',REDUP='127,154,171',CYAN='111,211,245',EMAS='242,193,78';
const HURUF='0123456789ABCDEF<>/|=+:.-';
let k=null,W=0,H=0,S=1,T=0,bunyiKe={},kirim=()=>{},hidup=null,hal=[],dur=[],terakhir=[],total=1,item=[],ukurKe=0,diamSaja=false;
const w=(o,a)=>`rgba(${o},${a})`;
const acak=(n)=>{const x=Math.sin(n*127.1+311.7)*43758.5453;return x-Math.floor(x)};
function bunyi(id,nama){if(bunyiKe[id])return;bunyiKe[id]=1;kirim('bunyi:'+nama)}
// huruf yang belum "terbaca" tampil sebagai simbol acak yang berganti cepat
function sandi(s,p,biji){p=cl(p);if(p>=1)return s;const n=s.length,m=Math.floor(p*(n+4));let o='';for(let i=0;i<n&&i<m;i++){const jadi=i<m-4||s[i]===' ';o+=jadi?s[i]:HURUF[Math.floor(acak(biji+i*7+Math.floor(T*28))*HURUF.length)]}return o}
function huruf(px,tebal=300){c.font=`${tebal} ${px}px Sora, -apple-system, sans-serif`}
function muat(s,px,maks,min,tebal){huruf(px,tebal);const l=c.measureText(s).width;if(l>maks){px=Math.max(min,px*maks/l);huruf(px,tebal)}return px}
function baris(s,maks,n){const k=s.split(' '),o=[];let a='';for(const x of k){const b=a?a+' '+x:x;if(c.measureText(b).width>maks&&a){o.push(a);a=x}else a=b}if(a)o.push(a);if(o.length>n){o.length=n;let z=o[n-1];while(z&&c.measureText(z+'…').width>maks)z=z.slice(0,-1);o[n-1]=z+'…'}return o}
function garis(x1,y1,x2,y2,o,a,l=1){c.strokeStyle=w(o,a);c.lineWidth=l;c.beginPath();c.moveTo(x1,y1);c.lineTo(x2,y2);c.stroke()}
const angka=s=>{const m=/Rp([\d.]+)/.exec(s||'');return m?+m[1].replace(/\./g,''):null},menit=s=>{const m=/^(\d{1,2})\.(\d{2})/.exec(s||'');return m?+m[1]*60+ +m[2]:null};
const rp=n=>'Rp'+Math.round(n).toString().replace(/\B(?=(\d{3})+(?!\d))/g,'.');

function siapkan(x,tetap){k=x;bunyiKe={};hal=[];dur=[];if(!x)return;
 item=x.baris.map(([a,b,g],i)=>{const r=/^(\d+) × (\d+)/.exec(b),d=/^(sisa |keluar )?(Rp[\d.]+)(?: dari (Rp[\d.]+))?/.exec(b);
  return{a,b,g,i,m:menit(b),r:r&&[+r[1],+r[2]],uang:d&&{n:angka(d[2]),dari:d[3]?angka(d[3]):null,sisa:(d[1]||'').trim()==='sisa',teks:d[2]}}});
 const j=x.jenis,n=item.length;if(j==='selesai'){x.macam='fakta';x.pakai=[];hal=[{q:'fakta'}];dur=[1e6];total=6.5;return}if(j==='gelas'||j==='misi'){x.macam='dom';x.pakai=['dom'];hal=[{q:'dom',isi:[]}];dur=[1e6];total=j==='misi'?20:16;return}if(j==='cuaca'&&n){x.macam='cuaca';x.pakai=['cuaca'];hal=[{q:'cuaca',isi:item}];dur=[1e6];total=18;return}if(j==='gerak'&&n){x.macam='gerak';x.pakai=['gerak'];hal=item.map(v=>({q:'gerak',isi:[v]}));dur=item.map(()=>x.tiap||Gerakan.PUTAR*2);total=dur.reduce((a,b)=>a+b,0);x.baris.forEach(b=>Gerakan.muat(b[3]));return}
 if(j==='bacaan'&&n){x.macam='bacaan';x.pakai=['bacaan'];hal=item.map(v=>({q:'bacaan',isi:[v]}));dur=item.map(v=>v.g?45:Math.min(66,Math.max(12,5+v.a.length*.065)));total=dur.reduce((a,b)=>a+b,0);return}
 x.macam=!n?'fakta':item.every(v=>v.r||!v.b)&&item.some(v=>v.r)?'gym':item.every(v=>v.uang&&v.uang.dari!==null||!v.uang)&&item.some(v=>v.uang&&v.uang.dari)?'budget':item.every(v=>v.uang)?'harga':j==='waktu'&&item.every(v=>v.m!==null)?'waktu':j==='rinci'?'rinci':j==='teks'?'teks':'umum';
 if(!tetap||!x.pakai)x.pakai=pilih(x.macam,n);
 const baca=h=>Math.min(26,Math.max(5.5,2.8+h.reduce((a,v)=>a+v.a.length+v.b.length,0)*.06));
 for(const [q,ulang] of x.pakai.map((t,i)=>[t,i>0])){const per={kolom:x.macam==='rinci'?3:4,blok:6,papan:W<1200?18:24}[q]||n,jh=Math.max(1,Math.ceil(n/per)),rata=Math.ceil(n/jh);
  for(let i=0;i<n;i+=rata){const isi=item.slice(i,i+rata);hal.push({q,isi});dur.push(ulang?Math.max(8,baca(isi)*.7):baca(isi)+.14*Math.min(8,isi.length))}}
 if(!n){hal=[{q:'fakta'}];dur=[1e6]}
 total=dur.reduce((a,b)=>a+b,0);if(j==='timer'||j==='stopwatch')total=8}

// Template dipilih dari jenis dan banyaknya isi, dan tidak mengulang yang baru saja dipakai.
// Sedikit = besar dan lega; banyak = semuanya terlihat sekaligus dalam satu layar.
function pilih(m,n){if(!n)return[];const pj=item.reduce((a,v)=>a+v.a.length,0)/n;let o;
 if(m==='rinci')o=n<4?['kolom','blok']:['blok'];
 else if(m==='umum'&&pj>30)o=n<4?['kolom','blok']:['blok'];
 else if(n===1)o=['cincin'];else if(n<4)o=m==='teks'?['kolom','papan']:['cincin','kolom'];
 else if(m==='waktu')o=n<5?['cincin','dial','kolom','garis']:n<11?['garis','dial','papan']:n<15?['papan','dial']:['papan'];
 else if(m==='harga')o=n<5?['cincin','peringkat','kolom']:n<11?['peringkat','dial','batang','papan']:n<15?['papan','dial']:['papan'];
 else if(m==='budget')o=n<5?['cincin','batang','kolom']:['batang','dial','papan'];
 else if(m==='gym')o=n<5?['cincin','kolom','papan']:n<10?['dial','papan','batang']:['papan'];
 else o=n<5?['kolom','papan']:n<15?['papan','dial']:['papan'];
 const baru=o.filter(q=>!terakhir.includes(q)),u=baru.length?baru:o.filter(q=>q!==terakhir[0]).length?o.filter(q=>q!==terakhir[0]):o,a=u[Math.floor(Math.random()*u.length)],h=[a];
 // isi yang banyak dan punya jam atau angka: disusul satu sudut pandang lain
 if(n>4&&['waktu','harga','gym','budget'].includes(m)){const b=o.filter(q=>q!==a);if(b.length)h.push(b[Math.floor(Math.random()*b.length)])}
 terakhir=[...h].reverse().concat(terakhir).slice(0,2);return h}

function kolom(v,x,y,lb,tg,p,q,no){           // p = masuk 0..1+, q = keluar 0..1
 const em=v.g==='on',ck=v.g==='cek',o=em?EMAS:PUTIH,ao=em?EMAS:CYAN,al=eo(p*2.2)*(1-eb(q))*(ck?.42:1);if(al<=.003)return;
 const gl=q>0?(acak(no+Math.floor(T*40))-.5)*18*q*S:0,d=(1-eo(p*1.4))*22*S;c.save();c.globalAlpha=al;c.translate(x+gl,y+d);
 const g=eo(p*1.7)*(1-eb(q));garis(0,0,lb*g,0,ao,.75,1.5);garis(0,0,0,tg*eo(p*1.2)*(1-q),ao,.16,1);c.fillStyle=w(ao,1);c.fillRect(0,-2.5*S,26*S*g,5*S);
 // titik berjalan di garis atas
 const jl=(T*.35+no*.21)%1;c.fillStyle=w(ao,.9*Math.sin(jl*Math.PI));c.fillRect(lb*g*jl,-1.5,10*S,3);
 c.textBaseline='alphabetic';c.textAlign='left';const px=18*S;huruf(Math.max(11,15*S),400);c.fillStyle=w(REDUP,.8);c.fillText(sandi(String(no+1).padStart(2,'0'),p*2,no),px,34*S);
 let yy=34*S;const isi=lb-px-8*S;
 if(k.macam==='rinci'){const f=muat(v.b,Math.max(17,30*S),isi,12,300);c.fillStyle=w(ao,1);yy+=46*S;c.fillText(sandi(v.b,p*1.6,no*9),px,yy);huruf(Math.max(15,30*S),300);c.fillStyle=w(o,1);const bs=v.a.split(/, | · /).flatMap(z=>baris(z[0].toUpperCase()+z.slice(1),isi,2));bs.slice(0,8).forEach((z,i)=>{const e=p*1.5-.12-i*.1;if(e>0)c.fillText(sandi(z,e*2.4,no*31+i),px,yy+(50+i*44)*S)})}
 else if(k.macam==='teks'){huruf(Math.max(18,36*S),300);c.fillStyle=w(o,1);baris(v.a,isi,4).forEach((z,i)=>c.fillText(sandi(z,p*1.9-i*.2,no*31+i),px,yy+(62+i*46)*S))}
 else{const besar=v.uang?v.uang.teks:v.b||'•',f=muat(besar,Math.max(28,(k.macam==='waktu'?82:v.uang?50:58)*S),isi,14,200);yy+=Math.max(f*1.02,66*S);
  let tampil=besar;if(v.uang&&p<1)tampil=rp(v.uang.n*eo(p*1.25));else tampil=sandi(besar,p*1.7,no*13);c.fillStyle=w(ao===EMAS?EMAS:PUTIH,1);c.fillText(tampil,px,yy);
  let y2=yy+14*S;if(v.uang&&v.uang.dari){huruf(Math.max(13,21*S),300);c.fillStyle=w(REDUP,1);c.fillText((v.uang.sisa?'sisa, dari ':'terpakai, dari ')+rp(v.uang.dari),px,yy+30*S);y2+=26*S}
  huruf(Math.max(16,31*S),300);c.fillStyle=w(o,ck?.7:.94);const bs=baris(v.a,isi,3);bs.forEach((z,i)=>{const X=px,Y=y2+(38+i*40)*S;c.fillText(sandi(z,p*1.6-.15-i*.12,no*31+i),X,Y);if(ck&&p>.7){const l=c.measureText(z).width;garis(X,Y-9*S,X+l*eo((p-.7)*3),Y-9*S,PUTIH,.8,1.5)}});
  const yg=tg-34*S;
  if(v.r){const [s,r]=v.r,dg=Math.min(isi/(r+1),17*S);for(let a=0;a<s;a++)for(let b=0;b<r;b++){const n=a*r+b,e=cl((p-.45)*2.4*(s*r)-n);c.fillStyle=w(ao,.13+.8*e);c.beginPath();c.arc(px+dg*(b+.5),yg-(s-1-a)*dg*1.15,dg*(.17+.13*e),0,7);c.fill()}}
  else if(v.uang){const mx=Math.max(...item.map(z=>z.uang?z.uang.dari||z.uang.n:0),1),n=v.uang.dari?(v.uang.sisa?1-v.uang.n/v.uang.dari:v.uang.n/v.uang.dari):v.uang.n/mx,L=isi*.94,e=eo((p-.35)*1.5),sg=26;for(let i=0;i<sg;i++){const on=i/sg<cl(n)*e;c.fillStyle=w(on?(v.uang.dari&&n>1?'255,120,95':ao):CYAN,on?.9:.12);c.fillRect(px+L*i/sg,yg-16*S,L/sg*.62,20*S)}}
  else if(v.m!==null&&k.macam==='waktu'){const L=isi*.94,e=eo((p-.3)*1.5);for(let i=0;i<=24;i++){const u=i%6===0;garis(px+L*i/24,yg,px+L*i/24,yg-(u?13:7)*S,CYAN,(u?.5:.22)*cl(e*3-i/12))}const X=px+L*(v.m/1440)*e;c.fillStyle=w(ao,1);c.beginPath();c.moveTo(X,yg-18*S);c.lineTo(X-6*S,yg-28*S);c.lineTo(X+6*S,yg-28*S);c.fill();garis(px,yg,X,yg,ao,.9,2)}}
 c.restore()}

function halaman(h,ke,t,d,x0,y0,l,tg,putaran){const n=h.length,cw=Math.min(l/n,(k.macam==='rinci'?520:430)*S),L=cw*n,sx=x0+(l-L)/2;h.forEach((v,i)=>{const p=(t-.14*i)/.95,q=cl((t-(d-.42)-.05*i)/.34);kolom(v,sx+cw*i,y0,cw-34*S,tg,p,q,v.i);
  if(putaran===0){if(t>.14*i)bunyi(`k${ke}-${i}`,'kolom');for(let z=1;z<6;z++)if(t>.14*i+.10+z*.085)bunyi(`t${ke}-${i}-${z}`,'tek');if(i===0&&t>d-.40)bunyi('h'+ke,'hilang')}})}

function gWaktu(t,d,x0,y0,l,tg,pt){const q=eb((t-(d-.6))/.55),a=eo(t*1.6)*(1-q),Y=y0+tg*.80,L=l*.94,x=x0+l*.03,e=eo(t/1.3),now=new Date(),nm=now.getHours()*60+now.getMinutes();
 const lo=Math.max(0,Math.floor(Math.min(...item.map(v=>v.m))/60)-1)*60,hi=Math.min(1440,(Math.ceil(Math.max(...item.map(v=>v.m))/60)+1)*60),X=m=>x+L*(m-lo)/(hi-lo);
 c.save();c.globalAlpha=a;garis(x,Y,x+L*e,Y,CYAN,.55,1.5);huruf(Math.max(11,16*S),300);c.textAlign='center';c.textBaseline='alphabetic';const lk=(hi-lo)/60>14?2:1;
 for(let m=lo;m<=hi;m+=15){const u=m%60===0,z=(m-lo)/(hi-lo);if(z>e)break;garis(X(m),Y,X(m),Y+(u?12:5)*S,CYAN,u?.5:.2);if(u&&(m/60)%lk===0){c.fillStyle=w(REDUP,.9);c.fillText(String(m/60).padStart(2,'0'),X(m),Y+34*S)}}
 // gelombang kepadatan hari
 c.beginPath();for(let i=0;i<=220;i++){const m=lo+(hi-lo)*i/220;if(i/220>e)break;let s=0;for(const v of item){const z=(m-v.m)/38;s+=Math.exp(-z*z)}const yy=Y-(s*20+2*Math.sin(m*.05+T*3)*(.4+s))*S;i?c.lineTo(X(m),yy):c.moveTo(X(m),yy)}c.strokeStyle=w(CYAN,.42);c.lineWidth=1.4;c.stroke();
 if(k.judul==='Hari ini'&&nm>lo&&nm<hi){garis(X(nm),Y+8*S,X(nm),y0+10*S,EMAS,.35);c.fillStyle=w(EMAS,.9);c.fillText('sekarang',X(nm),Y+58*S)}
 const ak=[-1e9,-1e9,-1e9,-1e9,-1e9,-1e9],tf=Math.max(14,25*S);c.textAlign='left';item.forEach((v,i)=>{const z=(t-.35-i*.13);if(z<=0)return;if(pt===0)bunyi('g'+i,'tek');const p=eo(z*2.4);huruf(tf,300);const s=v.a.length>22?v.a.slice(0,21)+'…':v.a,lb=Math.max(c.measureText(s).width,60*S)+26*S;let r=ak.findIndex(u=>u<X(v.m)-2);if(r<0)r=ak.indexOf(Math.min(...ak));let xx=X(v.m);const kiri=xx+lb>x+L+20*S;if(kiri)c.textAlign='right';ak[r]=xx+(kiri?10*S:lb);
  const yy=Y-(104+r*70)*S,o=v.g==='on'?EMAS:CYAN;garis(xx,Y,xx,Y+(yy-Y)*p,o,.55,1.2);c.fillStyle=w(o,1);c.beginPath();c.arc(xx,Y,(3.5+2*Math.max(0,1-z*2))*S+1,0,7);c.fill();const dx=kiri?-9*S:9*S;huruf(tf,400);c.fillStyle=w(o,p);c.fillText(sandi(v.b,z*3,i*5),xx+dx,yy+8*S);huruf(tf,300);c.fillStyle=w(v.g==='on'?EMAS:PUTIH,p*.95);c.fillText(sandi(s,z*2.2,i*17),xx+dx,yy+36*S);c.textAlign='left'});c.restore()}

function gBatang(t,d,x0,y0,l,tg,pt){const bud=k.macam==='budget',gym=k.macam==='gym',q=eb((t-(d-.6))/.55),a=eo(t*1.6)*(1-q),n=item.length,cw=Math.min(l/n,190*S),sx=x0+(l-cw*n)/2,Y=y0+tg*.78,mx=Math.max(...item.map(v=>gym?(v.r?v.r[0]*v.r[1]:0):v.uang?v.uang.dari||v.uang.n:0),1);c.save();c.globalAlpha=a;garis(sx,Y,sx+cw*n*eo(t/1.1),Y,CYAN,.5,1.3);
 for(let i=1;i<=4;i++)garis(sx,Y-tg*.6*i/4,sx+cw*n*eo(t/1.4),Y-tg*.6*i/4,CYAN,.08);let jml=0;
 item.forEach((v,i)=>{const z=t-.25-i*.09,p=eo(z*1.7),b=cw*.46,x=sx+cw*(i+.5),nl=gym?(v.r?v.r[0]*v.r[1]:0):v.uang?(bud?(v.uang.dari?(v.uang.sisa?v.uang.dari-v.uang.n:v.uang.n):v.uang.n):v.uang.n):0;jml+=v.g==='cek'?0:nl;if(z<=0)return;if(pt===0)bunyi('g'+i,'tek');const o=v.g==='on'?EMAS:CYAN,h=tg*.6*nl/mx*p,sg=Math.max(4,7*S);
  if(bud&&v.uang&&v.uang.dari){const ht=tg*.6*v.uang.dari/mx*p;c.strokeStyle=w(CYAN,.35);c.lineWidth=1;c.strokeRect(x-b/2,Y-ht,b,ht)}
  for(let y=0;y<h;y+=sg){c.fillStyle=w(o,(v.g==='cek'?.25:.35)+.55*(y/Math.max(h,1)));c.fillRect(x-b/2,Y-Math.min(y+sg*.68,h),b,Math.min(sg*.68,h-y))}c.textAlign='center';
  const teks=gym?String(Math.round(nl*p)):rp(nl*p).replace('Rp','');muat(teks,Math.max(12,24*S),cw*.94,9,400);c.fillStyle=w(o,1);const atas=bud&&v.uang&&v.uang.dari?tg*.6*v.uang.dari/mx*p:h;c.fillText(teks,x,Y-atas-12*S);
  huruf(Math.max(13,22*S),300);c.fillStyle=w(PUTIH,.9*p*(v.g==='cek'?.5:1));baris(gym?v.a:v.a.replace(/ \d.*$/,''),cw*.92,3).forEach((s,j)=>c.fillText(sandi(s,z*2.4,i*17+j),x,Y+(32+j*28)*S))});
 c.textAlign='right';const e=eo((t-.3)/1.4),jd=gym?Math.round(jml*e)+' repetisi':rp(jml*e);huruf(Math.max(20,46*S),200);c.fillStyle=w(EMAS,1);c.fillText(jd,x0+l,y0+34*S);huruf(Math.max(11,17*S),300);c.fillStyle=w(REDUP,1);c.fillText(gym?item.reduce((s,v)=>s+(v.r?v.r[0]:0),0)+' set':bud?'terpakai bulan ini':'yang belum dibeli',x0+l,y0+62*S);c.restore()}

const nilaiB=v=>v.uang?v.uang.teks:v.b,warna=v=>v.g==='on'?EMAS:CYAN;
const isian=v=>v.uang?(v.uang.dari?(v.uang.sisa?1-v.uang.n/v.uang.dari:v.uang.n/v.uang.dari):v.uang.n/Math.max(1,...item.map(z=>z.uang?z.uang.n:0))):v.m!==null?v.m/1440:v.r?1:0;
const ket=v=>v.uang&&v.uang.dari?(v.uang.sisa?'sisa, dari ':'dari ')+rp(v.uang.dari):'';
const tutup=(t,d)=>1-eb((t-(d-.5))/.45);
function bunyiIsi(ke,n,t,d,pt,jd){if(pt)return;for(let i=0;i<n;i++)if(t>.15+i*jd)bunyi(`i${ke}-${i}`,i%4?'tek':'kolom');if(t>d-.45)bunyi('h'+ke,'hilang')}

// CINCIN: 1 sampai 4 isi, masing-masing satu lingkaran ukur
function cincin(h,ke,t,d,x0,y0,l,tg,pt){const n=h.length,sj=n===1,cw=l/n,R=sj?tg*.47:Math.min(cw*.37,tg*.335),y=y0+(sj?tg*.5:R*1.12),z0=tutup(t,d);bunyiIsi(ke,n,t,d,pt,.22);c.save();
 h.forEach((v,i)=>{const p=(t-.22*i)/1.1,e=eo(p);if(p<=0)return;const x=x0+cw*(i+.5),o=warna(v);c.globalAlpha=eo(p*2)*z0*(v.g==='cek'?.5:1);
  if(i<n-1){const a=x+R*1.16,b=x+cw-R*1.16;garis(a,y,a+(b-a)*eo(p-.3),y,CYAN,.3,1.2);const j=(T*.4+i*.3)%1;c.fillStyle=w(CYAN,Math.sin(j*Math.PI));c.fillRect(a+(b-a)*j-4,y-1.5,8,3)}
  const f=cl(isian(v)),sg=v.r?v.r[0]:0;
  if(sg)for(let q=0;q<sg;q++){const a=-Math.PI/2+q/sg*6.2832+.05,g=(6.2832/sg-.1)*cl(e*sg-q);if(g>0){c.strokeStyle=w(o,.9);c.lineWidth=5*S+1;c.beginPath();c.arc(x,y,R,a,a+g);c.stroke()}}
  else for(let q=0;q<72;q++){const s=q/72;if(s>e)break;const a=s*6.2832-Math.PI/2,on=s<f*e;garis(x+Math.cos(a)*R,y+Math.sin(a)*R,x+Math.cos(a)*(R-(q%6?11:19)*S),y+Math.sin(a)*(R-(q%6?11:19)*S),on?o:CYAN,on?.95:.17,on?2.2:1.1)}
  c.strokeStyle=w(o,.45);c.lineWidth=1.4;for(const b of[0,Math.PI]){c.beginPath();c.arc(x,y,R*1.1,T*.4+i+b,T*.4+i+b+.9*e);c.stroke()}
  c.textAlign='center';c.textBaseline='alphabetic';const b=nilaiB(v),pn=b||String(v.i+1).padStart(2,'0'),fz=muat(pn,(sj?150:v.uang?56:76)*S,R*1.5,14,200);c.fillStyle=w(v.g==='on'?EMAS:PUTIH,1);
  const lama=v.uang&&p<1?rp(v.uang.n*eo(p*1.2)):sandi(pn,p*1.6,i*13);c.fillText(lama,x,y+(sj?0:fz*.34));
  const kt=ket(v);if(kt&&!sj){huruf(Math.max(12,18*S),300);c.fillStyle=w(REDUP,1);c.fillText(kt,x,y+fz*.34+28*S)}
  huruf(Math.max(sj?18:15,(sj?38:29)*S),300);c.fillStyle=w(v.g==='on'?EMAS:PUTIH,.95);baris(v.a,sj?R*1.5:cw*.86,3).forEach((s,q)=>c.fillText(sandi(s,p*1.6-.2-q*.12,i*31+q),x,(sj?y+56*S:y+R*1.1+50*S)+q*(sj?48:37)*S))});c.restore()}

// DIAL: sampai 14 isi di kiri dan kanan; tengahnya membesarkan satu per satu
function dial(h,ke,t,d,x0,y0,l,tg,pt){const n=h.length,X=W/2,Y=y0+tg*.5,R=tg*.44,nk=Math.ceil(n/2),z0=tutup(t,d),e=eo(t/1.2);bunyiIsi(ke,n,t,d,pt,.08);c.save();c.globalAlpha=z0*eo(t*2);
 const lk=Math.max(1.15,(d-2)/n),kini=Math.min(n-1,Math.max(0,Math.floor((t-1)/lk))),pk=cl((t-1-kini*lk)/.45),v0=h[kini],o0=warna(v0);
 for(let i=0;i<96;i++){if(i/96>e)break;const a=i/96*6.2832-Math.PI/2+T*.03,u=i%8===0;garis(X+Math.cos(a)*R,Y+Math.sin(a)*R,X+Math.cos(a)*(R-(u?15:7)*S),Y+Math.sin(a)*(R-(u?15:7)*S),CYAN,u?.55:.22,1.2)}
 for(const [r,s,g,o] of [[1.06,.3,1.4,CYAN],[.86,-.45,.8,EMAS]]){c.strokeStyle=w(o,.55);c.lineWidth=1.6;c.beginPath();c.arc(X,Y,R*r,T*s,T*s+g*e);c.stroke()}
 const lb=l/2-R*1.06-84*S,ls=Math.min(108*S,tg/nk);
 h.forEach((v,i)=>{const kr=i<nk,q=kr?i:i-nk,m=kr?nk:n-nk,y=Y+(q-(m-1)/2)*ls,p=(t-.3-i*.08)/.8;if(p<=0)return;const o=warna(v),nyala=i===kini&&t>1,xl=kr?x0+lb:W-x0-lb,al=eo(p*2)*(v.g==='cek'?.45:1);
  // penghubung ke lingkaran
  const dy=cl((y-Y)/(R*1.06),-.93,.93),xr=X+(kr?-1:1)*Math.sqrt(1-dy*dy)*R*1.06,yr=Y+dy*R*1.06,xb=xl+(kr?1:-1)*(14*S),bl=eo(p);c.strokeStyle=w(nyala?o:CYAN,(nyala?.95:.24)*al);c.lineWidth=nyala?1.8:1;c.beginPath();c.moveTo(xb,y);c.lineTo(xb+(xr-xb)*bl,y+(yr-y)*bl);c.stroke();c.fillStyle=w(o,al);c.beginPath();c.arc(xb,y,(nyala?5:3)*S+.6,0,7);c.fill();
  const b=nilaiB(v)||'',s=kr?-1:1,xt=xl;c.textAlign=kr?'right':'left';c.textBaseline='middle';let bw=0;if(b){huruf(Math.max(14,30*S),nyala?400:300);bw=Math.min(lb*.46,Math.max(...h.map(z=>c.measureText(nilaiB(z)||'').width)));muat(b,Math.max(14,30*S),bw,11,nyala?400:300);c.fillStyle=w(o,al);c.fillText(sandi(b,p*1.7,i*7),xt,y);bw+=20*S}
  huruf(Math.max(13,25*S),300);c.fillStyle=w(v.g==='on'?EMAS:PUTIH,al*(nyala?1:.8));const bs=baris(v.a,lb-bw,ls>58*S&&ls>40?2:1);bs.forEach((z,g)=>c.fillText(sandi(z,p*1.6-.1,i*17+g),xt+s*bw,y+(g-(bs.length-1)/2)*31*S))});
 if(t>.9){c.textAlign='center';c.textBaseline='alphabetic';const pn=nilaiB(v0)||String(v0.i+1).padStart(2,'0'),f=muat(pn,78*S,R*1.4,15,200);c.globalAlpha=z0*eo(pk*1.6);c.fillStyle=w(v0.g==='on'?EMAS:PUTIH,1);c.fillText(sandi(pn,.35+pk,kini*3),X,Y-2*S);huruf(Math.max(13,25*S),300);c.fillStyle=w(PUTIH,.9);const bk=baris(v0.a,R*1.3,3),kt=ket(v0);bk.forEach((z,q)=>c.fillText(sandi(z,.3+pk,kini*5+q),X,Y+(40+q*32)*S));if(kt){huruf(Math.max(11,18*S),300);c.fillStyle=w(REDUP,1);c.fillText(kt,X,Y+(44+bk.length*32)*S)}}c.restore()}

// PAPAN: semua isi sekaligus, disisir satu sorotan
function papan(h,ke,t,d,x0,y0,l,tg,pt){const n=h.length,cs=n<4?1:Math.max(2,Math.ceil(n/6)),rs=Math.ceil(n/cs),jr=46*S,cw=(l-jr*(cs-1))/cs,ch=Math.min(tg/rs,(n<4?150:112)*S),z0=tutup(t,d),yy0=y0+(tg-ch*rs)*.35,besar=n<4?1.35:cs>3?.86:1;bunyiIsi(ke,n,t,d,pt,.055);
 const lk=Math.max(.5,(d-2.2)/n),kini=Math.floor((t-1.3)/lk);c.save();h.forEach((v,i)=>{const p=(t-.055*i)/.8;if(p<=0)return;const q=Math.floor(i/rs),x=x0+q*(cw+jr),y=yy0+(i%rs)*ch,o=warna(v),nyala=i===kini,e=eo(p*1.4);c.globalAlpha=z0*eo(p*2)*(v.g==='cek'?.42:1);
  if(nyala){const s=cl((t-1.3-kini*lk)/.25),g=c.createLinearGradient(x,0,x+cw,0);g.addColorStop(0,w(o,.17*s));g.addColorStop(1,w(o,0));c.fillStyle=g;c.fillRect(x,y,cw,ch)}
  garis(x,y,x+cw*e,y,CYAN,.2,1);c.fillStyle=w(o,1);c.fillRect(x,y-1,(nyala?52:20)*S*e,2.5);
  const b=nilaiB(v)||String(v.i+1).padStart(2,'0'),fb=Math.max(15,37*S*besar);huruf(fb,300);const bw=Math.min(cw*.42,Math.max(...h.map(z=>c.measureText(nilaiB(z)||'00').width)));c.textBaseline='middle';c.textAlign='left';muat(b,fb,bw,11,300);c.fillStyle=w(v.b?o:REDUP,1);const my=y+ch*.5;c.fillText(v.uang&&p<1?rp(v.uang.n*eo(p)):sandi(b,p*1.7,i*7),x+10*S,my);
  const fa=Math.max(13,27*S*besar),xa=x+10*S+bw+24*S,kt=ket(v);huruf(fa,300);c.fillStyle=w(v.g==='on'?EMAS:PUTIH,.95);const bs=baris(v.a,cw-bw-40*S,ch>fa*2.5?2:1),jm=bs.length+(kt?1:0);bs.forEach((z,g)=>{const Y=my+(g-(jm-1)/2)*fa*1.25;c.fillText(sandi(z,p*1.6-.1,i*17+g),xa,Y);if(v.g==='cek')garis(xa,Y,xa+c.measureText(z).width*eo(p-.4),Y,PUTIH,.8,1.3)});
  if(kt){huruf(fa*.76,300);c.fillStyle=w(REDUP,1);c.fillText(kt,xa,my+(jm-1)/2*fa*1.25)}
  if(v.uang){c.fillStyle=w(o,.75);c.fillRect(x,y+ch-5*S,cw*cl(isian(v))*eo(p-.3),2)}});c.restore()}

// BLOK: penjelasan panjang (analisis, alasan), dibaca sekaligus
function blok(h,ke,t,d,x0,y0,l,tg,pt){const n=h.length,cs=n<4?1:2,rs=Math.ceil(n/cs),jr=70*S,cw=(l-jr*(cs-1))/cs,ch=tg/rs,z0=tutup(t,d);bunyiIsi(ke,n,t,d,pt,.2);c.save();h.forEach((v,i)=>{const p=(t-.2*i)/1;if(p<=0)return;const q=i%cs,x=x0+q*(cw+jr),y=y0+Math.floor(i/cs)*ch,o=warna(v),e=eo(p*1.3);c.globalAlpha=z0*eo(p*2);
  c.fillStyle=w(o,.9);c.fillRect(x,y,3,(ch-22*S)*e);const g=c.createLinearGradient(x,0,x+cw*.7,0);g.addColorStop(0,w(o,.075));g.addColorStop(1,w(o,0));c.fillStyle=g;c.fillRect(x,y,cw*e,ch-22*S);
  c.textAlign='left';c.textBaseline='alphabetic';const tx=x+24*S,fb=muat(v.b||v.a,Math.max(17,35*S),cw-40*S,12,300);c.fillStyle=w(o,1);c.fillText(sandi(v.b||v.a,p*1.6,i*9),tx,y+38*S);if(!v.b)return;const fa=Math.max(13,25*S);huruf(fa,300);c.fillStyle=w(PUTIH,.92);baris(v.a[0].toUpperCase()+v.a.slice(1),cw-44*S,Math.max(1,Math.floor((ch-72*S)/(fa*1.36)))).forEach((z,g)=>c.fillText(sandi(z,p*1.5-.15-g*.1,i*31+g),tx,y+38*S+fa*1.5+g*fa*1.36))});c.restore()}

// PERINGKAT: harga dari yang terbesar
function peringkat(h,ke,t,d,x0,y0,l,tg,pt){const u=[...h].sort((a,b)=>(b.uang?b.uang.n:0)-(a.uang?a.uang.n:0)),n=u.length,ch=Math.min(tg/n,92*S),mx=Math.max(1,...u.map(v=>v.uang?v.uang.n:0)),yy=y0+(tg-ch*n)*.35,z0=tutup(t,d),xb=x0+l*.33,L=l*.5;bunyiIsi(ke,n,t,d,pt,.1);c.save();
 u.forEach((v,i)=>{const p=(t-.1*i)/1;if(p<=0)return;const o=warna(v),y=yy+ch*(i+.5),e=eo(p*1.1),nl=v.uang?v.uang.n:0;c.globalAlpha=z0*eo(p*2)*(v.g==='cek'?.42:1);c.textBaseline='middle';c.textAlign='right';huruf(Math.max(13,28*S),300);c.fillStyle=w(v.g==='on'?EMAS:PUTIH,.95);const s=baris(v.a,l*.31,1)[0];c.fillText(sandi(s,p*1.6,i*17),xb-24*S,y);
  const sg=60,on=nl/mx*sg*e,tb=Math.min(ch*.42,26*S);for(let q=0;q<sg;q++){const a=q<on;c.fillStyle=w(o,a?.35+.6*q/sg:.07);c.fillRect(xb+L*q/sg,y-tb/2,L/sg*.62,tb)}
  c.textAlign='left';huruf(Math.max(14,30*S),i?300:400);c.fillStyle=w(o,1);c.fillText(rp(nl*e),xb+L+22*S,y)});
 c.textAlign='right';c.textBaseline='alphabetic';c.globalAlpha=z0*eo(t);huruf(Math.max(20,50*S),200);c.fillStyle=w(EMAS,1);c.fillText(rp(h.reduce((a,v)=>a+(v.g!=='cek'&&v.uang?v.uang.n:0),0)*eo(t/1.6)),x0+l,H*.175);huruf(Math.max(12,20*S),300);c.fillStyle=w(REDUP,1);c.fillText('jumlahnya',x0+l,H*.175+38*S);c.restore()}

// CUACA: tiap waktu satu kolom; baris = [keterangan, jam, on = sekarang, kode BMKG, suhu, malam]
function cuaca(h,ke,t,d,x0,y0,l,tg,pt){const n=h.length,cw=Math.min(l/n,330*S),sx=x0+(l-cw*n)/2,R=Math.min(cw*.34,tg*.24),yi=y0+tg*.30,su=h.map(v=>+k.baris[v.i][4]),lo=Math.min(...su),hi=Math.max(...su),yg=y0+tg*1.02;bunyiIsi(ke,n,t,d,pt,.14);c.save();
 const X=i=>sx+cw*(i+.5),Y=i=>yg-(hi>lo?(su[i]-lo)/(hi-lo):.5)*tg*.10;
 h.forEach((v,i)=>{const p=(t-.35-i*.12)/.9;if(p<=0)return;const b=k.baris[v.i],on=v.g==='on',o=on?EMAS:CYAN,a=eo(p*1.8);c.globalAlpha=a;c.textAlign='center';c.textBaseline='alphabetic';
  huruf(Math.max(14,26*S),on?400:300);c.fillStyle=w(o,1);c.fillText(sandi(on?'Sekarang':v.b,p*2,i*7),X(i),y0+20*S);if(on){garis(X(i)-34*S*a,y0+34*S,X(i)+34*S*a,y0+34*S,EMAS,.9,2)}
  Langit.ikon(c,X(i),yi+(1-a)*20*S,R,+b[3],T+i*1.7,b[5]==='1',a);c.globalAlpha=a;c.shadowBlur=0;
  huruf(Math.max(28,68*S),200);c.fillStyle=w(on?EMAS:PUTIH,1);c.fillText(sandi(b[4]+'°',p*1.8,i*13),X(i)+8*S,y0+tg*.70);
  const f=Math.max(13,23*S);huruf(f,300);c.fillStyle=w(PUTIH,.9);baris(v.a,cw*.88,2).forEach((z,g)=>c.fillText(sandi(z,p*1.6-.15-g*.1,i*31+g),X(i),y0+tg*.70+(42+g*31)*S))});
 // naik turunnya suhu
 const e=eo((t-.7)/1.3);c.globalAlpha=1;if(n>1&&e>0){c.beginPath();for(let i=0;i<n-1;i++)for(let q=0;q<=20;q++){const z=(i+q/20)/(n-1);if(z>e)break;const u=q/20,s=u*u*(3-2*u),xx=X(i)+cw*u,yy=Y(i)+(Y(i+1)-Y(i))*s;i||q?c.lineTo(xx,yy):c.moveTo(xx,yy)}c.strokeStyle=w(CYAN,.6);c.lineWidth=1.6;c.stroke()}
 h.forEach((v,i)=>{if(n>1&&i/(n-1)>e)return;const o=v.g==='on'?EMAS:CYAN;c.fillStyle=w(o,1);c.beginPath();c.arc(X(i),Y(i),4*S+1,0,7);c.fill()});c.restore()}

// GERAK: peragaan satu gerakan, petunjuknya, dan daftar gerakan lain di bawah
function gerak(h,ke,t,d,x0,y0,l,tg,pt){const v=h[0],b=k.baris[v.i],n=item.length,z0=k.baris.length>1?tutup(t,d):1,H1=H*(n>1?.555:.62),w1=Math.min(l*.44,H1*1.06),X=x0+l*.02,Y=H*.265;Gerakan.pakai(c,S);
 if(pt===0||n>1){if(t>.02)bunyi('g'+ke+pt,'kolom');for(let i=1;i<7;i++)if(t>i*.09)bunyi(`g${ke}${pt}-${i}`,'tek');if(n>1&&t>d-.45)bunyi('gh'+ke+pt,'hilang')}
 c.save();c.globalAlpha=z0;const r=Gerakan.peraga(b[3],X,Y,w1,H1,t,T,z0);
 // siku ukur di pojok
 c.globalAlpha=z0*eo(t*1.6);const q=26*S,e=eo(t*1.4);for(const [a,u,p,o] of [[X,Y,1,1],[X+w1,Y,-1,1],[X,Y+H1,1,-1],[X+w1,Y+H1,-1,-1]]){garis(a,u,a+q*p*e,u,CYAN,.55,1.4);garis(a,u,a,u+q*o*e,CYAN,.55,1.4)}
 const kx=X+w1+70*S,kl=x0+l-kx,p=t/1;c.textAlign='left';c.textBaseline='alphabetic';let y=Y+44*S;
 if(r){const [m,f]=r,nm=f===0?'Posisi awal':f===1&&m>.98?'Posisi akhir':f===1?'Lakukan':'Kembali pelan',o=f===2||f===0?CYAN:EMAS;huruf(Math.max(12,20*S),400);c.fillStyle=w(o,1);c.fillText(nm,X+14*S,Y+34*S);const bx=X+14*S,bl=150*S;garis(bx,Y+48*S,bx+bl,Y+48*S,CYAN,.2,3);garis(bx,Y+48*S,bx+bl*m,Y+48*S,o,1,3)}
 const fn=muat(v.a,Math.max(22,54*S),kl,16,200);c.fillStyle=w(PUTIH,1);baris(v.a,kl,2).forEach((s,i)=>{if(i)y+=fn*1.12;c.fillText(sandi(s,p*1.6-i*.2,ke*31+i),kx,y)});
 if(v.b){y+=52*S;huruf(Math.max(18,38*S),300);c.fillStyle=w(EMAS,1);c.fillText(sandi(v.b,p*1.6-.2,ke*7+3),kx,y)}
 y+=40*S;huruf(Math.max(13,22*S),300);c.fillStyle=w(REDUP,1);c.fillText(sandi('Otot '+b[4]+(b[5]?', '+b[5]:''),p*1.6-.3,ke*5),kx,y);y+=30*S;garis(kx,y,kx+kl*eo(p-.2),y,CYAN,.22);
 const lk=[['Mulai',0],['Gerakkan',1],['Jaga',2]],fs=Math.max(14,25*S),f0=r?(r[1]===0?0:1):0;lk.forEach(([j,i])=>{const s=b[6+i];if(!s)return;const e=cl(p*1.3-.35-i*.22),ny=i===f0;if(e<=0)return;c.globalAlpha=z0*eo(e*2);y+=42*S;const y1=y;huruf(Math.max(12,18*S),400);c.fillStyle=w(i===2?EMAS:CYAN,ny||i===2?1:.6);c.fillText(j,kx+18*S,y);huruf(fs,300);c.fillStyle=w(PUTIH,ny?1:.74);baris(s,kl-20*S,3).forEach((q,g)=>{y+=fs*1.36;c.fillText(sandi(q,e*2.2-g*.12,ke*17+i*5+g),kx+18*S,y)});garis(kx,y1-16*S,kx,y1-16*S+(y-y1+24*S)*eo(e*1.4),i===2?EMAS:CYAN,ny?.95:.25,ny?3:1.5)});
 c.restore();
 // semua gerakan dalam latihan ini
 if(n>1){const jr=Math.min(128*S,(kl+14*S)/n),kw=jr-14*S,sx=kx,yy=Y+H1-kw-38*S;c.save();k.baris.forEach((q,i)=>{const e=ke===0&&pt===0?eo((t-.2-i*.08)*1.6):1,on=i===ke,xx=sx+i*jr;if(e<=0)return;c.globalAlpha=e;if(on){c.fillStyle='rgba(111,211,245,.10)';c.fillRect(xx,yy,kw,kw)}garis(xx,yy,xx+kw*e,yy,on?EMAS:CYAN,on?1:.25,on?2.5:1);if(on)garis(xx,yy+kw,xx+kw*cl(t/d),yy+kw,EMAS,.9,2);Gerakan.kecil(q[3],xx+kw*.08,yy+kw*.06,kw*.84,e*(on?1:.42))});c.restore()}
 huruf(Math.max(9,12.5*S),300);c.textAlign='right';c.fillStyle=w(REDUP,.6);c.fillText('Ilustrasi: Bryl Lim dan Everkinetic, CC BY-SA 4.0, diubah',x0+l,H*.985)}

// Teks utuh, misalnya hadis: ukuran huruf menyesuaikan supaya seluruh kalimat terlihat, tidak pernah dipotong
function bacaan(h,ke,t,d,x0,y0,l,tg){const v=h[0],ar=(v.b||'').trim(),jr=56*S,la=ar?(l-jr)*.56:l*.86,lb=l-jr-la,al=eo(t*1.4);c.save();c.globalAlpha=al;c.textBaseline='alphabetic';
 const cocok=(s,px,min,maks,jarak,pakai)=>{let o;for(;;px-=1){pakai(px);o=baris(s,maks,1e4);if(o.length*px*jarak<=tg||px<=min)return[o,px]}};
 // doa: bacaan latin di atas, artinya di bawah, dengan satu ukuran huruf
 const lt=(v.g||'').trim();let o,ol=[],f=Math.max(17,34*S);for(;;f-=1){huruf(f,400);ol=lt?baris(lt,la,1e4):[];huruf(f,300);o=baris(v.a,la,1e4);if((o.length+ol.length+(lt?.7:0))*f*1.5<=tg||f<=9)break}
 const yl=ol.length?(ol.length+.7)*f*1.5:0;c.textAlign='left';[[ol,0,CYAN,400],[o,yl,PUTIH,300]].forEach(([b,dy,wr,tb],q)=>{huruf(f,tb);c.fillStyle=w(wr,1);b.forEach((z,i)=>{const e=cl(t*1.6-(i+q*ol.length)*.09);if(e>0){c.globalAlpha=al*e;c.fillText(z,x0,y0+dy+f+i*f*1.5)}})});
 if(ar){c.globalAlpha=al;garis(x0+la+jr/2,y0,x0+la+jr/2,y0+tg*eo(t/1.2),CYAN,.22);const [q,g]=cocok(ar,Math.max(22,44*S),12,lb,1.75,p=>{c.font=`400 ${p}px AmiriJ, "Geeza Pro", serif`});c.direction='rtl';c.textAlign='right';c.fillStyle=w(EMAS,1);q.forEach((z,i)=>{const e=cl(t*1.6-i*.12);if(e>0){c.globalAlpha=al*e;c.fillText(z,x0+l,y0+g+i*g*1.75)}});c.direction='ltr'}
 c.restore();k.utuh=o.join(' ')===v.a.split(' ').join(' ')&&yl+o.length*f*1.5<=tg+1}

const TPL={dom(){},cuaca,bacaan,gerak,kolom:halaman,cincin,dial,papan,blok,peringkat,garis:(h,ke,...a)=>gWaktu(...a),batang:(h,ke,...a)=>gBatang(...a)};

// angka yang berjalan: tiap huruf punya tempat tetap supaya tidak bergoyang
function digit(s,x,y,f){const lb=z=>z===':'||z===','?.32:.66,n=[...s].reduce((a,z)=>a+lb(z),0)*f;let X=x-n/2;c.textAlign='center';for(const z of s){const b=lb(z)*f;c.fillText(z,X+b/2,y);X+=b}}
function hitung(t,x0,y0,l,tg){const h=hidup(k),x=W/2,y=y0+tg*.47,e=eo(t/1.1),R=Math.min(l*.34,tg*.46),kd=h.kedip?.55+.45*Math.sin(T*6):1,o=h.kedip?EMAS:CYAN,n=120;c.save();c.globalAlpha=eo(t*2);
 for(let i=0;i<n;i++){const z=i/n;if(z>e)break;const on=z<h.maju,a=z*6.2832-Math.PI/2,u=i%10===0;garis(x+Math.cos(a)*R,y+Math.sin(a)*R,x+Math.cos(a)*(R-(u?30:20)*S),y+Math.sin(a)*(R-(u?30:20)*S),o,on?.95*kd:.16,on?2.6*Math.max(.7,S):1.2)}
 if(h.maju>0&&h.maju<1){const a=h.maju*e*6.2832-Math.PI/2;c.fillStyle=w(EMAS,1);c.beginPath();c.arc(x+Math.cos(a)*(R+12*S),y+Math.sin(a)*(R+12*S),5*S+1,0,7);c.fill()}
 for(const [r,s,g,q] of [[1.12,.35,1.5,CYAN],[1.12,.35,.5,EMAS]]){c.strokeStyle=w(q,.5);c.lineWidth=1.6;c.beginPath();c.arc(x,y,R*r,-T*s+(q===EMAS?3:0),-T*s+(q===EMAS?3:0)+g*e);c.stroke()}
 const f=Math.min(170*S,R*1.5/([...h.teks].reduce((a,z)=>a+(z===':'||z===','?.32:.66),0)));huruf(f,200);c.textBaseline='middle';c.fillStyle=w(h.kedip?EMAS:PUTIH,h.kedip?.6+.4*kd:1);digit(h.teks,x,y-12*S,f);c.textAlign='center';muat(h.ket,Math.max(14,27*S),R*1.35,11,300);c.fillStyle=w(REDUP,1);c.fillText(sandi(h.ket,t*1.4-.2,9),x,y+f*.55+22*S);
 if(h.kedip){huruf(Math.max(13,22*S),300);c.fillStyle=w(REDUP,.9);c.fillText('Bilang "stop", atau klik di mana saja',x,y+R*1.12+44*S)}
 c.restore();if(t>.02)bunyi('f','kolom');for(let i=1;i<9;i++)if(t>i*.085)bunyi('f'+i,'tek')}

function fakta(t,x0,y0,l,tg){if(k.jenis==='selesai')return MisiSelesai(c,k,t,T,{W,H,S,sandi,huruf,muat,garis,bunyi});if(hidup&&['timer','stopwatch','habis'].includes(k.jenis))return hitung(t,x0,y0,l,tg);const x=W/2,y=y0+tg*.47,p=t/1.1,e=eo(p),R=Math.min(l*.3,tg*.41);c.save();c.globalAlpha=eo(t*2);for(let i=0;i<72;i++){const a=i/72*Math.PI*2-Math.PI/2+T*.05,u=i%6===0;if(i/72>e)break;c.strokeStyle=w(CYAN,u?.55:.2);c.lineWidth=1.2;c.beginPath();c.moveTo(x+Math.cos(a)*R,y+Math.sin(a)*R);c.lineTo(x+Math.cos(a)*(R-(u?18:9)*S),y+Math.sin(a)*(R-(u?18:9)*S));c.stroke()}
 for(const [r,s,g,o] of [[1.07,.5,1.9,CYAN],[.88,-.8,1.1,EMAS]]){c.strokeStyle=w(o,.7);c.lineWidth=2;c.beginPath();c.arc(x,y,R*r,T*s,T*s+g*e);c.stroke()}
 c.textAlign='center';c.textBaseline='middle';const f=muat(k.judul,150*S,R*1.55,18,200);c.fillStyle=w(PUTIH,1);c.fillText(sandi(k.judul,p*1.4,3),x,y-10*S);muat(k.sub||'',Math.max(14,26*S),R*1.5,11,300);c.fillStyle=w(REDUP,1);c.fillText(sandi(k.sub||'',p*1.5-.3,9),x,y+f*.62+16*S);c.restore();if(t>.02)bunyi('f','kolom');for(let i=1;i<9;i++)if(t>i*.085)bunyi('f'+i,'tek')}

return{kv,set kirim(f){kirim=f},set hidup(f){hidup=f},
 get gerak(){return !!k&&k.macam==='gerak'},ukur(w_,h_,s){W=w_;H=h_;S=Math.max(.52,s);const r=Math.min(devicePixelRatio||1,2);kv.width=W*r;kv.height=H*r;kv.style.width=W+'px';kv.style.height=H+'px';c.setTransform(r,0,0,r,0,0);if(k)siapkan(k,true)},
 pasang(x){siapkan(x)},
 lama(){return k?total:0},jadwal(){return dur},
 gambar(t,buka,waktu){T=waktu;c.globalAlpha=1;c.clearRect(0,0,W,H);if(!k||buka<=.01)return;c.save();c.globalAlpha=1;const x0=W*.075,l=W*.85,y0=H*(k.macam==='fakta'?.12:.285),tg=H*(k.macam==='fakta'?.62:.40);
  if(k.macam==='fakta'){fakta(t,x0,y0,l,tg)}else{
   const p=t/.7,j=sandi(k.judul,p*1.4,1);c.textAlign='left';c.textBaseline='alphabetic';muat(k.judul,Math.max(30,74*S),l*.6,20,200);c.fillStyle=w(PUTIH,1);c.fillText(j,x0,H*.175);huruf(Math.max(13,23*S),300);c.fillStyle=w(REDUP,1);c.fillText(sandi(k.sub||'',p*1.3-.3,5),x0,H*.175+38*S);garis(x0,H*.24,x0+l*eo(t/1.1),H*.24,CYAN,.22);if(t>.01)for(let i=0;i<7;i++)if(t>i*.07)bunyi('j'+i,'tek');
   let u=t-.35;if(u>0){const pt=Math.floor(u/total);u-=pt*total;let i=0;while(i<hal.length-1&&u>=dur[i]){u-=dur[i];i++}
    const g=hal[i];TPL[g.q](g.isi,i,u,dur[i],x0,y0,l,['kolom','garis','batang'].includes(g.q)?tg*(g.q==='kolom'?1:1.12):H*.475,pt);
    // penunjuk halaman
    const n=hal.length,b=34*S;for(let z=0;z<n&&n>1&&g.q!=='gerak';z++){const X=x0+l-(n-z)*(b+8*S)+8*S;garis(X,H*.24,X+b,H*.24,CYAN,.25,3);if(z<i||z===i)garis(X,H*.24,X+b*(z<i?1:cl(u/dur[i])),H*.24,CYAN,.95,3)}}}
  c.restore();if(buka<1){c.save();c.globalCompositeOperation='destination-in';c.fillStyle=`rgba(0,0,0,${cl(buka*1.3)})`;c.fillRect(0,0,W,H);c.restore()}}}
})();

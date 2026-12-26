'use strict';
// Panggung jawaban: isi Jagaku tampil sebagai kolom data yang muncul, hilang, lalu berganti, ditambah grafik.
// Semuanya fungsi dari waktu, jadi gerakannya halus di kecepatan layar berapa pun.
const Panggung=(()=>{
const kv=document.createElement('canvas'),c=kv.getContext('2d');kv.id='p';
const cl=(v,a=0,b=1)=>Math.max(a,Math.min(b,v)),eo=v=>1-Math.pow(1-cl(v),3),eb=v=>{v=cl(v);return v<.5?4*v*v*v:1-Math.pow(-2*v+2,3)/2};
const PUTIH='243,249,252',REDUP='127,154,171',CYAN='111,211,245',EMAS='242,193,78';
const HURUF='0123456789ABCDEF<>/|=+:.-';
let k=null,W=0,H=0,S=1,T=0,bunyiKe={},kirim=()=>{},hidup=null,hal=[],dur=[],total=1,item=[],ukurKe=0,diamSaja=false;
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

function siapkan(x){k=x;bunyiKe={};hal=[];if(!x)return;
 item=x.baris.map(([a,b,g],i)=>{const r=/^(\d+) × (\d+)/.exec(b),d=/^(sisa |keluar )?(Rp[\d.]+)(?: dari (Rp[\d.]+))?/.exec(b);
  return{a,b,g,i,m:menit(b),r:r&&[+r[1],+r[2]],uang:d&&{n:angka(d[2]),dari:d[3]?angka(d[3]):null,sisa:(d[1]||'').trim()==='sisa',teks:d[2]}}});
 const j=x.jenis,n=item.length;x.macam=!n?'fakta':item.every(v=>v.r||!v.b)&&item.some(v=>v.r)?'gym':item.every(v=>v.uang&&v.uang.dari!==null||!v.uang)&&item.some(v=>v.uang&&v.uang.dari)?'budget':item.every(v=>v.uang)?'harga':j==='waktu'&&item.every(v=>v.m!==null)?'waktu':j==='rinci'?'rinci':j==='teks'?'teks':'umum';
 const sempit=W<1200,per={waktu:4,harga:5,gym:5,budget:4,rinci:3,teks:4,umum:4}[x.macam]||1,p=Math.max(1,per-(sempit&&per>3?1:0));
 const jh=Math.max(1,Math.ceil(n/p)),rata=Math.ceil(n/jh);for(let i=0;i<n;i+=rata)hal.push(item.slice(i,i+rata));
 // lamanya tampil mengikuti banyaknya tulisan, supaya sempat dibaca santai sebelum berganti
 const baca=h=>Math.max(5,2.6+h.reduce((a,v)=>a+v.a.length+v.b.length,0)*.062);
 dur=hal.map(h=>.14*h.length+baca(h));
 if(['waktu','harga','gym','budget'].includes(x.macam)&&n>1){hal.push('grafik');dur.push(Math.max(9,3+n*.9))}
 if(!n){hal=['fakta'];dur=[1e6]}
 total=dur.reduce((a,b)=>a+b,0);if(j==='timer'||j==='stopwatch')total=8}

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

// angka yang berjalan: tiap huruf punya tempat tetap supaya tidak bergoyang
function digit(s,x,y,f){const lb=z=>z===':'||z===','?.32:.66,n=[...s].reduce((a,z)=>a+lb(z),0)*f;let X=x-n/2;c.textAlign='center';for(const z of s){const b=lb(z)*f;c.fillText(z,X+b/2,y);X+=b}}
function hitung(t,x0,y0,l,tg){const h=hidup(k),x=W/2,y=y0+tg*.47,e=eo(t/1.1),R=Math.min(l*.34,tg*.46),kd=h.kedip?.55+.45*Math.sin(T*6):1,o=h.kedip?EMAS:CYAN,n=120;c.save();c.globalAlpha=eo(t*2);
 for(let i=0;i<n;i++){const z=i/n;if(z>e)break;const on=z<h.maju,a=z*6.2832-Math.PI/2,u=i%10===0;garis(x+Math.cos(a)*R,y+Math.sin(a)*R,x+Math.cos(a)*(R-(u?30:20)*S),y+Math.sin(a)*(R-(u?30:20)*S),o,on?.95*kd:.16,on?2.6*Math.max(.7,S):1.2)}
 if(h.maju>0&&h.maju<1){const a=h.maju*e*6.2832-Math.PI/2;c.fillStyle=w(EMAS,1);c.beginPath();c.arc(x+Math.cos(a)*(R+12*S),y+Math.sin(a)*(R+12*S),5*S+1,0,7);c.fill()}
 for(const [r,s,g,q] of [[1.12,.35,1.5,CYAN],[1.12,.35,.5,EMAS]]){c.strokeStyle=w(q,.5);c.lineWidth=1.6;c.beginPath();c.arc(x,y,R*r,-T*s+(q===EMAS?3:0),-T*s+(q===EMAS?3:0)+g*e);c.stroke()}
 const f=Math.min(170*S,R*1.5/([...h.teks].reduce((a,z)=>a+(z===':'||z===','?.32:.66),0)));huruf(f,200);c.textBaseline='middle';c.fillStyle=w(h.kedip?EMAS:PUTIH,h.kedip?.6+.4*kd:1);digit(h.teks,x,y-12*S,f);c.textAlign='center';muat(h.ket,Math.max(14,27*S),R*1.35,11,300);c.fillStyle=w(REDUP,1);c.fillText(sandi(h.ket,t*1.4-.2,9),x,y+f*.55+22*S);
 if(h.kedip){huruf(Math.max(13,22*S),300);c.fillStyle=w(REDUP,.9);c.fillText('Bilang "Hai Jaga, stop", tepuk 2 kali, atau klik',x,y+R*1.12+44*S)}
 c.restore();if(t>.02)bunyi('f','kolom');for(let i=1;i<9;i++)if(t>i*.085)bunyi('f'+i,'tek')}

function fakta(t,x0,y0,l,tg){if(hidup&&['timer','stopwatch','habis'].includes(k.jenis))return hitung(t,x0,y0,l,tg);const x=W/2,y=y0+tg*.47,p=t/1.1,e=eo(p),R=Math.min(l*.3,tg*.41);c.save();c.globalAlpha=eo(t*2);for(let i=0;i<72;i++){const a=i/72*Math.PI*2-Math.PI/2+T*.05,u=i%6===0;if(i/72>e)break;c.strokeStyle=w(CYAN,u?.55:.2);c.lineWidth=1.2;c.beginPath();c.moveTo(x+Math.cos(a)*R,y+Math.sin(a)*R);c.lineTo(x+Math.cos(a)*(R-(u?18:9)*S),y+Math.sin(a)*(R-(u?18:9)*S));c.stroke()}
 for(const [r,s,g,o] of [[1.07,.5,1.9,CYAN],[.88,-.8,1.1,EMAS]]){c.strokeStyle=w(o,.7);c.lineWidth=2;c.beginPath();c.arc(x,y,R*r,T*s,T*s+g*e);c.stroke()}
 c.textAlign='center';c.textBaseline='middle';const f=muat(k.judul,150*S,R*1.55,18,200);c.fillStyle=w(PUTIH,1);c.fillText(sandi(k.judul,p*1.4,3),x,y-10*S);muat(k.sub||'',Math.max(14,26*S),R*1.5,11,300);c.fillStyle=w(REDUP,1);c.fillText(sandi(k.sub||'',p*1.5-.3,9),x,y+f*.62+16*S);c.restore();if(t>.02)bunyi('f','kolom');for(let i=1;i<9;i++)if(t>i*.085)bunyi('f'+i,'tek')}

return{kv,set kirim(f){kirim=f},set hidup(f){hidup=f},
 ukur(w_,h_,s){W=w_;H=h_;S=Math.max(.52,s);const r=Math.min(devicePixelRatio||1,2);kv.width=W*r;kv.height=H*r;kv.style.width=W+'px';kv.style.height=H+'px';c.setTransform(r,0,0,r,0,0);if(k)siapkan(k)},
 pasang(x){siapkan(x)},
 lama(){return k?total:0},jadwal(){return dur},
 gambar(t,buka,waktu){T=waktu;c.globalAlpha=1;c.clearRect(0,0,W,H);if(!k||buka<=.01)return;c.save();c.globalAlpha=1;const x0=W*.075,l=W*.85,y0=H*(k.macam==='fakta'?.12:.285),tg=H*(k.macam==='fakta'?.62:.40);
  if(k.macam==='fakta'){fakta(t,x0,y0,l,tg)}else{
   const p=t/.7,j=sandi(k.judul,p*1.4,1);c.textAlign='left';c.textBaseline='alphabetic';muat(k.judul,Math.max(30,74*S),l*.6,20,200);c.fillStyle=w(PUTIH,1);c.fillText(j,x0,H*.175);huruf(Math.max(13,23*S),300);c.fillStyle=w(REDUP,1);c.fillText(sandi(k.sub||'',p*1.3-.3,5),x0,H*.175+38*S);garis(x0,H*.24,x0+l*eo(t/1.1),H*.24,CYAN,.22);if(t>.01)for(let i=0;i<7;i++)if(t>i*.07)bunyi('j'+i,'tek');
   let u=t-.35;if(u>0){const pt=Math.floor(u/total);u-=pt*total;let i=0;while(i<hal.length-1&&u>=dur[i]){u-=dur[i];i++}
    if(hal[i]==='grafik')(k.macam==='waktu'?gWaktu:gBatang)(u,dur[i],x0,y0,l,tg,pt);else halaman(hal[i],i,u,dur[i],x0,y0,l,tg,pt);
    // penunjuk halaman
    const n=hal.length,b=34*S;for(let z=0;z<n&&n>1;z++){const X=x0+l-(n-z)*(b+8*S)+8*S;garis(X,H*.24,X+b,H*.24,CYAN,.25,3);if(z<i||z===i)garis(X,H*.24,X+b*(z<i?1:cl(u/dur[i])),H*.24,CYAN,.95,3)}}}
  c.restore();if(buka<1){c.save();c.globalCompositeOperation='destination-in';c.fillStyle=`rgba(0,0,0,${cl(buka*1.3)})`;c.fillRect(0,0,W,H);c.restore()}}}
})();

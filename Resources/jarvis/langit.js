'use strict';
// Suasana layar utama: langit mengikuti jam matahari di kota pengguna (tengah malam, subuh, sunrise, siang, sore, sunset, senja, malam)
// dan cuaca jam ini (awan, hujan, petir, kabut). Juga ikon cuaca bergerak untuk prakiraan besok.
const Langit=(()=>{
const buat=()=>{const c=document.createElement('canvas');c.style.cssText='position:absolute;left:0;top:0;width:100%;height:100%;z-index:-1;pointer-events:none';return c};
const A=buat(),B=buat(),a=A.getContext('2d'),b=B.getContext('2d');let W=1,H=1,S=1,r=1,J=null,C=null,gambarAkhir=0,kunci='',kilat=0,kilatLagi=6,meteor=null,meteorLagi=9,tLalu=0,paksa=null;
const cl=(v,x=0,y=1)=>Math.max(x,Math.min(y,v)),ca=(c,o)=>`rgba(${c[0]|0},${c[1]|0},${c[2]|0},${o})`,cm=(p,q,k)=>p.map((v,i)=>v+(q[i]-v)*k);
let sd=23;const rn=()=>(sd=(sd*16807)%2147483647)/2147483647;
const BIN=Array.from({length:230},()=>({x:rn(),y:Math.pow(rn(),1.35)*.8,s:.35+1.25*Math.pow(rn(),4),f:rn()*6.28,k:.5+1.6*rn(),w:rn()<.14?[255,214,150]:rn()<.5?[190,222,255]:[235,245,255]}));
const HJ=Array.from({length:230},()=>({x:rn(),y:rn(),z:.35+.65*rn()})),AW=Array.from({length:9},(_,i)=>({x:rn(),y:.05+.33*rn(),s:.7+.9*rn(),v:.0016+.0022*rn(),n:Array.from({length:9},()=>[(rn()-.5)*1.7,(rn()-.5)*.36,.32+.36*rn()])}));
// [langit atas, tengah, kaki langit, pendar, kuat pendar, bintang]
const F={tengah:[[2,4,10],[4,8,18],[8,20,34],[60,110,170],.16,1],malam:[[4,8,17],[6,15,28],[11,38,56],[80,170,205],.24,.85],subuh:[[7,12,32],[16,24,56],[50,46,86],[150,110,190],.34,.55],fajar:[[14,28,60],[46,50,92],[176,92,88],[255,150,110],.6,.15],
 terbit:[[24,54,94],[92,92,118],[236,142,78],[255,186,96],.85,0],pagi:[[20,78,134],[64,136,182],[240,202,146],[255,228,172],.6,0],siang:[[12,70,126],[30,112,166],[96,166,200],[255,244,216],.5,0],sore:[[18,56,92],[62,84,108],[186,138,94],[255,206,120],.65,0],
 terbenam:[[20,32,70],[84,54,90],[222,96,48],[255,140,60],.9,0],senja:[[9,14,38],[34,26,66],[104,44,80],[236,96,130],.5,.35]};
const NAMA={tengah:'Tengah malam',malam:'Malam',subuh:'Subuh',fajar:'Fajar',terbit:'Matahari terbit',pagi:'Pagi',siang:'Siang',sore:'Sore',terbenam:'Matahari terbenam',senja:'Senja'};
function urutan(t){const M=6e4,d=new Date(t);d.setHours(0,0,0,0);const o=d.getTime(),j=J||{},w=(k,h)=>j[k]?j[k]-new Date(j[k]).setHours(0,0,0,0)+o:o+h*36e5,sb=w('subuh',4.2),tb=w('terbit',5.4),mg=w('maghrib',17.9),is=w('isya',19.2),dz=w('dzuhur',11.7);
 return{tb,mg,dz,o,L:[[o,'tengah'],[Math.min(sb-50*M,o+3.4*36e5),'tengah'],[sb,'subuh'],[tb-22*M,'fajar'],[tb+4*M,'terbit'],[tb+70*M,'pagi'],[dz-60*M,'siang'],[mg-190*M,'siang'],[mg-70*M,'sore'],[mg-6*M,'terbenam'],[mg+8*M,'terbenam'],[mg+32*M,'senja'],[is+20*M,'malam'],[o+22.4*36e5,'malam'],[o+23.5*36e5,'tengah'],[o+24*36e5,'tengah']]}}
function saat(t){const u=urutan(t),L=u.L;let i=0;while(i<L.length-2&&t>=L[i+1][0])i++;const k=cl((t-L[i][0])/Math.max(1,L[i+1][0]-L[i][0])),e=k*k*(3-2*k),p=F[L[i][1]],q=F[L[i+1][1]];return{w:p.map((v,n)=>Array.isArray(v)?cm(v,q[n],e):v+(q[n]-v)*e),nama:NAMA[L[k<.5?i:i+1][1]],...u}}
const jenis=k=>k===null||k===undefined?'':k<=1?'cerah':k===2?'cerahawan':k===3||k===4?'awan':k===10||k===45||k===5?'kabut':k===17||k>=95?'petir':k===60||k===61||k===80?'ringan':k===63?'sedang':k===65?'lebat':'awan';
const tebal=()=>({cerah:0,cerahawan:.35,awan:.8,kabut:.55,ringan:.75,sedang:.9,lebat:1,petir:1}[jenis(C)]||0),hujan=()=>({ringan:.35,sedang:.65,lebat:1,petir:.8}[jenis(C)]||0);
const GUN=[[.20,.115,.10],[.29,.15,.13],[.55,.055,.2],[.78,.10,.16],[.90,.07,.12]];   // dua gunung kembar di kiri, bukit di kanan
const gn=(x,l)=>{let h=.022;for(const [c,t,w] of GUN){const d=Math.abs(x-c-(l?.06:0))/w;h=Math.max(h,t*(l?.5:1)*Math.pow(Math.max(0,1-d),1.35))}return h+.0035*Math.sin(x*61+l*3)+.0022*Math.sin(x*143+l)};
function ukur(w,h,s){W=w;H=h;S=s;r=Math.min(devicePixelRatio||1,2);A.width=W*r;A.height=H*r;a.setTransform(r,0,0,r,0,0);q_=Math.min(r,q_);const q=q_;B.width=W*q;B.height=H*q;b.setTransform(q,0,0,q,0,0);kunci=''}
const bulat=(c,x,y,R,w,o,e=.0)=>{const g=c.createRadialGradient(x,y,R*e,x,y,R);g.addColorStop(0,ca(w,o));g.addColorStop(.35,ca(w,o*.42));g.addColorStop(.7,ca(w,o*.1));g.addColorStop(1,ca(w,0));c.fillStyle=g;c.fillRect(x-R,y-R,R*2,R*2)};
// Bulan sesuai langit sebenarnya: hanya ada saat memang di atas kaki langit, setinggi dan semiring aslinya (bulan.js)
let lb=null;
const surya_=s=>{const t=paksa!==null?paksa:Date.now(),f=(t-s.tb)/(s.mg-s.tb),kaki=H*.955,n=Math.sin(Math.PI*f);return{f,x:W*(.405+.25*f-.115*Math.sin(Math.PI*2*cl(f))),y:kaki+H*.012-n*H*.80,rendah:1-cl(Math.abs(Math.sin(Math.PI*cl(f)))*1.6),e:Math.min(1,(f+.06)/.06,(1.06-f)/.06),ada:f>-.06&&f<1.06}};
const punggung=(c,u)=>{const kaki=H*.955;c.moveTo(-9,H+9);for(let x=-8;x<=W+8;x+=4)c.lineTo(x,kaki-gn(x/W,u)*H*(u?1.55:.8));c.lineTo(W+9,H+9);c.closePath()};
function bulan(t,bi,tb,kaki){lb=null;const h=Bulan.hitung(t,J&&J.lat!=null?J.lat:-6.2,J&&J.lon!=null?J.lon:-new Date(t).getTimezoneOffset()/4);if(h.tinggi<-2||h.terang<.012)return;
 const siang=bi<.12,o=(siang?.34*cl((h.terang-.12)*4):Math.max(.45,cl(bi*1.5)))*(1-tb*.72);if(o<.02)return;const n=cl(h.jalan),q=Math.pow(Math.max(0,Math.sin(h.tinggi*Math.PI/180)),.52),x=W*(.40+.42*n),y=kaki-H*.03-H*.795*q,R=Math.max(18,33*S)*385000/h.jarak;
 if(!siang){const e=h.terang*o,w=cm([150,195,235],[255,186,120],cl(1-h.tinggi/14));bulat(a,x,y,R*(4+4.5*h.terang),w,.05*o+.25*e);if(h.terang>.9)bulat(a,x,y,W*.30,w,.10*e)}
 Bulan.gambar(a,x,y,R,h,o,siang);lb=siang?null:{x,y,R:R*1.15,h,o}}
const diBulan=(x,y)=>lb&&Math.hypot(x-lb.x,y-lb.y)<lb.R;
function diam(t){const s=saat(t),[at,tg,kk,pd,ku,bi]=s.w,tb=tebal(),ab=c=>cm(c,[c.reduce((x,y)=>x+y)/3*.92,c.reduce((x,y)=>x+y)/3*.98,c.reduce((x,y)=>x+y)/3*1.08],Math.pow(tb,1.9)*.62).map(v=>v*(1-.28*tb));
 const kaki=H*.955,g=a.createLinearGradient(0,0,0,kaki);g.addColorStop(0,ca(ab(at),1));g.addColorStop(.5,ca(ab(tg),1));g.addColorStop(.86,ca(ab(cm(tg,kk,.72)),1));g.addColorStop(1,ca(ab(kk),1));a.globalCompositeOperation='source-over';a.globalAlpha=1;a.fillStyle=g;a.fillRect(0,0,W,H);
 // bagian tengah dan kiri tetap teduh supaya tulisan dan bola selalu terbaca
 const v=a.createRadialGradient(W*.6,H*.45,0,W*.6,H*.45,W*.42);v.addColorStop(0,'rgba(3,8,14,.50)');v.addColorStop(.6,'rgba(3,8,14,.26)');v.addColorStop(1,'rgba(3,8,14,0)');a.fillStyle=v;a.fillRect(0,0,W,H);
 const l=a.createLinearGradient(0,0,W*.36,0);l.addColorStop(0,'rgba(3,8,14,.42)');l.addColorStop(.55,'rgba(3,8,14,.30)');l.addColorStop(1,'rgba(3,8,14,0)');a.fillStyle=l;a.fillRect(0,0,W,H);
 a.globalCompositeOperation='lighter';if(bi>.02)for(const q of BIN){a.fillStyle=ca(q.w,.55*bi*(1-tb*.85)*(.3+.5*q.s)*(1-q.y*.7));a.beginPath();a.arc(q.x*W,q.y*H,q.s*Math.max(.8,1.25*S),0,7);a.fill()}
 const M=surya_(s),nyala=hujan()>0?.16:1-tb*.72;
 if(M.ada){const {x,y,rendah,e}=M;
  // langit ikut menyala di sekitar matahari: lebar dan hangat waktu rendah, rapat dan putih waktu tinggi
  a.save();a.translate(x,y);a.scale(1,.42+.58*(1-rendah));bulat(a,0,0,W*(.30+.26*rendah),pd,ku*(.55+.20*rendah)*nyala*e);a.restore();bulat(a,x,y,W*(.085+.05*rendah),cm(pd,[255,246,225],.35),.34*nyala*e);
  if(tb<.7){const R=Math.max(13,(23+17*rendah)*S),o=nyala*nyala*e;bulat(a,x,y,R*3.2,cm(pd,[255,238,196],.4),.36*o);
   const inti=cm([255,255,252],[255,247,214],rendah),pinggir=cm([255,252,236],[255,208,112],rendah),m=a.createRadialGradient(x,y,0,x,y,R);m.addColorStop(0,ca(inti,o));m.addColorStop(.62,ca(inti,o));m.addColorStop(.93,ca(pinggir,o));m.addColorStop(1,ca(pinggir,0));a.fillStyle=m;a.beginPath();a.arc(x,y,R,0,7);a.fill()}}
 else{bulat(a,W*(M.f<0?.42:.64),kaki,W*.5,pd,ku*.7*nyala);}
 bulan(t,bi,tb,kaki);
 a.globalCompositeOperation='source-over';
 const terang=cl((1-bi)*1.1)*(1-tb*.5),hijau=cm([10,34,40],[22,58,54],terang);
 for(const [u,o,tp] of [[1,.86,.62],[0,.96,.34]]){a.beginPath();punggung(a,u);const w=cm(cm([3,8,13],hijau,terang*(u?.9:.7)),ab(kk),tp*(u?.62:.34)),m=a.createLinearGradient(0,H*(u?.76:.82),0,H);m.addColorStop(0,ca(w,o));m.addColorStop(1,ca(cm([3,7,12],hijau,terang*.35),.97));a.fillStyle=m;a.fill();
  a.lineWidth=1;a.strokeStyle=ca(cm([111,211,245],pd,.55),(u?.20:.34)*(1-.5*terang));a.stroke();
  // punggung bukit yang kena cahaya matahari
  if(M.ada&&nyala>.45){const q=M.rendah*M.e*nyala,g=a.createRadialGradient(M.x,M.y,0,M.x,M.y,W*(.16+.14*M.rendah));g.addColorStop(0,ca([255,236,190],.95*q));g.addColorStop(.35,ca(pd,.55*q));g.addColorStop(1,ca(pd,0));a.strokeStyle=g;a.lineWidth=Math.max(1.4,2.4*S);a.stroke();
   a.save();a.beginPath();punggung(a,u);a.clip();a.globalCompositeOperation='lighter';bulat(a,M.x,kaki-H*.02,W*.20,pd,.20*q);a.restore()}
  // kabut tipis di kaki bukit belakang waktu pagi dan petang
  if(u&&M.ada&&M.rendah>.05){const g=a.createLinearGradient(0,H*.86,0,H*.97);g.addColorStop(0,ca(kk,0));g.addColorStop(1,ca(cm(kk,[255,240,220],.25),.34*M.rendah));a.fillStyle=g;a.fillRect(0,H*.86,W,H*.11)}}
 // garis kontur hologram, hanya terasa waktu gelap
 a.lineWidth=1;for(let k=1;k<5;k++){a.beginPath();a.strokeStyle=ca([111,211,245],(.085-.013*k)*(1-.75*terang));for(let x=0;x<=W;x+=5){const y=kaki-gn(x/W,0)*H*.8*(1-k*.17)+k*H*.006;x?a.lineTo(x,y):a.moveTo(x,y)}a.stroke()}}
// ---- berkas cahaya dan burung ----
/// Berkas cahaya dari balik bukit: hanya waktu matahari rendah dan langit cukup cerah
function berkas(T,s){const M=surya_(s),tb=tebal(),o=M.ada?M.rendah*M.e*(1-tb*1.2):0;if(o<.04)return;const pd=s.w[3];b.save();b.beginPath();b.moveTo(0,0);b.lineTo(W,0);b.lineTo(W,H*.955-gn(1,0)*H*.8);for(let x=W;x>=0;x-=8)b.lineTo(x,H*.955-Math.max(gn(x/W,0)*H*.8,gn(x/W,1)*H*1.55));b.closePath();b.clip();b.globalCompositeOperation='lighter';b.translate(M.x,M.y);
 const L=W*.46,g=b.createRadialGradient(0,0,W*.02,0,0,L);g.addColorStop(0,ca(pd,0));g.addColorStop(.06,ca(pd,.17*o));g.addColorStop(.4,ca(pd,.07*o));g.addColorStop(1,ca(pd,0));b.fillStyle=g;for(let i=0;i<11;i++){const u=-Math.PI*(.06+.088*i)+.035*Math.sin(T*.11+i*2.1),l=.018+.020*(.5+.5*Math.sin(T*.23+i*1.7));b.beginPath();b.moveTo(0,0);b.lineTo(Math.cos(u-l)*L,Math.sin(u-l)*L);b.lineTo(Math.cos(u+l)*L,Math.sin(u+l)*L);b.closePath();b.fill()}b.restore()}
let kawan=[],kawanLagi=1.5,kicauLagi=3,kicau=null;
/// Berapa ramai burungnya: paling banyak dari fajar sampai pagi, sesekali siang, ramai lagi waktu pulang sore, tidak ada malam atau saat hujan
function ramai(t,s){if(hujan()>0)return 0;const m=6e4,a1=cl((t-(s.tb-25*m))/(12*m)),a2=cl((s.tb+210*m-t)/(40*m)),c1=cl((t-(s.mg-100*m))/(25*m)),c2=cl((s.mg+14*m-t)/(10*m)),hr=t>s.tb&&t<s.mg?.16:0;return Math.max(a1*a2,.75*c1*c2,hr)}
function kawanBaru(s,t){const pulang=t>s.dz,n=3+Math.floor(Math.random()*Math.random()*11),k=Math.random()<.55?1:-1,jauh=Math.random(),z=(.75+1.15*jauh*jauh),A=[];for(let i=0;i<n;i++){const sisi=i%2?1:-1,b_=Math.ceil(i/2);A.push({dx:-b_*(15+5*Math.random())+(Math.random()-.5)*9,dy:sisi*b_*(6.5+3*Math.random())+(Math.random()-.5)*8,f:Math.random()*6.28,k:.9+.2*Math.random(),u:.85+.3*Math.random()})}
 return{A,k:pulang?-k:k,z,x:0,y:H*(.10+.42*Math.random()*(1.15-.5*jauh)),v:W*(.020+.016*z),n:(Math.random()-.6)*.05,g:Math.random()*6.28}}
function burung(T,dt,t,s){const q=ramai(t,s);kawanLagi-=dt;if(q>.5&&kicau){kicauLagi-=dt;if(kicauLagi<0){kicauLagi=t<s.dz?7+Math.random()*11:16+Math.random()*22;kicau()}}else kicauLagi=Math.min(kicauLagi,3);if(q>0&&kawanLagi<0&&kawan.length<(q>.5?6:1)){const k=kawanBaru(s,t),l=W*.06+k.A.length*9*k.z*S;k.x=k.k>0?-l:W+l;kawan.push(k);kawanLagi=(q>.5?2.2:22)+Math.random()*(q>.5?5:26)}
 if(!kawan.length)return;b.save();b.globalCompositeOperation='source-over';b.lineCap=b.lineJoin='round';kawan=kawan.filter(k=>k.k>0?k.x<W*1.12+k.A.length*12*S:k.x>-W*.12-k.A.length*12*S);
 const gelap=cm([8,16,26],s.w[2],.16);for(const k of kawan){k.x+=k.k*k.v*dt;k.y+=(k.n*k.v+Math.sin(T*.35+k.g)*H*.0035)*dt;const u=Math.max(.55,S*1.15)*k.z;b.fillStyle=b.strokeStyle=ca(gelap,.50+.42*cl(k.z));
  for(const p of k.A){const x=k.x+k.k*p.dx*u*1.35+Math.sin(T*.7+p.f)*3*u,y=k.y+p.dy*u*1.2+Math.sin(T*.9+p.f*2)*2.6*u;if(x<-30||x>W+30)continue;
   // mengepak beberapa kali, lalu melayang sebentar
   const r_=(T*p.k*.28+p.f)%1,melayang=cl((r_-.66)*9)*cl((1-r_)*9),kp=Math.sin(T*p.k*11.5/Math.sqrt(k.z+.25)+p.f)*(1-melayang)+.28*melayang,w=8.2*u*p.u,d=k.k;
   b.beginPath();b.moveTo(x+d*w*.62,y-w*.04);b.quadraticCurveTo(x+d*w*.1,y-w*.16,x-d*w*.62,y+w*.02);b.quadraticCurveTo(x,y+w*.17,x+d*w*.62,y-w*.04);b.fill();
   for(const [l,tj] of [[1,1],[.82,.86]]){const sx=x+d*w*(.16-.10*(l<1)),uj=sx-d*w*.34,uy=y-kp*w*.98*tj,sk=sx-d*w*.02,sy=y-kp*w*.50*tj-w*.20*(1-Math.abs(kp));b.globalAlpha=l;b.beginPath();b.moveTo(sx+d*w*.13,y-w*.04);b.quadraticCurveTo(sk+d*w*.16,sy-w*.05,uj,uy);b.quadraticCurveTo(sk-d*w*.20,sy+w*.14,sx-d*w*.26,y+w*.03);b.closePath();b.fill()}b.globalAlpha=1}}b.restore()}
// gumpalan awan digambar sekali, lalu tinggal digeser; ringan walau layarnya besar
const SP=[0,1,2].map(()=>{const c=document.createElement('canvas');c.width=360;c.height=216;return c});
function awanBaru(s){const tb=tebal(),w=cm(cm(s.w[2],[150,175,195],.35),s.w[3],.18*s.w[4]);SP.forEach((c,i)=>{const y=c.getContext('2d');y.clearRect(0,0,360,216);for(const [p,q,R] of AW[i].n)bulat(y,180+p*88,108+q*88,R*132,w,.11*tb)})}
let lama=0,q_=1.25,akhirB=0;
function gerak(T,dt,t){b.clearRect(0,0,W,H);const s=saat(t),[, ,kk,pd,ku,bi]=s.w,tb=tebal(),h=hujan();
 if(bi>.05){b.globalCompositeOperation='lighter';for(let i=0;i<BIN.length;i+=3){const q=BIN[i],o=Math.pow(.5+.5*Math.sin(T*q.k+q.f),4)*bi*(1-tb*.9)*(1-q.y);if(o<.06)continue;const x=q.x*W,y=q.y*H;if(diBulan(x,y))continue;const R=(2+5*q.s)*Math.max(.7,S);b.strokeStyle=ca(q.w,.5*o);b.lineWidth=.8;b.beginPath();b.moveTo(x-R,y);b.lineTo(x+R,y);b.moveTo(x,y-R);b.lineTo(x,y+R);b.stroke()}
  meteorLagi-=dt;if(meteorLagi<0&&tb<.6){meteor={x:W*(.35+.55*Math.random()),y:H*(.03+.16*Math.random()),p:0};meteorLagi=14+22*Math.random()}
  if(meteor){const m=meteor;m.p+=dt/1.05;if(m.p>=1)meteor=null;else{const o=Math.sin(Math.PI*m.p)*bi,x=m.x-m.p*W*.24,y=m.y+m.p*H*.15,n=W*.10,g=b.createLinearGradient(x,y,x+n,y-n*.35);g.addColorStop(0,`rgba(235,248,255,${.9*o})`);g.addColorStop(1,'rgba(111,211,245,0)');b.strokeStyle=g;b.lineWidth=1.8;b.beginPath();b.moveTo(x,y);b.lineTo(x+n,y-n*.35);b.stroke()}}}
berkas(T,s); b.globalCompositeOperation='source-over';
 if(tb>.05){b.globalAlpha=1;for(let i=0;i<Math.round(3+6*tb);i++){const q=AW[i],w=q.s*W*.36;b.drawImage(SP[i%3],((q.x+T*q.v*(1+h))%1.5-.25)*W-w/2,q.y*H-w*.3,w,w*.6)}}
 burung(T,dt,t,s);
 if(jenis(C)==='kabut')for(let i=0;i<4;i++){b.save();b.translate(W*(.5+.3*Math.sin(T*.05+i*1.7)),H*(.70+.07*i));b.scale(1,.13);bulat(b,0,0,W*.5,[150,180,200],.13);b.restore()}
 if(h>0){b.lineCap='round';const n=Math.round(HJ.length*h),mir=.10;for(const [z0,z1,o,l] of [[.35,.6,.13,.8],[.6,.82,.20,1],[.82,1.01,.30,1.3]]){b.strokeStyle=`rgba(165,215,240,${o})`;b.lineWidth=l;b.beginPath();for(let i=0;i<n;i++){const q=HJ[i];if(q.z<z0||q.z>=z1)continue;const y=((q.y+T*(.75+.65*q.z))%1.1-.05)*H*.97,x=((q.x*1.1-y/H*mir+1)%1.1-.05)*W,p=H*.034*q.z*(1+.5*h);b.moveTo(x,y);b.lineTo(x-p*mir*1.6,y+p)}b.stroke()}
  // percikan di kaki langit
  b.lineWidth=1;for(let i=0;i<n;i+=6){const q=HJ[i],f=(T*1.3*q.z+q.y*7)%1,x=q.x*W,y=H*(.955+.035*q.z);b.strokeStyle=`rgba(165,215,240,${.28*(1-f)})`;b.beginPath();b.ellipse(x,y,2+13*f*S,.6+3.2*f*S,0,0,7);b.stroke()}}
 if(jenis(C)==='petir'){kilatLagi-=dt;if(kilatLagi<0){kilat=1;kilatLagi=7+13*Math.random();let x=W*(.42+.5*Math.random()),y=0;kilatJ=[[x,y]];while(y<H*.72){x+=(Math.random()-.5)*W*.035;y+=H*(.03+.05*Math.random());kilatJ.push([x,y])}}
  if(kilat>.02){kilat*=Math.exp(-dt*5.5);b.fillStyle=`rgba(170,215,255,${.10*kilat})`;b.fillRect(0,0,W,H);b.globalCompositeOperation='lighter';for(const [l,o] of [[7,.12],[1.6,.85]]){b.strokeStyle=`rgba(200,230,255,${o*kilat})`;b.lineWidth=l*Math.max(.7,S);b.beginPath();kilatJ.forEach(([x,y],i)=>i?b.lineTo(x,y):b.moveTo(x,y));b.stroke()}b.globalCompositeOperation='source-over'}}}
let kilatJ=[];
function gambar(T){const t=paksa!==null?paksa:Date.now(),dt=Math.min(.1,Math.max(0,T-tLalu));tLalu=T;const k=Math.floor(t/2e4)+'|'+C+'|'+(J?J.terbit:0);if(k!==kunci){kunci=k;diam(t);awanBaru(saat(t))}
 if(!window.UJI&&T-akhirB<.036)return;const d=Math.min(.12,T-akhirB);akhirB=T;const m=performance.now();gerak(T,d,t);lama+=(performance.now()-m-lama)*.05;
 if(lama>7&&q_>.55){q_*=.75;lama=0;B.width=W*q_;B.height=H*q_;b.setTransform(q_,0,0,q_,0,0)}}
// ---- ikon cuaca hologram ----
function ikon(c,x,y,R,kode,T,malam,o=1){const j=jenis(kode);c.save();c.translate(x,y);c.lineCap=c.lineJoin='round';const biru=[143,227,255],emas=[242,193,78],lw=Math.max(1.1,R*.055);c.lineWidth=lw;
 const awan=(dx,dy,z,w,ol)=>{c.save();c.translate(dx,dy);c.scale(z,z);c.beginPath();c.moveTo(-R*.52,R*.26);c.arc(-R*.42,R*.02,R*.25,1.9,4.6);c.arc(-R*.08,-R*.2,R*.34,3.5,5.9);c.arc(R*.36,-R*.02,R*.28,4.7,7.85);c.closePath();c.fillStyle=`rgba(9,26,38,${.92*o})`;c.fill();const g=c.createLinearGradient(0,-R*.5,0,R*.3);g.addColorStop(0,ca(w,.26*o));g.addColorStop(1,ca(w,.03*o));c.fillStyle=g;c.fill();c.shadowColor=ca(w,.9*o);c.shadowBlur=R*.22;c.strokeStyle=ca(w,ol*o);c.lineWidth=lw/z;c.stroke();c.restore()};
 const surya=(dx,dy,z)=>{c.save();c.translate(dx,dy);bulat(c,0,0,R*1.15*z,emas,.34*o);c.shadowColor=ca(emas,.9*o);c.shadowBlur=R*.22;c.strokeStyle=ca(emas,o);if(malam){c.beginPath();c.arc(0,0,R*.36*z,.7,5.0);c.arc(R*.17*z,-R*.13*z,R*.32*z,4.55,1.25,true);c.closePath();c.stroke()}else{c.beginPath();c.arc(0,0,R*.3*z,0,7);c.stroke();c.rotate(T*.22);for(let i=0;i<12;i++){c.rotate(.5236);const u=R*(.44+.03*Math.sin(T*2.2+i*2))*z,p=R*(i%2?.10:.17)*z;c.beginPath();c.moveTo(u,0);c.lineTo(u+p,0);c.stroke()}}c.restore()};
 const ayun=Math.sin(T*.8)*R*.035;
 if(j==='cerah')surya(0,0,1.45);
 else if(j==='kabut'){awan(ayun,-R*.16,.95,biru,.9);for(let i=0;i<3;i++){const g=Math.sin(T*.9+i*1.3)*R*.09;c.strokeStyle=ca(biru,(.75-.18*i)*o);c.beginPath();c.moveTo(-R*.5+g,R*(.3+i*.17));c.lineTo(R*.5+g,R*(.3+i*.17));c.stroke()}}
 else if(j){if(j==='cerahawan')surya(R*.3,-R*.24,1);else if(j==='awan')awan(R*.24-ayun,-R*.24,.68,biru,.4);const nh={ringan:3,sedang:5,lebat:7,petir:4}[j]||0;
  if(nh){c.lineWidth=lw*1.05;for(let i=0;i<nh;i++){const f=(T*(j==='ringan'?.95:1.4)+i*.37)%1,px=(-.4+.8*(i+.5)/nh)*R,py=R*(.16+.6*f);c.strokeStyle=ca(biru,Math.sin(Math.PI*f)*o);c.beginPath();c.moveTo(px,py);c.lineTo(px-R*.045,py+R*.15);c.stroke()}}
  awan(j==='cerahawan'?-R*.08+ayun:ayun,j==='cerahawan'?R*.1:-R*.1,nh?.95:1,biru,1);
  if(j==='petir'){const k=.35+.65*Math.pow(Math.max(0,Math.sin(T*2.6)*Math.sin(T*7.1)),.5);c.strokeStyle=ca(emas,k*o);c.shadowColor=ca(emas,k);c.shadowBlur=R*.3;c.lineWidth=lw*1.4;c.beginPath();c.moveTo(R*.08,-R*.02);c.lineTo(-R*.1,R*.3);c.lineTo(R*.1,R*.3);c.lineTo(-R*.05,R*.64);c.stroke()}}
 c.restore()}
return{A,B,ukur,gambar,ikon,set kicau(f){kicau=f},data(j,k){J=j||J;C=k===undefined?null:k},nama:()=>saat(paksa!==null?paksa:Date.now()).nama,get burung(){return kawan.reduce((n,k)=>n+k.A.length,0)},paksa(t){paksa=t;kunci='';kawan=[];kawanLagi=.5},kilat(){kilatLagi=0}}})();

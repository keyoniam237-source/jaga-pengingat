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
const F={tengah:[[2,4,10],[4,8,18],[8,20,34],[60,110,170],.16,1],malam:[[4,8,17],[6,15,28],[11,38,56],[80,170,205],.24,.85],subuh:[[7,12,32],[16,24,56],[50,46,86],[150,110,190],.34,.55],fajar:[[11,22,48],[36,38,76],[122,62,82],[255,140,120],.5,.15],
 terbit:[[13,34,62],[48,58,88],[152,88,66],[255,176,92],.72,0],pagi:[[9,38,64],[14,60,90],[36,98,122],[255,226,170],.42,0],siang:[[8,44,74],[13,66,100],[28,104,136],[255,240,205],.4,0],sore:[[11,40,66],[26,58,84],[98,88,82],[255,206,120],.52,0],
 terbenam:[[15,24,54],[62,40,72],[164,74,46],[255,136,58],.8,0],senja:[[9,14,38],[34,26,66],[104,44,80],[236,96,130],.5,.35]};
const NAMA={tengah:'Tengah malam',malam:'Malam',subuh:'Subuh',fajar:'Fajar',terbit:'Matahari terbit',pagi:'Pagi',siang:'Siang',sore:'Sore',terbenam:'Matahari terbenam',senja:'Senja'};
function urutan(t){const M=6e4,d=new Date(t);d.setHours(0,0,0,0);const o=d.getTime(),j=J||{},w=(k,h)=>j[k]?j[k]-new Date(j[k]).setHours(0,0,0,0)+o:o+h*36e5,sb=w('subuh',4.2),tb=w('terbit',5.4),mg=w('maghrib',17.9),is=w('isya',19.2),dz=w('dzuhur',11.7);
 return{tb,mg,o,L:[[o,'tengah'],[Math.min(sb-50*M,o+3.4*36e5),'tengah'],[sb,'subuh'],[tb-22*M,'fajar'],[tb+4*M,'terbit'],[tb+70*M,'pagi'],[dz-60*M,'siang'],[mg-190*M,'siang'],[mg-70*M,'sore'],[mg-6*M,'terbenam'],[mg+8*M,'terbenam'],[mg+32*M,'senja'],[is+20*M,'malam'],[o+22.4*36e5,'malam'],[o+23.5*36e5,'tengah'],[o+24*36e5,'tengah']]}}
function saat(t){const u=urutan(t),L=u.L;let i=0;while(i<L.length-2&&t>=L[i+1][0])i++;const k=cl((t-L[i][0])/Math.max(1,L[i+1][0]-L[i][0])),e=k*k*(3-2*k),p=F[L[i][1]],q=F[L[i+1][1]];return{w:p.map((v,n)=>Array.isArray(v)?cm(v,q[n],e):v+(q[n]-v)*e),nama:NAMA[L[k<.5?i:i+1][1]],...u}}
const jenis=k=>k===null||k===undefined?'':k<=1?'cerah':k===2?'cerahawan':k===3||k===4?'awan':k===10||k===45||k===5?'kabut':k===17||k>=95?'petir':k===60||k===61||k===80?'ringan':k===63?'sedang':k===65?'lebat':'awan';
const tebal=()=>({cerah:0,cerahawan:.35,awan:.8,kabut:.55,ringan:.75,sedang:.9,lebat:1,petir:1}[jenis(C)]||0),hujan=()=>({ringan:.35,sedang:.65,lebat:1,petir:.8}[jenis(C)]||0);
const GUN=[[.20,.115,.10],[.29,.15,.13],[.55,.055,.2],[.78,.10,.16],[.90,.07,.12]];   // dua gunung kembar di kiri, bukit di kanan
const gn=(x,l)=>{let h=.022;for(const [c,t,w] of GUN){const d=Math.abs(x-c-(l?.06:0))/w;h=Math.max(h,t*(l?.5:1)*Math.pow(Math.max(0,1-d),1.35))}return h+.0035*Math.sin(x*61+l*3)+.0022*Math.sin(x*143+l)};
function ukur(w,h,s){W=w;H=h;S=s;r=Math.min(devicePixelRatio||1,2);A.width=W*r;A.height=H*r;a.setTransform(r,0,0,r,0,0);q_=Math.min(r,q_);const q=q_;B.width=W*q;B.height=H*q;b.setTransform(q,0,0,q,0,0);kunci=''}
const bulat=(c,x,y,R,w,o,e=.0)=>{const g=c.createRadialGradient(x,y,R*e,x,y,R);g.addColorStop(0,ca(w,o));g.addColorStop(.35,ca(w,o*.42));g.addColorStop(.7,ca(w,o*.1));g.addColorStop(1,ca(w,0));c.fillStyle=g;c.fillRect(x-R,y-R,R*2,R*2)};
function bulan(x,y,R,t,o){const f=(((t/864e5-10962.76)%29.530589)+29.530589)%29.530589/29.530589,k=Math.cos(f*6.2832),n=f<.5;   // bentuk bulan mengikuti fase sebenarnya
 bulat(a,x,y,R*5.5,[150,195,235],.20*o*(1.1-Math.abs(k)*.3));a.save();a.translate(x,y);a.rotate(.35);a.globalAlpha=o;a.fillStyle='rgba(120,160,195,.10)';a.beginPath();a.arc(0,0,R,0,7);a.fill();
 a.beginPath();a.arc(0,0,R,-1.5708,1.5708,!n);a.ellipse(0,0,Math.abs(k)*R,R,0,1.5708,-1.5708,n?k>0:k<0);const g=a.createRadialGradient(-R*.3,-R*.3,R*.1,0,0,R*1.1);g.addColorStop(0,'#eef6fb');g.addColorStop(1,'#a9c3d6');a.fillStyle=g;a.fill();a.clip();
 a.fillStyle='rgba(90,120,150,.22)';for(const [p,q,z] of [[-.3,-.25,.24],[.25,.1,.3],[-.15,.45,.17],[.45,-.4,.13]]){a.beginPath();a.arc(p*R,q*R,z*R,0,7);a.fill()}a.restore()}
function diam(t){const s=saat(t),[at,tg,kk,pd,ku,bi]=s.w,tb=tebal(),ab=c=>cm(c,[c.reduce((x,y)=>x+y)/3*.92,c.reduce((x,y)=>x+y)/3*.98,c.reduce((x,y)=>x+y)/3*1.08],tb*.55).map(v=>v*(1-.28*tb));
 const kaki=H*.955,g=a.createLinearGradient(0,0,0,kaki);g.addColorStop(0,ca(ab(at),1));g.addColorStop(.5,ca(ab(tg),1));g.addColorStop(.86,ca(ab(cm(tg,kk,.72)),1));g.addColorStop(1,ca(ab(kk),1));a.globalCompositeOperation='source-over';a.globalAlpha=1;a.fillStyle=g;a.fillRect(0,0,W,H);
 // bagian tengah dan kiri tetap teduh supaya tulisan dan bola selalu terbaca
 const v=a.createRadialGradient(W*.6,H*.45,0,W*.6,H*.45,W*.42);v.addColorStop(0,'rgba(3,8,14,.50)');v.addColorStop(.6,'rgba(3,8,14,.26)');v.addColorStop(1,'rgba(3,8,14,0)');a.fillStyle=v;a.fillRect(0,0,W,H);
 const l=a.createLinearGradient(0,0,W*.36,0);l.addColorStop(0,'rgba(3,8,14,.42)');l.addColorStop(.55,'rgba(3,8,14,.30)');l.addColorStop(1,'rgba(3,8,14,0)');a.fillStyle=l;a.fillRect(0,0,W,H);
 a.globalCompositeOperation='lighter';if(bi>.02)for(const q of BIN){a.fillStyle=ca(q.w,.55*bi*(1-tb*.85)*(.3+.5*q.s)*(1-q.y*.7));a.beginPath();a.arc(q.x*W,q.y*H,q.s*Math.max(.8,1.25*S),0,7);a.fill()}
 const f=(t-s.tb)/(s.mg-s.tb),nyala=1-tb*.72;
 if(f>-.09&&f<1.09){const x=W*(.45+.215*f-.155*Math.sin(Math.PI*2*cl(f))),y=kaki-H*.018-Math.sin(Math.PI*f)*H*.80,rendah=1-cl(Math.abs(Math.sin(Math.PI*cl(f)))*1.6);const e=Math.min(1,(f+.09)/.09,(1.09-f)/.09);
  bulat(a,x,y,W*(.17+.20*rendah),pd,ku*.62*nyala*e);a.save();a.translate(x,y);a.scale(1,.16+.3*(1-rendah));if(rendah>.05)bulat(a,0,0,W*.52,pd,ku*.62*nyala*rendah*e);a.restore();
  if(f>-.03&&f<1.03&&tb<.7){const R=Math.max(16,(26+50*rendah)*S);a.globalAlpha=nyala*nyala*(.5+.5*rendah);const m=a.createRadialGradient(x,y,0,x,y,R);m.addColorStop(0,ca(cm(pd,[255,250,235],.75),1));m.addColorStop(.82,ca(cm(pd,[255,240,210],.35),.95));m.addColorStop(1,ca(pd,0));a.fillStyle=m;a.beginPath();a.arc(x,y,R,0,7);a.fill();
   // pita pemindai pada matahari rendah
   a.globalCompositeOperation='source-over';for(let i=0;i<5;i++){a.fillStyle=ca(ab(cm(kk,pd,.35)),.62*rendah);a.fillRect(x-R*.98,y+R*(-.05+i*.2),R*1.96,R*(.03+.018*i))}a.globalCompositeOperation='lighter';a.globalAlpha=1}}
 else{bulat(a,W*.6,kaki,W*.5,pd,ku*.7*nyala);const n=((t-s.mg+864e5)%864e5)/((s.tb-s.mg+2*864e5)%864e5);if(n>.04&&n<.97&&bi>.1)bulan(W*(.40+.42*n),H*(.30-.17*Math.sin(Math.PI*n)),Math.max(18,31*S),t,bi*(1-tb*.7))}
 a.globalCompositeOperation='source-over';
 for(const [u,o,tp] of [[1,.62,.55],[0,.9,.3]]){a.beginPath();a.moveTo(0,H);for(let x=0;x<=W;x+=4)a.lineTo(x,kaki-gn(x/W,u)*H*(u?1.55:.8));a.lineTo(W,H);a.closePath();const w=cm([3,8,13],ab(kk),tp*.5),m=a.createLinearGradient(0,H*.8,0,H);m.addColorStop(0,ca(w,o));m.addColorStop(1,'rgba(3,7,12,.96)');a.fillStyle=m;a.fill();a.strokeStyle=ca(cm([111,211,245],pd,.55),u?.20:.34);a.lineWidth=1;a.stroke()}
 // garis kontur hologram di badan gunung
 a.lineWidth=1;for(let k=1;k<5;k++){a.beginPath();a.strokeStyle=ca([111,211,245],.085-.013*k);for(let x=0;x<=W;x+=5){const y=kaki-gn(x/W,0)*H*.8*(1-k*.17)+k*H*.006;x?a.lineTo(x,y):a.moveTo(x,y)}a.stroke()}}
// gumpalan awan digambar sekali, lalu tinggal digeser; ringan walau layarnya besar
const SP=[0,1,2].map(()=>{const c=document.createElement('canvas');c.width=360;c.height=216;return c});
function awanBaru(s){const tb=tebal(),w=cm(cm(s.w[2],[150,175,195],.35),s.w[3],.18*s.w[4]);SP.forEach((c,i)=>{const y=c.getContext('2d');y.clearRect(0,0,360,216);for(const [p,q,R] of AW[i].n)bulat(y,180+p*88,108+q*88,R*132,w,.11*tb)})}
let lama=0,q_=1.25,akhirB=0;
function gerak(T,dt,t){b.clearRect(0,0,W,H);const s=saat(t),[, ,kk,pd,ku,bi]=s.w,tb=tebal(),h=hujan();
 if(bi>.05){b.globalCompositeOperation='lighter';for(let i=0;i<BIN.length;i+=3){const q=BIN[i],o=Math.pow(.5+.5*Math.sin(T*q.k+q.f),4)*bi*(1-tb*.9)*(1-q.y);if(o<.06)continue;const x=q.x*W,y=q.y*H,R=(2+5*q.s)*Math.max(.7,S);b.strokeStyle=ca(q.w,.5*o);b.lineWidth=.8;b.beginPath();b.moveTo(x-R,y);b.lineTo(x+R,y);b.moveTo(x,y-R);b.lineTo(x,y+R);b.stroke()}
  meteorLagi-=dt;if(meteorLagi<0&&tb<.6){meteor={x:W*(.35+.55*Math.random()),y:H*(.03+.16*Math.random()),p:0};meteorLagi=14+22*Math.random()}
  if(meteor){const m=meteor;m.p+=dt/1.05;if(m.p>=1)meteor=null;else{const o=Math.sin(Math.PI*m.p)*bi,x=m.x-m.p*W*.24,y=m.y+m.p*H*.15,n=W*.10,g=b.createLinearGradient(x,y,x+n,y-n*.35);g.addColorStop(0,`rgba(235,248,255,${.9*o})`);g.addColorStop(1,'rgba(111,211,245,0)');b.strokeStyle=g;b.lineWidth=1.8;b.beginPath();b.moveTo(x,y);b.lineTo(x+n,y-n*.35);b.stroke()}}}
 b.globalCompositeOperation='source-over';
 if(tb>.05){b.globalAlpha=1;for(let i=0;i<Math.round(3+6*tb);i++){const q=AW[i],w=q.s*W*.36;b.drawImage(SP[i%3],((q.x+T*q.v*(1+h))%1.5-.25)*W-w/2,q.y*H-w*.3,w,w*.6)}}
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
return{A,B,ukur,gambar,ikon,data(j,k){J=j||J;C=k===undefined?null:k},nama:()=>saat(paksa!==null?paksa:Date.now()).nama,paksa(t){paksa=t;kunci=''},kilat(){kilatLagi=0}}})();

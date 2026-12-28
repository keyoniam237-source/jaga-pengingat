'use strict';
// Kristal hologram: batu tiga dimensi yang berputar, lempeng bersegi untuk notifikasi, dan centang "Misi selesai".
const Kristal=(()=>{
const cl=(v,a=0,b=1)=>Math.max(a,Math.min(b,v)),eo=v=>1-Math.pow(1-cl(v),3),eb=v=>{v=cl(v);return 1+2.2*Math.pow(v-1,3)+1.2*Math.pow(v-1,2)};
const acak=n=>{const x=Math.sin(n*127.1+311.7)*43758.5453;return x-Math.floor(x)},ca=(c,o)=>`rgba(${c[0]|0},${c[1]|0},${c[2]|0},${o})`,cm=(p,q,k)=>p.map((v,i)=>v+(q[i]-v)*k);
const BIRU=[111,211,245],PUTIH=[235,250,255],UNGU=[150,120,255],EMAS=[242,193,78];
const L=(()=>{const a=[-.45,-.62,.64],n=Math.hypot(...a);return a.map(v=>v/n)})();
// batu: prisma segi enam dengan dua ujung runcing, seperti kuarsa
const TITIK=[],MUKA=[];{const n=6;TITIK.push([0,-1.32,0],[0,1.32,0]);for(let i=0;i<n;i++){const a=i/n*6.2832,r=.70+.05*(i%2);TITIK.push([Math.cos(a)*r,-.60+.07*(i%3),Math.sin(a)*r],[Math.cos(a)*r,.56-.06*(i%2),Math.sin(a)*r])}
 for(let i=0;i<n;i++){const j=(i+1)%n,a=2+2*i,b=3+2*i,c=2+2*j,d=3+2*j;MUKA.push([0,c,a],[a,c,d,b],[b,d,1])}}
function permata(c,x,y,R,T,o={}){const {a=1,rakit=1,pecah=0,warna=BIRU,putar=.55,miring=.16,dasar=0}=o;if(a<=0)return;const w=T*putar,cw=Math.cos(w),sw=Math.sin(w),cm_=Math.cos(miring),sm=Math.sin(miring),ct=Math.cos(.22+.05*Math.sin(T*.7)),st=Math.sin(.22+.05*Math.sin(T*.7));
 const P=TITIK.map(([X,Y,Z])=>{let u=X*cw+Z*sw,v=Z*cw-X*sw,h=Y*ct-v*st;v=Y*st+v*ct;return[u*cm_-h*sm,u*sm+h*cm_,v]});
 const F=MUKA.map((f,i)=>{const p=f.map(k=>P[k]),A=p[0],B=p[1],C=p[2],n=[(B[1]-A[1])*(C[2]-A[2])-(B[2]-A[2])*(C[1]-A[1]),(B[2]-A[2])*(C[0]-A[0])-(B[0]-A[0])*(C[2]-A[2]),(B[0]-A[0])*(C[1]-A[1])-(B[1]-A[1])*(C[0]-A[0])],q=Math.hypot(...n)||1;let m=p.reduce((s,v)=>[s[0]+v[0]/p.length,s[1]+v[1]/p.length,s[2]+v[2]/p.length],[0,0,0]);const g=(n[0]*m[0]+n[1]*m[1]+n[2]*m[2])<0?-1:1;return{p,n:n.map(v=>v/q*g),m,i}}).sort((u,v)=>u.m[2]-v.m[2]);
 c.save();c.lineJoin='round';const g=c.createRadialGradient(x,y,0,x,y,R*2);g.addColorStop(0,ca(warna,.30*a));g.addColorStop(.5,ca(warna,.08*a));g.addColorStop(1,ca(warna,0));c.fillStyle=g;c.fillRect(x-R*2,y-R*2,R*4,R*4);
 for(const f of F){const dp=f.n[2]>0,li=Math.max(0,f.n[0]*L[0]+f.n[1]*L[1]+f.n[2]*L[2]),k=Math.pow(li,26),jr=(1-eo(rakit*1.5-acak(f.i+3)*.5))*1.9+pecah*(1.2+1.6*acak(f.i+9)),al=a*cl(rakit*2.2-acak(f.i+3)*.8)*(1-eo(pecah));if(al<=.01)continue;
  const q=f.p.map(([X,Y])=>[x+(X+f.m[0]*jr)*R,y+(Y+f.m[1]*jr)*R]);c.beginPath();q.forEach((v,i)=>i?c.lineTo(...v):c.moveTo(...v));c.closePath();
  const w1=cm(warna,f.n[0]>0?UNGU:PUTIH,.16+.26*Math.abs(f.n[0])),gr=c.createLinearGradient(q[0][0],q[0][1],q[2][0],q[2][1]);gr.addColorStop(0,ca(cm(w1,PUTIH,k),al*(dp?.12+.36*li+.55*k:.07)));gr.addColorStop(1,ca(w1,al*(dp?.03+.12*li+.3*k:.02)));if(dasar&&dp){c.fillStyle=`rgba(5,18,29,${dasar*al})`;c.fill()}c.fillStyle=gr;c.fill();
  c.strokeStyle=ca(cm(warna,PUTIH,dp?.45+.5*k:.1),al*(dp?.85:.22));c.lineWidth=Math.max(.7,R*(dp?.016:.009));if(dp){c.shadowColor=ca(warna,.9*al);c.shadowBlur=R*.10}c.stroke();c.shadowBlur=0}
 c.restore()}
const IK={air:c=>{c.moveTo(12,3);c.bezierCurveTo(12,3,5.6,10.4,5.6,14.8);c.arc(12,14.8,6.4,Math.PI,0,true);c.bezierCurveTo(18.4,10.4,12,3,12,3);c.moveTo(8.7,15.2);c.arc(12,14.8,3.4,2.9,1.75,true)},
 sholat:c=>{c.moveTo(6,13);c.bezierCurveTo(6,10,9.6,9,12,6);c.bezierCurveTo(14.4,9,18,10,18,13);c.closePath();c.moveTo(6,13);c.lineTo(6,20.5);c.lineTo(18,20.5);c.lineTo(18,13);c.moveTo(3,20.5);c.lineTo(3,10);c.moveTo(21,20.5);c.lineTo(21,10);c.moveTo(10,20.5);c.lineTo(10,17.4);c.quadraticCurveTo(12,14.6,14,17.4);c.lineTo(14,20.5);c.moveTo(13,2.4);c.arc(12.2,3.4,1.5,-.9,.9,true)},
 gym:c=>{c.rect(4.8,6.5,3.2,11);c.rect(16,6.5,3.2,11);c.rect(2.2,9,2.6,6);c.rect(19.2,9,2.6,6);c.moveTo(8,12);c.lineTo(16,12)},
 quran:c=>{c.moveTo(12,6.6);c.bezierCurveTo(9.4,4.6,5.6,4.4,3,5.4);c.lineTo(3,18.4);c.bezierCurveTo(5.6,17.4,9.4,17.6,12,19.6);c.bezierCurveTo(14.6,17.6,18.4,17.4,21,18.4);c.lineTo(21,5.4);c.bezierCurveTo(18.4,4.4,14.6,4.6,12,6.6);c.lineTo(12,19.6);c.moveTo(6,9);c.quadraticCurveTo(8,8.6,9.6,9.4);c.moveTo(6,12.4);c.quadraticCurveTo(8,12,9.6,12.8);c.moveTo(18,9);c.quadraticCurveTo(16,8.6,14.4,9.4);c.moveTo(18,12.4);c.quadraticCurveTo(16,12,14.4,12.8)},
 makan:c=>{c.moveTo(4,11.4);c.lineTo(20,11.4);c.arc(12,11.4,8,0,Math.PI);c.moveTo(8.6,20.6);c.lineTo(15.4,20.6);c.moveTo(9,8.4);c.quadraticCurveTo(7.6,6.6,9,5);c.quadraticCurveTo(10.2,3.6,9,2.4);c.moveTo(14.4,8.4);c.quadraticCurveTo(13,6.6,14.4,5);c.quadraticCurveTo(15.6,3.6,14.4,2.4)},
 tugas:c=>{c.rect(4.6,4.4,14.8,16.6);c.moveTo(9,4.4);c.lineTo(9,2.6);c.lineTo(15,2.6);c.lineTo(15,4.4);c.moveTo(8,13);c.lineTo(11,16);c.lineTo(16.2,9.6)},
 jadwal:c=>{c.rect(3.6,5,16.8,15.4);c.moveTo(3.6,9.6);c.lineTo(20.4,9.6);c.moveTo(8,2.8);c.lineTo(8,6.8);c.moveTo(16,2.8);c.lineTo(16,6.8);c.moveTo(12,12);c.lineTo(12,15.2);c.lineTo(14.4,16.8)},
 waktu:c=>{c.arc(12,13,7.8,0,6.284);c.moveTo(12,8.6);c.lineTo(12,13);c.lineTo(15,14.8);c.moveTo(9.6,2.6);c.lineTo(14.4,2.6)},
 pesan:c=>{c.moveTo(4,5);c.lineTo(20,5);c.lineTo(20,16.4);c.lineTo(11,16.4);c.lineTo(6.6,20.2);c.lineTo(6.6,16.4);c.lineTo(4,16.4);c.closePath();c.moveTo(8,9);c.lineTo(16,9);c.moveTo(8,12.4);c.lineTo(13.4,12.4)},
 info:c=>{c.moveTo(12,3);c.quadraticCurveTo(12.8,11.2,21,12);c.quadraticCurveTo(12.8,12.8,12,21);c.quadraticCurveTo(11.2,12.8,3,12);c.quadraticCurveTo(11.2,11.2,12,3)}};
function ikon(c,n,x,y,u,warna=PUTIH,a=1,p=1){const f=IK[n]||IK.info;c.save();c.translate(x-u/2,y-u/2);c.scale(u/24,u/24);c.beginPath();f(c);c.lineWidth=1.25;c.lineJoin=c.lineCap='round';c.strokeStyle=ca(warna,a);c.shadowColor=ca(BIRU,a);c.shadowBlur=u*.22;if(p<1){c.setLineDash([140*cl(p),200])}c.stroke();c.stroke();c.restore()}
// centang yang ditulis dengan cahaya
function centang(c,x,y,R,p,warna=EMAS,a=1){const q=[[-.52,.04],[-.14,.42],[.58,-.44]],d1=Math.hypot(.38,.38),d2=Math.hypot(.72,.86),n=eo(p)*(d1+d2);if(n<=0)return;c.save();c.lineCap=c.lineJoin='round';c.beginPath();c.moveTo(x+q[0][0]*R,y+q[0][1]*R);const k1=cl(n/d1),k2=cl((n-d1)/d2);c.lineTo(x+(q[0][0]+.38*k1)*R,y+(q[0][1]+.38*k1)*R);if(k2>0)c.lineTo(x+(q[1][0]+.72*k2)*R,y+(q[1][1]-.86*k2)*R);
 c.shadowColor=ca(warna,a);c.shadowBlur=R*.5;c.strokeStyle=ca(warna,.55*a);c.lineWidth=R*.30;c.stroke();c.shadowBlur=R*.18;c.strokeStyle=ca(cm(warna,[255,255,255],.72),a);c.lineWidth=R*.13;c.stroke();c.restore()}
// serpihan kristal yang meledak pelan ke luar
function serpih(c,x,y,R,t,n=26,warna=BIRU){for(let i=0;i<n;i++){const l=1.1+.9*acak(i+5),p=t/l;if(p<=0||p>=1)continue;const a=i/n*6.2832+acak(i)*.5,d=R*(.9+eo(p)*(1.3+1.6*acak(i+2))),X=x+Math.cos(a)*d,Y=y+Math.sin(a)*d*.8+R*.35*p*p,s=R*(.05+.10*acak(i+7))*(1-p*.5),r=t*(2+4*acak(i+1))+i;c.save();c.translate(X,Y);c.rotate(r);c.scale(1,Math.abs(Math.cos(t*4+i))*.8+.2);c.beginPath();c.moveTo(0,-s*1.5);c.lineTo(s*.7,0);c.lineTo(0,s*1.5);c.lineTo(-s*.7,0);c.closePath();const w=i%4?warna:EMAS;c.fillStyle=ca(cm(w,PUTIH,.35),.5*(1-p));c.fill();c.strokeStyle=ca(PUTIH,.8*(1-p));c.lineWidth=1;c.stroke();c.restore()}}
// lempeng kristal bersegi: tepi terdiri dari banyak bidang yang memantulkan cahaya bergantian
function lempeng(c,x,y,w,h,T,o={}){const {rakit=1,pecah=0,emas=false}=o,ut=emas?EMAS:BIRU,b=h*.30;
 const lu=[[x+b*1.1,y],[x+w*.24,y+h*.02],[x+w*.42,y-h*.035],[x+w*.66,y+h*.015],[x+w-b*1.3,y-h*.01],[x+w-b*.2,y+h*.24],[x+w,y+h*.56],[x+w-b*.7,y+h],[x+w*.72,y+h*.985],[x+w*.50,y+h*1.035],[x+w*.27,y+h*.985],[x+b*.8,y+h*1.01],[x+b*.12,y+h*.72],[x-b*.04,y+h*.38]],n=lu.length,i0=h*.115;
 const da=lu.map(([X,Y])=>[X+(x+w/2-X)*(i0*1.5/(w/2)),Y+(y+h/2-Y)*(i0*2/h)]);
 c.save();c.lineJoin='round';const al=eo(rakit*1.6)*(1-eo(pecah));
 // isi kaca
 c.globalAlpha=al;c.beginPath();da.forEach((v,i)=>i?c.lineTo(...v):c.moveTo(...v));c.closePath();c.shadowColor='rgba(0,8,16,.8)';c.shadowBlur=h*.16;const g=c.createLinearGradient(x,y,x+w*.3,y+h);g.addColorStop(0,'rgba(14,44,62,.95)');g.addColorStop(.5,'rgba(6,20,31,.95)');g.addColorStop(1,'rgba(12,30,52,.95)');c.fillStyle=g;c.fill();c.shadowBlur=0;
 c.save();c.clip();for(let i=0;i<7;i++){const X=x+w*(.12+.15*i+.03*acak(i)),k=.5+.5*Math.sin(T*.9+i*1.7);c.beginPath();c.moveTo(X,y);c.lineTo(X+h*(.5+acak(i+4)),y+h);c.lineTo(X+h*(.9+acak(i+4)),y+h);c.lineTo(X+h*.35,y);c.closePath();c.fillStyle=ca(i%3?BIRU:UNGU,.018+.035*k);c.fill()}
 const s=((T*.23)%1.6-.3)*w;const q=c.createLinearGradient(x+s,0,x+s+h*.9,0);q.addColorStop(0,'rgba(220,246,255,0)');q.addColorStop(.5,'rgba(220,246,255,.13)');q.addColorStop(1,'rgba(220,246,255,0)');c.fillStyle=q;c.transform(1,0,-.55,1,(y+h/2)*.55,0);c.fillRect(x-h,y,w+2*h,h);c.restore();
 // bidang tepi
 for(let i=0;i<n;i++){const j=(i+1)%n,m=[(lu[i][0]+lu[j][0])/2,(lu[i][1]+lu[j][1])/2];for(let z=0;z<2;z++){const id=i*2+z,t=z?[lu[j],da[j],da[i]]:[lu[i],lu[j],da[i]],p=eo(rakit*1.7-acak(id+1)*.65),jr=1-p,a=Math.atan2(m[1]-(y+h/2),(m[0]-(x+w/2))*.35)+acak(id)*.7,dx=Math.cos(a)*(jr*h*1.5+pecah*h*(.7+1.2*acak(id+3))),dy=Math.sin(a)*(jr*h*1.1+pecah*h*(.5+.9*acak(id+6)))+pecah*pecah*h*.25,A=cl(p*1.4)*(1-eo(pecah));if(A<=.01)continue;
  const kl=Math.pow(.5+.5*Math.sin(T*1.25-m[0]/w*7+z*1.3+acak(id)*2.2),6),dasar=m[1]<y+h/2?.40:.16;c.globalAlpha=A;c.beginPath();t.forEach((v,k)=>k?c.lineTo(v[0]+dx,v[1]+dy):c.moveTo(v[0]+dx,v[1]+dy));c.closePath();const wr=cm(id%5===0?UNGU:ut,PUTIH,.15+.75*kl);if(z===0||1){c.fillStyle='rgba(6,20,31,.78)';c.fill()}c.fillStyle=ca(wr,dasar*(.55+.45*acak(id+2))+.45*kl);c.fill();c.strokeStyle=ca(cm(ut,PUTIH,.4+.5*kl),.55+.4*kl);c.lineWidth=1;c.stroke()}}
 c.globalAlpha=al;c.beginPath();lu.forEach((v,i)=>i?c.lineTo(...v):c.moveTo(...v));c.closePath();c.strokeStyle=ca(cm(ut,PUTIH,.35),.9*eo(rakit*2-1));c.lineWidth=1.4;c.shadowColor=ca(ut,1);c.shadowBlur=h*.09;c.stroke();c.restore()}
return{permata,ikon,centang,serpih,lempeng,BIRU,EMAS,PUTIH}})();

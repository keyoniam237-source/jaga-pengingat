'use strict';
// Ikon menu bergaya hologram: garis cahaya di dalam cincin HUD yang berputar. Gambar sendiri, kotak 24×24.
const Ikon=(()=>{
const N=560,G=[],GE=[];const BIRU={C:'111,211,245',P:'232,250,255',E:'242,193,78'},EMAS={C:'255,190,60',P:'255,246,214',E:'255,250,235'};
const bulat=(c,x,y,w,h,r)=>{c.moveTo(x+r,y);c.arcTo(x+w,y,x+w,y+h,r);c.arcTo(x+w,y+h,x,y+h,r);c.arcTo(x,y+h,x,y,r);c.arcTo(x,y,x+w,y,r);c.closePath()};
const gr=(c,...p)=>{c.moveTo(p[0],p[1]);for(let i=2;i<p.length;i+=2)c.lineTo(p[i],p[i+1])};
// tiap ikon: [bentuk utama (diberi isi tipis), garis detail, titik terang]
const B=[
 [c=>bulat(c,3.5,5,17,15.5,2.2),c=>{gr(c,3.5,9.6,20.5,9.6);gr(c,8,3,8,6.8);gr(c,16,3,16,6.8);for(const [x,y] of [[7,12.2],[11,12.2],[15,12.2],[7,16],[15,16]])c.rect(x,y,2,2)},c=>c.rect(10.7,15.7,2.6,2.6)],
 [c=>{gr(c,6.1,8,20.6,8,18.7,15.6,7.9,15.6);c.closePath()},c=>{gr(c,2.4,4,4.9,4,6.1,8,8.4,17.9,18.6,17.9);gr(c,10.4,8,11.2,15.6);gr(c,15.9,8,15,15.6);gr(c,7,11.8,19.6,11.8)},c=>{c.moveTo(11,20.6);c.arc(9.8,20.6,1.2,0,7);c.moveTo(18.4,20.6);c.arc(17.2,20.6,1.2,0,7)}],
 [c=>{bulat(c,4.4,4.2,15.2,17,2.1)},c=>{bulat(c,8.8,2.6,6.4,3.2,1);gr(c,12.6,10.4,16.8,10.4);gr(c,12.6,14,16.8,14);gr(c,12.6,17.6,16.8,17.6);gr(c,7.2,17.5,8.3,18.5,10.3,16.5)},c=>{gr(c,7.2,10.3,8.3,11.3,10.3,9.3);gr(c,7.2,13.9,8.3,14.9,10.3,12.9)},1],
 [c=>{c.moveTo(6,13.6);c.bezierCurveTo(6,10.4,9.6,9.4,12,6.6);c.bezierCurveTo(14.4,9.4,18,10.4,18,13.6);c.closePath()},c=>{gr(c,6,13.6,6,21,18,21,18,13.6);gr(c,3.2,21,3.2,10.4);gr(c,20.8,21,20.8,10.4);gr(c,2,21,22,21);gr(c,2.3,10.4,3.2,7.8,4.1,10.4,2.3,10.4);gr(c,19.9,10.4,20.8,7.8,21.7,10.4,19.9,10.4);c.moveTo(10,21);c.lineTo(10,17.8);c.quadraticCurveTo(10,16.2,12,15.2);c.quadraticCurveTo(14,16.2,14,17.8);c.lineTo(14,21)},c=>{c.moveTo(12.9,1.55);c.arc(12.1,3.3,1.95,-1.15,1.15,true);c.arc(12.95,3.3,1.55,1.5,-1.5)}],
 [c=>{bulat(c,5,6.2,3.4,11.6,1.2);bulat(c,15.6,6.2,3.4,11.6,1.2)},c=>{bulat(c,2.6,8.6,2.4,6.8,.9);bulat(c,19,8.6,2.4,6.8,.9);gr(c,8.4,10.9,15.6,10.9);gr(c,8.4,13.1,15.6,13.1);gr(c,1.2,12,2.6,12);gr(c,21.4,12,22.8,12)},c=>{gr(c,10.6,10.9,10.6,13.1);gr(c,12,10.9,12,13.1);gr(c,13.4,10.9,13.4,13.1)},1]];
function buat(){for(const [G_,{C,P,E}] of [[G,BIRU],[GE,EMAS]])B.forEach(([a,b,t,garisSaja])=>{const k=document.createElement('canvas');k.width=k.height=N;const c=k.getContext('2d'),s=N/24*.80;c.translate(N/2,N/2);c.scale(s,s);c.translate(-12,-12);c.lineCap=c.lineJoin='round';
 const isi=c.createLinearGradient(0,3,0,21);isi.addColorStop(0,`rgba(${C},.34)`);isi.addColorStop(1,`rgba(${C},.05)`);c.beginPath();a(c);c.fillStyle=isi;c.fill();
 // garis pindai hologram di dalam bentuk
 c.save();c.beginPath();a(c);c.clip();c.strokeStyle=`rgba(${C},.20)`;c.lineWidth=.12;c.beginPath();for(let y=2;y<23;y+=.55){c.moveTo(0,y);c.lineTo(24,y)}c.stroke();c.restore();
 const lapis=(w,o,bl,col)=>{c.shadowColor=`rgba(${C},1)`;c.shadowBlur=bl;c.strokeStyle=`rgba(${col},${o})`;c.lineWidth=w;c.beginPath();a(c);c.stroke();c.lineWidth=w*.8;c.beginPath();b(c);c.stroke()};
 lapis(1.5,.20,26,C);lapis(.85,.75,14,C);lapis(.36,1,4,P);
 c.shadowColor=`rgba(${E},1)`;c.shadowBlur=16;c.beginPath();t(c);if(garisSaja){c.strokeStyle=`rgba(${E},1)`;c.lineWidth=.62;c.stroke()}else{c.fillStyle=`rgba(${E},1)`;c.fill()}G_.push(k)})}
return{buat,
 // em = 0..1: semuanya sudah selesai, ikonnya berubah jadi emas terang
 gambar(c,k,x,y,r,T,a,isi,em=0){if(em>.01&&em<.99){this.gambar(c,k,x,y,r,T,a*(1-em),isi,0);a*=em;em=1}const penuh=em>=.99,{C,E}=penuh?EMAS:BIRU,g_=penuh?1.9+.35*Math.sin(T*1.7+k):1;c.save();c.translate(x,y);c.globalAlpha=a;const q=c.createRadialGradient(0,0,0,0,0,r*1.9);q.addColorStop(0,`rgba(${C},${.20*g_})`);q.addColorStop(.5,`rgba(${C},${.07*g_})`);q.addColorStop(1,`rgba(${C},0)`);c.fillStyle=q;c.fillRect(-r*1.9,-r*1.9,r*3.8,r*3.8);
  c.fillStyle='rgba(5,13,20,.72)';c.beginPath();c.arc(0,0,r*1.02,0,7);c.fill();
  const w=Math.max(1,r*.026),cin=(R,m,n,o,l,col=C)=>{c.strokeStyle=`rgba(${col},${o})`;c.lineWidth=l;c.beginPath();c.arc(0,0,R,m,n);c.stroke()};cin(r*1.02,0,7,.30,w*.8);
  const s=T*(.5+k*.07)*(k%2?-1:1);c.lineCap='round';cin(r*1.02,s,s+1.25,.95,w*2.1);cin(r*1.02,s+3.14,s+3.85,.7,w*2.1);cin(r*1.17,-s*1.5,-s*1.5+.8,.75,w*1.2,E);cin(r*1.17,-s*1.5+2.5,-s*1.5+4.1,.28,w*1.2);
  c.strokeStyle=`rgba(${C},.42)`;c.lineWidth=w*.8;c.beginPath();for(let i=0;i<48;i++){const u=i/48*6.2832+s*.4,z=i%4?.045:.09;c.moveTo(Math.cos(u)*r*.94,Math.sin(u)*r*.94);c.lineTo(Math.cos(u)*r*(.94-z),Math.sin(u)*r*(.94-z))}c.stroke();
  const e=r*1.94*(1+.012*Math.sin(T*2.1+k));if(isi)isi(c,r);else if(G[k]){c.imageSmoothingQuality='high';c.drawImage((penuh?GE:G)[k],-e/2,-e/2,e,e);if(penuh){c.globalCompositeOperation='lighter';c.globalAlpha=a*(.30+.14*Math.sin(T*1.7+k));c.drawImage(GE[k],-e/2,-e/2,e,e);c.globalCompositeOperation='source-over';c.globalAlpha=a}}
  // kilau pindai turun sesekali
  const g=(T*.32+k*.37)%1.6;if(g<1){c.save();c.beginPath();c.arc(0,0,r*.9,0,7);c.clip();const Y=-r+2*r*g,h=c.createLinearGradient(0,Y-r*.35,0,Y);h.addColorStop(0,`rgba(${C},0)`);h.addColorStop(1,`rgba(${C},.22)`);c.fillStyle=h;c.fillRect(-r,Y-r*.35,2*r,r*.35);c.restore()}c.restore()}}
})();

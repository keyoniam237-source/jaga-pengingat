'use strict';
// Peragaan gerakan gym sebagai hologram. Gambar garis: Workout Guide (Bryl Lim) dan Everkinetic, CC BY-SA 4.0, diubah (gerakan/ATRIBUSI.txt).
const Gerakan=(()=>{
const D={},minta={};let c=null,S=1,R=1;
const cl=(v,a=0,b=1)=>Math.max(a,Math.min(b,v)),eb=v=>{v=cl(v);return v<.5?4*v*v*v:1-Math.pow(-2*v+2,3)/2},eo=v=>1-Math.pow(1-cl(v),3);
function muat(s){if(minta[s])return;minta[s]=1;const e=document.createElement('script');e.src='gerakan/'+s+'.js';document.head.append(e)}
const batas=d=>{let X=0,Y=0,a=1e9,b=1e9,p=-1e9,q=-1e9,k='';const t=d.match(/[Mclz]|-?\d+/g);let i=0;while(i<t.length){if(/[Mclz]/.test(t[i])){k=t[i++];if(k==='z')continue}if(k==='M'){X=+t[i];Y=+t[i+1];i+=2}else{const n=k==='c'?6:2;X+=+t[i+n-2];Y+=+t[i+n-1];i+=n}a=Math.min(a,X);b=Math.min(b,Y);p=Math.max(p,X);q=Math.max(q,Y)}return[a,b,p,q]};
function isi(s,akhir,awal){const u=batas(akhir),v=batas(awal);D[s]={p:[new Path2D(awal),new Path2D(akhir)],k:[Math.min(u[0],v[0]),Math.min(u[1],v[1]),Math.max(u[2],v[2]),Math.max(u[3],v[3])],g:{}}}
// tiap pose digambar sekali pada ukuran layar, lengkap dengan pendarnya
function gbr(s,i,w,h,pendar){const d=D[s],n=i+'|'+Math.round(w)+'|'+Math.round(h)+'|'+R+'|'+pendar;if(d.g[n])return d.g[n];if(Object.keys(d.g).length>8)d.g={};
 const [a,b,p,q]=d.k,z=Math.min(w*.94/(p-a),h*.94/(q-b)),e=document.createElement('canvas');e.width=Math.ceil(w*R);e.height=Math.ceil(h*R);const y=e.getContext('2d');y.scale(R,R);y.translate(w/2-(a+p)/2*z,h*.97-q*z);y.scale(z,z);
 const gr=y.createLinearGradient(0,b,0,q);gr.addColorStop(0,'#d9f6ff');gr.addColorStop(.5,'#8fe3ff');gr.addColorStop(1,'#4fb4dc');y.fillStyle=gr;
 if(pendar){y.shadowColor='rgba(90,205,250,.95)';y.shadowBlur=20*S*R;y.globalAlpha=.55;y.fill(d.p[i],'evenodd');y.shadowBlur=6*S*R;y.globalAlpha=1}y.fill(d.p[i],'evenodd');return d.g[n]=e}
// 0 = posisi awal, 1 = posisi akhir; naik cepat, kembali pelan
const PUTAR=4.6;function tahap(t){t=t%PUTAR;return t<.7?[0,0]:t<1.5?[eb((t-.7)/.8),1]:t<2.4?[1,1]:t<4?[1-eb((t-2.4)/1.6),2]:[0,0]}
function peraga(s,x,y,w,h,t,T,o=1){if(!D[s]){muat(s);return null}const [m,f]=tahap(t),A=gbr(s,0,w,h,1),B=gbr(s,1,w,h,1),mas=eo(t/.9);c.save();
 // alas hologram
 const cx=x+w/2,ky=y+h*.975;c.globalAlpha=o*mas;for(const [r,l,a] of [[.46,1.5,.5],[.38,1,.25],[.54,1,.16]]){c.strokeStyle=`rgba(111,211,245,${a})`;c.lineWidth=l;c.beginPath();c.ellipse(cx,ky,w*r,w*r*.13,0,0,7);c.stroke()}
 c.strokeStyle='rgba(242,193,78,.8)';c.lineWidth=2;c.beginPath();c.ellipse(cx,ky,w*.46,w*.06,0,T*.7,T*.7+.9);c.stroke();c.beginPath();c.ellipse(cx,ky,w*.54,w*.07,0,-T*.5,-T*.5+.6);c.stroke();
 const g=c.createLinearGradient(0,ky,0,y);g.addColorStop(0,'rgba(80,190,235,.20)');g.addColorStop(.7,'rgba(80,190,235,.03)');g.addColorStop(1,'rgba(80,190,235,0)');c.fillStyle=g;c.beginPath();c.moveTo(cx-w*.46,ky);c.lineTo(x-w*.02,y);c.lineTo(x+w*1.02,y);c.lineTo(cx+w*.46,ky);c.closePath();c.fill();
 // tubuh terbentuk dari bawah ke atas saat pertama muncul
 c.beginPath();c.rect(x-w,y+h*(1-mas)-h*.05,w*3,h*1.15);c.clip();
 const gl=f&&m>.05&&m<.95?Math.sin(T*57)*2.2*S:0;const lapis=(G,a,d)=>{if(a>.004){c.globalAlpha=o*a;c.drawImage(G,x+d,y,w,h)}};
 lapis(A,.10+.90*Math.pow(1-m,1.4),gl);lapis(B,.10+.90*Math.pow(m,1.4),-gl);
 // garis pemindai
 const sy=y+h*(.5+.5*Math.sin(T*1.1)),sg=c.createLinearGradient(0,sy-26*S,0,sy);sg.addColorStop(0,'rgba(143,227,255,0)');sg.addColorStop(1,'rgba(143,227,255,.16)');c.globalAlpha=o*mas;c.fillStyle=sg;c.fillRect(x+w*.06,sy-26*S,w*.88,26*S);c.fillStyle='rgba(190,240,255,.5)';c.fillRect(x+w*.06,sy,w*.88,1);
 c.globalAlpha=o*.10;c.fillStyle='#04070b';for(let i=0;i<h;i+=4)c.fillRect(x,y+i,w,1);c.restore();return[m,f]}
function kecil(s,x,y,w,o){if(!D[s]){muat(s);return}c.save();c.globalAlpha=o;c.drawImage(gbr(s,1,w,w,0),x,y,w,w);c.restore()}
return{isi,muat,peraga,kecil,PUTAR,pakai(k,s){c=k;S=s;R=Math.min(devicePixelRatio||1,2)},ada:s=>!!D[s]}})();

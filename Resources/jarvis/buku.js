'use strict';
// Buku yang bisa dibuka dan dibalik. Halaman digambar ke kanvas, lalu dilengkungkan per irisan seperti kertas sungguhan.
const Buku=(()=>{
const cl=(v,a=0,b=1)=>Math.max(a,Math.min(b,v)),ha=v=>{v=cl(v);return v*v*(3-2*v)};
const KERTAS={jarvis:{k:'#0a1f2d',k2:'#061420',t:'#dcf5ff',r:'#7fc4de',g:'0,8,14',aks:'#f2c14e',holo:true},krem:{k:'#f4ecdb',k2:'#eadfc8',t:'#2b241c',r:'#8a7c68',g:'86,62,34',aks:'#8c3b1f'},putih:{k:'#f7f6f2',k2:'#ebe9e2',t:'#1f2124',r:'#7d8085',g:'60,60,66',aks:'#1d5a7a'},malam:{k:'#1b2027',k2:'#151a20',t:'#cfc6b6',r:'#7f8790',g:'0,0,0',aks:'#e0ad4c'}};
let serat={};
function tekstur(n){if(n==='jarvis')n='malam';if(serat[n])return serat[n];const c=document.createElement('canvas');c.width=c.height=256;const x=c.getContext('2d'),d=x.createImageData(256,256);let s=11;const r=()=>(s=(s*16807)%2147483647)/2147483647;for(let i=0;i<d.data.length;i+=4){const v=n==='malam'?255:90,a=r();d.data[i]=d.data[i+1]=v;d.data[i+2]=n==='malam'?255:60;d.data[i+3]=a*a*(n==='malam'?7:15)}x.putImageData(d,0,0);x.globalAlpha=n==='malam'?.02:.045;x.strokeStyle=n==='malam'?'#fff':'#6b5030';for(let i=0;i<70;i++){const X=r()*256,Y=r()*256,a=r()*6.3,l=6+r()*16;x.lineWidth=.6;x.beginPath();x.moveTo(X,Y);x.quadraticCurveTo(X+l*Math.cos(a),Y+l*Math.sin(a),X+l*Math.cos(a+.6),Y+l*Math.sin(a+.6));x.stroke()}return serat[n]=c}
// ---------- tata letak: paragraf rata kanan-kiri, huruf awal bab besar ----------
function susun(isi,o){const c=document.createElement('canvas').getContext('2d'),{w,h,u}=o,mL=w*.125,L=w-mL*2,mA=h*.105,mB=h*.105,lh=u*1.62,hal=[];let P=null,y=0;
 const baru=b=>{P={b,baris:[],awal:false};hal.push(P);y=mA+u};const F=(m='')=>`${m} ${u}px Literata,Georgia,serif`;
 isi.forEach((bab,bi)=>{if(hal.length%2)hal.push({b:bab.judul,kosong:true,baris:[]});baru(bab.judul);P.awal=true;P.no=bab.no;y=h*.40;
  bab.isi.forEach((p,pi)=>{const kata=p.split(/\s+/),dc=pi===0;c.font=F();let hurufBesar=0,sisaDC=0;if(dc){c.font=`${u*5.2}px Literata,Georgia,serif`;hurufBesar=c.measureText(kata[0][0]).width+u*.30;P.dc={h:kata[0][0],x:mL,y:y+lh*2,s:u*5.2};kata[0]=kata[0].slice(1);sisaDC=3;c.font=F()}
   const sp=c.measureText(' ').width;let br=[],lb=0,ind=dc?0:u*1.5;const tulis=akhir=>{if(y>h-mB-u*.2){baru(bab.judul)}const geser=sisaDC>0?hurufBesar:ind,ls=L-geser,tot=br.reduce((a,k)=>a+k.w,0),ga=br.length>1?(ls-tot)/(br.length-1):sp;P.baris.push({x:mL+geser,y,k:br.map(k=>k.t),w:br.map(k=>k.w),sp:akhir?Math.min(ga,sp):ga});y+=lh;ind=0;if(sisaDC>0)sisaDC--;br=[];lb=0};
   for(const t of kata){const wt=c.measureText(t).width,ls=L-(sisaDC>0?hurufBesar:ind);if(br.length&&lb+wt+sp*.86*br.length>ls)tulis(false);br.push({t,w:wt});lb+=wt}if(br.length)tulis(true);while(sisaDC>0){y+=lh;sisaDC--}})});
 return hal}
function kertas(c,w,h,tema){const W=KERTAS[tema],g=c.createLinearGradient(0,0,w,h);g.addColorStop(0,W.k);g.addColorStop(1,W.k2);c.fillStyle=g;c.fillRect(0,0,w,h);c.fillStyle=c.createPattern(tekstur(tema),'repeat');c.fillRect(0,0,w,h)}
function halaman(p,i,o){const {w,h,u,tema,judul,dpr}=o,W=KERTAS[tema];if(p&&p.m)return Mushaf.halaman(p.m,o,W);const e=document.createElement('canvas');e.width=w*dpr;e.height=h*dpr;const c=e.getContext('2d');c.scale(dpr,dpr);const g=c.createLinearGradient(0,0,w,h);g.addColorStop(0,W.k);g.addColorStop(1,W.k2);c.fillStyle=g;c.fillRect(0,0,w,h);c.fillStyle=c.createPattern(tekstur(tema),'repeat');c.fillRect(0,0,w,h);
 if(W.holo)kisi(c,w,h,u);if(!p||p.kosong)return e;
 if(p.pdf!==undefined){const G=p.gambar;if(!G){c.fillStyle=W.r;c.globalAlpha=.5;c.fillRect(w*.44,h/2-1,w*.12,2);return e}const r=G.width/G.height,s=Math.min(w,h*r),t=s/r,X=(w-s)/2,Y=(h-t)/2;
  if(tema!=='malam'&&!W.holo){c.globalCompositeOperation=p.warna?'source-over':'multiply';c.drawImage(G,X,Y,s,t);return e}
  if(p.warna){c.globalAlpha=.86;c.drawImage(G,X,Y,s,t);return e}
  // malam: tulisan hitam dibalik jadi terang, kertasnya tetap gelap
  const z=document.createElement('canvas');z.width=e.width;z.height=e.height;const y=z.getContext('2d');y.fillStyle='#fff';y.fillRect(0,0,z.width,z.height);y.drawImage(G,X*dpr,Y*dpr,s*dpr,t*dpr);y.globalCompositeOperation='difference';y.fillStyle='#fff';y.fillRect(0,0,z.width,z.height);y.globalCompositeOperation='multiply';y.fillStyle=W.t;y.fillRect(0,0,z.width,z.height);c.globalCompositeOperation='screen';c.drawImage(z,0,0,w,h);if(W.holo){c.globalAlpha=.55;c.drawImage(z,0,0,w,h)}return e}
 c.fillStyle=W.r;c.font=`italic ${u*.74}px Literata,Georgia,serif`;const ki=i%2===1;if(!p.awal){c.textAlign=ki?'left':'right';c.fillText(ki?judul:p.b,ki?w*.125:w*.875,h*.062)}
 c.textAlign='center';c.font=`${u*.76}px Literata,Georgia,serif`;c.fillText(i+1,w/2,h*.952);
 if(p.awal){c.fillStyle=W.aks;c.font=`${u*.92}px Literata,Georgia,serif`;c.fillText(p.no,w/2,h*.165);c.fillStyle=W.t;c.font=`${u*2.0}px Literata,Georgia,serif`;c.fillText(p.b,w/2,h*.232);c.strokeStyle=W.aks;c.lineWidth=1.2;c.beginPath();c.moveTo(w*.40,h*.275);c.lineTo(w*.485,h*.275);c.moveTo(w*.515,h*.275);c.lineTo(w*.60,h*.275);c.stroke();c.save();c.translate(w/2,h*.275);c.rotate(.785);c.fillStyle=W.aks;c.fillRect(-3.4,-3.4,6.8,6.8);c.restore()}
 c.textAlign='left';if(p.dc){c.fillStyle=W.aks;c.font=`${p.dc.s}px Literata,Georgia,serif`;c.fillText(p.dc.h,p.dc.x-u*.1,p.dc.y)}
 c.fillStyle=W.t;c.font=`${u}px Literata,Georgia,serif`;for(const b of p.baris){let X=b.x;b.k.forEach((t,j)=>{c.fillText(t,X,b.y);X+=b.w[j]+b.sp})}return e}
// halaman kaca: kisi halus, bingkai siku, dan garis pindai
function kisi(c,w,h,u){c.save();c.strokeStyle='rgba(111,211,245,.05)';c.lineWidth=1;const s=w/16;c.beginPath();for(let x=s;x<w;x+=s){c.moveTo(x,0);c.lineTo(x,h)}for(let y=s;y<h;y+=s){c.moveTo(0,y);c.lineTo(w,y)}c.stroke();const a=w*.045,b=h*.032,l=w*.07;c.strokeStyle='rgba(111,211,245,.55)';c.lineWidth=1.4;for(const [x,y,i,j] of [[a,b,1,1],[w-a,b,-1,1],[a,h-b,1,-1],[w-a,h-b,-1,-1]]){c.beginPath();c.moveTo(x+i*l,y);c.lineTo(x,y);c.lineTo(x,y+j*l);c.stroke()}c.restore()}
// ---------- kertas melengkung ----------
const N=150,dasar=s=>.60*Math.exp(-s*8.5)-.055*(1-s)-.01;
function bentuk(q){const X=[0],Z=[0],A=[];let x=0,z=0;for(let i=0;i<N;i++){const s=(i+.5)/N,a=dasar(s),m=ha(q*1.55-.55*(1-s)*1.0+.0*(s)),lk=Math.sin(Math.PI*q)*.55*(s-.5),t=a+(Math.PI-2*a)*m+lk*(1-Math.abs(2*q-1)*.3);A.push(t);x+=Math.cos(t)/N;z+=Math.sin(t)/N;X.push(x);Z.push(z)}return{X,Z,A}}
function lembar(c,depan,blk,q,o){const {cx,cy,w,h}=o,b=bentuk(q),px=(i)=>{const k=1/(1-b.Z[i]*.17);return[cx+b.X[i]*w*k,k,b.Z[i]]};const urut=[...Array(N).keys()];if(q>0&&q<1)urut.sort((i,j)=>(b.Z[i]+b.Z[i+1])-(b.Z[j]+b.Z[j+1]));
 for(const i of urut){const [x1,k1,z1]=px(i),[x2,k2]=px(i+1),muka=x2>=x1,T=muka?depan:blk;if(!T)continue;const D=o.dp||1,xa=Math.round(Math.min(x1,x2)*D)/D,l=Math.round(Math.max(x1,x2)*D)/D-xa;if(l<=0)continue;const iw=T.width/N,sx=muka?i*iw:T.width-(i+1)*iw,x=xa,k=(k1+k2)/2,H=h*k,y=cy-H/2-z1*h*.035;
  c.drawImage(T,sx,0,Math.max(1,iw),T.height,x,y,l,H);
  // cahaya dari kiri atas: miring ke kanan lebih gelap, ke kiri lebih terang
  const a=b.A[i],n=Math.cos(a-(muka?0:Math.PI)),kanan=Math.sin(a)*(muka?1:-1),s=(i+.5)/N,g=cl((1-n)*.42+(muka?-.10:.16)*kanan*(q>0&&q<1?1:.7)+.30*Math.exp(-s*17),0,.72);if(g>.004){c.fillStyle=`rgba(${o.gelap},${g})`;c.fillRect(x,y,l,H)}
  const kl=q>0&&q<1?cl(.20*Math.pow(cl(muka?1-Math.abs(a-1.0)*1.7:1-Math.abs(a-2.2)*1.7),2)):0;if(kl>.01){c.fillStyle=`rgba(${o.holo?'96,205,250':'255,246,224'},${kl})`;c.fillRect(x,y,l,H)}}
 if(o.holo){c.save();c.lineJoin='round';c.strokeStyle='rgba(140,226,255,.9)';c.shadowColor='rgba(111,211,245,1)';c.shadowBlur=12;c.lineWidth=1.5;c.beginPath();for(const sd of [-1,1]){for(let j=0;j<=N;j+=3){const i=sd<0?j:N-j,[x,k,z]=px(i);c.lineTo(x,cy+sd*h*k/2-z*h*.035)}}c.stroke();c.restore()}
 return b}
function buku(c,o){const {cx,cy,w,h,maju,tema,sampul,q,T}=o,W=KERTAS[tema];if(W.holo)return bukuHolo(c,o,W);const kn=4+15*(1-maju),kr=4+15*maju;c.save();
 // bayangan di meja
 for(const [d,a,b] of [[26,.55,60],[8,.5,18]]){c.save();c.shadowColor=`rgba(0,0,0,${a})`;c.shadowBlur=b;c.shadowOffsetY=d;c.fillStyle='#000';c.fillRect(cx-w-26,cy-h/2-8,w*2+52,h+22);c.restore()}
 // sampul keras
 const s0=cx-w-kr-13,s1=cx+w+kn+13,y0=cy-h/2-13,y1=cy+h/2+17;c.beginPath();c.roundRect(s0,y0,s1-s0,y1-y0,7);let g=c.createLinearGradient(s0,0,s1,0);g.addColorStop(0,sampul[0]);g.addColorStop(.46,sampul[0]);g.addColorStop(.5,sampul[1]);g.addColorStop(.54,sampul[0]);g.addColorStop(1,sampul[0]);c.fillStyle=g;c.fill();c.strokeStyle='rgba(255,255,255,.13)';c.lineWidth=1;c.stroke();
 // tumpukan kertas di pinggir: makin jauh membaca, makin tebal sebelah kiri
 for(const [sd,n] of [[-1,kr],[1,kn]])for(let i=Math.round(n);i>=0;i--){const e=i*1.0,x=sd<0?cx-w*.985-e:cx,ww=w*.985+e;c.fillStyle=W.k2;c.fillRect(x,cy-h/2+e*.34-1,ww,h+e*.32);c.fillStyle=`rgba(${W.g},${i%2?.20:.07})`;c.fillRect(x,cy-h/2+e*.34-1,ww,h+e*.32)}
 const u={cx,cy,w,h,gelap:W.g,dp:o.dp};lembar(c,o.kananBawah,null,0,u);lembar(c,null,o.kiriBawah,1,u);
 if(q>0&&q<1){const b=bentuk(q);let mx=0;for(let i=0;i<=N;i++)mx=Math.abs(b.X[i])>Math.abs(mx)?b.X[i]:mx;const e=b.X[N]*w,z=Math.max(...b.Z);
  // bayangan lembar yang terangkat
  c.save();c.beginPath();c.rect(cx-w*.985,cy-h/2,w*1.97,h);c.clip();const R=w*(.25+.55*z);g=c.createLinearGradient(cx+e-R*.9,0,cx+e+R,0);g.addColorStop(0,'rgba(0,0,0,0)');g.addColorStop(.42,`rgba(0,0,0,${.36*Math.min(1,z*1.6)})`);g.addColorStop(1,'rgba(0,0,0,0)');c.fillStyle=g;c.fillRect(cx-w,cy-h/2,2*w,h);c.restore();lembar(c,o.depan,o.balik,q,u)}
 // pita pembatas
 if(o.pita){const x=cx+w*.055,yb=cy+h/2;c.beginPath();c.moveTo(x-7,yb+6);c.lineTo(x+7,yb+5);c.quadraticCurveTo(x+11,yb+34,x+8+2*Math.sin(T),yb+58);c.lineTo(x+1,yb+50);c.lineTo(x-7+2*Math.sin(T),yb+60);c.quadraticCurveTo(x-2,yb+30,x-7,yb+6);g=c.createLinearGradient(x-8,0,x+9,0);g.addColorStop(0,'#7d1f22');g.addColorStop(.5,'#b8363a');g.addColorStop(1,'#7d1f22');c.fillStyle=g;c.fill()}
 c.restore()}
// buku hologram: papan kaca, tepi cahaya yang menebal di sisi yang sudah dibaca, lembar kaca yang melengkung
function bukuHolo(c,o,W){const {cx,cy,w,h,maju,q,T}=o,kr=5+13*maju,kn=5+13*(1-maju),x0=cx-w-kr-14,x1=cx+w+kn+14,y0=cy-h/2-14,y1=cy+h/2+18,b=26;c.save();
 const P=new Path2D();P.moveTo(x0+b,y0);P.lineTo(x1,y0);P.lineTo(x1,y1-b);P.lineTo(x1-b,y1);P.lineTo(x0,y1);P.lineTo(x0,y0+b);P.closePath();c.shadowColor='rgba(60,180,235,.55)';c.shadowBlur=60;c.fillStyle='rgba(5,17,27,.92)';c.fill(P);c.shadowBlur=14;c.strokeStyle='rgba(111,211,245,.65)';c.lineWidth=1.3;c.stroke(P);
 c.strokeStyle='rgba(200,243,255,.95)';c.lineWidth=2.6;const l=w*.13;c.beginPath();c.moveTo(x0,y0+b+l*.6);c.lineTo(x0,y0+b);c.lineTo(x0+b,y0);c.lineTo(x0+b+l,y0);c.moveTo(x1,y1-b-l*.6);c.lineTo(x1,y1-b);c.lineTo(x1-b,y1);c.lineTo(x1-b-l,y1);c.stroke();c.shadowBlur=0;
 for(const [sd,n] of [[-1,kr],[1,kn]])for(let i=Math.round(n/2);i>0;i--){const x=cx+sd*(w*.985+i*2);c.strokeStyle=(sd<0)!==!!o.rtl?`rgba(242,193,78,${.75-.05*i})`:`rgba(111,211,245,${.6-.05*i})`;c.lineWidth=1;c.beginPath();c.moveTo(x,cy-h/2+i*.6);c.lineTo(x,cy+h/2+i*.6);c.stroke()}
 const u={cx,cy,w,h,gelap:W.g,dp:o.dp,holo:true};lembar(c,o.kananBawah,null,0,u);lembar(c,null,o.kiriBawah,1,u);
 // cahaya di lipatan tengah
 let g=c.createLinearGradient(cx-w*.05,0,cx+w*.05,0);g.addColorStop(0,'rgba(111,211,245,0)');g.addColorStop(.5,'rgba(150,230,255,.38)');g.addColorStop(1,'rgba(111,211,245,0)');c.fillStyle=g;c.fillRect(cx-w*.05,cy-h/2,w*.1,h);
 if(q>0&&q<1){const B=bentuk(q),e=cx+B.X[N]*w,z=Math.max(...B.Z);g=c.createLinearGradient(e-w*.4,0,e+w*.4,0);g.addColorStop(0,'rgba(80,190,240,0)');g.addColorStop(.5,`rgba(80,190,240,${.30*z})`);g.addColorStop(1,'rgba(80,190,240,0)');c.fillStyle=g;c.fillRect(cx-w*.985,cy-h/2,w*1.97,h);lembar(c,o.depan,o.balik,q,u)}
 else{const s=(T*.09)%1.5;if(s<1){const y=cy-h/2+h*s;g=c.createLinearGradient(0,y-h*.10,0,y);g.addColorStop(0,'rgba(111,211,245,0)');g.addColorStop(1,'rgba(111,211,245,.055)');c.fillStyle=g;c.fillRect(cx-w*.985,Math.max(cy-h/2,y-h*.10),w*1.97,Math.min(h*.10,y-cy+h/2))}}
 // pembatas: pita cahaya emas
 const x=cx+w*.055,y=cy+h/2;c.shadowColor='rgba(242,193,78,1)';c.shadowBlur=14;c.fillStyle='rgba(242,193,78,.92)';c.beginPath();c.moveTo(x-5,y+4);c.lineTo(x+5,y+4);c.lineTo(x+5,y+50);c.lineTo(x,y+43);c.lineTo(x-5,y+50);c.closePath();c.fill();c.restore()}
// ---------- sampul untuk rak: kain, garis emas, judul; bukan meniru sampul terbitan ----------
function sampulHolo(c,x,y,w,h,b,T,on){c.save();if(on)y-=10;const k=w*.10,P=new Path2D();P.moveTo(x+k,y);P.lineTo(x+w,y);P.lineTo(x+w,y+h-k);P.lineTo(x+w-k,y+h);P.lineTo(x,y+h);P.lineTo(x,y+k);P.closePath();const em=on?'242,193,78':'111,211,245';
 // berkas cahaya dari rak
 let g=c.createLinearGradient(0,y+h+12,0,y);g.addColorStop(0,`rgba(${em},.30)`);g.addColorStop(1,`rgba(${em},0)`);c.fillStyle=g;c.beginPath();c.moveTo(x-4,y);c.lineTo(x+w+4,y);c.lineTo(x+w*.8,y+h+14);c.lineTo(x+w*.2,y+h+14);c.closePath();c.fill();
 // ketebalan halaman
 for(let i=5;i>0;i--){c.strokeStyle=`rgba(${em},${.42-.06*i})`;c.lineWidth=1;c.beginPath();c.moveTo(x+w+i*2,y+i*1.6);c.lineTo(x+w+i*2,y+h-k-i);c.stroke()}
 c.shadowColor=`rgba(${em},.9)`;c.shadowBlur=on?34:18;c.fillStyle='#071824';c.fill(P);c.shadowBlur=0;c.save();c.clip(P);
 if(b.g){const r=b.g.width/b.g.height,s=Math.max(w,h*r),t=s/r;c.globalAlpha=.90;c.drawImage(b.g,x+(w-s)/2,y+(h-t)/2,s,t);c.globalAlpha=1;c.fillStyle='rgba(20,90,130,.16)';c.fillRect(x,y,w,h)}
 else{g=c.createLinearGradient(x,y,x+w,y+h);g.addColorStop(0,'#0e3347');g.addColorStop(1,'#06131d');c.fillStyle=g;c.fillRect(x,y,w,h);const cx=x+w*.52;c.fillStyle='#e8f8ff';c.textAlign='center';let s=w*.115,br=[];const f=()=>{c.font=`300 ${s}px Sora,sans-serif`;br=[];let l='';for(const t of b.j.split(' ')){if(l&&c.measureText(l+' '+t).width>w*.74){br.push(l);l=t}else l=l?l+' '+t:t}br.push(l);return br.every(l=>c.measureText(l).width<=w*.78)&&br.length<6};while(!f()&&s>8)s*=.94;br.forEach((l,i)=>c.fillText(l,cx,y+h*.20+i*s*1.28));hias(c,cx,y+h*.70,w*.18,b.h,'#6fd3f5')}
 c.fillStyle='rgba(140,220,255,.05)';for(let i=0;i<h;i+=4)c.fillRect(x,y+i,w,1);const q=((T*.16+b.warna*.21)%1.6);if(q<1){g=c.createLinearGradient(0,y+h*q-h*.16,0,y+h*q);g.addColorStop(0,'rgba(150,230,255,0)');g.addColorStop(1,'rgba(150,230,255,.20)');c.fillStyle=g;c.fillRect(x,y+h*q-h*.16,w,h*.16)}
 g=c.createLinearGradient(x,0,x+w*.1,0);g.addColorStop(0,'rgba(190,240,255,.30)');g.addColorStop(.5,'rgba(0,10,18,.35)');g.addColorStop(1,'rgba(0,0,0,0)');c.fillStyle=g;c.fillRect(x,y,w*.1,h);c.restore();
 c.strokeStyle=`rgba(${em},.85)`;c.lineWidth=1.4;c.stroke(P);c.restore()}
function sampulRak(c,x,y,w,h,b,T,on,holo){if(holo)return sampulHolo(c,x,y,w,h,b,T,on);c.save();const an=on?-10:0;y+=an;c.save();c.shadowColor='rgba(0,0,0,.7)';c.shadowBlur=on?46:26;c.shadowOffsetY=on?26:14;c.shadowOffsetX=9;c.fillStyle='#000';c.fillRect(x+4,y+4,w-4,h-6);c.restore();
 c.fillStyle='#e8dcc3';c.fillRect(x+6,y+5,w+3,h-9);for(let i=0;i<6;i++){c.fillStyle=`rgba(90,64,34,${i%2?.30:.10})`;c.fillRect(x+w-1+i*1.6,y+6,1,h-11)}
 c.beginPath();c.roundRect(x,y,w,h,[3,5,5,3]);let g=c.createLinearGradient(x,y,x+w,y+h);g.addColorStop(0,b.w[0]);g.addColorStop(1,b.w[1]);c.fillStyle=g;c.fill();c.save();c.clip();c.globalAlpha=.10;c.strokeStyle='#fff';c.lineWidth=.5;for(let i=0;i<w;i+=2.6){c.beginPath();c.moveTo(x+i,y);c.lineTo(x+i,y+h);c.stroke()}c.strokeStyle='#000';for(let i=0;i<h;i+=2.6){c.beginPath();c.moveTo(x,y+i);c.lineTo(x+w,y+i);c.stroke()}c.globalAlpha=1;
 g=c.createLinearGradient(x,0,x+w*.12,0);g.addColorStop(0,'rgba(255,255,255,.16)');g.addColorStop(.45,'rgba(0,0,0,.05)');g.addColorStop(.62,'rgba(0,0,0,.42)');g.addColorStop(.78,'rgba(255,255,255,.10)');g.addColorStop(1,'rgba(0,0,0,0)');c.fillStyle=g;c.fillRect(x,y,w*.12,h);g=c.createRadialGradient(x+w*.35,y+h*.1,0,x+w*.35,y+h*.1,h*.9);g.addColorStop(0,'rgba(255,240,210,.20)');g.addColorStop(1,'rgba(0,0,0,.12)');c.fillStyle=g;c.fillRect(x,y,w,h);c.restore();
 if(b.g){c.save();c.beginPath();c.roundRect(x,y,w,h,[3,5,5,3]);c.clip();const r=b.g.width/b.g.height,s=Math.max(w,h*r),t=s/r;c.drawImage(b.g,x+(w-s)/2,y+(h-t)/2,s,t);g=c.createLinearGradient(x,0,x+w*.12,0);g.addColorStop(0,'rgba(255,255,255,.22)');g.addColorStop(.5,'rgba(0,0,0,.05)');g.addColorStop(.66,'rgba(0,0,0,.34)');g.addColorStop(.8,'rgba(255,255,255,.14)');g.addColorStop(1,'rgba(0,0,0,0)');c.fillStyle=g;c.fillRect(x,y,w*.12,h);c.restore();c.restore();return}
 const em='#e3bd6c',cx=x+w*.55;c.strokeStyle=em;c.globalAlpha=.85;c.lineWidth=1.4;c.strokeRect(x+w*.17,y+h*.05,w*.76,h*.90);c.lineWidth=.7;c.strokeRect(x+w*.19,y+h*.0635,w*.72,h*.873);c.globalAlpha=1;hias(c,cx,y+h*.68,w*.17,b.h,em);
 c.fillStyle=em;c.textAlign='center';let s=w*.115;const k=b.j.split(' ');let br=[];const f=()=>{c.font=`600 ${s}px Literata,Georgia,serif`;br=[];let l='';for(const t of k){if(l&&c.measureText(l+' '+t).width>w*.62){br.push(l);l=t}else l=l?l+' '+t:t}br.push(l);return br.every(l=>c.measureText(l).width<=w*.64)};while(!f())s*=.94;br.forEach((l,i)=>c.fillText(l,cx,y+h*.20+i*s*1.22));c.font=`${w*.062}px Literata,Georgia,serif`;c.globalAlpha=.85;c.fillText(b.p||'',cx,y+h*.905);c.restore()}
function hias(c,x,y,r,k,w){c.save();c.translate(x,y);c.strokeStyle=c.fillStyle=w;c.lineWidth=1.3;const p=c.beginPath.bind(c);
 if(k===0){p();c.arc(0,0,r*.42,0,7);c.stroke();for(let i=0;i<16;i++){const a=i*.3927;p();c.moveTo(Math.cos(a)*r*.56,Math.sin(a)*r*.56);c.lineTo(Math.cos(a)*r*(i%2?.8:1),Math.sin(a)*r*(i%2?.8:1));c.stroke()}}
 if(k===1)for(let i=0;i<4;i++){p();for(let a=-1;a<=1.01;a+=.05)c.lineTo(a*r,(i-1.5)*r*.34+Math.sin(a*5+i)*r*.12);c.stroke()}
 if(k===2)for(let i=0;i<4;i++){c.save();c.rotate(i*.3927);c.strokeRect(-r*.62,-r*.62,r*1.24,r*1.24);c.restore()}
 if(k===3){for(let i=1;i<5;i++){p();c.arc(0,r*.6,r*i*.27,Math.PI,0);c.stroke()}p();c.moveTo(-r,r*.6);c.lineTo(r,r*.6);c.stroke()}
 if(k===4){p();c.arc(0,0,r*.8,.7,5.6);c.arc(r*.28,-r*.05,r*.62,5.35,.93,true);c.closePath();c.stroke()}c.restore()}
// ruang baca: meja gelap dengan cahaya lampu hangat
function ruangHolo(c,W,H,T,buka){let g=c.createRadialGradient(W/2,H*.5,0,W/2,H*.5,W*.62);g.addColorStop(0,'#0a2231');g.addColorStop(.5,'#06121c');g.addColorStop(1,'#04070c');c.fillStyle=g;c.fillRect(0,0,W,H);c.save();c.translate(W/2,H*.5);const S=Math.min(W,H*1.6);
 for(const [r,a,b,v,l,o] of [[.44,0,1.7,.05,1.5,.42],[.44,3.1,1.1,.05,1.5,.42],[.405,1,2.4,-.035,1,.26],[.475,4,.8,.08,2.4,.5],[.49,2,2.6,-.02,1,.2]]){c.strokeStyle=`rgba(${r===.475?'242,193,78':'111,211,245'},${o*(buka?.8:.45)})`;c.lineWidth=l;c.beginPath();c.arc(0,0,S*r,a+T*v,a+b+T*v);c.stroke()}
 c.strokeStyle=`rgba(111,211,245,${buka?.26:.15})`;c.lineWidth=1;c.beginPath();for(let i=0;i<120;i++){const a=i/120*6.2832+T*.01,r=S*.425,l=i%10?S*.006:S*.014;c.moveTo(Math.cos(a)*r,Math.sin(a)*r);c.lineTo(Math.cos(a)*(r+l),Math.sin(a)*(r+l))}c.stroke();c.restore();
 for(let i=0;i<46;i++){const u=(T*.010*(1+i%3)+i*.381)%1,X=W*((i*.618)%1)+16*Math.sin(T*.3+i),Y=H*(1-u);c.beginPath();c.arc(X,Y,.8+(i%3)*.5,0,7);c.fillStyle=`rgba(${i%7?'150,228,255':'242,193,78'},${.42*Math.sin(u*3.14)})`;c.fill()}}
function ruang(c,W,H,T,m,buka){if(m==='jarvis')return ruangHolo(c,W,H,T,buka);let g=c.createLinearGradient(0,0,0,H);g.addColorStop(0,'#0a0f15');g.addColorStop(1,'#06090d');c.fillStyle=g;c.fillRect(0,0,W,H);g=c.createRadialGradient(W*.5,H*.42,0,W*.5,H*.46,W*.62);const a=m==='malam'?.16:.34;g.addColorStop(0,`rgba(255,196,120,${a})`);g.addColorStop(.45,`rgba(168,104,52,${a*.42})`);g.addColorStop(1,'rgba(20,16,14,0)');c.fillStyle=g;c.fillRect(0,0,W,H);
 for(let i=0;i<36;i++){const u=(T*.008*(1+i%3)+i*.381)%1,X=W*((i*.618)%1)+20*Math.sin(T*.3+i),Y=H*(1-u);c.beginPath();c.arc(X,Y,.8+(i%3)*.5,0,7);c.fillStyle=`rgba(255,220,160,${.22*Math.sin(u*3.14)})`;c.fill()}}
// titik di layar → posisi di halaman (0..w, 0..h); sisi -1 kiri, 1 kanan
function letak(X,Y,o){const {cx,cy,w,h}=o,sd=X<cx?-1:1,b=bentuk(sd<0?1:0);let m=null,d=1e9;for(let i=0;i<=N;i++){const k=1/(1-b.Z[i]*.17),x=cx+b.X[i]*w*k,e=Math.abs(x-X);if(e<d){d=e;m={i,k,z:b.Z[i]}}}if(d>w*.02)return null;return{sd,x:(sd<0?1-m.i/N:m.i/N)*w,y:(Y-(cy-h*m.k/2-m.z*h*.035))/m.k}}
return{kertas,letak,KERTAS,susun,halaman,buku,sampulRak,ruang,ha}})();

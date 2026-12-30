'use strict';
// Bulan sungguhan: bentuk, kemiringan, tinggi, dan jarak dihitung dari jam sekarang dan kota pengguna (rumus Meeus yang diringkas, galat di bawah 0,2 derajat).
const Bulan=(()=>{
const D=Math.PI/180,{sin,cos,sqrt,atan2,acos,asin,max,min,abs,exp}=Math,mod=x=>((x%360)+360)%360,cl=(v,a=0,b=1)=>max(a,min(b,v));
const titik=(p,q)=>p[0]*q[0]+p[1]*q[1]+p[2]*q[2],silang=(p,q)=>[p[1]*q[2]-p[2]*q[1],p[2]*q[0]-p[0]*q[2],p[0]*q[1]-p[1]*q[0]],satu=p=>{const n=sqrt(titik(p,p))||1;return p.map(v=>v/n)};
// [D, M, M', F, bujur, jarak]
const LR=[[0,0,1,0,6.288774,-20905.355],[2,0,-1,0,1.274027,-3699.111],[2,0,0,0,.658314,-2955.968],[0,0,2,0,.213618,-569.925],[0,1,0,0,-.185116,48.888],[0,0,0,2,-.114332,-3.149],[2,0,-2,0,.058793,246.158],[2,-1,-1,0,.057066,-152.138],[2,0,1,0,.053322,-170.733],[2,-1,0,0,.045758,-204.586],[0,1,-1,0,-.040923,-129.62],[1,0,0,0,-.03472,108.743],[0,1,1,0,-.030383,104.755],[2,0,0,-2,.015327,10.321],[0,0,1,2,-.012528,0],[0,0,1,-2,.01098,79.661],[4,0,-1,0,.010675,-34.782],[0,0,3,0,.010034,-23.21],[4,0,-2,0,.008548,-21.636],[2,1,-1,0,-.007888,24.208],[2,1,0,0,-.006766,30.824],[1,0,-1,0,-.005163,-8.379]];
const LB=[[0,0,0,1,5.128122],[0,0,1,1,.280602],[0,0,1,-1,.277693],[2,0,0,-1,.173237],[2,0,-1,1,.055413],[2,0,-1,-1,.046271],[2,0,0,1,.032573],[0,0,2,1,.017198],[2,0,1,-1,.009266],[0,0,2,-1,.008822],[2,-1,0,-1,.008216],[2,0,-2,-1,.004324]];
function hitung(t,lat,lon){const d=t/864e5+2440587.5-2451545+8e-4,T=d/36525,M=mod(357.5291092+35999.0502909*T)*D,Lm=mod(218.3164477+481267.88123421*T),Dm=mod(297.8501921+445267.1114034*T)*D,Mm=mod(134.9633964+477198.8675055*T)*D,Fm=mod(93.272095+483202.0175233*T)*D,E=1-.002516*T;
 const Ls=(280.46646+36000.76983*T+(1.914602-.004817*T)*sin(M)+.019993*sin(2*M)+.000289*sin(3*M)-.00569)*D,arg=q=>q[0]*Dm+q[1]*M+q[2]*Mm+q[3]*Fm,e=q=>q[1]?E:1;
 let l=Lm,b=0,j=385000.56;for(const q of LR){l+=q[4]*e(q)*sin(arg(q));j+=q[5]*e(q)*cos(arg(q))}for(const q of LB)b+=q[4]*e(q)*sin(arg(q));l*=D;b*=D;
 const ob=(23.439291-.0130042*T)*D,st=mod(280.46061837+360.98564736629*(d-8e-4)+lon)*D,fi=lat*D;
 // ekliptika ke ekuator, lalu ke [timur, utara, atas] di kota pengguna
 const eku=(L,B)=>{const x=cos(B)*cos(L),y=cos(B)*sin(L),z=sin(B);return[x,y*cos(ob)-z*sin(ob),y*sin(ob)+z*cos(ob)]};
 const enu=v=>{const x=v[0]*cos(st)+v[1]*sin(st),y=-v[0]*sin(st)+v[1]*cos(st);return[y,-x*sin(fi)+v[2]*cos(fi),x*cos(fi)+v[2]*sin(fi)]};
 const qm=eku(l,b),s=enu(eku(Ls,0)),k=enu([0,-sin(ob),cos(ob)]),m0=enu(qm),m=satu([m0[0],m0[1],m0[2]-6371/j]);   // dilihat dari permukaan bumi
 let u=satu([-m[2]*m[0],-m[2]*m[1],1-m[2]*m[2]]);const r=silang(m,u),cahaya=[titik(s,r),titik(s,u),-titik(s,m)];
 const ds=asin(qm[2]),jam=((st-atan2(qm[1],qm[0]))/D+540)%360-180,H0=acos(cl(-Math.tan(fi)*Math.tan(ds),-1,1))/D||1,usia=mod((l-Ls)/D);
 return{usia,terang:(1+cahaya[2])/2,tinggi:asin(cl(m[2],-1,1))/D,arah:mod(atan2(m[0],m[1])/D),jalan:(jam+H0)/(2*H0),jarak:j,cahaya,kutub:atan2(titik(k,r),titik(k,u)),nama:nama(usia)}}
const nama=u=>u<6||u>354?'Bulan baru':u<84?'Sabit muda':u<96?'Separuh awal':u<172?'Cembung awal':u<=188?'Purnama':u<264?'Cembung akhir':u<276?'Separuh akhir':'Sabit tua';
// ---- permukaan: laut dan kawah pada letak aslinya [bujur, lintang, jari-jari, kuat] ----
const LAUT=[[-17,34,19,1],[18,28,11,1],[30,9,14,1],[59,17,8.5,1],[51,-6,11,.85],[34,-15,6.5,.85],[-16,-20,12,.8],[-39,-24,7.5,.95],[-58,20,17,.85],[-50,2,15,.8],[-24,-9,8,.75],[-31,8,9,.7],[4,13,5,.7],[-42,48,8,.6],[-28,57,5,.5],[-10,58,5,.55],[8,57,5,.55],[26,55,5,.45],[-68,40,9,.5]],KAWAH=[[-11,-43,2.6,1],[-20,10,2.4,.8],[-38,8,1.7,.6],[-47,24,1.6,.8],[61,-9,2,.35],[40,-2,1.2,.35],[-3,-9,2,.2]];
const arahBola=(b,l)=>[cos(l*D)*sin(b*D),sin(l*D),cos(l*D)*cos(b*D)],N=288,cv=document.createElement('canvas');cv.width=cv.height=N;const cx=cv.getContext('2d');let peta=null,kunci='';
const acak=(x,y,z)=>{const h=sin(x*127.1+y*311.7+z*74.7)*43758.5453;return h-Math.floor(h)},hl=f=>f*f*(3-2*f);
const derau=(x,y,z)=>{const i=Math.floor(x),j=Math.floor(y),k=Math.floor(z),u=hl(x-i),v=hl(y-j),w=hl(z-k),c=(a,b,q)=>a+(b-a)*q,g=(a,b,q)=>acak(i+a,j+b,k+q);return c(c(c(g(0,0,0),g(1,0,0),u),c(g(0,1,0),g(1,1,0),u),v),c(c(g(0,0,1),g(1,0,1),u),c(g(0,1,1),g(1,1,1),u),v),w)};
function buatPeta(){const L=LAUT.map(q=>[arahBola(q[0],q[1]),q[2],q[3]]),K=KAWAH.map(q=>[arahBola(q[0],q[1]),q[2],q[3]]),al=new Float32Array(N*N),re=new Float32Array(N*N);
 for(let j=0;j<N;j++)for(let i=0;i<N;i++){const x=(i+.5-N/2)/(N/2-1),y=-(j+.5-N/2)/(N/2-1),q=x*x+y*y;if(q>1.03)continue;const z=sqrt(max(0,1-q)),n=[x,y,z],w=(derau(x*3.2+9,y*3.2,z*3.2)-.5)*13+(derau(x*8,y*8+5,z*8)-.5)*9+(derau(x*21,y*21+5,z*21)-.5)*4;let g=0;
  for(const [c,r,k] of L){const a=acos(cl(titik(n,c),-1,1))/D+w*min(1,r/12);g+=k*hl(cl((r*1.12-a)/(r*.85)+.28))}g=1-exp(-1.5*g);g*=.82+.36*derau(x*6+3,y*6,z*6);
  let v=.95-.45*g+(derau(x*7,y*7,z*7)-.5)*.10+(derau(x*24,y*24,z*24)-.5)*.09;
  K.forEach(([c,r,k],o)=>{const a=acos(cl(titik(n,c),-1,1))/D;v+=.30*k*exp(-a*a/(r*r*1.6));if(o<2){const t=satu([n[0]-c[0],n[1]-c[1],n[2]-c[2]]),h=atan2(t[1],t[0]);v+=k*(o?.10:.17)*max(0,sin(h*(o?7:5)+o+derau(h*3,a*.05,o)*3))**5*exp(-a/(o?9:26))}});
  al[j*N+i]=cl(v,.25,1.15);re[j*N+i]=derau(x*17,y*17+3,z*17)*.6+derau(x*36,y*36,z*36)*.4}
 peta={al,re}}
/// Menggambar piringan ke kanvas kecil, kutub utara bulan di atas; diputar saat ditempel
function piringan(h,hangat,siang){const kc=[h.usia*4|0,h.kutub*40|0,h.cahaya[0]*60|0,hangat*12|0,siang].join();if(kc===kunci)return;kunci=kc;if(!peta)buatPeta();
 const im=cx.createImageData(N,N),o=im.data,c=cos(h.kutub),s=sin(h.kutub),[a,b,lz]=h.cahaya,lx=a*c-b*s,ly=a*s+b*c,bumi=siang?0:.13+.15*(1-h.terang),W=[236-8*hangat+16*hangat,244-34*hangat,251-88*hangat];
 for(let j=1;j<N-1;j++)for(let i=1;i<N-1;i++){const x=(i+.5-N/2)/(N/2-1),y=-(j+.5-N/2)/(N/2-1),q=x*x+y*y;if(q>1.02)continue;const p=j*N+i,z=sqrt(max(0,1-q)),v=peta.al[p],gx=peta.re[p+1]-peta.re[p-1],gy=peta.re[p-N]-peta.re[p+N];
  const mu=x*lx+y*ly+z*lz-(gx*lx+gy*ly)*.42*(1-.7*abs(lz)),f=hl(cl((mu+.02)/.24))*(.88+.20*cl(mu)),tepi=cl((1-sqrt(q))*(N/2-1)+.5),t=bumi+(1-bumi)*f,k=p*4;
  for(let e=0;e<3;e++)o[k+e]=((1-f)*[88,120,152][e]*(.55+.45*v)*bumi*3+f*W[e]*v)/max(.001,(1-f)*bumi*3+f);o[k+3]=255*tepi*t}
 cx.putImageData(im,0,0)}
/// c = konteks, (x,y) pusat, R jari-jari, h = hasil hitung, o = kuat, siang = tampak pucat di langit terang
function gambar(c,x,y,R,h,o,siang){const hangat=cl(1-h.tinggi/16)**1.4*.9;piringan(h,hangat,!!siang);c.save();c.globalCompositeOperation=siang?'lighter':'source-over';c.globalAlpha=o;c.translate(x,y);c.rotate(h.kutub);c.imageSmoothingQuality='high';c.drawImage(cv,-R,-R,R*2,R*2);c.restore()}
return{hitung,gambar,nama}})();
if(typeof module!=='undefined')module.exports=Bulan;

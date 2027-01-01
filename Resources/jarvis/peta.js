'use strict';
// Peta cuaca sekarang: bentuk asli pulau dan kota pengguna dalam 3D, dengan awan satelit, pantauan hujan, dan angin yang bergerak.
// Pantauan hujan = petak RainViewer tiap 10 menit. Indonesia di luar jangkauan radar darat mereka, jadi di sini isinya perkiraan, bukan radar; jangan sebut radar di layar.
// Satuan dunia = km dari pusat kota (x timur, y utara, z atas). Data datang dari aplikasi lewat Peta.data / Peta.langsung.
const Peta=(()=>{
const {PI,sin,cos,tan,exp,log,min,max,abs,sqrt,hypot,floor,round,atan2,asin}=Math,cl=(v,a=0,b=1)=>max(a,min(b,v)),hl=v=>{v=cl(v);return v*v*(3-2*v)},campur=(a,b,t)=>a+(b-a)*t,el=(t,k,h)=>{const e=document.createElement(t);if(k)e.className=k;if(h!==undefined)e.textContent=h;return e};
const ARAH=['utara','timur laut','timur','tenggara','selatan','barat daya','barat','barat laut'],mata=d=>ARAH[round(((d%360)+360)%360/45)%8],jamT=s=>{const t=new Date(s*1000);return String(t.getHours()).padStart(2,'0')+'.'+String(t.getMinutes()).padStart(2,'0')},ribu=n=>String(round(n)).replace(/\B(?=(\d{3})+$)/g,'.');
const DEKAT=11.5;let kirim=()=>{},DM,kv,g,ov,o,HUD={},C=null,K=null,L=null,buka=false,siap=false,gagal='',ps={},P={},W=1,H=1,DP=1,Q=1,t0=0,ditutup=null,KM=[],rd=null,aw=null,kondisi=null,berat=0;
const kam={x:0,y:0,d:900,td:900,tx:0,ty:0,mulai:0,film:true};
const css=el('style');css.textContent=`#Pt{position:absolute;inset:0;z-index:60;opacity:0;visibility:hidden;transition:opacity .45s,visibility .45s;background:radial-gradient(90% 80% at 50% 45%,#07131e,#03070c 78%);cursor:grab;touch-action:none}#Pt.on{opacity:1;visibility:visible}#Pt:active{cursor:grabbing}#Pt>canvas{position:absolute;inset:0;width:100%;height:100%}
#Pt::after{content:'';position:absolute;left:0;top:0;width:46%;height:62%;pointer-events:none;background:radial-gradient(100% 100% at 0 0,rgba(3,8,14,.78),rgba(3,8,14,.42) 45%,transparent 72%)}#Pt .ka,#Pt .kj,#Pt .ba{z-index:1}#Pt .ka{position:absolute;left:3.4%;top:4.2%;width:min(34%,calc(620px*var(--s)));pointer-events:none;text-shadow:0 0 14px rgba(3,8,14,.95),0 0 4px rgba(3,8,14,.8)}#Pt .ka h1{font-weight:300;font-size:max(17px,calc(30px*var(--s)));color:#8fe3ff}#Pt .ka b{display:block;font-weight:200;font-size:max(64px,calc(150px*var(--s)));line-height:1.02;letter-spacing:-.03em;color:#f3f9fc}#Pt .ka p{font-size:max(18px,calc(36px*var(--s)));line-height:1.25;color:#f3f9fc}#Pt .ka ul{list-style:none;margin-top:calc(20px*var(--s))}#Pt .ka li{display:grid;grid-template-columns:7.2em 1fr;font-size:max(14px,calc(22px*var(--s)));line-height:1.75;color:#eaf4f9}#Pt .ka li i{font-style:normal;color:#a3b9c6}#Pt .ka li.em{color:#ffd873}
#Pt .kj{position:absolute;right:2.6%;top:4%;display:flex;gap:calc(12px*var(--s))}#Pt button{font-size:max(14px,calc(20px*var(--s)));color:#cfe6f1;padding:.55em 1em;border:1px solid rgba(111,211,245,.34);background:rgba(6,18,28,.72)}#Pt button:hover,#Pt button.on{border-color:#6fd3f5;color:#fff}#Pt button:focus-visible{outline-offset:2px;border-radius:0}
#Pt .ba{position:absolute;left:3.4%;right:3.4%;bottom:3.4%;display:flex;align-items:flex-end;justify-content:space-between;gap:3%;pointer-events:none;text-shadow:0 0 12px rgba(3,8,14,.95)}#Pt .jm{display:flex;gap:calc(38px*var(--s))}#Pt .jm div{text-align:center;font-size:max(13px,calc(19px*var(--s)));line-height:1.35;color:#a3b9c6}#Pt .jm canvas{display:block;margin:.2em auto;width:max(38px,calc(62px*var(--s)));height:max(38px,calc(62px*var(--s)))}#Pt .jm em{font-style:normal;color:#f3f9fc;font-size:1.2em}#Pt .jm .on{color:#ffd873}#Pt .jm .on em{color:#ffd873}#Pt small{display:block;max-width:calc(760px*var(--s) + 120px);text-align:right;font-size:max(11px,calc(14px*var(--s)));line-height:1.5;color:#8ea6b4}`;
// ---------- shader ----------
const KEP='#version 300 es\nprecision highp float;precision highp int;precision highp sampler2D;\n',UMUM=`
uniform mat4 M;uniform vec2 tg,geo,kk;uniform float d,E,T,siang,ex,adaR,adaA,adaK,rata,aw,badai;uniform vec4 h6,h7,wa;uniform vec2 ang;uniform sampler2D tN,tR,tL,tK,r6,r7,tA,tD;uniform vec3 kilat;
float ac(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float nz(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(ac(i),ac(i+vec2(1,0)),f.x),mix(ac(i+vec2(0,1)),ac(i+vec2(1,1)),f.x),f.y);}
float fb(vec2 p){return texture(tD,p*.125).r;}          // derau halus yang sudah dihitung sekali
vec2 ll(vec2 p){return geo+p/kk;}                       // km -> lon,lat
vec2 un(vec2 p){vec2 g=ll(p);return vec2((g.x-94.)/48.,(8.-g.y)/20.);}
float wil(vec2 p){vec2 q=abs(p);return 1.-smoothstep(70.,79.,max(q.x,q.y));}
float ht(vec2 p){vec2 u=un(p);float n=u.x>0.&&u.x<1.&&u.y>0.&&u.y<1.?textureLod(tN,vec2(clamp(u.x,.0002,.9998)*.5,u.y),d>500.?1.:0.).r:0.;n*=n*4.;
 float w=wil(p)*adaK;if(w>0.){float r=textureLod(tR,vec2((p.x/160.+.5)*.5,.5-p.y/160.),d>120.?1.:0.).r;n=mix(n,r*r*4.,w);}return n;}
vec2 mer(vec2 p){vec2 g=radians(ll(p));return vec2(g.x/6.2831853+.5,.5-log(tan(.7853982+g.y*.5))/6.2831853);}
float hujan(vec2 p){if(adaR<.5)return rata*smoothstep(.30,.62,fb(p*.10+ang*T*.01+3.)+.25);vec2 m=mer(p),a=(m-h7.xy)/h7.zw;if(a.x>.004&&a.x<.996&&a.y>.004&&a.y<.996)return texture(r7,a).r;a=(m-h6.xy)/h6.zw;return a.x>0.&&a.x<1.&&a.y>0.&&a.y<1.?texture(r6,a).r:0.;}
float sat(vec2 p){vec2 g=ll(p),u=vec2((g.x-wa.x)/(wa.z-wa.x),(wa.w-g.y)/(wa.w-wa.y));return u.x>0.&&u.x<1.&&u.y>0.&&u.y<1.?texture(tA,u).r:0.;}
float awanD(vec2 p){float s=exp2(floor(log2(d*.30))),f=fract(log2(d*.30));vec2 q=p-ang*T*s*.05;float n=mix(fb(q/s*1.6)*.72+fb(q/s*4.9+3.1)*.28,fb(q/s*.8)*.72+fb(q/s*2.45+3.1)*.28,f);
 float k=1.-smoothstep(45.,220.,d),r=hujan(p),c=mix(sat(p)*adaA+(1.-adaA)*aw*.6,max(aw*.86,sat(p)*.5),k);c=max(c,smoothstep(.16,.5,r)*.95);return smoothstep(.86-c*.62,1.20-c*.50,n+.10)*(.35+.65*c);}
`;
const VT=`layout(location=0) in vec2 a;out vec2 p;out float hh;void main(){vec2 b=a*mix(vec2(1.),abs(a),.55)*E;p=tg+b;hh=ht(p);gl_Position=M*vec4(p,hh*ex,1);}`;
const FT=`in vec2 p;in float hh;out vec4 o;
void main(){vec2 u=un(p),l=vec2(p.x/1400.+.5,.5-p.y/1400.);float w=wil(p)*adaK;vec4 L=max(max(abs(l.x-.5),abs(l.y-.5))<.5?texture(tL,l):vec4(0),vec4(0));
 float h=ht(p),sN=u.x>0.&&u.x<1.?texture(tN,vec2(.5+clamp(u.x,.0002,.9998)*.5,u.y)).r:.52,sh=sN;if(w>0.){sh=mix(sN,texture(tR,vec2(.5+clamp(p.x/160.+.5,.001,.999)*.5,.5-p.y/160.)).r,w);}
 float da=smoothstep(.35,.65,L.r);if(d<60.)da=max(da,step(.0008,h));
 vec3 laut=mix(vec3(.010,.030,.052),vec3(.030,.105,.160),siang);float om=sin(p.x*18./d*3.+T*.8+fb(p*9./d)*7.)*sin(p.y*14./d*3.-T*.6);laut+=vec3(.02,.06,.085)*(.35+.65*siang)*om*om*.34;
 vec2 gd=abs(fract(ll(p))-.5),gw=fwidth(ll(p));float gr=max(smoothstep(gw.x*1.2,0.,.5-gd.x),smoothstep(gw.y*1.2,0.,.5-gd.y));laut+=vec3(.12,.32,.42)*gr*.16*smoothstep(60.,200.,d);
 float e=clamp(sqrt(h)/1.75,0.,1.);vec3 tn=mix(vec3(.030,.105,.140),vec3(.10,.33,.42),e);tn=mix(tn,vec3(.62,.83,.90),smoothstep(.72,1.,e)*.7);tn*=mix(1.,1.65,siang);
 float s=(sh-.52);tn*=1.+s*mix(2.3,1.7,siang);tn+=vec3(.25,.55,.66)*max(s,0.)*.55;
 float st=d<45.?.05:d<200.?.25:.5,q=h/st,f=fwidth(q);float kt=(1.-smoothstep(0.,1.6,abs(fract(q-.5)-.5)/max(f,1e-4)))*(1.-smoothstep(.18,.5,f));tn+=vec3(.16,.50,.62)*kt*.30*step(.02,h);
 vec3 c=mix(laut,tn,da);c+=vec3(.28,.80,.98)*L.g*(.55+.12*sin(T*1.3))*smoothstep(14.,60.,d);
 // jalan, sungai, rel
 vec2 k=p/18.+.5;k.y=1.-k.y;float kd=max(abs(p.x),abs(p.y));if(adaK>.5&&kd<9.&&d<110.){float t=smoothstep(110.,42.,d)*smoothstep(9.,7.2,kd);vec4 J=texture(tK,k),B=textureLod(tK,k,3.6),B2=textureLod(tK,k,5.2);float ml=mix(1.,.55,siang);
  c=mix(c,mix(vec3(.02,.14,.24),vec3(.06,.30,.44),siang),J.b*t*.85);c+=vec3(.10,.55,.85)*(J.b*.16+B.b*.05)*t*(1.+.5*sin(T*1.6+p.x*5.+p.y*3.));
  c+=vec3(.30,.78,.95)*(J.r*.72+B.r*.22)*t*ml;c+=vec3(1.,.74,.32)*(J.g*1.05+B.g*.75+B2.g*.65)*t*ml;}
 // bayangan awan dan hujan di tanah
 float aD=awanD(p+vec2(.5,-.5)*d*.05);c*=1.-.42*aD*(1.-smoothstep(200.,600.,d)*.5);
 float r=hujan(p);if(r>.02){vec3 w1=r<.5?mix(vec3(.10,.42,.95),vec3(.25,.88,1.),r*2.):r<.68?mix(vec3(.25,.88,1.),vec3(1.,.80,.25),(r-.5)/.18):mix(vec3(1.,.80,.25),vec3(1.,.28,.42),min(1.,(r-.68)/.18));
  float a=smoothstep(.05,.24,r),tp=1.-smoothstep(0.,1.5,abs(fract(r*12.)-.5)/max(fwidth(r*12.),1e-4)+.0);c=mix(c,w1*(.45+.55*r),a*mix(.20,.62,smoothstep(12.,160.,d)));c+=w1*tp*a*.10*smoothstep(20.,80.,d);
  if(d<70.){float z=d*.020;vec2 q2=p/z;for(int i=0;i<2;i++){vec2 id=floor(q2),fq=fract(q2)-.5;float n=ac(id+float(i)*17.),ph=fract(T*(.9+n*.5)+n*7.),R=length(fq+(vec2(ac(id+3.),ac(id+9.))-.5)*.5);c+=vec3(.55,.88,1.)*smoothstep(.05,.0,abs(R-ph*.34))*(1.-ph)*a*.42*step(n,.25+r);q2=q2*1.37+5.1;}}}
 c+=vec3(.75,.85,1.)*kilat.z*.6*exp(-dot(p-kilat.xy,p-kilat.xy)/(d*d*.012));
 float tp=length(p-tg)/E;o=vec4(c*smoothstep(.98,.62,tp),1);}`;
const VA=`layout(location=0) in vec2 a;uniform float z;out vec2 p;void main(){p=tg+a*E*.98;gl_Position=M*vec4(p,z,1);}`;
const FA=`in vec2 p;uniform float z,lap;out vec4 o;void main(){vec2 g=p+lap*d*vec2(.13,.07);float a=awanD(g);if(a<.004)discard;float at=awanD(g+vec2(-.035,.035)*d),r=hujan(p),tb=clamp((a-at)*1.6+.55,0.,1.);
 vec3 c=mix(mix(vec3(.10,.17,.25),vec3(.42,.58,.70),tb),mix(vec3(.48,.57,.66),vec3(.95,.98,1.),tb),siang);c=mix(c,vec3(.17,.23,.31)*mix(.8,1.3,siang),smoothstep(.2,.65,r)*.75);c+=vec3(.8,.9,1.)*kilat.z*exp(-dot(p-kilat.xy,p-kilat.xy)/(d*d*.010));
 float j=length(p-tg)/d,bk=mix(mix(.22,.70,smoothstep(40.,300.,d)),1.,smoothstep(.16,.75,j));a*=bk*(lap>.5?.40:.66)*smoothstep(.97,.60,length(p-tg)/E);o=vec4(c*a,a);}`;
const VH=`layout(location=0) in vec2 a;layout(location=1) in vec4 b;uniform vec2 px;uniform float z;out float v;out float al;void main(){float B=E*.62,sp=mix(.75,1.25,b.w);vec2 q=tg+(fract(b.xy+ang*T*.006)*2.-1.)*B;float r=hujan(q),f=fract(b.z+T*sp*1.05),zz=z*(1.-f),pj=z*mix(.10,.17,r);
 float n=step(b.w,.10+r*1.1)*smoothstep(.10,.26,r);vec2 mi=ang*z*.10;vec4 A=M*vec4(q+mi*(zz/z),zz+ht(q)*ex,1),Z=M*vec4(q+mi*((zz+pj)/z),zz+pj+ht(q)*ex,1);vec2 s=normalize((Z.xy/Z.w-A.xy/A.w)*px+1e-5);vec4 c=a.y>.5?Z:A;c.xy+=vec2(-s.y,s.x)*a.x*(1.0+r*.9)*c.w/px;v=a.y;al=n*(.30+.55*r)*smoothstep(0.,.12,f)*smoothstep(1.,.90,f)*smoothstep(1.,.6,length(q-tg)/B);gl_Position=n>0.?c:vec4(2,2,2,1);}`;
const FH=`in float v,al;out vec4 o;void main(){float a=al*(1.-v)*(1.-v*.3);o=vec4(vec3(.66,.90,1.)*a,a*.5);}`;
const VW=`layout(location=0) in vec2 a;layout(location=1) in vec4 b;uniform vec2 px;uniform float z,laju;out float al;vec3 ps(float s,vec2 q,float L){vec2 n=vec2(-ang.y,ang.x);return vec3(q+ang*L*(s-.5)+n*d*.020*sin(s*7.+b.w*6.28+T*.4)*(.4+b.z),z*(.18+.62*b.z));}
void main(){float B=E*.60,L=d*(.35+.5*laju);vec2 q=tg+(b.xy*2.-1.)*B;float s=fract(T*(.05+.17*laju)*(.7+.6*b.z)+b.w),u=a.y,t=s*1.35-u*.30;vec4 A=M*vec4(ps(t,q,L),1),Z=M*vec4(ps(t+.012,q,L),1);vec2 k=normalize((Z.xy/Z.w-A.xy/A.w)*px+1e-5);A.xy+=vec2(-k.y,k.x)*a.x*1.5*A.w/px;al=(1.-u)*(1.-u)*smoothstep(0.,.12,t)*smoothstep(1.05,.8,t)*step(0.,t)*smoothstep(1.,.55,length(q-tg)/B)*(.34+.42*laju);gl_Position=A;}`;
const FW=`in float al;out vec4 o;void main(){o=vec4(vec3(.72,.95,1.)*al,al*.25);}`;
function prog(v,f){const p=g.createProgram();for(const [t,s] of [[g.VERTEX_SHADER,v],[g.FRAGMENT_SHADER,f]]){const h=g.createShader(t);g.shaderSource(h,KEP+UMUM+s);g.compileShader(h);if(!g.getShaderParameter(h,g.COMPILE_STATUS))throw new Error(g.getShaderInfoLog(h));g.attachShader(p,h)}g.linkProgram(p);if(!g.getProgramParameter(p,g.LINK_STATUS))throw new Error(g.getProgramInfoLog(p));const u={},n=g.getProgramParameter(p,g.ACTIVE_UNIFORMS);for(let i=0;i<n;i++){const a=g.getActiveUniform(p,i).name;u[a]=g.getUniformLocation(p,a)}return{p,u}}
const satuR=()=>(g.pixelStorei(g.UNPACK_ALIGNMENT,1),0);
function tekstur(n,sumber,o_={}){const t=P[n]||g.createTexture();P[n]=t;g.bindTexture(g.TEXTURE_2D,t);satuR();if(o_.r)g.texImage2D(g.TEXTURE_2D,0,g.R8,o_.r[0],o_.r[1],0,g.RED,g.UNSIGNED_BYTE,sumber);else g.texImage2D(g.TEXTURE_2D,0,o_.satu?g.R8:g.RGBA8,o_.satu?g.RED:g.RGBA,g.UNSIGNED_BYTE,sumber);
 const mp=!o_.rata;if(mp)g.generateMipmap(g.TEXTURE_2D);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,mp?g.LINEAR_MIPMAP_LINEAR:g.LINEAR);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MAG_FILTER,g.LINEAR);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE);const a=mp&&g.getExtension('EXT_texture_filter_anisotropic');if(a)g.texParameterf(g.TEXTURE_2D,a.TEXTURE_MAX_ANISOTROPY_EXT,8)}
const gb=u=>new Promise((s,j)=>{const i=new Image();i.onload=()=>s(i);i.onerror=()=>j(new Error('gambar'));i.src=u});
const kanvas=(w,h)=>{const c=document.createElement('canvas');c.width=w;c.height=h;return c};
let vG,nG,vQ,vH,nH=5200,vW,nW=300,SG=18;
let coba='';
function mesin(){if(g&&!g.isContextLost())return;g=null;siap=false;pantai='';P={};if(K)K._ok=false;if(rd)rd.baru=1;if(aw)aw.baru=1;coba='';
 // kanvas yang konteksnya sudah gagal tidak bisa dipakai lagi, jadi tiap percobaan memakai kanvas baru
 for(const o_ of [{antialias:true,powerPreference:'high-performance'},{antialias:false},{antialias:false,powerPreference:'low-power'}]){const b=el('canvas'),x=b.getContext('webgl2',{alpha:false,...o_}),ok=x&&!x.isContextLost()&&x.createShader(x.VERTEX_SHADER);coba+=ok?'ok ':x?'hilang ':'nihil ';if(ok){kv.replaceWith(b);kv=b;g=x;break}}
 if(!g)throw new Error('WebGL2 tidak ada: '+coba);kv.addEventListener('webglcontextlost',()=>{coba+='putus ';g=null;siap=false;if(buka)setTimeout(()=>buka&&siapkan(),900)});
 ps={t:prog(VT,FT),a:prog(VA,FA),h:prog(VH,FH),w:prog(VW,FW)};const buf=(d_,t=g.ARRAY_BUFFER)=>{const b=g.createBuffer();g.bindBuffer(t,b);g.bufferData(t,d_,g.STATIC_DRAW);return b},N=230,v=new Float32Array((N+1)*(N+1)*2),ix=new Uint32Array(N*N*6);let k=0;for(let j=0;j<=N;j++)for(let i=0;i<=N;i++){v[k++]=i/N*2-1;v[k++]=j/N*2-1}k=0;for(let j=0;j<N;j++)for(let i=0;i<N;i++){const a=j*(N+1)+i;ix.set([a,a+1,a+N+1,a+1,a+N+2,a+N+1],k);k+=6}
 vG=g.createVertexArray();g.bindVertexArray(vG);buf(v);g.enableVertexAttribArray(0);g.vertexAttribPointer(0,2,g.FLOAT,false,0,0);buf(ix,g.ELEMENT_ARRAY_BUFFER);nG=ix.length;
 vQ=g.createVertexArray();g.bindVertexArray(vQ);buf(new Float32Array([-1,-1,1,-1,-1,1,1,1]));g.enableVertexAttribArray(0);g.vertexAttribPointer(0,2,g.FLOAT,false,0,0);
 const inst=(s,n)=>{const q=g.createVertexArray();g.bindVertexArray(q);buf(new Float32Array(s));g.enableVertexAttribArray(0);g.vertexAttribPointer(0,2,g.FLOAT,false,0,0);const r=new Float32Array(n*4);for(let i=0;i<r.length;i++)r[i]=Math.random();buf(r);g.enableVertexAttribArray(1);g.vertexAttribPointer(1,4,g.FLOAT,false,0,0);g.vertexAttribDivisor(1,1);return q};
 vH=inst([-1,0,1,0,-1,1,1,1],nH);const s=[];for(let i=0;i<=SG;i++)s.push(-1,i/SG,1,i/SG);vW=inst(s,nW);g.bindVertexArray(null);
 for(const n of ['tN','tR','tL','tK','r6','r7','tA'])tekstur(n,new Uint8Array([0]),{r:[1,1],rata:1});derau()}
function derau(){const n=512,o_=new Float32Array(n*n),R=new Float32Array(65536);for(let i=0;i<65536;i++)R[i]=Math.random();let a=.5,f=8,tot=0;for(let k=0;k<6;k++,f*=2,a*=.55){tot+=a;const h=(x,y)=>R[((y%f)*f+(x%f)+k*7919)&65535];for(let y=0;y<n;y++){const Y=y/n*f,j=floor(Y),v=hl(Y-j);for(let x=0;x<n;x++){const X=x/n*f,i=floor(X),u=hl(X-i);o_[y*n+x]+=a*campur(campur(h(i,j),h(i+1,j),u),campur(h(i,j+1),h(i+1,j+1),u),v)}}}const b=new Uint8Array(n*n);for(let i=0;i<b.length;i++)b[i]=cl((o_[i]/tot-.5)*1.45+.5)*255;tekstur('tD',b,{r:[n,n]});g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_S,g.REPEAT);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_T,g.REPEAT)}
// ---------- bahan peta ----------
let nusa=null;const muatNusantara=()=>nusa||(nusa=new Promise((s,j)=>{const e=document.createElement('script');e.src='nusantara.js';e.onload=()=>s(NUSANTARA);e.onerror=()=>{nusa=null;j(new Error('nusantara'))};document.head.append(e)}));
const kx=()=>111.32*cos(C.lat*PI/180),KY=110.574;
let pantai='';
async function pulau(){const k=C.lat+','+C.lon;if(pantai===k)return;const N=await muatNusantara(),im=await gb(N.relief);tekstur('tN',im,{satu:1});const n=2048,c=kanvas(n,n),q=c.getContext('2d'),x=l=>((l/200-C.lon)*kx()/1400+.5)*n,y=l=>(.5-(l/200-C.lat)*KY/1400)*n;q.fillStyle='#000';q.fillRect(0,0,n,n);q.globalCompositeOperation='lighter';
 const j=new Path2D();for(const r of N.darat){let a=0,b=0;for(let i=0;i<r.length;i+=2){a+=r[i];b+=r[i+1];i?j.lineTo(x(a),y(b)):j.moveTo(x(a),y(b))}j.closePath()}q.fillStyle='#f00';q.fill(j,'evenodd');q.lineJoin='round';for(const [w,s] of [[9,'rgba(0,255,0,.12)'],[4.5,'rgba(0,255,0,.28)'],[1.7,'#0f0']]){q.lineWidth=w;q.strokeStyle=s;q.stroke(j)}tekstur('tL',c);pantai=k}
function gambarKota(){const n=3072,c=kanvas(n,n),q=c.getContext('2d'),s=K.setengah||9000,u=K.satuan||5,X=v=>(v*u/s*.5+.5)*n,Y=v=>(.5-v*u/s*.5)*n;q.fillStyle='#000';q.fillRect(0,0,n,n);q.globalCompositeOperation='lighter';q.lineCap=q.lineJoin='round';
 const jalur=(L_,m=0,tutup=false)=>{const p=new Path2D();for(const r of L_){let a=0,b=0;for(let i=m;i+1<r.length;i+=2){a+=r[i];b+=r[i+1];i>m?p.lineTo(X(a),Y(b)):p.moveTo(X(a),Y(b))}if(tutup)p.closePath()}return p},gr=(p,w,s_)=>{q.lineWidth=w;q.strokeStyle=s_;q.stroke(p)};
 q.fillStyle='rgb(0,0,255)';q.fill(jalur(K.air||[],0,true));gr(jalur((K.sungai||[]).filter(r=>r[0]===2),1),9,'rgb(0,0,230)');gr(jalur((K.sungai||[]).filter(r=>r[0]!==2),1),3,'rgb(0,0,150)');
 gr(jalur(K.k||[]),1.25,'rgba(255,0,0,.62)');gr(jalur(K.s||[]),2.6,'rgb(230,0,0)');gr(jalur(K.rel||[]),1.4,'rgba(255,60,0,.55)');gr(jalur(K.b||[]),4.2,'rgb(60,255,0)');gr(jalur(K.landas||[]),9,'rgba(160,60,0,.9)');tekstur('tK',c)}
async function pasangKota(){if(!K||!g||K._ok)return;if(K.relief)tekstur('tR',await gb(K.relief),{satu:1});gambarKota();K._ok=true}
// ---------- radar dan satelit ----------
// Warna "Universal Blue" RainViewer kembali jadi kekuatan hujan (dBZ/60)
function kuat(r,h,b,a){   // merah, hijau, biru
 if(a<40)return 0;if(b>h+30&&r>200)return 1;                                    // ungu muda: di atas 60 dBZ
 if(b<110&&r>140)return h>200?.58+(238-min(238,h))/68*.09:h>119?.67+(170-min(170,h))/51*.08:.75+(119-min(119,h))/119*.2;   // kuning, jingga, merah
 if(b>r+24)return h>=153?cl(.25+(221-h)/68*.08,.22,.33):h>=85?.33+(153-h)/68*.17:.50+(85-h)/17*.05;                        // biru
 return .10}                                                                    // krem: belum jadi hujan di tanah
async function raster(d_){const n=d_.n,s=512,c=kanvas(n*s,n*s),q=c.getContext('2d',{willReadFrequently:true});await Promise.all(d_.gambar.map(async(u,i)=>{if(!u)return;try{q.drawImage(await gb(u),(i%n)*s,floor(i/n)*s)}catch(e){}}));const p=q.getImageData(0,0,n*s,n*s).data,o_=new Uint8Array(n*s*n*s);for(let i=0;i<o_.length;i++)o_[i]=kuat(p[i*4],p[i*4+1],p[i*4+2],p[i*4+3])*255;const w=2**d_.z;return{o:o_,m:n*s,a:[d_.x/w,d_.y/w,n/w,n/w],ts:d_.ts}}
const mer=(x,y)=>{const lo=C.lon+x/kx(),la=(C.lat+y/KY)*PI/180;return[lo/360+.5,.5-log(tan(PI/4+la/2))/(2*PI)]};
function nilai(R,x,y){const m=mer(x,y),i=floor((m[0]-R.a[0])/R.a[2]*R.m),j=floor((m[1]-R.a[1])/R.a[3]*R.m);return i<0||j<0||i>=R.m||j>=R.m?0:R.o[j*R.m+i]/255}
function awanSatelit(im){const c=kanvas(im.width,im.height),q=c.getContext('2d',{willReadFrequently:true});q.drawImage(im,0,0);const p=q.getImageData(0,0,c.width,c.height).data,o_=new Uint8Array(c.width*c.height);
 for(let i=0;i<o_.length;i++){const r=p[i*4],g_=p[i*4+1],b=p[i*4+2],a=max(r,g_,b),z=min(r,g_,b);let v;if(a-z>36)v=b>g_&&b>r?(g_>90?.42:.55):g_>=r?.72:g_>90?.84:.95;else v=a<55||a>222?1:cl((a-122)/78)*.42;o_[i]=v*255}
 // piksel satelit 2 km dihaluskan supaya tidak kotak-kotak
 const w=c.width,h=c.height;let s=o_;for(let z=0;z<3;z++){const n=new Uint8Array(w*h);for(let y=0;y<h;y++)for(let x=0;x<w;x++){let a=0,m=0;for(let j=-2;j<=2;j++){const Y=y+(z%2?j:0),X=x+(z%2?0:j);if(X>=0&&Y>=0&&X<w&&Y<h){a+=s[Y*w+X];m++}}n[y*w+x]=a/m}s=n}return{o:s,w,h}}
async function pasangLangsung(){if(!L)return;const l=L;if(l.radar&&l.radar.z7){const kc=l.radar.ts+(l.radar.z6?'+':'');if(kc!==(rd&&rd.kc)&&!(rd&&rd.ts===l.radar.ts&&rd.r6)){const b=await raster({...l.radar.z7,ts:l.radar.ts}),a=l.radar.z6?await raster({...l.radar.z6,ts:l.radar.ts}):null;rd={ts:l.radar.ts,kc,r6:a,r7:b,baru:1}}}
 if(l.awan&&l.awan.ts!==(aw&&aw.ts)){aw={ts:l.awan.ts,kotak:l.awan.kotak,...awanSatelit(await gb(l.awan.gambar)),baru:1}}
 if(g){if(rd&&rd.baru){if(rd.r6)tekstur('r6',rd.r6.o,{r:[rd.r6.m,rd.r6.m],rata:1});tekstur('r7',rd.r7.o,{r:[rd.r7.m,rd.r7.m],rata:1});rd.baru=0}if(aw&&aw.baru){tekstur('tA',aw.o,{r:[aw.w,aw.h],rata:1});aw.baru=0}}}
const pin=()=>C&&C.saya?[(C.saya[1]-C.lon)*kx(),(C.saya[0]-C.lat)*KY]:[0,0];   // letak pengguna, km dari pusat peta
const segar=()=>rd&&Date.now()/1000-rd.ts<45*60;
/// Keadaan sekarang di kota: hujan dari radar kalau ada, sisanya dari prakiraan BMKG yang disesuaikan ke menit ini
function nilaiKini(){if(!C)return null;const k={suhu:C.suhu,awan:C.awan,angin:C.angin,arah:C.arah,lembap:C.lembap,kode:C.kode,radar:false,hujan:0,ket:C.ket,badai:C.kode>=95};
 const [px,py]=pin();if(segar()){let m=0,s=0,n=0;for(let y=-2.4;y<=2.4;y+=.6)for(let x=-2.4;x<=2.4;x+=.6)if(hypot(x,y)<2.6){const v=nilai(rd.r7,px+x,py+y);m=max(m,v);s+=v;n++}const v=max(m*.85,s/n);k.radar=true;
  if(m>=.24){k.hujan=v;k.kode=v<.42?61:v<.60?63:65;k.ket=v<.42?'Hujan ringan':v<.60?'Hujan sedang':v<.75?'Hujan lebat':'Hujan sangat lebat';if(C.kode>=95&&v>.5){k.kode=95;k.ket='Hujan petir'}else k.badai=v>.78}
  else{k.badai=false;if(C.hujanP){k.kode=C.awan>=70?3:C.awan>=35?2:0;k.ket=k.kode===3?'Berawan':k.kode===2?'Cerah berawan':'Cerah'}
   let b=1e9,bx=0,by=0;for(let r=3;r<150&&b>1e8;r+=1.5)for(let a=0;a<48;a++){const x=r*sin(a/48*2*PI),y=r*cos(a/48*2*PI);if(nilai(r<110||!rd.r6?rd.r7:rd.r6,px+x,py+y)>=.25){b=r;bx=x;by=y;break}}if(b<1e8)k.dekat=[b,mata(atan2(bx,by)*180/PI)]}}
 else if(C.hujanP){k.hujan=C.kode>=95?.7:C.kode===65?.66:C.kode===63?.52:.36}return k}
// ---------- kamera dan gambar ----------
function matriks(){const f=1/tan(20*PI/180),z=kam.d,pk=campur(.52,.98,1-hl(log(z/14)/log(900/14)))*1,hd=.10*sin(t0*.05)*hl(1-z/500),ax=sin(hd),ay=cos(hd),jx=kam.x-ax*z*sin(pk),jy=kam.y-ay*z*sin(pk),jz=z*cos(pk),F=[ax*sin(pk),ay*sin(pk),-cos(pk)],R=[ay,-ax,0],U=[R[1]*F[2]-R[2]*F[1],R[2]*F[0]-R[0]*F[2],R[0]*F[1]-R[1]*F[0]],n=z*.05,j=z*12,as=W/H,e=[jx,jy,jz],dt=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
 const V=[R[0],U[0],-F[0],0,R[1],U[1],-F[1],0,R[2],U[2],-F[2],0,-dt(R,e),-dt(U,e),dt(F,e),1],X=[f/as,0,0,0,0,f,0,0,0,0,(j+n)/(n-j),-1,0,0,2*j*n/(n-j),0],M=new Float32Array(16);for(let c=0;c<4;c++)for(let r=0;r<4;r++){let s=0;for(let i=0;i<4;i++)s+=X[i*4+r]*V[c*4+i];M[c*4+r]=s}kam.M=M;kam.R=R;kam.pk=pk;return M}
const proyek=(x,y,z)=>{const M=kam.M,w=M[3]*x+M[7]*y+M[11]*z+M[15];return w<=0?null:[(M[0]*x+M[4]*y+M[8]*z+M[12])/w*.5*W+W/2,H/2-(M[1]*x+M[5]*y+M[9]*z+M[13])/w*.5*H,w]};
const matahari=()=>{const n=Date.now()/864e5+2440587.5-2451545,G=(357.529+.98560028*n)*PI/180,l=(280.459+.98564736*n+1.915*sin(G)+.02*sin(2*G))*PI/180,e=.40909,ra=atan2(cos(e)*sin(l),cos(l)),de=asin(sin(e)*sin(l)),h=((18.697374558+24.06570982441908*n)*15+C.lon)*PI/180-ra,f=C.lat*PI/180;return asin(sin(f)*sin(de)+cos(f)*cos(de)*cos(h))*180/PI};
let kilat=[0,0,0],nKilat=0,cabang=null;
function ukur(){if(!kv)return;W=innerWidth;H=innerHeight;DP=min(devicePixelRatio||1,1.35)*Q;kv.width=max(2,round(W*DP));kv.height=max(2,round(H*DP));const r=min(devicePixelRatio||1,2);ov.width=W*r;ov.height=H*r;o.setTransform(r,0,0,r,0,0)}
function gambar(t){if(!buka||!siap||!C)return;const dt=cl(t-t0,0,.1);t0=t;const S=min(W/1920,H/1080);
 // film pembuka: seluruh pulau dulu, lalu turun ke kota
 if(kam.film){const u=(t-kam.mulai-1.5)/5.2;kam.d=exp(campur(log(860),log(kam.akhir),u<=0?0:u>=1?1:hl(u)*.55+hl(hl(u))*.45));kam.td=kam.d;if(u>=1){kam.film=false;tandai()}}
 else{const k=1-exp(-dt*3.2);kam.d=exp(campur(log(kam.d),log(kam.td),k));kam.x=campur(kam.x,kam.tx,k);kam.y=campur(kam.y,kam.ty,k)}
 const M=matriks(),d=kam.d,E=d*1.9,z=d*.17,kd=kondisi=nilaiKini(),ex=1.15+d*.012,sg=hl((matahari()+7)/15),al=(kd.arah+180)*PI/180,ang=[sin(al),cos(al)],lj=cl(kd.angin/32,.04,1);
 // petir: hanya di tempat radar menunjukkan hujan sangat lebat, atau BMKG bilang hujan petir dan memang sedang hujan
 kilat[2]*=exp(-dt*7);if(t>nKilat){nKilat=t+1.4+Math.random()*4.5;for(let i=0;i<40;i++){const x=kam.x+(Math.random()-.5)*d*1.2,y=kam.y+(Math.random()-.5)*d*.9,v=segar()?nilai(d>70&&rd.r6?rd.r6:rd.r7,x,y):kd.hujan;if(v>(kd.badai?.45:.74)){kilat=[x,y,1];cabang=Array.from({length:9},(_,i)=>(Math.random()-.5)*d*.035*(i?1:0));break}}}
 g.viewport(0,0,kv.width,kv.height);g.clearColor(.012,.028,.045,1);g.clear(g.COLOR_BUFFER_BIT|g.DEPTH_BUFFER_BIT);const T=t%4000,adaR=segar()?1:0,adaA=aw&&Date.now()/1000-aw.ts<4*3600?1:0;
 const pk=q=>{g.useProgram(q.p);const u=q.u,f=(n,...v)=>{if(u[n]!==undefined)g['uniform'+v.length+'f'](u[n],...v)};if(u.M)g.uniformMatrix4fv(u.M,false,M);f('tg',kam.x,kam.y);f('geo',C.lon,C.lat);f('kk',kx(),KY);f('d',d);f('E',E);f('T',T);f('siang',sg);f('ex',ex);f('adaR',adaR);f('adaA',adaA);f('adaK',K&&K._ok?1:0);f('rata',kd.hujan);f('aw',cl(kd.awan/100));f('h6',...(rd&&rd.r6?rd.r6.a:[9,9,1,1]));f('h7',...(rd?rd.r7.a:[0,0,1,1]));f('wa',...(aw?aw.kotak:[0,0,1,1]));f('ang',...ang);f('kilat',...kilat);f('px',kv.width/2,kv.height/2);f('laju',lj);['tN','tR','tL','tK','r6','r7','tA','tD'].forEach((n,i)=>{if(u[n]!==undefined){g.activeTexture(g.TEXTURE0+i);g.bindTexture(g.TEXTURE_2D,P[n]);g.uniform1i(u[n],i)}});return u};
 g.enable(g.DEPTH_TEST);g.disable(g.BLEND);pk(ps.t);g.bindVertexArray(vG);g.drawElements(g.TRIANGLES,nG,g.UNSIGNED_INT,0);
 g.depthMask(false);g.enable(g.BLEND);g.blendFunc(g.ONE,g.ONE_MINUS_SRC_ALPHA);
 let u=pk(ps.w);g.uniform1f(u.z,z);g.bindVertexArray(vW);g.drawArraysInstanced(g.TRIANGLE_STRIP,0,(SG+1)*2,round(nW*cl(.28+lj*1.1)*(Q<.7?.6:1)));
 u=pk(ps.a);g.bindVertexArray(vQ);for(const [l,q] of Q<.7?[[0,z]]:[[0,z],[1,z*1.4]]){g.uniform1f(u.z,q);g.uniform1f(u.lap,l);g.drawArrays(g.TRIANGLE_STRIP,0,4)}
 u=pk(ps.h);g.uniform1f(u.z,z);g.bindVertexArray(vH);g.drawArraysInstanced(g.TRIANGLE_STRIP,0,4,round(nH*(Q<.7?.55:1)));g.depthMask(true);g.bindVertexArray(null);
 lapis(t,S,d,z,ex);ikonJam(t);if(t-(HUD.t||-9)>1){HUD.t=t;tulis()}
 if(dt>.034){if(++berat>25&&Q>.45){Q*=.82;berat=0;ukur()}}else berat=max(0,berat-.5)}
// tulisan nama tempat, penanda kota, kilat
function lapis(t,S,d,z,ex){o.clearRect(0,0,W,H);const kotak=[],hr=(px,b=300)=>o.font=`${b} ${px}px Sora,-apple-system,sans-serif`,bebas=(x,y,w,h)=>{const k=[x-w/2-8,y-h-3,x+w/2+8,y+6];if(k[0]<W*.30&&k[1]<H*.47||k[3]>H*.80||k[1]<H*.09||k[0]<8||k[2]>W-8)return false;for(const q of kotak)if(k[0]<q[2]&&k[2]>q[0]&&k[1]<q[3]&&k[3]>q[1])return false;kotak.push(k);return true};
 const p0=proyek(pin()[0],pin()[1],.1*ex);o.textAlign='center';o.lineJoin='round';
 if(p0){const [x,y]=p0,h=74*S+26,n=C.nama;for(let i=0;i<3;i++){const q=(t*.45+i/3)%1;o.beginPath();o.ellipse(x,y,(8+58*q)*max(.7,S),(8+58*q)*max(.7,S)*cos(kam.pk),0,0,7);o.strokeStyle=`rgba(255,206,96,${.75*(1-q)})`;o.lineWidth=1.8;o.stroke()}
  const gr=o.createLinearGradient(0,y,0,y-h);gr.addColorStop(0,'rgba(255,206,96,1)');gr.addColorStop(1,'rgba(255,206,96,.25)');o.strokeStyle=gr;o.lineWidth=2;o.beginPath();o.moveTo(x,y);o.lineTo(x,y-h);o.stroke();o.beginPath();o.arc(x,y,4.5*max(.8,S),0,7);o.fillStyle='#fff3d0';o.fill();hr(max(18,34*S),400);const w=o.measureText(n).width;kotak.push([x-w/2-14,y-h-46*S,x+w/2+14,y+14]);o.lineWidth=6;o.strokeStyle='rgba(3,9,15,.8)';o.strokeText(n,x,y-h-10);o.fillStyle='#ffe7ad';o.fillText(n,x,y-h-10)}
 const nm=(s,x,y,zz,px,w,a,b=300,titik)=>{const p=proyek(x,y,zz);if(!p||a<.03)return;hr(px,b);const l=o.measureText(s).width;if(!bebas(p[0],p[1]-(titik?9:0),l,px))return;o.globalAlpha=a;if(titik){o.fillStyle=w;o.beginPath();if(titik==='g'){o.moveTo(p[0],p[1]-7);o.lineTo(p[0]+6,p[1]+3);o.lineTo(p[0]-6,p[1]+3)}else o.arc(p[0],p[1],2.6,0,7);o.fill()}o.lineWidth=4.5;o.strokeStyle='rgba(3,9,15,.78)';o.strokeText(s,p[0],p[1]-(titik?9:0));o.fillStyle=w;o.fillText(s,p[0],p[1]-(titik?9:0));o.globalAlpha=1};
 const kecil=max(13,19*S),a1=cl((d-150)/120),a2=cl((d-26)/22)*cl((230-d)/80),a3=cl((44-d)/16);
 if(a1>0)for(const [n,la,lo] of KM){const x=(lo-C.lon)*kx(),y=(la-C.lat)*KY;if(hypot(x,y)>25)nm(n,x,y,.05*ex,max(13,21*S),'#cfe9f5',a1*.95,300,1)}
 const T_=(K&&K.tempat)||[];
 if(a2>0){for(const q of T_)if(q[3]==='gunung'&&q[4]>1400)nm(`${q[0]} ${ribu(q[4])} m`,q[1]/1e3,q[2]/1e3,q[4]/1e3*ex,max(13,20*S),'#bff0dc',a2,300,'g');for(const q of T_)if(q[3]==='city'&&hypot(q[1],q[2])>4000)nm(q[0],q[1]/1e3,q[2]/1e3,.1*ex,max(13,21*S),'#e6f3fa',a2,300,1)}
 if(a3>0)for(const j of ['bandara','stasiun','stadion','town','suburb','tempat','village'])for(const q of T_)if(q[3]===j&&hypot(q[1],q[2])<11000&&!(j==='village'&&d>13))nm(q[0].replace(/(^|\s)[a-z]/g,c=>c.toUpperCase()),q[1]/1e3,q[2]/1e3,.1*ex,j==='town'||j==='suburb'?max(14,22*S):kecil,j==='stasiun'||j==='bandara'?'#ffdf9a':j==='tempat'||j==='stadion'?'#bff0dc':'#dcebf3',a3*(j==='village'?.75:.95),j==='town'?400:300,j==='town'||j==='suburb'||j==='village'?0:1);
 if(kilat[2]>.12&&cabang){const n=cabang.length-1;o.beginPath();let b=kilat[0];for(let i=0;i<=n;i++){b+=cabang[i];const p=proyek(b,kilat[1],z*(1-i/n)*1.02+.05*ex);if(!p)break;i?o.lineTo(p[0],p[1]):o.moveTo(p[0],p[1])}o.shadowColor='rgba(150,200,255,1)';o.shadowBlur=22;o.strokeStyle=`rgba(236,246,255,${kilat[2]})`;o.lineWidth=2.6;o.stroke();o.shadowBlur=0}}
function tulis(){const k=kondisi;if(!k)return;const s=(e,v)=>{if(e.textContent!==v)e.textContent=v};s(HUD.h,`Cuaca sekarang di ${C.nama}`);s(HUD.b,`${round(k.suhu)}°`);s(HUD.p,k.ket);const b=[];if(k.radar&&!k.hujan)b.push(['Hujan',k.dekat?`Terdekat ${round(k.dekat[0])} km di ${k.dekat[1]}`:'Tidak ada di sekitar']);else if(k.hujan)b.push(['Hujan',k.radar?'Terpantau sekarang':'Menurut prakiraan','em']);if(k.radar&&!k.hujan&&C.hujanP)b.push(['Prakiraan',C.ket]);if(k.angin!=null)b.push(['Angin',k.angin<1.5?'Tenang':`${round(k.angin)} km/jam dari ${mata(k.arah)}`]);if(k.awan!=null)b.push(['Awan',`${round(k.awan)}%`]);if(k.lembap!=null)b.push(['Kelembapan',`${round(k.lembap)}%`]);
 const j=JSON.stringify(b);if(HUD.l.dataset.j!==j){HUD.l.dataset.j=j;HUD.l.textContent='';for(const [a,c,e] of b){const l=el('li',e||'');l.append(el('i','',a),c);HUD.l.append(l)}}
 const q=[];q.push(segar()?`Pantauan hujan ${jamT(rd.ts)}, RainViewer`:'Pantauan hujan belum tersedia, memakai prakiraan');if(aw)q.push(`awan satelit Himawari ${jamT(aw.ts)}, NASA GIBS`);q.push('suhu dan angin BMKG');s(HUD.s,q.join('. ').replace(/\. ([a-z])/g,(m,c)=>'. '+c.toUpperCase())+(K?'. Peta © kontributor OpenStreetMap.':'.'))}
let jamK='';function susunJam(){const j=JSON.stringify(C.jam||[]);if(j===jamK)return;jamK=j;HUD.j.textContent='';(C.jam||[]).slice(0,8).forEach(q=>{const e=el('div',q[2]==='on'?'on':''),c=el('canvas');e.append(q[2]==='on'?'Sekarang':q[1],c,el('em','',q[4]+'°'));c._k=[+q[3],q[5]==='1',q[2]==='on'];HUD.j.append(e)})}
function ikonJam(t){const se=HUD.j.querySelector('.on em');if(se&&kondisi&&se.textContent!==round(kondisi.suhu)+'°')se.textContent=round(kondisi.suhu)+'°';HUD.j.querySelectorAll('canvas').forEach((c,i)=>{const n=round(c.clientWidth*min(devicePixelRatio||1,2));if(!n)return;if(c.width!==n)c.width=c.height=n;const q=c.getContext('2d');q.clearRect(0,0,n,n);Langit.ikon(q,n/2,n/2,n*.44,c._k[2]&&kondisi?kondisi.kode:c._k[0],t+i*1.7,c._k[1])})}
function tandai(){HUD.bp.classList.toggle('on',kam.td>150);HUD.bk.classList.toggle('on',kam.td<60)}
const ke=(d,x=pin()[0],y=pin()[1])=>{kam.film=false;kam.td=d;kam.tx=x;kam.ty=y;tandai();kirim('bunyi:slide')};
async function siapkan(){try{mesin();ukur();await pulau();siap=true;await pasangKota();await pasangLangsung()}catch(e){console.log('peta',e.message);gagal=e.message;const w=e.message;setTimeout(()=>{if(gagal===w)gagal=''},6e4);tutup();if(ditutup)ditutup(true)}}
function tampil(){if(!C||gagal)return false;if(buka)return true;buka=true;const [x0,y0]=pin();Object.assign(kam,{film:true,d:860,td:860,x:x0,y:y0,tx:x0,ty:y0,akhir:K?DEKAT:60});DM.classList.add('on');kirim('peta:buka');kirim('bunyi:slide');susunJam();const j=()=>{kam.mulai=performance.now()/1000};j();siapkan().then(j);return true}
function tutup(){if(!buka)return;buka=false;DM.classList.remove('on');kirim('peta:tutup');if(ditutup)ditutup(false)}
return{get buka(){return buka},get status(){return[buka,siap,gagal||'-',coba,K&&K._ok?'kota':'tanpa kota',rd?'radar '+jamT(rd.ts)+(rd.r6?' lengkap':' kota saja'):'tanpa radar',aw?'satelit '+jamT(aw.ts):'tanpa satelit',kondisi?kondisi.ket+' '+round(kondisi.suhu)+' '+(kondisi.dekat||''):'','Q '+Q.toFixed(2),'jarak '+kam.d.toFixed(1)].join(' | ')},get bisa(){return !!C&&!gagal},tampil,tutup,ukur,gambar,
 pasang(f,selesai){kirim=f;ditutup=selesai;document.head.append(css);DM=el('div');DM.id='Pt';kv=el('canvas');ov=el('canvas');o=ov.getContext('2d');const a=el('div','ka'),b=el('div','kj'),c=el('div','ba');a.append(HUD.h=el('h1'),HUD.b=el('b'),HUD.p=el('p'),HUD.l=el('ul'));b.append(HUD.bp=el('button','','Lihat pulau'),HUD.bk=el('button','','Lihat kota'),HUD.x=el('button','','Tutup'));c.append(HUD.j=el('div','jm'),HUD.s=el('small'));DM.append(kv,ov,a,b,c);document.body.append(DM);
  HUD.bp.onclick=()=>ke(860);HUD.bk.onclick=()=>ke(K?DEKAT:60);HUD.x.onclick=tutup;DM.addEventListener('click',e=>e.stopPropagation());
  DM.addEventListener('wheel',e=>{e.preventDefault();kam.film=false;kam.td=cl(kam.td*exp(cl(e.deltaY,-120,120)*.0022),K?5:25,1050);tandai()},{passive:false});
  let s=null;DM.addEventListener('pointerdown',e=>{if(e.target.closest('button'))return;s=[e.clientX,e.clientY];DM.setPointerCapture(e.pointerId)});DM.addEventListener('pointermove',e=>{if(!s)return;const q=kam.d*.73/H;kam.film=false;kam.tx=cl(kam.tx-(e.clientX-s[0])*q,-600,600);kam.ty=cl(kam.ty+(e.clientY-s[1])*q/cos(kam.pk),-600,600);s=[e.clientX,e.clientY]});DM.addEventListener('pointerup',()=>s=null);DM.addEventListener('pointercancel',()=>s=null)},
 /// c = {nama,lat,lon,suhu,kode,ket,hujanP,awan,angin,arah,lembap,jam:[…]}
 data(c){const p=C;C=c||null;if(!C){if(buka)tutup();return}if(p&&(p.lat!==C.lat||p.lon!==C.lon)){K=null;rd=aw=null;if(buka)siapkan()}if(buka)susunJam()},
 kota(k){K=k;if(kam.film)kam.akhir=DEKAT;else if(abs(kam.td-60)<1)kam.td=DEKAT;if(siap)pasangKota().catch(e=>console.log('kota',e.message))},
 langsung(l){L=l;return pasangLangsung()},set kotaLain(v){KM=v},
 /// Langit di layar utama ikut radar: hujan hanya kalau memang sedang hujan
 kini(kode){if(!C||!segar())return kode;return nilaiKini().kode},get radarHujan(){if(!C||!segar())return null;const k=nilaiKini();return k.hujan?k.ket:''}}
})();

'use strict';
// Bola cahaya versi HD (WebGL2): bentuk yang sama dengan gambar 2D, digambar GPU pada ketajaman penuh layar dengan pendar HDR.
// BolaHD(kanvas) → {ukuran(px), gambar({T,V,AN,K})} atau null kalau WebGL2 tidak ada.
function BolaHD(kv){
const g=kv.getContext('webgl2',{alpha:true,premultipliedAlpha:true,antialias:false,powerPreference:'high-performance'});if(!g)return null;
const hdr=!!g.getExtension('EXT_color_buffer_float')||!!g.getExtension('EXT_color_buffer_half_float');g.getExtension('OES_texture_float_linear');
const KEP=`#version 300 es
precision highp float;precision highp int;`;
const prog=(v,f)=>{const p=g.createProgram();for(const [t,s] of [[g.VERTEX_SHADER,v],[g.FRAGMENT_SHADER,f]]){const h=g.createShader(t);g.shaderSource(h,KEP+s);g.compileShader(h);if(!g.getShaderParameter(h,g.COMPILE_STATUS))throw new Error(g.getShaderInfoLog(h));g.attachShader(p,h)}g.linkProgram(p);if(!g.getProgramParameter(p,g.LINK_STATUS))throw new Error(g.getProgramInfoLog(p));const u={};for(let i=0,n=g.getProgramParameter(p,g.ACTIVE_UNIFORMS);i<n;i++){const a=g.getActiveUniform(p,i).name;u[a]=g.getUniformLocation(p,a)}return{p,u}};
const LB='const float LEBAR=2.6;';
// Benang: rumus bentuk dan getarannya sama dengan gambar 2D, digambar GPU setajam piksel layar.
const benang=prog(LB+`
layout(location=0) in vec2 a;layout(location=1) in vec4 b;   // b = fase, gugus
uniform float T,V,AN,PX,TB;out float vX,vW;out vec3 vC;
vec3 hsl(float h,float s,float l){vec3 k=clamp(abs(mod(h/60.+vec3(0,4,2),6.)-3.)-1.,0.,1.);return l+s*(k-.5)*(1.-abs(2.*l-1.));}
void main(){float p=b.x*6.28319,k=b.y;vec3 f;float sp,sc,hu,al,lw,TT;
 if(k<.5){f=vec3(3,5,7);sp=.55;sc=1.06;hu=192.;al=.15;lw=1.25;TT=T;}else if(k<1.5){f=vec3(2,4,5);sp=-.5;sc=.84;hu=214.;al=.10;lw=1.;TT=T*1.15+9.;}
 else if(k<2.5){f=vec3(4,3,6);sp=.42;sc=1.18;hu=268.;al=.105+.055*V;lw=1.;TT=T*.8+4.;}else if(k<3.5){f=vec3(3,2,5);sp=-.36;sc=.97;hu=318.;al=.085+.06*V;lw=1.;TT=T*.9+13.;}
 else{f=vec3(2,3,7);sp=.3;sc=1.1;hu=42.;al=.10+.08*V;lw=1.;TT=T*.7+21.;}
 vec2 q[3];for(int i=0;i<3;i++){float t=a.x*6.28319+float(i-1)*.008;
  float w=1.+.13*sin(f.x*t+p+TT*sp)+.08*sin(f.y*t-p*2.-TT*sp*.7)+.05*sin(f.z*t+p*3.+TT*sp*1.3)+V*(.115*sin(17.*t+p*1.5)*sin(TT*47.+p*5.)+.06*sin(29.*t-p*2.)*sin(TT*63.+p*3.)+.10*sin(p*3.+TT*9.));
  float r=.6818*sc*(1.+.10*V)*w*(.64+.36*abs(sin(p*.5+t*.5+TT*.16))),g=t+p*.35+AN*(sp<0.?-.8:1.);q[i]=r*vec2(cos(g),-sin(g));}
 vec2 d=normalize(q[2]-q[0]),n=vec2(-d.y,d.x);float h=max(lw/440.*TB,PX*.5),l=h+PX;vW=h/PX;vX=a.y*l/PX;
 float A=al*(.35+.65*pow(.5+.5*sin(p*2.+TT*.7),2.));
 vC=hsl(hu+18.*sin(p+TT*.3),.88,.64+.13*sin(p*2.+TT*.5))*A*min(1.7,lw/440./h*1.35+.25);
 gl_Position=vec4((q[1]+n*a.y*l)/LEBAR,0,1);}`,`
in float vX,vW;in vec3 vC;out vec4 o;void main(){o=vec4(vC*clamp(vW+.5-abs(vX),0.,1.),0);}`);
const inti=prog(`
layout(location=0) in vec2 a;out vec2 p;void main(){p=a*2.6;gl_Position=vec4(a,0,1);}`,`
in vec2 p;uniform float T,V,AN;out vec4 o;
vec3 hsl(float h){vec3 k=clamp(abs(mod(h/60.+vec3(0,4,2),6.)-3.)-1.,0.,1.);return .6+.85*(k-.5)*.8;}
float kl(float x){return x<0.||x>1.?0.:1.;}
void main(){vec3 c=vec3(0);float r=length(p);
 for(int j=0;j<9;j++){float i=float(j),a=i*2.4+T*(.16+.03*i),d=(58.+34.*sin(T*.35+i*1.9))/220.,q=(70.+22.*sin(T*.5+i))/220.;vec2 m=vec2(d*cos(a),-d*sin(a)*.9);float x=length(p-m)/q;int g=j%3;c+=hsl(g==2?268.:g==1?192.:206.)*.13*pow(max(0.,1.-x),1.35);}
 float P=1.+.10*sin(T*1.9)+.04*sin(T*5.1)+.42*V,x=r/(.51*P);
 c+=vec3(.86,.97,1.)*2.3*exp(-x*x/.0066)+vec3(.45,.84,1.)*.85*exp(-x/.115)+vec3(.16,.51,.75)*.20*max(0.,1.-x);
 c+=vec3(.12,.50,.72)*.10*exp(-r/.75);
 for(int k=0;k<4;k++){float t=float(k)*.7854+AN*.4;vec2 e=vec2(p.x*cos(t)-p.y*sin(t),p.x*sin(t)+p.y*cos(t));float L=(k%2==0?150.:92.)/220.*P,u=max(0.,1.-abs(e.x)/L);c+=vec3(.80,.95,1.)*(k%2==0?.60:.42)*u*u*exp(-e.y*e.y/(.0000105+.00002*u));}
 o=vec4(c,0);}`);
const debu=prog(LB+`
layout(location=0) in vec4 b;layout(location=1) in vec4 d;uniform float T,K,SZ;out vec3 c;
void main(){float A=b.y+T*b.z,X=cos(A)*b.x,Y=sin(A)*b.x*sin(b.w),z=sin(A)*cos(b.w),k=d.x*.35-.5;vec2 q=vec2(X*cos(k)-Y*sin(k),-(X*sin(k)+Y*cos(k)));
 float al=(.35+.65*(z*.5+.5))*(.55+.45*sin(T*1.7+d.z));if(z<0.&&length(q)<.97)al=0.;c=(d.w>.5?vec3(1.,.72,.30):vec3(.58,.88,1.))*al*1.15;gl_Position=vec4(q/LEBAR,0,1);gl_PointSize=max(3.,d.y*SZ*(.55+.45*K));}`,`
in vec3 c;out vec4 o;void main(){float r=length(gl_PointCoord*2.-1.);o=vec4(c*(exp(-r*r*16.)*1.5+.16*max(0.,1.-r)*max(0.,1.-r)),0);}`);
const PEN=`
layout(location=0) in vec2 a;out vec2 u;void main(){u=a*.5+.5;gl_Position=vec4(a,0,1);}`;
const turun=prog(PEN,`in vec2 u;uniform sampler2D S;uniform float A;out vec4 o;void main(){vec2 d=.5/vec2(textureSize(S,0));vec3 c=(texture(S,u+d*vec2(-2,-2)).rgb+texture(S,u+d*vec2(2,-2)).rgb+texture(S,u+d*vec2(-2,2)).rgb+texture(S,u+d*vec2(2,2)).rgb)*.125+(texture(S,u+d*vec2(-1,-1)).rgb+texture(S,u+d*vec2(1,-1)).rgb+texture(S,u+d*vec2(-1,1)).rgb+texture(S,u+d*vec2(1,1)).rgb)*.125;if(A>.5){float l=max(c.r,max(c.g,c.b));c*=smoothstep(.35,1.3,l);c=min(c,vec3(12));}o=vec4(c,1);}`);
const naik=prog(PEN,`in vec2 u;uniform sampler2D S;out vec4 o;void main(){vec2 d=1./vec2(textureSize(S,0));vec3 c=texture(S,u).rgb*4.;c+=(texture(S,u+d*vec2(1,0)).rgb+texture(S,u-d*vec2(1,0)).rgb+texture(S,u+d*vec2(0,1)).rgb+texture(S,u-d*vec2(0,1)).rgb)*2.;c+=texture(S,u+d).rgb+texture(S,u-d).rgb+texture(S,u+d*vec2(1,-1)).rgb+texture(S,u+d*vec2(-1,1)).rgb;o=vec4(c/16.,1);}`);
const akhir=prog(PEN,`in vec2 u;uniform sampler2D S,B;uniform float V,T;out vec4 o;
void main(){float r=length(u*2.-1.),e=smoothstep(1.,.55,r);vec3 c=texture(S,u).rgb+texture(B,u).rgb*(.21+.05*V);c*=e;
 // puncak terang melandai, jadi detail benang di dekat inti tidak hilang jadi putih rata
 float m=max(c.r,max(c.g,c.b));vec3 h=c/max(m,1e-4);float t=1.-exp(-m*1.55);c=mix(h,vec3(1),smoothstep(.75,2.6,m)*.85)*t;
 float n=fract(sin(dot(gl_FragCoord.xy+fract(T)*61.,vec2(12.9898,78.233)))*43758.5453)-.5;float al=max(c.r,max(c.g,c.b));
 c=clamp(c+n/255.*step(.004,al),0.,al);o=vec4(c,al);}`);

// ---- data ----
let sd=11;const rnd=()=>(sd=(sd*16807)%2147483647)/2147483647;
const SEG=420,strip=new Float32Array((SEG+1)*4);for(let i=0;i<=SEG;i++)strip.set([i/SEG,-1,i/SEG,1],i*4);
const bn=[];for(const [k,n] of [[0,150],[1,80],[2,60],[3,22],[4,12]])for(let i=0;i<n;i++)bn.push([i/n,k,0,0]);
const buf=(d)=>{const b=g.createBuffer();g.bindBuffer(g.ARRAY_BUFFER,b);g.bufferData(g.ARRAY_BUFFER,d,g.STATIC_DRAW);return b};
const vb=g.createVertexArray();g.bindVertexArray(vb);buf(strip);g.enableVertexAttribArray(0);g.vertexAttribPointer(0,2,g.FLOAT,false,0,0);buf(new Float32Array(bn.flat()));g.enableVertexAttribArray(1);g.vertexAttribPointer(1,4,g.FLOAT,false,0,0);g.vertexAttribDivisor(1,1);
const vq=g.createVertexArray();g.bindVertexArray(vq);buf(new Float32Array([-1,-1,3,-1,-1,3]));g.enableVertexAttribArray(0);g.vertexAttribPointer(0,2,g.FLOAT,false,0,0);
const ND=170,dt=[];for(let i=0;i<ND;i++)dt.push(1.12+Math.pow(rnd(),2)*1.15,rnd()*6.283,.12+.3*rnd(),(rnd()-.5)*1.5,rnd()*3.14,3.4*(.5+1.7*Math.pow(rnd(),3)),rnd()*6.28,rnd()<.16?1:0);
const vd=g.createVertexArray();g.bindVertexArray(vd);buf(new Float32Array(dt));g.enableVertexAttribArray(0);g.vertexAttribPointer(0,4,g.FLOAT,false,32,0);g.enableVertexAttribArray(1);g.vertexAttribPointer(1,4,g.FLOAT,false,32,16);
// ---- sasaran gambar ----
let N=0,tx,mip=[];
function tek(n){const t=g.createTexture();g.bindTexture(g.TEXTURE_2D,t);if(hdr)g.texImage2D(g.TEXTURE_2D,0,g.RGBA16F,n,n,0,g.RGBA,g.HALF_FLOAT,null);else g.texImage2D(g.TEXTURE_2D,0,g.RGBA8,n,n,0,g.RGBA,g.UNSIGNED_BYTE,null);for(const [k,v] of [[g.TEXTURE_MIN_FILTER,g.LINEAR],[g.TEXTURE_MAG_FILTER,g.LINEAR],[g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE],[g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE]])g.texParameteri(g.TEXTURE_2D,k,v);const f=g.createFramebuffer();g.bindFramebuffer(g.FRAMEBUFFER,f);g.framebufferTexture2D(g.FRAMEBUFFER,g.COLOR_ATTACHMENT0,g.TEXTURE_2D,t,0);return{t,f,n}}
function ukuran(n){n=Math.max(64,Math.round(n/32)*32);if(n===N)return;N=n;kv.width=kv.height=n;
 for(const m of [tx,...mip])if(m){g.deleteTexture(m.t);g.deleteFramebuffer(m.f)}
 tx=tek(n);mip=[];for(let k=n>>1;k>=16&&mip.length<6;k>>=1)mip.push(tek(k));}
const pakai=(p,s)=>{g.useProgram(p.p);if(!s)return;const f=(k,v)=>p.u[k]&&g.uniform1f(p.u[k],v);f('T',s.T);f('V',s.V);f('AN',s.AN);f('K',s.K);f('PX',5.2/N);f('SZ',N/520);f('TB',s.TB||1)};
const kotak=(p,t,f,n)=>{g.bindFramebuffer(g.FRAMEBUFFER,f);g.viewport(0,0,n,n);g.activeTexture(g.TEXTURE0);g.bindTexture(g.TEXTURE_2D,t);p.u.S&&g.uniform1i(p.u.S,0);g.drawArrays(g.TRIANGLES,0,3)};
function gambar(s){
 g.bindFramebuffer(g.FRAMEBUFFER,tx.f);g.viewport(0,0,N,N);g.clearColor(0,0,0,0);g.clear(g.COLOR_BUFFER_BIT);g.enable(g.BLEND);g.blendFunc(g.ONE,g.ONE);
 pakai(benang,s);g.bindVertexArray(vb);g.drawArraysInstanced(g.TRIANGLE_STRIP,0,(SEG+1)*2,bn.length);
 pakai(debu,s);g.bindVertexArray(vd);g.drawArrays(g.POINTS,0,Math.round(40+130*s.K));
 pakai(inti,s);g.bindVertexArray(vq);g.drawArrays(g.TRIANGLES,0,3);g.disable(g.BLEND);
 pakai(turun);let l=tx.t;mip.forEach((m,i)=>{g.uniform1f(turun.u.A,i?0:1);kotak(turun,l,m.f,m.n);l=m.t});
 pakai(naik);g.enable(g.BLEND);g.blendFunc(g.ONE,g.ONE);for(let i=mip.length-1;i>0;i--)kotak(naik,mip[i].t,mip[i-1].f,mip[i-1].n);g.disable(g.BLEND);
 pakai(akhir,s);g.activeTexture(g.TEXTURE1);g.bindTexture(g.TEXTURE_2D,mip[0].t);g.uniform1i(akhir.u.B,1);kotak(akhir,tx.t,null,N);g.bindVertexArray(null)}
return{ukuran,gambar,LEBAR:2.6,hilang:()=>g.isContextLost(),g}}

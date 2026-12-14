// ===== 公共库：所有镜头共用，改动先跟总控说 =====
// 每个镜头文件只写 main()（可选再写 map()）。uniform：
//   uR 分辨率(1920x1080 横屏)  ut 镜头内时间(秒)  uD 镜头时长  uT 全片时间
// 输出线性 HDR 颜色到 O（不要自己做 tonemap / gamma，后期 pass 统一做）
precision highp float;
uniform vec2 uR; uniform float ut, uT, uD;
out vec4 O;
#define PI 3.14159265

// 注意（k2 发现）：h31/n3/fbm 在坐标原点附近质量差，体积噪声会出笔直亮缝 → 噪声坐标先加一个大偏移（如 +vec3(37.1,11.3,73.7)）再用
float h31(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
vec3 h33(vec3 p){p=fract(p*vec3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.xxy+p.yxx)*p.zyx);}
float h21(vec2 p){return h31(vec3(p,1.7));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
            mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){float a=.5,s=0.;for(int i=0;i<6;i++){s+=a*n3(p);p=p*2.03+vec3(1.7,9.2,3.1);a*=.5;}return s;}
float fbm3(vec3 p){float a=.5,s=0.;for(int i=0;i<3;i++){s+=a*n3(p);p=p*2.03+vec3(1.7,9.2,3.1);a*=.5;}return s;}
mat2 rot(float a){float c=cos(a),s=sin(a);return mat2(c,-s,s,c);}

// 屏幕坐标：横屏，y∈[-.5,.5]，x∈[-.89,.89]
vec2 suv(){return (gl_FragCoord.xy-.5*uR)/uR.y;}
// 相机：返回列为 right/up/forward 的矩阵，rd = cam(...)*normalize(vec3(uv,焦距))
mat3 cam(vec3 ro,vec3 ta,float roll){vec3 f=normalize(ta-ro);vec3 r=normalize(cross(vec3(sin(roll),cos(roll),0.),f));return mat3(r,cross(f,r),f);}
// 机载手持抖动（电影 IMAX 机舱感），k≈0.002~0.02
vec3 shake(float k){return k*(vec3(n3(vec3(uT*1.7,0,0)),n3(vec3(0,uT*1.5,5)),n3(vec3(3,0,uT*1.3)))-.5);}

vec3 stars(vec3 d){
 vec3 c=vec3(0.);
 for(int i=0;i<3;i++){
  float s=120.+float(i)*140.;
  vec3 q=d*s; vec3 id=floor(q); vec3 f=fract(q)-.5;
  vec3 r=h33(id+float(i)*17.);
  float b=pow(r.x,18.)*4.;
  float dd=length(f-(r-.5)*.6);
  c+=b*exp(-dd*dd*300.)*mix(vec3(1.,.85,.7),vec3(.75,.85,1.),r.y);
 }
 float m=fbm3(d*3.); c+=vec3(.015,.02,.03)*m*m;
 return c;
}

// ---- 黑洞（史瓦西半径=1，吸积盘在 y=0 平面）----
// 镜头可在 shots.json 的 defs 里改：DISK_IN 内径 / DISK_OUT 外径 / DISK_GAIN 亮度 / HAZE 盘面辉光
#ifndef DISK_IN
#define DISK_IN 2.6
#endif
#ifndef DISK_OUT
#define DISK_OUT 16.
#endif
#ifndef DISK_GAIN
#define DISK_GAIN 1.4
#endif
#ifndef HAZE
#define HAZE .004
#endif
vec3 diskEm(vec3 q, vec3 v){
 float r=length(q.xz);
 if(r<DISK_IN||r>DISK_OUT) return vec3(0);
 vec2 xz=rot(-uT*2.2*pow(r,-1.5))*q.xz;
 float n=fbm(vec3(xz*.9,r*.7));
 float st=fbm3(vec3(xz*4.,r*3.));
 float dens=smoothstep(DISK_IN,DISK_IN+.8,r)*smoothstep(DISK_OUT,mix(DISK_IN,DISK_OUT,.45),r)*(.3+1.2*n*n+.35*st);
 float temp=smoothstep(DISK_OUT*.75,DISK_IN,r);
 vec3 col=mix(vec3(1.,.38,.1),vec3(1.,.86,.66),temp)*(1.+2.5*temp);
 vec3 vel=normalize(vec3(-q.z,0,q.x));
 float dop=1.+.5*dot(vel,-normalize(v));
 return col*dens*dop*dop*DISK_GAIN;
}
// hor=1 表示射线掉进视界（纯黑）
vec3 BH(vec3 ro, vec3 rd, out float hor){
 hor=0.; vec3 p=ro, v=rd; vec3 col=vec3(0); float T=1.;
 vec3 hv=cross(p,v); float h2=dot(hv,hv);
 for(int i=0;i<700;i++){
  float r=length(p);
  if(r<1.){hor=1.;return col;}
  float dt=clamp(.045*r*(r-.8),.008,1.5);
  // 蛙跳积分（比欧拉准，视界附近不出条纹）
  v+=-.75*h2*p/pow(r,5.)*dt;
  vec3 pn=p+v*dt;
  float rn=length(pn);
  v+=-.75*h2*pn/pow(rn,5.)*dt;
  if(p.y*pn.y<0.){vec3 q=mix(p,pn,p.y/(p.y-pn.y)); vec3 e=diskEm(q,v); col+=T*e; T*=1.-clamp(dot(e,vec3(.33))*.9,0.,1.);}
  col+=T*vec3(1.,.5,.2)*HAZE*dt*exp(-abs(p.y)*1.5)*smoothstep(DISK_OUT,4.,r)*step(2.,r);
  p=pn;
  if(r>80.&&dot(p,v)>0.)break;
 }
 return col+T*stars(normalize(v));
}

// ---- SDF 工具 ----
float sdBox(vec3 p,vec3 b){vec3 q=abs(p)-b;return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.);}
float sdCyl(vec3 p,float r,float h){vec2 d=abs(vec2(length(p.xz),p.y))-vec2(r,h);return min(max(d.x,d.y),0.)+length(max(d,0.));}
// 原创小飞船“隼”：机头朝 +z，长约 3.2
float shipKestrel(vec3 q){
 float body=sdBox(q,vec3(.5,.16,1.4));
 body=max(body,(q.z-1.4)+abs(q.x)*1.3);
 body=max(body,q.y-.16+max(q.z-.3,0.)*.12);
 vec3 w=q-vec3(0,-.04,-.55); w.x=abs(w.x)-.78; w.xy*=rot(-.18);
 float wing=sdBox(w,vec3(.36,.025,.42));
 float eng=sdBox(q-vec3(0,0,-1.45),vec3(.42,.2,.18));
 vec3 nz=q-vec3(0,0,-1.66); nz.x=abs(nz.x)-.2; nz=nz.xzy;
 float noz=sdCyl(nz,.12,.08);
 float fin=sdBox(q-vec3(0,.27,-1.),vec3(.02,.12,.34));
 return min(min(min(body,wing),min(eng,noz)),fin);
}
// 原创空间站“桁架”：沿 x 轴，长约 12
float shipStation(vec3 p){
 float spine=sdBox(p,vec3(6.,.11,.11));
 vec3 c=p; c.x=mod(c.x+1.5,3.)-1.5;
 float drum=sdCyl(c.yxz,.55,.45); drum=max(drum,abs(p.x)-5.);
 vec3 r=p; r.x=abs(r.x)-1.5; r.y=abs(r.y)-.95;
 float rad=sdBox(r,vec3(.7,.012,.45));
 float strut=sdBox(r+vec3(0,.45,0),vec3(.03,.45,.03));
 return min(min(spine,drum),min(rad,strut));
}

#ifdef USE_MAP
float map(vec3 p);
vec3 nrm(vec3 p){vec2 e=vec2(.0015,-.0015);return normalize(e.xyy*map(p+e.xyy)+e.yyx*map(p+e.yyx)+e.yxy*map(p+e.yxy)+e.xxx*map(p+e.xxx));}
// 命中容差可在镜头文件里改（#define MARCH_EPS .0004 这类，细件不被撑粗）；默认值跟原来一样
#ifndef MARCH_EPS
#define MARCH_EPS .0012
#endif
#ifndef MARCH_EPS0
#define MARCH_EPS0 .0004
#endif
float march(vec3 ro,vec3 rd,float maxd){float t=0.;for(int i=0;i<180;i++){float d=map(ro+rd*t);if(d<MARCH_EPS*t+MARCH_EPS0)return t;t+=d*.8;if(t>maxd)break;}return -1.;}
// 金属机身着色：面板缝、随机色差、高光、菲涅尔
vec3 metal(vec3 p,vec3 n,vec3 rd,vec3 L,vec3 Lc,vec3 amb){
 vec3 g=abs(fract(p*3.)-.5);
 float line=smoothstep(.46,.5,max(g.x*(1.-abs(n.x)),max(g.y*(1.-abs(n.y)),g.z*(1.-abs(n.z)))));
 float tint=h31(floor(p*3.));
 vec3 alb=vec3(.2+.12*tint)*(1.-.55*line);
 float dif=max(dot(n,L),0.);
 float sp=pow(max(dot(n,normalize(L-rd)),0.),40.)*.8;
 float fr=pow(1.-max(dot(n,-rd),0.),4.);
 return alb*(Lc*dif+amb)+Lc*sp*(.3+tint*.5)+amb*fr*.6;
}
#endif

// 漂浮碎屑/尘粒：返回 rgb=发光，a=遮挡（暗碎屑）
vec4 debris(vec3 ro,vec3 rd,float seed,int n,float boxSize,float glowAmt){
 vec3 c=vec3(0); float occ=0.;
 for(int i=0;i<64;i++){ if(i>=n)break;
  vec3 r=h33(vec3(float(i),seed,3.1));
  vec3 p=ro+(r-.5)*boxSize; p.z=ro.z+r.z*boxSize*.9+.2;
  vec3 w=p-ro; float t=dot(w,rd); if(t<.05)continue;
  float d=length(w-rd*t); float s=.004+.012*r.y;
  float k=exp(-(d/s)*(d/s));
  if(r.x>.7) c+=k*glowAmt*mix(vec3(1.,.55,.25),vec3(.7,.8,1.),r.y);
  else occ=max(occ,smoothstep(s,s*.5,d)*.9);
 }
 return vec4(c,occ);
}

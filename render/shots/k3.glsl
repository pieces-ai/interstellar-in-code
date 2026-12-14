// k3 · 第4版（2026-12-06）：瀑布、底部云、黑影、光斑全部重做，加圆环飞船「九舱环」；机位、推近、结尾碎屑沿用第3版
// 做法：每一块都先算出「想要的屏幕颜色」，最后 toLin() 反算成线性再交给后期；曝光 10.5 只是为了让最白的地方也不触发后期泛光（发光都是直接画的）。
// 瀑布 = 盘面上一张云图，整体约 5°/秒 转，经过弯曲光线看过去：越冲越快、拉成条，都是透镜拉出来的。
//   表 LC/LT（亮度）、HC/HD/HB（冷暖）只是按参考量的大块明暗和颜色分布（每格 4° 宽），细节全是自己的噪声，没有用参考的画面。
// 底部云 = 每层一个速度（VW×层深），密度 → 每行的亮度表 DL → 配色。
//@exp 10.5
//@bloom 2
//@bloomsat .5
//@ca 0
//@streak 0
//@vig 0
//@grain .2
//@bands 8
// ---- 瀑布纹理 ----
#define NT 10
#define W1 .035
#define DF 6.
#define DA .022
#define DG .55
#define LW1 1.
#define CF1 5.
#define CGA .6
#define TA .85
#define PST .8
#define PW .3
#define PMX .6
#define STD .5
#define STA 3.2
#define WF .03
#define WFA 36.
#define WFL 6.
#define CF2 9.
#define COC 3
#define CGB .6
#define BIL .25
#define FA 1.
#define FW .8
#define FL .25
#define ENV 1.
#define OA .5
#define IZN .2
#define IZK 1.3
#define SLH .0010
#define SLM .09
#define HN1 .5
#define HN2 .45
#define HN3 .12
#define SK0 3.8
#define SK1 5.
#define HBO .07
#define RIM .5
#define LMS .7
#define LMD .6
#define KT0 1.22
#define KT1 .92
#define TAO .25
#define BRK .85
#define BFX 7.
#define BFY 40.
#define HNF 11.
// ---- 底部云 ----
#define NSH 4
#define VC0 .36
#define VC1 .5
#define NW 16
#define WY0 .690
#define WY1 .150
#define WP0 .05
#define WP1 .55
#define WH .010
#define WA_ .95
#define MWA .35
#define MWB .10
#define MG .55
#define MB .65
#define MAN 2.2
#define MO .0
#define MED .14
#define MOP .93
#define MI .5
#define MT0 .1
#define MT1 1.1
#define NGR .25
#define NI .2
#define HUE 1.3
#define NY0 .938
#define MLT .35
#define NLN 1.1
#define MV .38
#define GC0 .1
#define GC1 .9
#define GP 1.1
#define GR0 .35
#define GA 1.5
#define MI2 .32
#define MV2 .75
#define NTR .06
#define NCW .36
#define NCP .46
#define NR0 .022
#define NR1 .070
#define NB3 .012
#define NFL .45
#define NUP .35
#define NSM 2e-4
#define NE0 .006
#define NE1 .012
#define NSK .05
#define NLT 12.
#define NYR .03
#define GSX 1.35
#define GSY 1.6
#define NG7 1.2
#define NSL .66
#define NSY .022
#define NSW .0040
#define GSS .53
// ---- 结尾火花 ----
#define SPT0 8.58
#define SPN 26
#define SPFX -.2
#define SPFY .05
#define SPV .25
#define SPI 1.1
#define TAU 6.2831853
// 曝光跟 //@exp 一致。开得高，让最亮处也不到后期泛光的门槛（.7）：光晕、柔边都按参考直接画，不靠后期
#define EXPO 10.5
// ---------------- 显示色 ↔ 线性 ----------------
vec3 acesI(vec3 y){y=clamp(y,0.,.995); vec3 a=2.51-2.43*y, b=.03-.59*y; return (-b+sqrt(b*b+.56*a*y))/(2.*a);}
float l601(vec3 c){return dot(c,vec3(.299,.587,.114));}
// 想在成片里看到的颜色 d（0–1）→ 交给后期的线性值：倒着扣掉后期的明暗偏色、gamma、ACES、曝光
vec3 toLin(vec3 d){float l=l601(d);
 d/=mix(vec3(1.),vec3(.92,1.,1.06),smoothstep(.5,0.,l)*.5)*mix(vec3(1.),vec3(1.06,1.,.92),smoothstep(.4,1.,l)*.4);
 return acesI(pow(clamp(d,0.,1.),vec3(2.2)))/EXPO;}
// 场景亮度 Y（跟参考量色时用的同一刻度）→ 成片亮度 0–1
float toL(float y){y=max(y*2.2,0.);return pow(clamp((y*(2.51*y+.03))/(y*(2.43*y+.59)+.14),0.,1.),1./2.2);}
// 瀑布调色：成片亮度 → 颜色。同样亮度下参考只沿一条轴变：金橙饱和（PS）↔ 灰褐（PG），u = 0 灰 … 1 饱和
const float PL[13]=float[13](22.,37.,52.,69.,88.,109.,131.,153.,176.,199.,220.,238.,250.);
const vec3 PS[13]=vec3[13](vec3(27,28,22),vec3(47,36,29),vec3(72,47,34),vec3(101,60,38),vec3(135,73,39),vec3(175,88,41),vec3(204,109,48),vec3(226,132,61),vec3(242,160,79),vec3(249,192,101),vec3(252,220,129),vec3(253,241,171),vec3(253,251,208));
const vec3 PG[13]=vec3[13](vec3(21,28,30),vec3(35,40,44),vec3(53,53,52),vec3(78,67,62),vec3(106,82,70),vec3(140,98,79),vec3(172,115,93),vec3(203,136,104),vec3(227,160,118),vec3(246,186,138),vec3(250,214,160),vec3(252,238,194),vec3(253,250,215));
vec3 pal(float L,float u){L*=255.; int j=0; for(int m=1;m<12;m++)if(L>PL[m])j=m; float g=clamp((L-PL[j])/(PL[j+1]-PL[j]),-1.,1.1);
 return clamp(mix(mix(PG[j],PS[j],u),mix(PG[j+1],PS[j+1],u),g),0.,254.)/255.;}
// ---------------- 噪声 ----------------
vec2 hg(vec2 p){vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.xx+q.yz)*q.zy)*2.-1.;}
float gn(vec2 x){vec2 i=floor(x),f=x-i,u=f*f*f*(f*(f*6.-15.)+10.);   // 梯度噪声，标准差约 .35
 return 1.4*mix(mix(dot(hg(i),f),dot(hg(i+vec2(1,0)),f-vec2(1,0)),u.x),mix(dot(hg(i+vec2(0,1)),f-vec2(0,1)),dot(hg(i+vec2(1,1)),f-vec2(1,1)),u.x),u.y);}
float h1(float x){return fract(sin(x*127.1+3.7)*43758.5453);}
const mat2 R2=mat2(.8,.6,-.6,.8);
// ---------------- 火云：盘面上的云（x = ln 半径, y = 盘面角度弧度）----------------
// 盘面有一点厚度，光线斜着穿过去：沿斜穿方向（gSl）把细纹平均掉，横着的边保持清楚 —— 参考里火舌的朝向、越往右越发毛都是这么来的
// 透镜再把它沿流向拉长：画面上半截成了丝束，下半截压回原样，就是一团团火舌、碎块
vec2 gSl;
vec2 wrp(vec2 p){return p+W1*vec2(gn(p*3.1+vec2(3.7,9.2)),gn(p*3.1+vec2(17.3,4.1)));}
// 盘面上的大布局：参考 11 个时刻换算到盘面坐标，重叠处对得上（误差 .17，本身起伏 1.3），说明它就是一张跟着盘面转的图。只取低频（每格 4° × .15）；细节全是噪声
// 行 = 角度 48°、52° … 132°，列 = ln 半径 LC。值 = ln 亮度
const float LC[19]=float[19](1.05,1.15,1.25,1.35,1.45,1.57,1.7,1.85,2.,2.15,2.3,2.45,2.62,2.8,3.,3.25,3.55,3.9,4.35);
const float LT[418]=float[418](
 .18,.01,-.05,-.09,-.17,-.24,-1.03,-1.32,-1.85,-2.16,-2.90,-2.73,-2.56,-2.57,-2.67,-2.79,-2.90,-2.98,-3.02,
 .18,.04,-.06,-.12,-.09,-.18,-1.29,-.94,-2.90,-2.97,-2.69,-2.14,-2.46,-2.48,-2.65,-2.80,-2.92,-3.01,-3.07,
 .16,.02,-.05,-.18,-.07,-.07,-1.43,-.48,-1.70,-2.95,-2.95,-2.35,-2.58,-2.22,-2.66,-2.84,-2.97,-3.09,-3.16,
 .20,0.,-.04,-.19,-.19,-.14,-.82,-1.21,-1.99,-2.18,-3.37,-3.16,-2.44,-2.88,-2.95,-2.91,-3.05,-3.22,-3.33,
 .16,-.01,-.05,-.11,-.34,-.31,-.78,-1.37,-2.62,-2.61,-2.76,-3.24,-2.84,-2.64,-2.96,-2.81,-3.10,-3.39,-3.62,
 .15,0.,-.03,-.09,-.33,-.53,-1.21,-1.44,-2.00,-2.06,-1.99,-2.84,-3.39,-3.14,-2.84,-2.98,-3.10,-3.62,-4.14,
 .14,.02,-.01,-.07,-.12,-.67,-.91,-1.30,-1.58,-1.73,-2.37,-2.64,-3.09,-2.98,-2.96,-2.98,-3.26,-3.81,-5.18,
 .12,.04,-.01,-.06,-.13,-.34,-.62,-1.16,-1.66,-1.93,-1.89,-2.66,-3.23,-3.00,-3.41,-3.61,-3.78,-4.25,-5.49,
 .13,.04,-.03,-.11,-.16,-.16,-.51,-1.07,-1.47,-2.15,-1.78,-2.35,-2.84,-2.99,-2.81,-3.85,-4.40,-4.67,-5.44,
 .15,.01,-.10,-.30,-.62,-.91,-.75,-.75,-1.65,-2.05,-2.11,-2.22,-2.49,-2.94,-3.13,-3.43,-4.32,-5.10,-5.25,
 .13,-.01,-.13,-.45,-.93,-1.26,-.92,-.61,-1.26,-1.86,-2.42,-2.73,-2.61,-2.86,-3.21,-3.14,-4.39,-5.11,-5.46,
 .12,-.08,-.24,-.56,-1.06,-1.51,-1.54,-1.20,-1.25,-1.69,-2.11,-2.79,-3.06,-3.14,-2.98,-3.51,-3.81,-4.67,-5.52,
 .15,-.02,-.13,-.53,-1.15,-1.58,-1.99,-2.60,-2.23,-2.08,-2.03,-2.11,-3.14,-3.36,-3.00,-3.57,-3.36,-4.19,-5.05,
 .15,.06,.04,-.15,-.51,-1.22,-1.47,-2.00,-2.23,-1.40,-1.84,-2.38,-3.02,-3.21,-2.95,-3.43,-3.60,-3.78,-4.71,
 .17,.05,-.06,-.16,-.11,-.42,-1.27,-.94,-1.88,-1.40,-1.70,-2.61,-3.17,-3.52,-3.39,-3.38,-3.57,-3.64,-4.59,
 .17,.06,-.06,-.15,-.53,-.54,-.92,-1.51,-2.03,-1.90,-2.02,-2.36,-2.92,-3.42,-3.55,-3.39,-3.50,-3.71,-4.36,
 .16,.08,-.01,-.24,-1.09,-.85,-.93,-2.01,-2.03,-1.54,-2.49,-2.70,-2.43,-2.66,-2.80,-3.19,-3.50,-3.87,-4.43,
 .13,-.01,-.48,-.81,-1.33,-.82,-1.10,-2.52,-1.54,-1.86,-2.82,-3.21,-2.94,-2.87,-3.27,-3.42,-3.84,-3.87,-4.49,
 .10,-.40,-1.16,-.30,-.89,-1.05,-2.27,-2.49,-2.18,-2.25,-2.46,-2.90,-3.13,-3.26,-3.57,-3.80,-3.96,-3.98,-4.64,
 -.15,-.94,-.86,-.65,-1.13,-1.43,-1.41,-2.54,-1.96,-2.38,-2.56,-3.21,-2.90,-3.28,-3.89,-3.85,-4.32,-4.66,-4.94,
 -.19,-.61,-.99,-.41,-.59,-1.95,-2.62,-2.85,-2.49,-2.15,-2.38,-3.28,-2.97,-3.54,-4.09,-4.17,-4.79,-5.05,-5.45,
 -.39,-.59,-.77,-.74,-1.03,-1.76,-2.31,-2.55,-2.48,-2.41,-2.61,-3.02,-3.19,-3.57,-3.98,-4.28,-4.68,-4.98,-5.22);
float layL(vec2 q){int j=0; for(int m=1;m<18;m++)if(q.x>LC[m])j=m; float g=clamp((q.x-LC[j])/(LC[j+1]-LC[j]),0.,1.), v=clamp((degrees(q.y)-48.)/4.,0.,20.999); int i=int(v); v-=float(i); g=g*g*(3.-2.*g); v=v*v*(3.-2.*v); i=i*19+j;
 return mix(mix(LT[i],LT[i+1],g),mix(LT[i+19],LT[i+20],g),v);}
// 颜色布局（同样亮度下 0 = 灰褐，1 = 金橙），暗部、亮部各一张。行 = 56°、62° … 128°
const float HC[9]=float[9](1.2,1.5,1.8,2.1,2.45,2.8,3.2,3.7,4.3);
const float HD[117]=float[117](
 .21,.20,.17,.14,.40,.43,.43,.36,.34,
 .22,.21,.17,.05,.42,.47,.49,.32,.32,
 .25,.25,.25,.29,.53,.53,.48,.10,.29,
 .28,.29,.31,.35,.43,.80,.79,.64,.63,
 .30,.31,.34,.38,.44,.62,.81,.66,.70,
 .30,.32,.35,.40,.36,.59,.90,.63,.59,
 .30,.31,.34,.38,.24,.35,.77,.74,.51,
 .28,.29,.32,.37,.49,.23,.43,.76,.49,
 .24,.25,.27,.29,.34,.16,.32,.56,.58,
 .21,.21,.21,.20,.19,.05,.52,.46,.35,
 .17,.16,.15,.12,.05,.21,.19,.32,.09,
 .13,.12,.09,.14,.23,.32,.10,.21,.01,
 .11,.09,.05,.12,.24,.41,.26,.17,.07);
const float HB[117]=float[117](
 .41,.32,.46,.40,.33,.41,.31,.19,.15,
 .49,.52,.62,.57,.49,.60,.35,.11,.10,
 .56,.65,.66,.78,.71,.56,.29,-.19,.05,
 .52,.67,.65,.84,.74,.75,.82,.21,.24,
 .35,.27,.66,.81,.88,.83,.92,.57,.47,
 .25,.25,.55,.79,.71,.82,.96,.69,.60,
 .34,.09,.55,.72,.54,.64,.76,.68,.63,
 .29,.11,.23,.58,.57,.46,.71,.67,.60,
 .22,.10,.40,.54,.63,.30,.51,.51,.51,
 .25,.29,.24,.43,.52,.40,.52,.45,.44,
 .10,.17,.09,.20,.27,.49,.41,.33,.36,
 .30,.28,.29,.26,.57,.45,.18,.29,.32,
 .43,.37,.23,.63,.59,.47,.31,.30,.31);
vec2 layH(vec2 q){int j=0; for(int m=1;m<8;m++)if(q.x>HC[m])j=m; float g=clamp((q.x-HC[j])/(HC[j+1]-HC[j]),0.,1.), v=clamp((degrees(q.y)-56.)/6.,0.,11.999); int i=int(v); v-=float(i); g=g*g*(3.-2.*g); v=v*v*(3.-2.*v); i=i*9+j;
 return mix(mix(vec2(HD[i],HB[i]),vec2(HD[i+1],HB[i+1]),g),mix(vec2(HD[i+9],HB[i+9]),vec2(HD[i+10],HB[i+10]),g),v);}
float tab9(float x,float v[9]){const float KL[9]=float[9](1.1,1.386,1.609,1.84,2.303,2.741,3.258,3.912,4.787);
 int j=0; for(int m=1;m<8;m++)if(x>KL[m])j=m; float g=clamp((x-KL[j])/(KL[j+1]-KL[j]),0.,1.3); return mix(v[j],v[j+1],g);}
const float KS[9]=float[9](.07,.22,.44,.48,.50,.38,.31,.28,.22);   // 细节的强弱随半径（ln 值的标准差，参考减掉大布局后量的）
// 一层火云 = 大团（大布局被分形地扯碎、压成几个台阶：团边清楚、里面平）+ 火苗（细、斜着拉长、边上出絮，有的地方密有的地方疏）
const float CS=cos(STD), SN=sin(STD);
#define KT (KT0+(KT1-KT0)*smoothstep(2.5,8.,ut))   // 参考前几秒明暗对比强，后面变弱
float cloudV(vec2 p,float nf){
 vec2 q=wrp(p), d=vec2(0.); float f=DF,a=DA; for(int i=0;i<3;i++){ float k=clamp(nf-float(i),0.,1.); if(k<=0.)break; d+=a*k*vec2(gn(q*f+vec2(31.2,7.7)+9.*float(i)),gn(q*f+vec2(5.1,53.9)+9.*float(i))); a*=DG; f*=2.17; }
 q+=d; float s=gn(q*CF1+vec2(13.1,7.7))+CGA*gn(q*CF1*2.13+vec2(26.2,15.4)), lm=1.-LMS*exp(-.5*(pow((p.x-1.55)/.26,2.)+pow((degrees(p.y)-94.)/6.5,2.))), ks=KT*tab9(p.x,KS)*lm*(1.+IZK*smoothstep(1.75,1.3,p.x)*smoothstep(1.78,2.02,p.y));   // 左下那团粉褐色的软烟：里面平滑
 float ou=smoothstep(2.2,3.1,p.x), V=layL(p+LW1*(q-p))+ks*(TA*(1.+TAO*ou)*s*2.4+BRK*ou*smoothstep(3.4,6.,ut)*clamp(nf-1.7,0.,1.)*2.4*gn(q*vec2(BFX,BFY)+vec2(3.,71.))), z=V/PST, g=floor(z), r=z-g; V=mix(V,PST*(g+smoothstep(.5-PW,.5+PW,r)),PMX*lm)+RIM*lm*exp(-pow((r-.66)/.085,2.))*smoothstep(-3.6,-2.2,V)-LMD*(1.-lm)/LMS;   // 团边上一道细亮边；左下那团烟再暗一点

 float al=CS*q.x+SN*q.y, ac=-SN*q.x+CS*q.y;                                                  // 羽化：沿一个方向被拉出长短不一的絮（错开量横向变得快）
 al+=WF*(gn(vec2(ac*WFA,al*WFL)+vec2(7.,3.))+.5*gn(vec2(ac*WFA*2.3,al*WFL*2.)+vec2(1.,77.))*clamp(nf-1.5,0.,1.));
 vec2 x=vec2(al,ac*STA); s=0.; a=1.; f=CF2; float v=0.;
 for(int i=0;i<COC;i++){ float k=clamp(nf-log(CF2*STA/CF1)/log(2.13)+.4-float(i),0.,1.); float n=gn(x*f+vec2(13.1,7.7)*float(i)); n=mix(n,abs(n)*1.5-.42,BIL); s+=a*k*n; v+=a*a*.125; a*=CGB; f*=2.13; x+=vec2(.017,-.011); }
 s/=sqrt(v); return V+ks*FA*(smoothstep(-FW,FW,s)*2.-1.+FL*s)*exp(ENV*gn(q*5.3+vec2(41.,17.)));}
// 沿光线斜穿的方向（sl）和快门里扫过的方向（mb）一起平均
float fireV(vec2 p,vec2 mb,vec2 sl,float nf){ int n=uR.y>1080.5?4*NT:NT; float c=0.; for(int i=0;i<n;i++){ float a=(float(i)+.5)/float(n)-.5,   /* 4K：取样密 4 倍，不然一道道细平行线 */ b=fract(float(i)*.618034+.3)-.5; c+=cloudV(p+sl*a+mb*b,nf); } return c/float(n); }
// ---------------- 机位（第1版起按参考逐帧拟合，没动）----------------
#define CF 3.
#define CANA 1.5
#define CD 9.
void camK3(float t,out vec3 ro,out mat3 C){
 float e=radians(mix(2.5,1.2,smoothstep(.5,9.5,t))); ro=CD*vec3(0.,sin(e),-cos(e));
 vec2 sk=vec2(n3(vec3(t*1.3,0.,0.)),n3(vec3(0.,t*1.1,7.)))-.5;   // 轻微机舱晃动
 float yaw=radians(((-.00326*t-.01172)*t+.97997)*t+22.534+sk.x*.08), pit=-e+radians((.01069*t+.35663)*t-.54561+sk.y*.08);
 vec3 fw=vec3(sin(yaw)*cos(pit),sin(pit),cos(yaw)*cos(pit));
 C=cam(ro,ro+fw,radians(-3.-1.5*(1.-smoothstep(0.,4.,t))));
 float ra=radians(-.8*smoothstep(3.5,6.5,t)-.75*smoothstep(7.,8.6,t)); vec3 k=-normalize(ro); float cr=cos(ra),sr=sin(ra);
 for(int i=0;i<3;i++){vec3 v=C[i]; C[i]=v*cr+cross(k,v)*sr+k*dot(k,v)*(1.-cr);}
}
// 光线在弯曲时空里走（史瓦西，rs=1），找它第一次穿过盘面的点：x = ln 半径, y = 方位。z：1=打到盘面 0=飞走 -1=掉进黑洞
vec3 diskHit(vec3 p,vec3 v){
 vec3 hv=cross(p,v); float h2=dot(hv,hv);
 for(int i=0;i<900;i++){
  float r=length(p); if(r<1.02)return vec3(0.,0.,-1.);
  float dt=min(clamp(.045*r*(r-.8),.008,2.5),.04+abs(p.y)*.45);
  v-=.75*h2*p/(r*r*r*r*r)*dt; vec3 pn=p+v*dt; float rn=length(pn); v-=.75*h2*pn/(rn*rn*rn*rn*rn)*dt;
  if(p.y*pn.y<0.){vec3 q=p+(pn-p)*(p.y/(p.y-pn.y)); float R=length(q.xz); vec2 er=q.xz/R; gSl=vec2(dot(v.xz,er),dot(v.xz,vec2(-er.y,er.x)))/max(abs(v.y),.004); return vec3(log(R),atan(q.z,q.x),1.);}
  p=pn; if(rn>400.&&dot(p,v)>0.)break; }
 return vec3(6.,v.y/length(v),0.);}                                                          // 没打到盘面：y = 飞出去的仰角（正好擦着盘面外缘 = 0）
// ---------------- 瀑布 ----------------
#define SHUT (1./48.)
float phiT(float t){return radians((((.001777*t+.002121)*t-.312545)*t+6.538912)*t);}   // 盘面整体转过的角度：约 5°/秒，跟半径无关（参考逐帧量出来反算的）；画面上越冲越快是透镜越拉越长
float omT(float t){return radians(((.0071079*t+.0063633)*t-.625090)*t+6.538912);}
#define WHTA 2.4
#define SKY (vec3(12.5,18.,15.)/255.)
// 盘面外缘外面那层发蓝的淡烟（3 秒前几乎没有，6 秒后最明显）：从盘面外圈连续地淡到天空，带几道顺着瀑布的纹
vec3 smk(vec3 h,vec2 P,float t){ float w=1./(1.+exp(((h.z>.5?-exp(-h.x):max(h.y,0.)-(uR.y>1080.5?.0025:0.))-.005)/.004)), a=dot(P,vec2(.79,-.62)), b=dot(P,vec2(.62,.79));
 return vec3(17.,16.,22.)/255.*w*(.12+.88*smoothstep(3.2,6.6,t))*(1.-.15*smoothstep(7.2,8.,t))*max(1.+.55*gn(vec2(a/46.,b/190.-t*.9))+.4*gn(vec2(a/19.,b/120.-t*1.4)),0.);}
vec3 fall(vec3 h,vec2 dx,vec2 dy,float t,vec3 sky){
 // 快门内每个像素在盘面坐标里扫过的向量 = 盘面转动 + 镜头推近
 vec2 vc=vec2(mix(-39.,-5.,smoothstep(0.,8.,t)),mix(18.,62.,smoothstep(0.,6.5,t)))/1280.*uR.x;   // 镜头带来的漂移（像素/秒，右、下为正）
 vec2 mb=(vec2(0.,omT(t))-dx*vc.x+dy*vc.y)*SHUT;
 float fw=max(length(dx),length(dy))*.55, nf=1.+log(.5/max(fw*CF1,1e-5))/log(2.13), lr=h.x, pd=degrees(h.y);
 float wh=WHTA*(1.-smoothstep(24.,42.,pd))+3.*(1.-smoothstep(13.,27.,pd)), ks=1.-.6*smoothstep(27.,14.,pd);   // 最下面：盘面近端，一片奶白
 float asp=dot(vec4(dx,dy),vec4(dx,dy))/max(abs(dx.x*dy.y-dx.y*dy.x),1e-9); nf-=OA*log2(max(asp/9.,1.));       // 透镜把盘面拉长了多少倍（上半截 20–40，下半截 5–12）：拉得越长细纹越少
 vec2 sl=gSl*SLH; sl*=min(1.,SLM/max(length(sl),1e-5));
 vec2 q=vec2(lr,h.y+phiT(t)); float V=fireV(q,mb,sl,nf-1.6*smoothstep(3.2,4.,lr)-IZN*smoothstep(1.6,1.25,lr)), m=layL(q);
 V-=m; V=m+.06+(V<0.?-.95*(1.-exp(V/.95)):V)+.6*smoothstep(-.62,0.,m);   // 暗处别黑死；奶白的内圈推到全白
 float L=toL(exp(mix(m,V,ks)+wh)); vec2 hh=layH(q+.04*vec2(gn(q*9.),gn(q*9.+vec2(27.,9.))));
 vec2 x=wrp(q); x=vec2(CS*x.x+SN*x.y,(-SN*x.x+CS*x.y)*STA);
 float u=mix(hh.x,hh.y,smoothstep(.30,.45,L))+HN1*gn(q*vec2(7.,6.)+vec2(91.,27.))+HN2*gn(x*HNF+vec2(5.,83.))+HN3*(V-m)+HBO*smoothstep(.35,.6,L)*(1.+smoothstep(5.,8.,t));   // 每条火苗自己的颜色也有差别
 vec3 D=pal(L,clamp(u,-.15,1.15));
 return mix(D,sky,smoothstep(SK0,SK1,lr+.5*gn(q*vec2(3.,9.)+vec2(7.,41.))));}                 // 最外面化进天空：一层发蓝的淡烟
// ---------------- 黑影：蛋形轮廓 ----------------
// 参考 11 个时刻的右沿、下沿拟合：从 (−40, 200+12t) 往外量的半径，每 15° 一个点，随时间三次多项式；误差平均 1.6 像素@1320。左下被光盖住的一段顺势延下去
const float EG[52]=float[52](
 600.9,566.9,538.1,514.4,494.9,480.4,471.0,444.1,369.5,285.6,234.4,207.8,202.2,
 -82.3,-184.9,-261.3,-311.7,-336.5,-337.5,-313.4,-251.6,-159.8,-75.0,-10.3,30.1,47.0,
 -6.6,7.6,18.9,27.2,31.9,29.8,18.7,9.7,13.2,9.6,-5.4,-24.2,-43.7,
 -6.4,16.0,35.2,51.3,63.8,69.4,62.3,45.7,33.1,16.1,-4.3,-16.5,-17.4);
float egR(float th,float s){ float u=clamp((th+90.)/15.,0.,12.), i=clamp(floor(u),1.,10.), f=u-i; int j=int(i); vec4 v; for(int k=0;k<4;k++){int m=j-1+k; v[k]=EG[m]+s*(EG[13+m]+s*(EG[26+m]+s*EG[39+m]));}
 return .5*dot(v,vec4(-f+2.*f*f-f*f*f,2.-5.*f*f+3.*f*f*f,f+4.*f*f-3.*f*f*f,f*f*f-f*f));}
float egg(vec2 P,float t){   // P：1320×726 像素坐标；返回到轮廓的距离（外为正）。中心在画外左边，画面里没有奇点
 vec2 e=P-vec2(-40.,200.+12.*t); float th=degrees(atan(e.y,e.x)), s=t/8., r=egR(th,s), g=(egR(th+2.,s)-egR(th-2.,s))/radians(4.)/r; return (length(e)-r)/sqrt(1.+g*g);}
vec3 shadowCol(vec2 P,float d,float t){   // 里面：青灰，越往里越暗；边上一圈暖色柔光；左下是从画外漫进来的一片光（斜着化开，没有团）。数都是按参考逐点量的
 float e=smoothstep(6.6,8.,t), am=mix(mix(.62,1.,smoothstep(1.4,3.4,t)),.62,e);
 vec3 c=mix(vec3(10,41,49),vec3(8,34,38),e)+am*vec3(70,58,52)*exp(min(d,0.)/mix(125.,90.,e));
 vec2 h=(P-vec2(mix(250.,110.,smoothstep(0.,4.,t)),0.))/vec2(62.,85.); c+=vec3(22,24,31)*exp(-dot(h,h))*exp(-pow((t-1.8)/1.9,2.));      // 上面一小片淡蓝反光
 c=mix(c,vec3(168,145,114),exp(min(d,0.)/11.));                                                       // 暖色柔边
 float dl=266.1+(35.48-1.7614*t)*t+.0414*pow(max(P.x,0.),1.6)+.0024*pow(max(P.x-70.,0.),2.)-P.y, G=1./(1.+exp((dl-26.)/(dl<26.?24.:33.)));
 c+=vec3(225.*pow(G,.93),186.*G,143.*pow(G,.92))+vec3(22,24,23)*exp(-dl*dl/16200.);
 return min(c,mix(vec3(252,236,205),vec3(253,249,214),smoothstep(.75,.97,G)))/255.;}
// ---------------- 底部云 ----------------
// ---------------- 底部云 ----------------
// 从远到近四种东西，各自只有一个速度（流速 = VW·S，参考逐行量的：y=.74 约 −450，y=.90 约 −780，近处青黑云 −1100…−1300 像素/秒@1280）：
//   白带下面的细云丝（顶边清楚、底边化开）→ 半透明的橙色薄层 → 一团团压扁的暗云 → 2.2 秒起从右边进来的青黑色近云
// 先算「浓淡」C（0 = 云缝里透出来的光，1 = 最厚的暗云），再按参考逐行、逐时的 7/50/93 百分位换成亮度，最后上色
#define YH .51
#define VW 2.78
#define BLW .058
// 云的调色表：成片亮度 → 颜色（参考底部云按亮度分档的平均色，开头偏金橙，2 秒后偏粉褐、暗处转青黑）
const float QL[14]=float[14](19.,28.,37.,48.,61.,76.,93.,112.,133.,156.,180.,203.,223.,249.);
const vec3 QE[14]=vec3[14](vec3(24,20,15),vec3(34,27,20),vec3(50,36,24),vec3(68,43,29),vec3(86,53,35),vec3(111,65,39),vec3(142,76,43),vec3(176,90,47),vec3(204,110,60),vec3(226,135,77),vec3(241,165,105),vec3(247,194,140),vec3(252,220,174),vec3(253,250,212));
const vec3 QN[14]=vec3[14](vec3(16,23,21),vec3(24,30,27),vec3(34,37,34),vec3(50,47,41),vec3(74,57,43),vec3(101,68,46),vec3(129,81,53),vec3(158,96,63),vec3(188,116,76),vec3(212,139,93),vec3(234,165,113),vec3(249,194,140),vec3(252,220,170),vec3(253,251,213));
vec3 qal(float L,float la){L=clamp(L,12.,252.); int j=0; for(int m=1;m<13;m++)if(L>QL[m])j=m; float g=clamp((L-QL[j])/(QL[j+1]-QL[j]),-1.,1.2);
 return clamp(mix(mix(QE[j],QN[j],la),mix(QE[j+1],QN[j+1],la),g),0.,253.)/255.;}
// 浓淡 → 亮度：行 .66–.98（每 .04），时间 0–8 秒（每 1.6 秒）
const float DL[162]=float[162](
 236.,226.,198.,211.,181.,122.,86.,66.,44.,
 233.,227.,188.,183.,158.,90.,63.,55.,45.,
 242.,215.,209.,153.,90.,54.,34.,27.,25.,
 241.,227.,217.,139.,72.,32.,28.,29.,28.,
 240.,240.,219.,133.,73.,45.,30.,28.,30.,
 239.,239.,227.,127.,65.,39.,37.,38.,41.,
 243.,238.,227.,230.,221.,201.,126.,89.,71.,
 245.,239.,231.,219.,222.,192.,107.,82.,68.,
 247.,242.,232.,209.,169.,123.,76.,47.,40.,
 247.,245.,234.,218.,121.,78.,47.,41.,39.,
 245.,246.,239.,217.,107.,86.,55.,45.,41.,
 244.,245.,243.,214.,95.,74.,51.,58.,55.,
 248.,245.,237.,242.,242.,234.,190.,120.,90.,
 248.,246.,239.,237.,238.,235.,182.,120.,92.,
 248.,248.,242.,236.,220.,206.,166.,101.,75.,
 248.,248.,245.,238.,202.,124.,110.,80.,58.,
 248.,248.,247.,240.,169.,127.,117.,74.,65.,
 248.,248.,248.,240.,168.,113.,117.,97.,87.);
float rowL(float y,float tw,float C){ float a=clamp((y-.66)/.04,0.,7.999), b=clamp(tw/1.6,0.,4.999); int i=int(a),j=int(b); float u=a-float(i),v=b-float(j); vec3 r;
 for(int p=0;p<3;p++){int k=p*54+j*9+i; r[p]=mix(mix(DL[k],DL[k+1],u),mix(DL[k+9],DL[k+10],u),v);}
 return C<.5?mix(r.z,r.y,C*2.):mix(r.y,r.x,C*2.-1.);}
// 暗云的浓度：先扭一扭，越细的起伏越横（快门拖的）
float mass(vec2 p,float py){
 p+=MWA*vec2(gn(p*.9+vec2(3.1,7.7)),.5*gn(p*.9+vec2(9.2,1.3))); p+=MWB*vec2(gn(p*2.9+5.),.6*gn(p*2.9+vec2(1.,8.)));
 float v=gn(p*vec2(.8,1.)),a=MG; v+=a*gn(p*vec2(1.9,2.6)+11.3); a*=MG; float c=gn(p*vec2(3.9,5.6)+27.1); v+=a*mix(c,abs(c)*2.2-.6,MB); a*=MG;
 v+=a*gn(p*vec2(6.4,13.)+3.3)*clamp(1.8-13.*py*3.,0.,1.); a*=MG; v+=a*gn(p*vec2(7.,31.)+9.)*clamp(1.8-31.*py*3.,0.,1.); return v;}
// 云身上横着拖开的斑驳：一块块橙的、褐的
float mott(vec2 p,float py){ p+=.16*vec2(gn(p*1.7+vec2(4.,1.)),.5*gn(p*1.7+vec2(2.,9.)));
 return gn(p*vec2(1.3,2.6))+.95*gn(p*vec2(2.7,6.3)+7.7)+.55*gn(p*vec2(4.9,14.)+3.1)*clamp(1.8-14.*py*3.,0.,1.)+.35*gn(p*vec2(6.8,31.)+5.9)*clamp(1.8-31.*py*3.,0.,1.);}
// 暗云：顶边行、边的起伏、浓（顶边）、淡（往下透光处）
#define NM 7
const float MS[28]=float[28](
 .797,.016,.55,-.1,
 .818,.022,.70,-.1,
 .842,.028,.80,-.1,
 .868,.032,.85,-.1,
 .898,.034,.85,.0,
 .932,.036,.85,.1,
 .968,.036,.85,.2);
// 近云：平的云底上堆着大小不一的圆云头，表面一团团鼓包，再被横着扯碎。返回到云边的深度（画面高的比例，里面为正）
float bankD(float Z,float yr,float S,float Y,float o,float rk){
 Z+=NTR*gn(vec2(Z*1.1+o,yr*21.));
 float W=NCW*.55*rk/S,c=floor(Z/W),d=yr-Y+.014*gn(vec2(Z*.6+o,o));
 for(int i=-2;i<3;i++){ float k=c+float(i); if(h1(k*1.71+o*3.3)+1.1*gn(vec2(k*.2+o,o*1.9))<NCP)continue;
  float r=rk*mix(NR0,NR1,h1(k*3.13+o)); vec2 e=vec2((Z-(k+.5+.7*(h1(k*5.3+o)-.5))*W)*S*NFL,yr-Y+NUP*r*h1(k*7.7+o)), f=vec2(d,r-length(e)); d=.5*(f.x+f.y+sqrt((f.x-f.y)*(f.x-f.y)+NSM)); }
 vec2 q=vec2(Z*S,yr); return d+NB3*(abs(gn(q*vec2(13.,17.)+o))*2.-.45+.5*(abs(gn(q*vec2(29.,37.)-o))*2.-.45));}
float gG,gN,gS;   // 透光、近云占多少、近云里的亮缝
float dens(float xh,float y,float yr,float t,float px){   // yr：没倾斜的行，近云用
 float s=max(y-YH,.12), X=xh/s+VW*t;
 // 薄层：整片的橙纱，带横纹
 vec2 p=vec2(X*.7,3.2/s); p+=.3*vec2(gn(p*1.1+3.),gn(p*1.1+vec2(9.,1.)));
 float C=VC0+VC1*(gn(p)+.5*gn(p*vec2(1.7,2.6)+17.)+.3*gn(p*vec2(2.9,6.1)+5.));
 // 细云丝：每条顶边清楚，往下化开，两头收尖
 for(int k=0;k<NW;k++){ float f=float(k), Y=WY0+WY1*(f+.5*h1(f*3.3))/float(NW), S=Y-YH, o=f*5.17+1.3; float Z=xh/S+VW*t;
  if(y<Y-.012||y>Y+.045)continue;
  float pr=smoothstep(WP0,WP1,gn(vec2(Z*.62+o,o*1.7))+.45*gn(vec2(Z*1.7-o,o*2.3))), h=WH*(.4+.9*pr)*mix(.6,1.5,h1(f*7.7+floor(Z*.3)));  if(pr<=0.)continue;
  float d=y-(Y+.010*gn(vec2(Z*.8+o,3.1+o))+.0035*gn(vec2(Z*3.1-o,9.+o)));
  C+=WA_*pr*smoothstep(-.0036,.0030,d)*exp(-max(d,0.)/h)*(1.+.6*gn(vec2(Z*3.3+o,d*210.)))*(1.-.5*clamp(C,0.,1.4)); }
 // 暗云
 float lt=smoothstep(1.6,3.2,t+.6*xh);
 for(int k=0;k<NM;k++){ int i=k*4; float Y=MS[i],H=MS[i+1],S=Y-YH; if(y<Y-2.2*H)continue; float Z=xh/S+VW*t,o=float(k)*9.17+2.3,v=(y-Y)/S*MAN;
  float m=mass(vec2(Z+o*1.7,v+o),MAN/S*px), D=m+(y-Y)/H*.55+MO, a=smoothstep(-MED,MED*1.6+.25*lt,D); if(a<=0.)continue;
  float g=smoothstep(-.35,.35,gn(vec2(Z*.75-o,o*1.3+v*.6)));
  C=mix(C,mix(MS[i+2],mix(MS[i+2]-.1,MS[i+3],g),smoothstep(MT0,MT1,(y-Y)/H*.55+.5*m))+mix(MI,MI2,lt)*mott(vec2(Z-o*2.1,v+o*3.),MAN/S*px)+mix(MV,MV2,lt)*(gn(vec2(Z*.62+o*2.7,v*.45+o))+.6*gn(vec2(Z*1.5-o,v*.9+o*3.))),a*MOP); }
 C-=MLT*smoothstep(.83,.90,yr)*smoothstep(1.6,3.,t+.6*xh);   // 近云来了以后，它后面这些云要亮一点，近云才衬得出来
 // 云缝透光：隔一段一团，贴在近云上沿后面
 gN=0.; gG=0.; gS=0.; { float S=GSS,Z=xh/S+VW*t; float c=floor(Z/GP); for(int i=-1;i<2;i++){ float k=c+float(i), r=h1(k*3.7+.9); if(r<GR0)continue; vec2 e=vec2((Z-(k+.2+.6*h1(k*1.9+4.))*GP)/(GSX*.365/GSS*mix(.16,.34,h1(k*6.1))),(yr-.886+NYR*.9*smoothstep(3.8,5.2,t))/(GSY*mix(.016,.030,h1(k*4.3)))); gG+=GA*(.5+.5*r)*exp(-dot(e,e))*max(1.+.9*gn(vec2(Z*3.1,yr*46.))+.6*gn(vec2(Z*7.,yr*110.)),0.); } gG*=smoothstep(2.4,3.6,t); }
 // 近云：不跟着倾斜
 for(int k=0;k<3;k++){ float f=float(k),S=.55+.05*f,o=f*4.7+1.9,Z=xh/S+VW*t, en=Z-(.889/S+VW*(2.1+.15*f)); if(en<-.2)continue;
  float D=bankD(Z,yr,S,NY0-NYR*smoothstep(3.8,5.2,t)+.036*f+.12*smoothstep(.6,-.2,en)+NSK*smoothstep(20.6,21.4,Z),o,1.), a=smoothstep(-NE0,NE1+.03*smoothstep(.0,.5,gn(vec2(Z*.9-o,o*3.3))),D); if(a<=0.)continue;
  float l7=smoothstep(6.8,7.4,t+.3*xh), ln=smoothstep(.1-.35*l7,.5-.35*l7,gn(vec2(Z*.55-o,o*2.1+yr*3.)));   // 有的地方底下透出几道光
  C=mix(C,(k==0?1.:.92)-NGR*(1.+NG7*l7)*smoothstep(.01,.08,D)-NLN*ln*smoothstep(.030,.055,D)*(.7+1.1*gn(vec2(Z*1.3+o,yr*85.)))+NI*mott(vec2(Z*.8+o*3.1,yr/S*MAN+o),MAN/S*px),a*(k==0?.97:.8)); gG*=1.-a; gN=mix(gN,1.,a); gS*=1.-a;
  if(k<2){ float e=(yr-(NY0-NYR*smoothstep(3.8,5.2,t)+.036*f+NSY+.011*gn(vec2(Z*1.1-o,5.))+.004*gn(vec2(Z*3.7+o,2.))))/(NSW*(1.+.8*gn(vec2(Z*2.3+o,8.))+.5*gn(vec2(Z*7.+o,3.)))); gS+=a*NSL*smoothstep(6.3,6.9,t+.3*xh)*smoothstep(-.08,.60,gn(vec2(Z*.95+o*3.7,o))+.35*gn(vec2(Z*4.1+o,o)))*max(.75+.7*gn(vec2(Z*6.3-o,yr*70.)),0.)*(exp(-e*e)+.30*exp(-e*e/14.)); } }
 return C;}
// 7.8 秒起贴着镜头掠过去的黑云：先一块平顶的，顶上几缕横着扯碎的烟，隔一道缝，后面又是一排云头。返回遮住多少
#define FS 2.
float flyby(float xh,float yr,float t){ float Z=xh/FS+VW*t, u=Z+.30*(yr-.9); if(u<22.)return 0.;
 vec2 q=vec2(Z*FS,yr); float w=gn(q*vec2(3.1,23.))+.7*gn(q*vec2(6.,53.)+7.), n=gn(q*vec2(4.,9.))+.5*gn(q*vec2(9.,27.));
 float d=min(min((u-22.206)*FS*.7,(22.545-u)*FS*.7)+.040*w,yr-.806+.10*(u-22.2)+.020*n+.010*w), a=smoothstep(-.005,.014,d);
 float m=1.-abs(Z-22.485)/.135-max(.812-yr,0.)/.095; a=max(a,smoothstep(.10,.50,m+.75*w)*smoothstep(-.1,.25,m)*smoothstep(.83,.81,yr));   // 顶上一团烟，横着扯碎
 float b=bankD(Z,yr,FS,.900-.072*smoothstep(-.05,.45,gn(vec2(Z*4.1,5.)))-.042*smoothstep(-.1,.4,gn(vec2(Z*9.7,2.)))+.016*n,31.7,1.5)+min((u-22.66)*FS*.5,0.)+.02*w; return max(a,smoothstep(-.006,.018,b)*smoothstep(22.5,22.62,u));}
vec3 deck(vec2 q,float t){   // q：画面坐标 0–1，y 从上往下
 float la=smoothstep(1.,2.8,t), tl=.045*smoothstep(.3,1.6,t)*(1.-.75*smoothstep(5.2,6.6,t));
 float xh=(q.x-.5)*uR.x/uR.y, y=q.y+tl*xh, px=1./uR.y, s=max(y-YH,.12), L=0.;
 float G=0.,N=0.,SL=0.; for(int i=0;i<NSH;i++){ float f=(float(i)+.5)/float(NSH)-.5, C=dens(xh+f*BLW*s,y,q.y,t,px); L+=rowL(y,t+clamp(xh/(s*VW),-1.4,1.4),clamp(C,-.4,1.3)); G+=gG*smoothstep(GC1,GC0,C); N+=gN; SL+=gS; }
 L/=float(NSH); G=1.-exp(-1.2*G/float(NSH)); L=mix(L,max(L,138.+78.*G),min(G*1.25,1.));
 float F=0.; if(t>7.6){ for(int i=0;i<12;i++)F+=flyby(xh+((float(i)+.5)/12.-.5)*BLW*FS,q.y,t); F/=12.; }
 L+=NLT*(1.-.8*smoothstep(5.2,6.4,t))*N/float(NSH)*smoothstep(75.,35.,L);                                                // 近云不要死黑
 vec3 c=qal(L,la); c=mix(c,mix(vec3(212,108,60),vec3(253,176,104),smoothstep(.3,.85,G))/255.,.8*min(G*1.25,1.)*smoothstep(240.,195.,L));   // 云缝里的橙光：中间亮、边上暗红
 c*=mix(vec3(1.),vec3(.87,1.02,1.11),N/float(NSH)*smoothstep(70.,36.,L));   // 近云偏青
 c=mix(c,vec3(240,170,142)/255.,min(SL/float(NSH),1.));                                                          // 近云之间透光的细缝
 float X=xh/s+VW*t, hu=1.7*gn(vec2(X*.42+3.,2.1/s)), pk=smoothstep(.1,.8,hu+.7*smoothstep(.8,1.6,t)*smoothstep(4.4,3.,t)-.25*smoothstep(4.,5.,t)), gd=smoothstep(0.,.8,-hu);
 c+=HUE*smoothstep(232.,200.,L)*(pk*smoothstep(130.,185.,L)*vec3(0.,-.016,.036)+gd*smoothstep(140.,190.,L)*vec3(.006,.016,-.07)+smoothstep(60.,110.,L)*smoothstep(190.,140.,L)*vec3(.02,-.012,-.012)*(1.-la));   // 有的地方偏粉，有的偏金
 // 左边过曝的光漫过来：暗云蒙一层青灰，靠近白带的地方发奶白（按参考左边几列量的）
 float gx=q.x*1320., ga=smoothstep(2.6,3.8,t), lt=smoothstep(4.6,8.2,t), g1=ga*mix(.36,.46,lt)*exp(-gx/mix(165.,190.,lt))*smoothstep(.80,.88,q.y)*(1.-.35*smoothstep(.93,.99,q.y)*(1.-lt));
 float g2=ga*exp(-gx*gx/mix(5200.,15000.,lt))*exp(-max(q.y-.855,0.)/mix(.036,.055,lt));
 c=mix(c,vec3(dot(c,vec3(.3,.5,.2)))*vec3(.93,1.05,1.02),clamp(g1*2.2,0.,.8)*smoothstep(170.,110.,L)); c+=(1.-c)*g1*vec3(.95,1.02,.95); c=mix(c,mix(vec3(253,252,217),vec3(253,236,197),smoothstep(.72,.84,q.y))/255.,g2);
 if(F>0.){ vec3 k=vec3(11,20,21)/255.; k+=(1.-k)*.15*exp(-gx/170.)*vec3(.35,1.,1.05); k=mix(k,mix(vec3(252,240,206),vec3(118,146,130),smoothstep(.76,.93,q.y))/255.,exp(-gx*gx/mix(16000.,9000.,smoothstep(.78,.95,q.y)))); c=mix(c,k,F); }
 return c;}
// ---------------- 右边的镜头光斑：一圈很淡的暗洋红，里面微微发紫，中心一点淡粉（位置、颜色都是按参考量的）----------------
vec3 flare(vec2 P,float t){
 float a=smoothstep(1.6,3.,t)*mix(1.2,.58,smoothstep(3.4,7.8,t)); vec2 e=P-vec2(1322.,290.6+(.6*t-18.3)*t); float r=length(e/vec2(86.,98.)), k=(r-1.)*90.;
 vec3 F=a*(vec3(50,12,14)*exp(-k*k/170.)+mix(vec3(20,10,16),vec3(13,5,20),smoothstep(3.6,5.5,t))*smoothstep(2.,-14.,k)*(.45+.55*exp((k+14.)/22.)))+mix(1.,.85,smoothstep(5.,8.,t))*smoothstep(1.6,3.,t)*vec3(68,30,52)*exp(-dot(e,e)/380.);
 return toLin(SKY+F/255.)-toLin(SKY);}
// ---------------- 结尾碎屑火花（参考 8.6 秒起：右上两道蓝白短线往右上飞、瀑布中间一道橙红短线带亮头、左边一个白色短划、下面云海上一片小白点）----------------
vec3 sparkSeg(vec2 uv,vec2 p,vec2 d,float len,float w,vec3 c,float I){
 float px=1./1080.;   // 按 1080 行算粗细，4K 时碎屑不会变细
 vec2 ab=d*len; float h=clamp(dot(uv-p,ab)/max(dot(ab,ab),1e-10),0.,1.);
 float dd=length(uv-p-ab*h)/px, dh=length(uv-p-ab)/px;
 return c*I*(exp(-dd*dd/(w*w))*(.35+.65*h)+.7*exp(-dh*dh/(w*w*2.5)));   // 尾巴淡、头亮
}
vec3 sparks(vec2 uv,float t){
 float s=t-SPT0;
 if(s<=0.)return vec3(0);
 vec3 col=vec3(0);
 float px=1./1080.;   // 按 1080 行算粗细，4K 时碎屑不会变细
 col+=sparkSeg(uv,vec2(.60,.395)+vec2(.42,.24)*s,normalize(vec2(1.,.55)),.024,.9,vec3(.72,.86,1.),SPI*smoothstep(0.,.05,s));
 col+=sparkSeg(uv,vec2(.71,.445)+vec2(.36,.22)*(s-.12),normalize(vec2(1.,.6)),.017,.8,vec3(.8,.9,1.),SPI*.75*smoothstep(.12,.17,s));
 col+=sparkSeg(uv,vec2(-.105,.355)+vec2(.06,.05)*(s-.15),normalize(vec2(.85,.5)),.02,1.1,vec3(1.,.45,.2),SPI*.9*smoothstep(.15,.2,s));
 col+=sparkSeg(uv,vec2(-.445,.118)+vec2(-.07,.015)*(s-.08),normalize(vec2(-1.,.25)),.007,.75,vec3(1.,.95,.9),SPI*.6*smoothstep(.08,.12,s));
 for(int i=0;i<64;i++){if(i>=SPN)break;
  vec3 h=h33(vec3(float(i),7.13,2.31));
  float tb=.1+h.z*.3; if(s<tb)continue;
  vec2 p=vec2(mix(-.3,.86,h.x),mix(-.46,-.04,h.y));
  p+=(p-vec2(SPFX,SPFY))*(s-tb)*SPV;               // 慢慢往外散（镜头往前冲）
  float d=length(uv-p)/px;
  float tw=.65+.35*sin(t*37.+h.x*23.);
  col+=mix(vec3(1.,.92,.85),vec3(.8,.9,1.),h.y)*SPI*.4*tw*smoothstep(0.,.06,s-tb)*exp(-d*d/.8);
 }
 return col;
}
//RINGSHIP_BEGIN
// ==== 圆环飞船「九舱环」（我们自己的设计；k1、k3 共用，整段照抄即可，只用到公共库的 uR）====
//   一圈 9 个舱段：3 个大的居住舱、6 个小的货舱，一大两小轮着排，一根细管串成环；3 根辐条接到中心轴；
//   中心轴前面伸出对接臂（头上一个方形对接节点和航行灯），后面是发动机，旁边一对窄散热板。轴不转，环绕着轴慢慢转
// 用法：vec4 s=ringShip(uv,pos,dia,spin,mode,t);  col=col*(1.-s.a)+s.rgb;      （在镜头自己的超采样循环里调）
//       vec4 s=ringShipAA(uv,pos,dia,spin,mode,t);                              （镜头没有超采样时用这个，自带 16 个采样）
//   uv、pos：屏幕坐标，同公共库 suv()（画面中心为 0，画高 = 1，y 向上）   dia：环的外径，画高 = 1（1080 高下 28 像素 = 28./1080.）
//   spin：环的转角（弧度；参考是顺时针每秒 8–9 度 → k1 用 .5-t*.15）   t：秒，只管航行灯闪
//   mode：0 = 在黑暗里，舱段受光、舷窗亮   1 = 背着亮光，剪影 + 朝光那一沿的暖边 + 小灯   中间值连续过渡
//   返回 rgb = 已经乘过遮挡的颜色（线性、过曝光之前；//@exp 不是 1 又没自己除回去的镜头，要把 rgb 除以曝光），a = 遮挡 0–1
//   越小辐条、轴、舱段间的缝画得越粗一点，18 像素也认得出
float rsM;                                                        // 命中的材料：0 管子和辐条 1 小舱 1.5 大舱 2 中心轴 3 散热板
mat2 rsR(float a){float c=cos(a),s=sin(a);return mat2(c,-s,s,c);}
float rsBox(vec3 p,vec3 b,float r){vec3 q=abs(p)-b+r;return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.)-r;}
float rsSD(vec3 o,float spin,float th){                            // 环在 xy 平面，轴是 z，外半径 1
 vec3 q=o; q.xy=rsR(spin)*q.xy;
 float sg=6.2831853/9., a=atan(q.y,q.x), k=floor(a/sg+.5), big=step(mod(k+9.,3.),.5);
 vec3 m=q; m.xy=rsR(k*sg)*q.xy;
 float dm=rsBox(m-vec3(.83,0.,0.),mix(vec3(.115+.04*th,.155-.01*th,.12),vec3(.165+.03*th,.215,.18),big),.04);
 float dt=length(vec2(length(q.xy)-.8,q.z))-.045-.01*th;
 float a3=6.2831853/3., k3=floor(a/a3+.5); vec3 s=q; s.xy=rsR(k3*a3)*q.xy;
 float ds=rsBox(s-vec3(.45,0.,0.),vec3(.36,.038+.02*th,.05),.01);
 float r=length(o.xy), dh=max(r-.17-.05*th,abs(o.z-.05)-.34);
 dh=min(dh,max(r-.11,abs(o.z-.5)-.18)); dh=min(dh,max(r-.055-.02*th,abs(o.z+.6)-.36)); dh=min(dh,rsBox(o-vec3(0.,0.,-.95),vec3(.13,.1,.1),.02));
 float df=rsBox(o-vec3(0.,0.,.34),vec3(.46,.014,.1),.005), d=min(dt,ds);
 rsM=0.; if(dm<d){d=dm;rsM=1.+.5*big;} if(dh<d){d=dh;rsM=2.;} if(df<d){d=df;rsM=3.;}
 return d;
}
vec4 ringShip(vec2 uv,vec2 pos,float dia,float spin,float mode,float t){
 vec2 u=(uv-pos)/(.5*dia); if(dot(u,u)>1.9)return vec4(0.);
 float th=1.-smoothstep(17.,30.,dia*uR.y);
 mat3 M=mat3(1.,0.,0., 0.,.9,.436, 0.,-.436,.9)*mat3(.94,0.,-.342, 0.,1.,0., .342,0.,.94);   // 斜着看：环略扁，看得见对接臂伸出来
 vec3 ro=transpose(M)*vec3(u,-3.), rd=transpose(M)*vec3(0.,0.,1.); float z=1.2, d=1.;
 for(int i=0;i<56;i++){d=rsSD(ro+rd*z,spin,th); if(d<.004||z>5.)break; z+=d*.8;}
 if(d>.02)return vec4(0.);
 vec3 p=ro+rd*z; float mt=rsM; vec2 e=vec2(.012,-.012); vec3 n=vec3(0.);
 for(int i=0;i<4;i++){vec3 k=i==0?e.xyy:i==1?e.yyx:i==2?e.yxy:e.xxx; n+=k*rsSD(p+k,spin,th);}
 n=normalize(n); vec3 nw=M*n;
 vec3 alb=mt>2.5?vec3(.25,.3,.42):mt>1.9?vec3(.5,.48,.45):mt>.9?vec3(.8,.77,.72):vec3(.4);
 float key=max(dot(nw,normalize(vec3(.75,.45,-.55))),0.), up=max(nw.y*.8+.5*nw.z,0.);
 vec3 c=alb*(vec3(1.,.86,.7)*key*mix(.42,.02,mode)+vec3(.012,.013,.016))+vec3(1.,.72,.38)*pow(up,2.5)*mix(.04,mix(.22,.07,th),mode);
 vec3 q=p; q.xy=rsR(spin)*q.xy; float sg=6.2831853/9., k=floor(atan(q.y,q.x)/sg+.5); q.xy=rsR(k*sg)*q.xy; k=mod(k+9.,9.);
 if(mt>.9&&mt<1.9){                                                // 每个舱段朝镜头那面一排舷窗，有的舱亮、有的舱暗
  float b=step(1.2,mt), win=smoothstep(.07,.04,abs(q.x-.83))*smoothstep(mix(.13,.19,b),mix(.09,.15,b),abs(q.y))*step(n.z,-.3);
  c+=vec3(1.,.9,.74)*win*mix(1.5,mix(.3,.03,th),mode)*(.4+.6*fract(sin(k*12.9898+3.)*43758.5453));
 }
 c+=vec3(1.,.35,.2)*1.6*smoothstep(.13,.07,length(p-vec3(0.,.1,-.98)))*(.35+.65*smoothstep(.2,.9,sin(t*5.)));   // 对接节点上的航行灯，慢慢闪
 c+=vec3(.8,.9,1.)*.6*smoothstep(.15,.07,length(p.xy))*step(p.z,-.22)*step(-.34,p.z);
 return vec4(c,1.);
}
vec4 ringShipAA(vec2 uv,vec2 pos,float dia,float spin,float mode,float t){
 if(length(uv-pos)>dia*.75+2./uR.y)return vec4(0.);
 vec4 s=vec4(0.); for(int i=0;i<16;i++)s+=ringShip(uv+(vec2(float(i)+.5,mod(float(i)*7.,16.)+.5)/16.-.5)/uR.y,pos,dia,spin,mode,t);
 return s/16.;
}
//RINGSHIP_END
// 小飞船的航线（参考量的，三次拟合，误差 < .1 像素@1320）和外径（18 → 12.5 像素@1320 = 26 → 18 像素@1920）
vec2 shipP(float t){vec2 p=vec2(995.+(-73.04+(3.417-.1258*t)*t)*t,319.8+(10.629+(.3174-.00597*t)*t)*t); return vec2((p.x/1320.-.5)*uR.x/uR.y,.5-p.y/726.);}
float shipW(float t){return (18.3-(.35+.05*t)*t)/726.;}
void main(){
 vec2 uv=suv(), q=vec2(gl_FragCoord.x/uR.x,1.-gl_FragCoord.y/uR.y), P=q*vec2(1320.,726.); float t=ut;
 vec3 D;
 float wa=mix(.565,.596,smoothstep(5.5,8.,t)), wd=smoothstep(wa,wa+.04,q.y);                // 瀑布脚 → 底部云：后段瀑布脚压得更低
 vec3 up=vec3(253,251,214)/255.;
 vec3 ro; mat3 C; camK3(t,ro,C);
 vec3 rd=C*normalize(vec3(uv.x,uv.y/CANA,CF));
 vec3 h=vec3(0); if(q.y<.64)h=diskHit(ro,rd);
 vec2 dx=dFdx(h.xy),dy=dFdy(h.xy);
 bool bad=!(max(length(dx),length(dy))<.3)||h.x>5.6;
 if(h.z>-.5&&wd<1.){ up=SKY+smk(h,P,t); if(h.z>.5&&!bad)up=fall(h,dx,dy,t,up); }
 up=mix(up,vec3(252,240,199)/255.,.8*smoothstep(.3,.58,q.x)*smoothstep(1.5,4.5,t)*smoothstep(.93,.985,l601(up)));   // 瀑布脚下那条白：右边后段偏奶黄
 D=up;
 if(wd>0.)D=mix(up,deck(q,t),wd);
 // 黑影
 float d=egg(P,t); if(d<14.){vec3 s=shadowCol(P,d,t); D=mix(D,s,smoothstep(8.,-1.,d)); }
 vec3 c=toLin(D); if(P.x>1190.&&P.y<420.)c+=flare(P,t);
 vec4 s=ringShipAA(uv,shipP(t),shipW(t),-.14*t,1.,t); c=c*(1.-s.a)+s.rgb/EXPO;                  // 九舱环：背着亮光，是剪影
 O=vec4(c+sparks(uv,t)*2.82/EXPO,1.);
}

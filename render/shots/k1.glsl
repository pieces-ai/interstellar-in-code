// k1  黑洞光环从暗处显现、成形、变大 → 起雾、露出星球表面   (0–5.8s)   第5版
// 镜头几乎贴在吸积盘平面里正侧面看过去（只抬高一点点），慢慢靠近：
//   · 中间那条横线 = 正侧面看到的盘面
//   · 线上方的拱门 / 线下方的 U 弧（细亮线）= 绕黑洞多转半圈才出来的光（光子环），按测地线算
//   · 左右两团厚光 = 黑洞背后那一半盘面被引力透镜抬上来/压下去的像；右侧朝镜头转过来，多普勒更亮
//   · 0–2.2s  盘面物质一团一团被点亮 → 先闪零碎光片，再连成整个结构（右下那条是从上往下分几拍亮起来的）
//   · 2.4–3.4s 贴着盘面的一层云雾（星球云面）近沿从镜头下面扫过去，把下方 U 弧挡出画面（左右两边各有各的节奏）
//   · 3s 以后 雾被照亮：下半是灰蓝色星球表面，拱门里也提亮成灰蓝，横线变粗、变亮、发光
// 第4版（总控和用户的意见）：
//   · 小飞船「九舱环」：我们自己的设计（//RINGSHIP_BEGIN … //RINGSHIP_END 那一段，k3 共用），从头到尾都在，轨迹照参考量的；开头受光、亮舷窗，3 秒后是剪影 + 暖边 + 小灯
//   · 亮线是翻滚的热气：粗细不匀、上沿毛糙、金橙色；上面另有一条细红线接住细环的脚
//   · 拱门里是平滑的灰蓝，3.6 秒前后飘几缕淡云丝（不再有绕圈的丝）；光带里的细丝打散、化开（k1rings）
//   · 黑位抬到约 15,12,9（K1_FLOOR）；没有星星；碎片端头化开
//   · 每个像素 8 个子采样（旋转网格 + 快门内时间抖动），在显示亮度里平均；小飞船 24 个
//   · 云面明暗校准表（K1_LUT）：照参考逐块量的，离亮线的距离 × 时间 × 左右，乘在云面亮度上，别手改
// 第5版（用户：「这个风感要做到位」）：
//   · 云海换成被大风撕开的薄纱（k1wind + k1sea）：五层，丝斜着往右边地平线收，越近跑得越快，边跑边变形；照亮的范围也被撕成一道道斜的暗舌头（dw），快门 1/48 秒
//   · 亮线以上也有风（gGu）：黑烟碎片刮过光带和细环，光带外沿被扯毛、拖出桃色的烟；拱门里有往右下斜的淡丝；2.4s 左边光带脚下压着一条黑云
//   · 亮线 3.2–4.2s 裂成几股火丝（strand）；3.2s 以后光带的边化开
// 参考画面的一个特点：细环竖向比横向长 2.65%（K1_SQ，像变形宽银幕镜头）→ 黑洞这一层按这个比例拉伸。
// 后期 pass 的处理：公共后期会把原始亮度 >1.0 的细线复制成重影、>1.6 的复制成一排横向条纹（黑影里的细弧条纹就是这么来的）。
//   所以本镜头把曝光标成 6、输出时再除以 6：画面亮度不变，但交给后期的数值都在 0.68 以下，后期的光晕/拉丝不触发；
//   辉光、烧白（k1soft：红绿先顶到 4.08、蓝只到一部分 → 最亮处是奶黄）全在本文件里自己画。
//   公共后期的色差在本文件里预先抵消 8 成（K1_CA；三个通道必须用循环算，分开写三次 k1shade 会在这台机器的显卡上出 8×4 的坏块）。
// 时间：所有时间数字 = 录屏里的真实时刻（K1_T0 = 0）。暗角、公共颗粒见下面的后期指令。
//@vig 0
//@grain .5
//@exp 6.0
#define K1_T0 0.
#define K1_F 3.2
#define K1_ELEV .005
#define K1_LY .0133
#define K1_VIG 0.   // 12-06 总控：公共后期已按 //@vig 0 关掉本镜暗角，这里同步改 0（k1 会话要求）
#define K1_CAL 0
#define K1_SQ 1.0265
#define K1_R1 1.75
#define K1_R2 9.6
#define K1_RR 4.2
#define K1_RW .9
#define K1_RING 1.051
#define K1_SHUT .0083
#define K1_CA .8
#define K1_VS .9918   // 录屏底部黑边裁掉以后，参考画面竖向放大了 732/726
#define K1_FLOOR vec3(.0021,.00118,.00058)
#define K1_SK .9   // 云海反差
#define K1_SM .80  // 云海明暗的平均值
//#define K1_DEBUG

float gT,gR,gW,gY,gTs; vec2 gP;
float k1sq(float x){return x*x;}   // 平方一律用这个：pow(负数,2.) 的结果显卡不保证（实测会零星出坏点）

// 一圈圈细环纹（盘面被较差转动拉成同心的细丝，像土星环）：位置只跟半径 x 有关，顺着环的方向 y 只让深浅慢慢变
//   k1step = 一段一段、边缘利落的一维噪声（每格再随机切一刀 → 宽窄不一的小环）
//   返回 (尘埃暗缝的厚度 τ, 小环的亮度 0..1, 极细的亮线)
float k1step(float x,float s){
 float i=floor(x), f=x-i, c=.2+.6*h21(vec2(i,s));
 return f<c?h21(vec2(i,s+17.)):h21(vec2(i,s+31.));
}
vec3 k1rings(float x,float y,float s){
 x+=.5*(n3(vec3(y*.35,x*.07,s))-.5)+1.5*(n3(vec3(y*1.7,x*.22,s+4.))-.5)+.5*(n3(vec3(y*5.,x*.6,s+5.))-.5);   // 丝被揉得有分有合，不是一圈圈平行线
 float m1=smoothstep(.3,.7,n3(vec3(x*.13,y*1.1,s+1.))), m2=smoothstep(.25,.75,n3(vec3(x*.37+5.,y*2.1,s+2.)));
 float br=smoothstep(.35,.7,n3(vec3(x*.45,y*2.6,s+6.)));                  // 顺着环一截有丝、一截化开
 float a=abs(n3(vec3(x,y*.9,s+1.7))-.5), b=abs(n3(vec3(x*2.6+7.,y*1.4,s+3.1))-.5);
 float R=mix(.5,.6*n3(vec3(x*.9,y*.7,s+8.))+.4*n3(vec3(x*3.1,y*1.5,s+9.)),.35+.65*br);
 float tau=1.5*smoothstep(.09,0.,a)*m1+.8*smoothstep(.1,0.,b)*m2*br+1.1*smoothstep(.45,.25,R);
 float hair=br*(.7*smoothstep(.06,0.,abs(n3(vec3(x*1.7+11.,y*.8,s+7.3))-.5))+.35*smoothstep(.08,0.,abs(n3(vec3(x*4.3+5.,y*1.6,s+9.1))-.5)));
 return vec3(tau,R,hair);
}

vec3 k1soft(vec3 x,vec3 L){vec3 k=L*.55;return mix(x,k+(L-k)*(1.-exp(-(x-k)/(L-k))),step(k,x));}

// 开场 0.1–1.5s 的零碎光片：参考里它们不是乱闪，而是固定在几处（左下像梯子的 6 根横档、右下贴着暗带一小块），各自亮灭
//   每行 15 格 = 镜头内时间 0.1s,0.2s…1.5s 的亮度（照参考高清帧逐帧量的：1=烧亮，.41=中等，.17=暗，.06=隐约）；
//   行 0–5 = 左下从上到下 6 根横档，行 6 = 右下那一块
float k1key(int k,float t){
 const float A[105]=float[105](
  1.,0.,.06,1.,1.,1.,.1,.03,0.,1.,1.,1.,1.,1.,1.,
  1.,0.,0.,0.,0.,0.,0.,0.,.01,.25,1.,1.,1.,1.,1.,
  1.,.6,.33,.035,0.,0.,0.,.015,.06,.25,1.,1.,1.,1.,1.,
  1.,1.,1.,.045,0.,0.,0.,0.,0.,0.,0.,0.,0.,.3,1.,
  0.,0.,0.,.08,.05,.07,.06,.33,.15,.1,0.,0.,0.,0.,0.,
  .3,.7,.33,.05,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,
  0.,0.,0.,0.,.08,.25,.7,1.,1.,1.,1.,1.,1.,1.,1.);
 float x=clamp((t-.1)*10.,0.,13.999); int i=int(x);
 return mix(A[k*15+i],A[k*15+i+1],smoothstep(0.,1.,fract(x)));
}
float k1rung(float y,float yk,float s){float e=(y-yk)/s; e*=e; return exp(-e*e);}
float k1rungC(float y,float yk,float s){return smoothstep(1.,.92,abs(y-yk)/s);}          // 边缘利落的横档（像被刀切过）
// 一块横档的明暗：上沿亮、往下淡下去；k=这一块的亮度（越亮，中间偏上那一道白炽的芯越明显）
float k1slab(float y,float yk,float s,float k,float soft){
 float e=(y-yk)/s;
 return k*smoothstep(1.,1.-soft,abs(e))*(.3+.6*smoothstep(-.5,.8,e)+3.5*smoothstep(.45,1.,k)*exp(-k1sq((e-.4)/.3)));
}
// 横档里面再分成宽窄不一的细条，条与条之间留一道细黑缝，各自亮度不同、各自闪
float k1slats(float y,float s,float t){
 float i=floor(y), f=y-i, c=.25+.5*h21(vec2(i,s));
 float id=f<c?i:i+.5;
 float v=h21(vec2(id,s+17.)), fk=h21(vec2(id+floor(t*11.+v*7.)*.37,s+5.));
 float e=min(min(f,1.-f),abs(f-c));
 return (.28+.72*v)*(.6+.4*fk)*mix(1.,smoothstep(0.,.03,e),.25+.6*h21(vec2(i,s+41.)));
}
// 四条厚光带“长出来”的进度（照参考逐个角度量出来的）
//   参考里光带不是一下子整条烧白：正在长的那一头先是暗红 → 三文鱼红 → 再往里才烧成奶黄，烧白的前沿跟在端头后面慢慢推
//   w=沿光带方向的亮度系数（端头 0.05 左右，往里指数涨到 1）   th=团块门槛（越低越连成一整条）   g=整条的亮度   sf=再放软多少   jg=端头的毛边
void k1grow(vec2 P,float t,float sf,float jg,out float w,out float th,out float g){
 float a=atan(abs(P.y),abs(P.x));                     // 离横线的角度
 float full=smoothstep(1.4,1.9,t);
 float y=P.y+jg;
 if(P.y>0.){
  if(P.x>0.){                                         // 右上：0.4s 贴着横线亮起一小片往上长，1.2s 暗一下，之后每秒往上长 0.2
   float h=(.03+.128*smoothstep(.15,.85,t))*(.9+.2*n3(vec3(t*2.3,7.,1.)))*(1.-.68*smoothstep(1.05,1.2,t))+.2*max(t-1.2,0.)*(1.+.8*smoothstep(2.5,2.9,t))+.05*smoothstep(2.,2.2,t)+.035*exp(-k1sq((t-.1)/.07));
   w=min(1.,.055*exp((h-y)/(mix(.007,.022,smoothstep(.4,.8,t))+sf*.3)))*mix(exp(-max(P.x/gR-1.42,0.)/.1),1.,smoothstep(1.4,2.2,t)); th=-1.;   // 开场贴着横线往右拖的那条脚只有一小截
   g=smoothstep(.2,.38,t)*(1.-.86*smoothstep(.95,1.15,t)*(1.-smoothstep(1.3,1.6,t)))+.012*smoothstep(0.,.1,t)*smoothstep(.4,.2,t)+.1*exp(-k1sq((t-.1)/.05));   // 开场第一帧先闪一下
   g*=mix(.8+.4*n3(vec3(t*2.9,3.,2.)),1.,smoothstep(1.45,1.72,t));
  }else{                                              // 左上：1.5s 先在半腰亮一块三文鱼红，2.2s 烧白，2.6s 往下接到横线，2.8s 往上长出画
   float lo=.095-.04*smoothstep(2.,2.2,t)-.12*smoothstep(2.4,2.65,t);
   float hi=.27+.04*smoothstep(2.4,2.6,t)+.11*smoothstep(2.6,2.8,t)+.3*smoothstep(2.8,3.,t);
   w=min(1.,.055*exp((y-lo)/(.023+sf*.3)))*smoothstep(lo-.05-sf*.4,lo-.012,y)*min(1.,.055*exp((hi-y)/(.035+sf*.3)));
   th=mix(1.5,-1.,smoothstep(1.2,1.8,t));
   g=.012+.19*smoothstep(1.4,1.6,t)+.35*smoothstep(1.6,1.8,t)+.45*smoothstep(2.,2.2,t);
  }
 }else{                                               // 下面两条：从暗带边上往下长；右下比左下慢半拍
  float f, sc=.065+sf*.5;
  if(P.x<0.){                                         // 左下：开场先闪一大片，1.4s 起成条
   f=mix(1.3,.7+.17*smoothstep(1.6,1.8,t)+.24*smoothstep(2.,2.4,t),smoothstep(1.2,1.45,t));
   w=min(1.,.055*exp((f-a)/sc));
   float yn=P.y/gR+.05*P.x/gR, so=sf>0.?.7:.5;       // 横档略微歪一点；位置、高矮照参考量的（画面 y≈715 / 788 / 838 / 925 / 1010 / 1060）
   float rg=k1slab(yn,-.651,.061,k1key(0,t),so)+k1slab(yn,-.767,.043,k1key(1,t),so)+k1slab(yn,-.857,.043,k1key(2,t),so)
           +k1slab(yn,-.999,.095,k1key(3,t),so)+k1slab(yn,-1.137,.0775,k1key(4,t),so)+k1slab(yn,-1.222,.049,k1key(5,t),so);
   th=-1.;
   float lw2=.12*smoothstep(.6,.9,a);
   g=mix((.09*(1.+4.*smoothstep(1.15,1.55,t))*rg+.0003*step(sf,0.))*(.85+.3*n3(vec3(t*9.,5.,1.))),1.,full);   // 横档之间留一点点暗红的底：看得出是同一条光带被切开的
  }else{                                              // 右下：开场只在最底下闪一小段；1s 起贴着暗带一小条，2s 才开始往下长
   f=.46-.11*(1.-smoothstep(.6,.9,t))+.085*smoothstep(1.7,1.85,t)+.045*smoothstep(1.85,2.1,t)+.2*smoothstep(2.1,2.35,t)+.08*smoothstep(2.35,2.6,t)+.38*smoothstep(2.6,2.85,t)+.16*smoothstep(2.85,3.,t);
   sc=mix(.012,.035,smoothstep(1.2,1.6,t))+.055*smoothstep(2.4,2.6,t)-.03*smoothstep(2.65,2.85,t)+sf*.5;       // 2s 前只是贴着暗带的一小条，头收得很急
   float fl=smoothstep(1.,1.12,a)*smoothstep(.22,.1,t);
   w=max(min(1.,.055*exp((f-a)/sc))*smoothstep(.4,.5,t),fl);
   w=min(1.,w+k1rung(a,mix(.93,1.05,smoothstep(1.9,2.1,t)),mix(.1,.17,smoothstep(1.9,2.1,t)))*(.008*smoothstep(1.7,1.8,t)-.006*smoothstep(2.2,2.35,t))+.004*smoothstep(1.95,2.1,t)*(1.-.5*smoothstep(2.2,2.35,t))*(1.-smoothstep(1.2,1.3,a))+.025*exp(-k1sq((a-1.1)/.05)-k1sq((t-2.1)/.09)));   // 2s 前后下面先单独亮一段，之后才和上面连起来
   th=-1.;
   g=mix(.06,mix(.2*k1key(6,t)*(.85+.3*n3(vec3(t*9.,2.,6.))),1.,smoothstep(1.25,1.6,t)),smoothstep(.25,.4,t));
  }
 }
}
// 厚光带：黑洞背后盘面的直接像
vec3 k1emDirect(vec3 q,vec3 v){
 float r=length(q.xz);
 if(r<K1_R1||r>K1_R2)return vec3(0);
 vec3 vel=normalize(vec3(q.z,0.,-q.x));                 // 盘面转向：右侧朝镜头转过来
 float sd=dot(vel,-normalize(v));                        // >0 迎着镜头（右），<0 背着镜头（左）
 float sm=smoothstep(-.7,.7,sd);
 float sa=atan(abs(gP.y),abs(gP.x));                     // 画面上离横线的角度
 // 迎着镜头那一侧内圈最亮 → 亮带紧挨细环；背着镜头那一侧内圈被多普勒压暗 → 亮带靠外
 // （量过透镜映射：画面半径/细环半径 1.2↔r=3, 1.27↔3.6, 1.34↔4.3, 1.41↔5.1, 1.48↔6, 1.6↔8；
 //   参考里右侧亮芯在 1.20–1.35（越往上越窄，到 1.28），左侧在 1.37–1.47，里沿很利落、外沿软，外面拖一层发灰的三文鱼色）
 // 2.5–3.2s 左边亮带里沿往细环这边烧进来（1.37→1.21）
 // 后半段（3.4–5.6s）：左边亮带和细环之间一直留着一道空，里沿化成一大片很软的淡黄绿；
 //   右边 3.5s 起往里烧，4.5s 把细环和亮带之间差不多填白，外沿留一层软的三文鱼色
 float late=smoothstep(2.6,4.6,gT), lateL=smoothstep(2.6,4.,gT), lateR=smoothstep(3.75,4.4,gT), lateRo=smoothstep(3.6,4.4,gT);
 float soft=mix(lateL,lateR,sm);
 float lo=(1.-smoothstep(.08,.62,sa))*smoothstep(0.,.1,sa), el=.25*lo, hi=smoothstep(.06,.66,sa), loR=1.-smoothstep(.12,.42,sa);   // 左上亮带靠下那一截（离横线 10–20°）：雾先从下面漫上来，里沿和软肩都比上面早一拍
 float rin=mix(mix(4.6,3.8,smoothstep(2.8-el+.15*hi,3.3-el+.3*hi,gT))-.2*smoothstep(3.4+.1*hi,3.7+.2*hi,gT)-.2*smoothstep(3.8,4.5,gT),mix(mix(3.35,3.2,smoothstep(.9,1.6,gT))-.1*loR-.2*loR*smoothstep(3.,3.3,gT),2.4,smoothstep(3.75,4.4,gT)),sm);   // 左边里沿：2.8s 1.36 → 3.2s 1.29 → 4.4s 1.25（照参考量的）
 float rout=mix(mix(5.6+.8*smoothstep(2.4,2.8,gT),9.5,late),mix(mix(4.05-.3*smoothstep(.7,1.1,gT)+.15*smoothstep(1.2,1.6,gT)+.2*smoothstep(1.5,1.9,gT),mix(3.4,3.75,smoothstep(1.5,1.9,gT)),smoothstep(.05,.5,sa))+.15*smoothstep(3.,3.4,gT),4.8,smoothstep(3.45,4.5,gT)),sm);
 float eS=1.-smoothstep(1.1,1.6,gT);                    // 开场左下那几块比后来成条的光带略靠外（照参考量的）
 if(gP.y<0.){float yA=.25*eS*smoothstep(-.725,-.685,gP.y/gR+.05*gP.x/gR); rin=mix(4.33+.2*eS+yA,3.15+.15*smoothstep(2.6,2.85,gT),sm); rout=mix(4.93+1.05*eS+yA,mix(4.,mix(mix(4.15,3.92,smoothstep(2.3,2.55,gT)),4.15,smoothstep(2.6,2.85,gT)),smoothstep(.05,.5,sa)),sm); late=0.; lateL=0.; lateR=0.; lateRo=0.; soft=0.;}
 float gi=max(rin-r,0.), di=gi/mix(.11,mix(.11,.35,lateR),sm), dq=max(r-rout,0.)/mix(mix(gP.y<0.?.4:.3,1.,late),mix(.15,.5,lateRo),sm);
 float d0=(r-rin)/(rout-rin);                            // 0..1 横跨亮带
 float shelf=gP.y>0.?(.045*smoothstep(3.32,3.52,gT)-.015*smoothstep(3.7,3.9,gT)+.05*loR*smoothstep(2.9,3.3,gT))*exp(-gi/.75)*step(r,rin):0.;   // 右边 3.5s 起亮带里侧先垫一层暖光，4s 后才整片填白
 float shL=gP.y>0.?(.33*smoothstep(2.7-.7*el,3.25-2.*el,gT)+.75*(1.+.3*hi)*smoothstep(3.5-.1*hi,4.4-.6*hi,gT))*(1.+.3*lo)*exp(-gi/mix(.5,.3,smoothstep(3.4,4.2,gT)))+(.1+.15*smoothstep(3.7,4.6,gT))*smoothstep(3.3,4.1,gT)*smoothstep(.12,.38,sa)*exp(-gi/mix(.6,.8,smoothstep(4.,4.7,gT))):0.;   // 左边里沿往细环方向慢慢淡下去的软肩（3s 起有，后来变亮变短）
 float inR=mix(exp(-di*di),exp(-di*1.5),lateR);
 float outer=exp(-pow(dq,mix(mix(1.15,2.,late),mix(1.,1.4,lateRo),sm)));   // 右边外沿 3.6s 前一直很利落（奶黄→三文鱼红→暗红只占一小截），之后才变软
 float prof=mix(exp(-k1sq(gi/.11)),inR,sm)*outer, profS=mix(shL,shelf,sm)*outer;
 prof*=mix(exp(-mix(gP.y<0.?mix(mix(2.,.9,smoothstep(1.5,2.2,gT)),mix(1.1,2.3,sm),smoothstep(mix(2.3,2.55,sm),mix(2.6,2.8,sm),gT)):mix(1.8,.9,smoothstep(1.3,1.7,gT)),mix(3.,.9,smoothstep(1.2,2.,gT)),sm*step(0.,gP.y))*clamp(d0,0.,1.)),1.,late);
 float cz=smoothstep(.25,.85,prof);                                          // 亮芯=1，往外淡下去的地方=0          // 前半段里沿最亮、往外递减：亮度不够的地方只有里沿一细条烧白，外面是三文鱼红
 float tail=mix(.0065,.006,sm)*exp(-max(r-rout,0.)/mix(3.,.9,sm))*step(rout,r)*smoothstep(K1_R2,K1_R2-1.5,r)*(.6+.8*n3(vec3(r*1.7,gT*.3,8.)));   // 左边：淡而远，一直拖到画外；右边：贴着外沿一截
 if(gP.y<0.)tail*=mix(.2,mix(.8,1.,sm),smoothstep(1.3,2.2,gT));                         // 开场那几块碎片外面不拖红雾
 if(gP.y>0.)tail*=mix(1.,(.5+1.8*smoothstep(1.8,2.3,gT))*mix((1.-.35*smoothstep(2.6,2.9,gT)*(1.-smoothstep(3.05,3.3,gT)))*(1.+.3*smoothstep(3.4,3.8,gT)),1.-.35*smoothstep(2.6,2.9,gT)-.15*smoothstep(3.1,3.3,gT)+.2*smoothstep(3.6,3.9,gT),smoothstep(.15,.3,sa))*mix(1.,.6,smoothstep(.1,.3,sa)),sm);   // 右上外沿那层红雾：3s 前很淡，3.4–3.8s 变浓   // 外侧拖的那层发灰的三文鱼色
 // 贴着盘面看，整条光带只对应正后方很窄的一个扇面；u≈画面上的 cot(角度)
 float u=atan(q.x,q.z)/K1_ELEV;
 float ua=sign(u)*log(abs(u)+sqrt(u*u+1.));              // asinh；不能直接写 log(u+sqrt(u*u+1))，u 很负时会算出 log(0)
 // 顺着光带方向的几道细纹 + 横向的刷痕（下面两条刷痕更重，像一格一格的梯子）
 float dw=d0+.16*(n3(vec3(sa*7.,gT*.25,7.))-.5)+.06*(n3(vec3(sa*23.,3.,gT*.4))-.5);   // 细纹带点弯，不跟边沿平行（不然像等高线）
 float rl=.6*n3(vec3(dw*3.+3.,3.,gT*.07))+.4*n3(vec3(dw*8.,5.,gT*.1));
 rl=mix(.5,1.35,smoothstep(.3,.7,rl)); rl=mix(rl,1.,.55*late);
 rl*=.82+.2*n3(vec3(gP.x*9.,gP.y*130.,gT*4.))+.16*n3(vec3(gP.x*5.,gP.y*310.,gT*3.));
 rl*=mix(1.,gP.y<0.?.35+1.3*n3(vec3(gP.x*3.,gP.y*55.,gT*2.)):.75+.5*n3(vec3(gP.x*14.,gP.y*4.,gT*2.)),1.-late);
 if(gP.y<0.)rl*=mix(1.5*k1slats((gP.y+.05*gP.x)*52.+3.3,mix(4.,9.,step(0.,gP.x)),gT),1.,.5+.35*smoothstep(1.2,1.7,gT));   // 下面那几块是一格一格的横档，里面再分细条；连成整条以后还留一点
 // 团块：一小片一小片地亮
 float cl=.75*n3(vec3(ua*3.3,r*.3,2.+gT*2.1))+.25*n3(vec3(ua*8.,r*.9,5.+gT*3.));
 if(gP.y<0.)cl=.7*n3(vec3(gP.x*2.5,gP.y*16.,2.+gT*2.1))+.3*n3(vec3(gP.x*6.,gP.y*40.,5.+gT*3.));   // 下面两条的团块是横着一格一格的
 float w,th,g; k1grow(gP,gT,0.,.03*(n3(vec3(r*5.,gT*1.5,3.))-.5)*mix(.25,1.,smoothstep(.4,1.2,gT)),w,th,g);   // 端头撕成一丝一丝的
 float m=w*g*smoothstep(th,th+.16,cl);
 // ---- 第3版细节：同心细纹、尘埃暗缝、热点 ----
 float flow=gT*.2*pow(4./max(r,2.),1.5);                                    // 顺着光带流动，里圈快
 vec3 fb=k1rings(r*5.,ua*1.1+flow,3.);
 float wide=smoothstep(.66,.8,n3(vec3(r*1.3+2.,7.3,21.)))*smoothstep(.2,.6,n3(vec3(r*.4,ua*.4+flow*.5,22.)));   // 两三道宽一些的尘埃带
 float tauR=fb.x+2.2*wide*(.5+fb.y), tau=tauR*mix(1.,mix(.5,.22,late),cz);               // 亮芯里暗缝浅一些：烧白的地方只透出几道橙黄的缝
 float thr=.5+1.1*fb.y+1.5*fb.z; thr=mix(thr*1.4,.9+.3*thr,cz);                                            // 小环有亮有暗（只在没烧白的地方看得出）
 float kn=fb.z*smoothstep(.55,.8,n3(vec3(r*.6,ua*5.+flow*6.,31.)));         // 细亮线上一截一截的白炽段，顺着轨道跑
 vec3 lanes=exp(-tau*vec3(1.,mix(1.,.62,late),1.))*thr;
 {float me=mix(.12,mix(.7,mix(.35,.12,sm),late),smoothstep(1.5,2.4,gT)); tauR*=me; lanes=mix(vec3(.75),lanes,me); kn*=me;}
 gY=max(gY,cz*min(m*prof*2.,1.)*smoothstep(1.,3.2,tauR)*mix(1.,.45,late));                          // 亮芯里的暗缝：先让蓝通道掉下去 → 奶黄里夹着金黄的细线
 gW=max(gW,m*prof*(.55*(.2+.8*smoothstep(.4,.7,fb.y))*(.35+.65*exp(-max(r-rin,0.)/.5))*exp(-tau*2.)+kn));   // 烧白的地方也分层：一丝奶黄一丝白炽，里沿最白
 vec3 ecS=mix(vec3(.95,1.,.4)*.13,vec3(1.,.8,.3)*.4,sm);   // 软肩的颜色：左边淡黄绿、右边暖黄，不是红（不然叠在雾上会出一条粉线）
 vec3 ec=mix(vec3(1.5,.3,.15),ecS,max((gP.y>0.?smoothstep(2.8,3.3,gT):0.)*smoothstep(0.,mix(.15,.6,sm),di),sm*lateRo*smoothstep(0.,.6,dq)));   // 后半段右边外沿也是淡下去的暖黄，不是粉红
 return (ec*prof*rl*m*lanes*(1.+2.*kn)+ecS*profS*mix(rl,1.,.75)*m*mix(1.,lanes.x,.08)+mix(vec3(1.3,.42,.38),vec3(1.1,.4,.24),gP.y<0.?1.:0.)*tail*min(1.,m*3.)*mix((.5+thr*.5)*exp(-tau*.5),.9,max(.5,late)))*mix(.85,1.15,sm);   // 很饱和的橙红：暗处深红、中间三文鱼粉，最亮处在后面软压成奶黄
}
// 细光环：绕到近侧再出来的高阶像。主环又细又利落（约 2 像素）；两边贴着几圈更细的环（盘面上别的亮圈绕过来的像），
//   各自一截一截地亮、慢慢转
vec3 k1emRing(vec3 q,vec3 v){
 float r=length(q.xz), ps=atan(gP.y,gP.x);
 vec3 vel=normalize(vec3(q.z,0.,-q.x));
 float dop=1.+.3*dot(vel,-normalize(v)); dop*=dop;
 float g=exp(-k1sq((r-K1_RR)/.4));
 float s1=smoothstep(.3,.6,n3(vec3(ps*3.+gT*.5,1.,gT*.2))), s2=smoothstep(.35,.65,n3(vec3(ps*5.-gT*.4,2.,gT*.25)));
 float s3=smoothstep(.3,.6,n3(vec3(ps*4.+gT*.3,3.,gT*.2))), s4=smoothstep(.4,.7,n3(vec3(ps*7.-gT*.6,4.,gT*.3)));
 g+=mix(.05,.3,smoothstep(2.4,3.,gT))*(.5*s1*exp(-k1sq((r-3.05)/.15))+.28*s2*exp(-k1sq((r-2.3)/.11))
   +.42*s3*exp(-k1sq((r-5.5)/.17))+.24*s4*exp(-k1sq((r-6.6)/.15))+.13*s1*exp(-k1sq((r-7.9)/.22)))*(1.-.95*smoothstep(3.,3.5,gT));
 return vec3(1.,.8,.58)*g*dop;
}
// 再多绕半圈的那一圈：整片盘面被压成不到 1 像素宽的一根发丝，贴在黑影边上
vec3 k1emRing3(vec3 q,vec3 v){
 float r=length(q.xz);
 vec3 vel=normalize(vec3(q.z,0.,-q.x));
 float dop=1.+.3*dot(vel,-normalize(v)); dop*=dop;
 return vec3(1.,.84,.66)*.03*exp(-k1sq((r-4.6)/2.4))*step(K1_R1,r)*dop;
}
// 2D 值噪声（五次插值，带种子）
float k1n2(vec2 x,float s){
 vec2 i=floor(x),f=x-i; f=f*f*f*(f*(f*6.-15.)+10.);
 return mix(mix(h31(vec3(i,s)),h31(vec3(i+vec2(1.,0.),s)),f.x),mix(h31(vec3(i+vec2(0.,1.),s)),h31(vec3(i+1.,s)),f.x),f.y);
}
// 很软的云雾（没有细丝、没有圈）：先揉弯，再叠五层。返回约 .5–1.5，平均约 1
float k1mist(vec2 q,float t,float s){
 q+=.5*vec2(k1n2(q*.9+vec2(t*.1,0.),s)-.5,k1n2(q*.9+vec2(9.,-t*.07),s+1.)-.5);
 float a=.5,v=0.; for(int i=0;i<5;i++){v+=a*k1n2(q,s+2.+float(i)); q=rot(.6)*q*2.07+vec2(1.7,9.2); a*=.52;}
 return .3+1.42*v;
}
// ---- 云海：有厚度的云，不是贴图 ----
// 单位 = 镜头离云顶的平均高度。镜头横着飞（参考里云贴着地平线往左冲，画面速度 ≈ 6×到地平线的距离/秒）→ 云面坐标 x 以每秒 6 往前走
float k1seaX(float t){float u=clamp((t-3.3)/.6,0.,1.); return 4.3*t+2.1*(.6*(u*u*u-.5*u*u*u*u)+max(t-3.9,0.));}   // 3.3s 前慢一些（照参考量的）
// 被大风撕开的薄云。w.x=横飞方向的云面坐标，w.y=纵深的对数（云有厚度：画面上的厚薄跟着远近走，不会被压成一条条横线）
//   先揉弯（大的揉弯把丝带成斜的、有卷有钩），再一层层加细；细丝比大团跑得快一点 → 阵风从大团上刮过去。返回 (密度 平均约0 ±.5, 大团的起伏)
vec2 k1wind(vec2 w,float px,float s,float t,float tl){
 vec2 q=vec2(w.x*.36+s*3.7,w.y*1.55+s*1.9);
 q+=vec2(.9,.75)*(vec2(n3(vec3(q*vec2(.5,.7),s+t*.10)),n3(vec3(q*vec2(.6,.6)+9.,s+4.+t*.12)))-.5)*2.;
 q+=vec2(.30,.26)*(vec2(n3(vec3(q*vec2(1.5,1.7)+3.,s+t*.3)),n3(vec3(q*vec2(1.3,1.5)+5.,s+7.+t*.3)))-.5)*2.;
 q.y+=w.x*.36*tl;
 float v=0.,a=.5,lo=0.; vec2 f=vec2(.8,1.);
 for(int i=0;i<7;i++){
  float k=smoothstep(.7,.22,px*f.y*1.55); if(k<=0.)break;
  v+=a*k*(n3(vec3(q*f+vec2(t*.10*float(i),0.),s*2.+float(i)*7.3+t*.12*float(i)))-.5);
  if(i==1)lo=v;
  q=rot(i%2==0?.16:-.2)*q; f*=vec2(1.95,2.1); a*=.54;
 }
 return vec2(v,lo);
}
// 五层薄纱叠在一起。每层按远近切成一段一段，一段里的云同一个远近（上下是云的厚度，不是地面 → 丝横着飞，不会从中间往外散），
//   段的两头淡出、五层互相错开 → 看不出段。近的跑得快、远的跑得慢。光从地平线那头照过来：迎光的一侧亮，破口里露出下面的暗
//   返回 (明暗 平均约1, 亮边, 冷暖, 大团的起伏)
vec4 k1sea(float x,float d,float X,float ph){
 const float SF=2.2, S=.8; d=max(d,.003);
 float T=1.,L=0.,R=0.,C=0.,lo=0., px=1./(d*1080.), lz=log(SF/d);
 for(int n=0;n<5;n++){
  float k=float(n), c=lz/S+k*.4, j=floor(c), f=c-j, win=sin(3.14159*f); win*=win;
  float zj=exp((j+.5-k*.4)*S), sd=mod(j*3.+k*7.,23.)*1.37;
  vec2 w=vec2(x*zj/SF+X*(mix(.6,1.5,smoothstep(42.,17.,zj))-.28*smoothstep(14.,8.,zj)+.03*k),lz);
  float tl=-.45*smoothstep(25.,6.,zj);
  vec2 v=k1wind(w,px,sd,gTs*3.2,tl), u=k1wind(w+vec2(.1,.11),px,sd,gTs*3.2,tl);
  float D=v.x-(.08-.05*k);
  float a=win*mix(.5,.8,k/4.)*smoothstep(-.12,.26,D);
  float lit=clamp(.5+3.*(v.x-u.x),0.,1.), thin=exp(-max(D,0.)*7.);
  L+=T*a*(.8+.5*lit); R+=T*a*lit*thin; C+=T*a*(n3(vec3(w*vec2(.1,.9),11.))-.5);
  lo+=win*.5*v.y;
  T*=1.-a;
 }
 L+=T*.46;
 return vec4(L,R,C,lo);
}
// 雾丝：大团 + 被气流拉成的细丝（三级）。x=顺着丝的方向，y=横跨方向。返回约 0.5–1.6，平均约 1
float k1wisp(vec2 q,float t,float s){
 q+=.3*vec2(fbm3(vec3(q*1.3+vec2(t*.05,-t*.02),s+t*.07))-.5,fbm3(vec3(q*1.3+7.+vec2(-t*.04,t*.03),s+3.))-.5);   // 先把坐标揉一下，丝才有弯有卷
 float a=fbm3(vec3(q.x*1.6+t*.06,q.y*3.6,s+t*.06));
 float b=fbm(vec3(q.x*4.6+t*.1,q.y*19.+a*3.,s+5.+t*.04));
 float c=n3(vec3(q.x*13.+t*.2,q.y*75.+b*5.,s+9.))*.6+n3(vec3(q.x*31.,q.y*190.+b*9.,s+12.))*.4;
 return .5+.8*a+.55*(b-.47)+.2*(c-.5);
}
// 自己的一份黑洞积分（公共 BH() 的蛙跳法）。改动：
//   按绕过的角度分清“直接像 / 高阶像”分开输出；不加体积辉光；掉进视界的光线不带回任何亮度
void BHk1(vec3 ro,vec3 rd,out vec3 cd,out vec3 cr,out vec3 vE,out float esc){
 cd=vec3(0); cr=vec3(0); vE=rd; esc=0.; gW=0.; gY=0.;
 vec3 p=ro,v=rd; vec3 hv=cross(p,v); float h2=dot(hv,hv);
 float ang=0.;
 for(int i=0;i<800;i++){
  float r=length(p);
  if(r<1.03)break;
  float dt=clamp(.04*r*(r-.8),.006,1.2);
  v+=-.75*h2*p/pow(r,5.)*dt;
  vec3 pn=p+v*dt;
  float rn=length(pn);
  v+=-.75*h2*pn/pow(rn,5.)*dt;
  ang+=length(cross(p,pn))/(r*rn);
  if(p.y*pn.y<0.){
   vec3 q=mix(p,pn,p.y/(p.y-pn.y));
   int k=int(floor(ang/PI+.5));          // 绕过了几个半圈：0=近侧盘面(就是那条横线，另画) 1=直接像 2=细环 3=更细的一圈
   if(k==1)cd+=k1emDirect(q,v);
   else if(k==2)cr+=k1emRing(q,v);
   else if(k==3){cr+=k1emRing3(q,v);break;}
   else if(k>3)break;
  }
  p=pn;
  if(rn>30.&&dot(p,v)>0.){esc=1.;vE=normalize(v);break;}
 }
}

//LUT_BEGIN 云面明暗校准表：照参考逐块量出来的（12 个时间 2.75–5.5s × 8 个离亮线的距离 × 左右 5 段），乘在云面亮度上
const float K1_LD[8]=float[8](40.,80.,130.,190.,260.,340.,440.,560.);
const float K1_LUT[480]=float[480](1.246,0.32,1.134,0.816,0.816,1.027,0.319,0.813,0.601,0.598,0.221,0.049,0.109,0.125,0.305,0.221,0.049,0.109,0.125,0.305,0.221,0.049,0.109,0.125,0.305,0.221,0.049,0.109,0.125,0.305,0.221,0.049,0.109,0.125,0.305,0.221,0.049,0.109,0.125,0.305,0.933,0.528,0.655,0.729,0.773,0.73,0.541,0.578,0.516,0.678,0.301,0.336,0.304,0.344,0.577,0.292,0.295,0.274,0.261,0.268,0.305,0.354,0.356,0.381,0.214,0.305,0.369,0.377,0.419,0.211,0.305,0.369,0.377,0.419,0.211,0.305,0.369,0.377,0.419,0.211,0.876,0.642,0.718,0.762,0.918,0.759,0.601,0.561,0.587,0.803,0.488,0.433,0.362,0.473,0.721,0.447,0.376,0.305,0.379,0.49,0.453,0.373,0.284,0.342,0.271,0.443,0.305,0.227,0.265,0.186,0.382,0.249,0.202,0.223,0.184,0.287,0.282,0.247,0.246,0.192,0.791,0.733,0.813,0.836,1.076,0.742,0.646,0.604,0.657,0.872,0.596,0.513,0.467,0.586,0.767,0.543,0.457,0.409,0.527,0.637,0.566,0.437,0.337,0.402,0.349,0.578,0.361,0.25,0.267,0.213,0.495,0.285,0.207,0.202,0.202,0.345,0.301,0.239,0.22,0.203,0.739,0.77,0.889,0.899,1.146,0.702,0.659,0.672,0.7,0.84,0.579,0.549,0.565,0.632,0.711,0.548,0.512,0.521,0.614,0.628,0.587,0.512,0.451,0.498,0.436,0.646,0.492,0.365,0.351,0.302,0.613,0.43,0.319,0.282,0.29,0.5,0.443,0.364,0.323,0.28,0.765,0.769,0.896,0.9,1.103,0.697,0.671,0.714,0.709,0.763,0.571,0.572,0.603,0.63,0.638,0.548,0.546,0.556,0.607,0.583,0.562,0.542,0.505,0.535,0.502,0.632,0.566,0.46,0.444,0.425,0.658,0.566,0.468,0.423,0.448,0.671,0.65,0.587,0.521,0.428,0.804,0.76,0.875,0.872,1.078,0.706,0.692,0.734,0.711,0.729,0.597,0.597,0.616,0.631,0.606,0.558,0.568,0.559,0.591,0.576,0.539,0.539,0.516,0.55,0.546,0.592,0.576,0.526,0.535,0.546,0.647,0.641,0.607,0.587,0.618,0.752,0.799,0.78,0.694,0.597,0.787,0.764,0.859,0.831,1.122,0.694,0.704,0.746,0.719,0.752,0.611,0.606,0.619,0.639,0.627,0.564,0.577,0.562,0.596,0.613,0.538,0.54,0.53,0.576,0.59,0.585,0.592,0.586,0.615,0.636,0.665,0.7,0.719,0.725,0.747,0.8,0.887,0.905,0.804,0.749,0.749,0.784,0.833,0.783,1.182,0.688,0.719,0.751,0.719,0.799,0.618,0.604,0.611,0.644,0.673,0.58,0.576,0.56,0.609,0.667,0.558,0.549,0.541,0.598,0.632,0.608,0.619,0.62,0.657,0.69,0.722,0.755,0.779,0.796,0.82,0.89,0.95,0.965,0.898,0.861,0.776,0.828,0.82,0.769,1.239,0.716,0.749,0.744,0.709,0.859,0.63,0.612,0.614,0.65,0.717,0.596,0.573,0.562,0.624,0.707,0.579,0.56,0.552,0.618,0.662,0.632,0.647,0.64,0.676,0.719,0.772,0.806,0.804,0.822,0.848,0.992,0.997,0.986,0.973,0.916,0.89,0.895,0.851,0.797,1.298,0.772,0.777,0.724,0.704,0.93,0.648,0.637,0.626,0.658,0.75,0.602,0.579,0.573,0.636,0.731,0.588,0.577,0.574,0.63,0.68,0.65,0.675,0.664,0.686,0.721,0.797,0.842,0.817,0.83,0.843,1.051,1.02,0.985,0.991,0.917,0.981,0.938,0.884,0.821,1.332,0.81,0.785,0.71,0.704,0.972,0.661,0.656,0.632,0.661,0.764,0.603,0.589,0.582,0.639,0.741,0.59,0.589,0.59,0.632,0.689,0.659,0.69,0.676,0.688,0.715,0.807,0.853,0.818,0.829,0.832,1.067,1.018,0.972,0.978,0.905);
float k1lutAt(int it,int id,float x){ int ix=int(clamp(floor(x),0.,3.)); float fx=clamp(x-float(ix),0.,1.); int b=(it*8+id)*5+ix; return mix(K1_LUT[b],K1_LUT[b+1],fx); }
float k1lut(float d,float px,float t){
 float ft=clamp((t-2.85)/.25,0.,10.999); int it=int(ft); ft-=float(it);
 float dp=d*1080.; int id=0; for(int i=1;i<7;i++) if(dp>K1_LD[i]) id=i;
 float fd=clamp((dp-K1_LD[id])/(K1_LD[id+1]-K1_LD[id]),0.,1.), x=px/.3556+2.;
 float a=mix(k1lutAt(it,id,x),k1lutAt(it,id+1,x),fd), b=mix(k1lutAt(it+1,id,x),k1lutAt(it+1,id+1,x),fd);
 return mix(1.,mix(a,b,ft),smoothstep(2.6,2.85,t));
}
//LUT_END
vec4 gSea; vec3 gGu; int gC; float gPh;   // 云海每个子采样只算一次（三个通道共用）；gTs=云海用的快门时刻（1/48 秒），gPh=剖面错开多少
vec3 k1shade(vec2 uv,float t){
 // ---- 镜头：贴着盘面往黑洞靠近 ----
 // 细环半径、圆心位置都是照参考逐帧量出来的：前 2 秒慢慢变大，之后加速，最后略收
 float x2=t-2., x3=t-2.05;
 float rhoR=(.5245+.0115*t+.00725*(x2+sqrt(x2*x2+.04))-.0055*k1sq(max(t-4.4,0.)/1.2))*.984;   // 细环在画面上的半径
 float sn=sin(atan(rhoR/(K1_RING*K1_F)));
 float D=2.598/sn; D=2.598/sn*sqrt(1.-1./D); D=2.598/sn*sqrt(1.-1./D); D=2.598/sn*sqrt(1.-1./D);   // 由半径反推镜头离黑洞多远
 vec2 c=vec2(-.0165-.0089*(x3+sqrt(x3*x3+.04)),.1523+.005*smoothstep(2.,2.9,t)-.006*smoothstep(3.,3.8,t))+shake(.0025).xy;   // 黑洞中心在画面上的位置
 vec3 ro=vec3(0.,D*K1_ELEV,-D);
 mat3 C=cam(ro,vec3(0.),.006*sin(t*.5+1.));
 vec2 p=uv-c;                                                    // 屏幕坐标（横线、云面、各种高度用）
 vec2 pb=vec2(p.x,p.y/K1_SQ);                                     // 黑洞层坐标：参考画面里细环竖向比横向长 2.65%（量了 4 帧，很稳；像变形宽银幕镜头）→ 黑洞层整体竖向拉长这么多
 float dy=p.y, rho=length(pb), psi=atan(pb.y,pb.x);
 // 横线（盘面近侧）：起先几乎正好穿过环心，3s 后往下沉一点，而且右边比左边略高（照参考逐列量的）
 float ly=dy+K1_LY-.0024*smoothstep(1.6,2.6,t)+.0038*smoothstep(3.1,3.7,t)-.012*max(p.x-.3,0.)*(1.-smoothstep(3.,3.8,t))-(.009*p.x+.006*max(p.x-.1,0.))*smoothstep(3.,3.8,t);

 // ---- 亮线以上的风（每个子采样算一次）：x=横着刮过光带的黑烟  y=拱门里的丝  z=被扯出去的亮烟 ----
 float guR=smoothstep(-.3,.3,p.x), guL=1.-guR;
 if(gC==0)gGu=ly>-.002&&t>2.1?vec3(k1wind(rot(mix(.05,-.42,guR))*p*mix(vec2(10.,11.5),vec2(15.,13.),guR)+vec2(gTs*11.5,guR*31.),.012,3.,gTs*4.5,0.).x,
                                   k1wind(rot(-.24)*p*vec2(6.5,6.)+vec2(gTs*8.,5.),.006,17.,gTs*6.,0.).x,
                                   k1wind(rot(-.3)*p*vec2(15.,13.)+vec2(gTs*13.,9.),.012,29.,gTs*4.5,0.).x):vec3(0.);
 guR*=smoothstep(2.7,3.15,t)*(1.-smoothstep(3.9,4.5,t)); guL*=smoothstep(2.12,2.3,t)*(1.-smoothstep(3.1,3.6,t));
 {float r0=rho/rhoR;                                             // 光带和细环也被风扯得一抖一抖：外沿抖得多 → 毛边，细环只抖一两个像素
  pb.x+=smoothstep(0.,.04,p.y)*(guR*mix(.006,.075,smoothstep(1.3,1.55,r0))+guL*smoothstep(2.6,2.9,t)*mix(.003,.03,smoothstep(1.3,1.55,r0)))*(gGu.z+.5*gGu.x)
   +smoothstep(0.,.03,p.y)*smoothstep(3.05,3.6,t)*(gPh-.5)*(.003+.027*smoothstep(1.08,1.2,r0));    // 3.2s 以后光带的边化开（8 个子采样横着错开）
   rho=length(pb); psi=atan(pb.y,pb.x);}

 // ---- 黑洞层（超采样在 main 里统一做） ----
 vec3 cd,cr,vE; float esc;
 gT=t; gR=rhoR; gP=pb;
 BHk1(ro,C*normalize(vec3(pb,K1_F)),cd,cr,vE,esc);

 float F=pow(smoothstep(2.4,4.6,t),1.3)*(1.-.2*exp(-k1sq((t-3.4)/.13)));                          // 雾被照亮的程度 0→1（照参考：3.5s 约四成，4.5s 就到头）
 float up=smoothstep(-.12,.2,sin(psi));                           // 线上方=1
 float rgt=smoothstep(-.9,.9,p.x);                                // 右侧=1
 float rgt01=smoothstep(-.3,.3,p.x);
 float sides=smoothstep(.15,.5,abs(cos(psi)));                    // 左右两侧=1，正上正下=0

 // 细环一段一段亮起来（照参考编排）；上方两条竖弧后来变粗、变亮、带辉光
 float aa=atan(abs(pb.y),abs(pb.x));
 float rnz=n3(vec3(psi*5.,t*3.,2.));
 float rm;
 if(p.y>0.){
  if(p.x>0.){                                                     // 右竖弧：跟着右上光片从横线往上长
   float hUR=(.05+.17*smoothstep(0.,.9,t)+.12*smoothstep(1.35,1.8,t))*(.8+.4*n3(vec3(t*2.3,7.,1.)))+.3*smoothstep(1.7,1.95,t);
   rm=smoothstep(.025,-.025,p.y-hUR+.015)*mix(.22,1.,smoothstep(.05,-.05,p.y-(.167+.1*smoothstep(1.9,2.2,t)+.25*smoothstep(2.3,2.6,t))));   // 亮的一截跟着右上光带往上走，再往上先只是暗暗的一条
  }else                                                           // 左竖弧：前面只偶尔闪一下，1.5s 后亮起来
   rm=smoothstep(-.03,.03,p.y-.1+.12*smoothstep(1.8,2.15,t))*mix(.08*smoothstep(.6,.75,n3(vec3(psi*16.,t*3.,2.)))*smoothstep(.4,.7,t)*smoothstep(.27,.2,p.y),1.,.3*smoothstep(1.4,1.75,t)+.7*smoothstep(1.95,2.2,t));
 }else{                                                           // 下面 U 弧：开场左下先闪一段，之后从两头往下合拢
  float lf=1.-rgt01;
  float fU=.50+.1*smoothstep(.55,.8,t)+.12*smoothstep(.8,1.,t)+.16*lf+.95*smoothstep(1.15,2.,t);
  rm=k1sq(smoothstep(.05,-.16,aa-fU))*smoothstep(mix(.5,.7,lf),mix(.62,.85,lf),t)*mix(1.,2.2,lf);
  float pc=psi+mix(1.85,1.71,t/.4), hw=.77*(1.-t/.45);
  rm=max(rm,smoothstep(.08,-.08,abs(pc)-hw)*mix(1.,.3,smoothstep(.05,.25,t))*smoothstep(.5,.35,t));
 }
 rm*=mix(.6+.8*rnz,1.,smoothstep(1.4,2.1,t));
 float ea=up*mix(.5*smoothstep(1.5,1.9,t)+.5*smoothstep(2.15,2.4,t),.62*smoothstep(1.5,1.9,t)+.38*smoothstep(2.,2.2,t),rgt01)*smoothstep(.255,.125,p.y-mix(.045,.07,rgt01)*smoothstep(2.0,2.4,t));                                   // 上面两条竖弧 1.8s 就已经粗、亮、带金黄辉光（照参考量的），2.7s 以后接回原来的曲线
 float gr=mix(1.6,5.,max(smoothstep(2.,3.6,t)*up,0.45*ea));
 float hit=exp(-k1sq((t-2.52)/.1))+.4*exp(-max(t-2.52,0.)/.45)*step(2.52,t);   // 对着音乐 2.4s 的爆点：细环整圈提亮一下，再慢慢落回
 vec3 ring=cr*gr*rm*(1.+.9*hit)*(1.-.9*up*smoothstep(3.2,3.9,t));
 float dr=rho-rhoR;
 float rw=.0022+.0032*max(smoothstep(2.2,3.05,t),mix(0.75,0.75,rgt01)*ea)+.0095*smoothstep(mix(3.1,3.3,rgt01),mix(3.8,4.2,rgt01),t)+.004*smoothstep(3.6,5.2,t);   // 竖弧半宽（照参考量的）
 float thick=max(smoothstep(2.2,3.2,t),mix(0.75,0.45,rgt01)*ea)*up*rm;
 float bun=smoothstep(.004,.012,rw);                                 // 弧变粗以后才分得出一束束细环
 vec3 ab=k1rings(dr*230.,psi*2.2+t*.12,11.);
 float aP=exp(-pow(abs(dr)/rw,mix(2.,1.75,bun)));
 float aW=exp(-k1sq(dr/(rw*.3)))*(.4+.6*ab.z)+.5*ab.z*aP;         // 中心一丝白炽
 vec3 arc=vec3(1.,.88,.56)*mix(1.3,3.,smoothstep(2.6,3.6,t))*thick*aP*mix(1.,exp(-ab.x*.3)*(.85+.3*ab.y+.4*ab.z),bun)
         +mix(vec3(1.,.78,.5),vec3(1.,.72,.3),smoothstep(2.6,3.4,t))*rm*(.25+.75*up)*mix(.05,.35,max(smoothstep(2.,4.,t),0.25*ea))*mix(.7,1.,rgt)*mix(1.,.65,rgt01*smoothstep(3.1,3.5,t)*(1.-smoothstep(3.8,4.3,t)))*exp(-abs(dr)/(mix(.01,.04,smoothstep(2.,4.5,t))*(dr>0.?mix(1.,.55,smoothstep(3.1,3.5,t)):1.)))
           *(1.+step(dr,0.)*mix(0.,1.6,rgt)*smoothstep(3.7,4.4,t));   // 后半段弧的里侧多一层暖光（右边更宽）
 // 厚光带：两侧亮，正上正下暗；整体由橙红慢慢烧到奶白
 float gd=18.+22.*smoothstep(2.8,4.6,t);
 vec3 hotB=cd*gd*mix(.03,1.,sides), hot=ring+arc;
 float pk=dy<0.?1.-smoothstep(1.,1.5,t):0.;                        // 开场下面那几块碎片偏粉：最亮处是三文鱼粉白，不是奶黄（照参考量的）
 hotB.gb*=mix(vec2(1.),vec2(.7,.75),pk);
 hotB.gb+=(dy<0.?mix(vec2(.045,.05),vec2(.07,.065),smoothstep(1.3,2.2,t)):vec2(.07,.065))*(1.-exp(-hotB.r/.18));   // 下面两条前 2 秒周围还没有雾：暗处是正红，不发灰
 hotB.g+=.3*max(hotB.r-1.5,0.)*smoothstep(0.,.5,1.-hotB.g/max(hotB.r,1e-3))*(1.-pk);                                    // 越亮越黄：暗红 → 橙 → 金黄 → 奶黄（照参考的颜色量出来的）
 {float lo=dy<0.?smoothstep(1.9,2.4,t):0.; hotB.g*=mix(1.,mix(.92,.52,smoothstep(.15,3.,hotB.r)),lo); hotB.b*=mix(1.,.42,lo);}      // 2.5–3.0s 下面两条光带是橙的：外沿红橙，往里才到金黄（照参考量的）
#ifdef K1_DEBUG
 hot+=vec3(0.,.6,0.)*smoothstep(.0015,0.,abs(dr));
#endif

 // ---- 贴着盘面的云雾层（星球云面）：没被照亮时只是一条暗带；近沿从镜头下方扫过，把下面的 U 弧挡掉 ----
 float d=max(-ly,0.);
 float eB=-.2535-.08*smoothstep(2.05,2.6,t)-.035*smoothstep(2.6,2.9,t)-.09*smoothstep(2.85,3.1,t)-.32*smoothstep(3.08,3.45,t), eT=.045+.02*smoothstep(2.6,3.,t);
 float dL=-.022+.03*smoothstep(2.25,2.4,t)-.045*smoothstep(2.42,2.55,t)+.03*smoothstep(2.62,2.72,t)-.02*smoothstep(2.82,2.92,t)+.037*smoothstep(3.02,3.12,t);
 float dR=-.022+.018*smoothstep(2.33,2.45,t)-.02*smoothstep(2.5,2.65,t)+.01*smoothstep(2.92,3.02,t)+.064*smoothstep(3.2,3.3,t);   // 参考里云沿不是匀速往下扫，而是一顿一顿地涌
 float eL=eB-.65*eT+dL, eR=eB+.6*eT+dR;              // 近沿在左、右两条光带处的高度分开定（照参考里两条光带被切掉的位置逐帧量的）
 float edge=mix(eL,eR,clamp((p.x+.65)/1.25,0.,1.))+eT*(p.x-clamp(p.x,-.65,.6))+.012*(fbm3(vec3(p.x*1.7,t*.45,4.))-.5)+.03*(n3(vec3(p.x*8.,dy*70.,t*1.3))-.5);   // 近沿位置照参考量的：2.4s −.28，2.8s −.36，3.0s −.43，3.2s −.52，3.4s 出画；右边比左边高
 float vs=mix(.8,1.,smoothstep(2.3,2.8,t));                        // 云雾近沿：没动之前边比较利落，扫下去时变软
 float sE=dy-edge;                                                 // >0 = 已经在云雾层里
 float veil=ly<0.?smoothstep(-.09*vs,.07*vs,sE):0.;
 float toe=smoothstep(2.4,2.7,t)*(.75+.5*n3(vec3(p.x*6.,dy*40.,t*1.5)));
 float sEh=sE+.02*(1.-smoothstep(2.2,2.7,t))*(k1n2(vec2(p.x*26.,t*1.5),61.)+.5*k1n2(vec2(p.x*80.,t*2.),62.)-.75)+.03*smoothstep(2.3,2.7,t)*(n3(vec3(rho/rhoR*9.,t*.6,4.))-.5)-.012;               // 光带一丝一丝的，各自被挡到的高度不一样 → 端头是毛的，不是一刀切平
 float vH=vs*mix(.85,.45,smoothstep(2.1,2.6,t));
 float veilH=dy<0.?smoothstep(-.14*vH,.02*vH,sEh):0.;               // 发光的东西被挡掉的位置比云面露出来的位置略靠下
 float T=dy<0.?exp(-2.6*toe*k1sq(clamp((sEh+.24)/.24,0.,1.)))*(1.-veilH):1.;   // 厚光带的透过率
 float TS=dy<0.?smoothstep(.02,-.1,sE)*(.35+.65*smoothstep(.55,1.2,k1mist(vec2(p.x*3.+t*.6,dy*9.),t,66.))):1.;                // 光带旁边那团烟：上沿慢慢化开，横着飘
 float TR=dy<0.?(1.-veilH)*exp(-5.*smoothstep(3.07,3.24,t))*(1.-smoothstep(3.2,3.32,t)):1.;         // 下面那段细弧：3.1s 起整段淡掉
 if(gC==0)gSea=ly<0.&&t>2.2?k1sea(p.x,d,k1seaX(gTs),gPh):vec4(1.,0.,0.,0.);
 float seaK=mix(mix(2.1,1.35,smoothstep(3.1,3.6,t)),K1_SK,smoothstep(3.6,4.4,t));                 // 反差：刚亮起来时大（一片亮一片黑），雾起来以后低
 float rim=gSea.y*smoothstep(.0,.05,d);
 float relief=max(1.+seaK*(gSea.x/K1_SM-1.)*smoothstep(.002,.03,d),.12);
 vec3 dtint=mix(vec3(.93,.98,1.08),vec3(1.03,1.,.96),smoothstep(.75,1.25,relief))*(1.+gSea.z*vec3(.15,-.05,.04))*mix(vec3(1.),vec3(1.14,1.02,.86),rim)
            *mix(vec3(1.25,1.06,.86),vec3(1.,.985,1.03),smoothstep(.03,.2,d));   // 影子发蓝、朝光的亮边发暖；一片偏紫一片偏橄榄；越靠近地平线越暖
 vec3 sc=mix(vec3(.95,1.,1.1),vec3(.83,1.,1.2),F)*dtint;
#if K1_CAL
 relief=1.;
#endif
 // 照亮的范围（下沿）也被风撕成一舌一舌的，跟着云一起往左冲
 float gu=3.6*gSea.w;
 float dw=d*exp(clamp(gu*mix(1.5,.6,smoothstep(3.9,4.8,t)),-1.2,mix(.7,.3,smoothstep(3.65,3.95,t)))*smoothstep(.02,.08,d)*smoothstep(2.9,3.2,t));
 vec3 surf=sc*(.016*smoothstep(3.3,4.6,t)+.115*exp(-dw*dw/.09)*F)*relief;          // 先亮地平线附近，远处（画面下方）晚一点才亮
 surf+=vec3(.97,1.,1.06)*.022*smoothstep(2.3,3.4,t)*(1.-.7*F)*exp(-d*7.)*relief;

 // ---- 横线（正侧面的盘面）：先从右往左显出一条暗红细线，后来变粗、变亮、发光 ----
 float xn=smoothstep(-.8,.5,p.x);                                  // 0=最左 1=右半边
 float lf0=.25-.36*t-.45*smoothstep(1.8,2.35,t);
 float lrev=smoothstep(lf0,lf0+.45,p.x);                           // 前沿：1.0s 到画面中间偏左，1.5s 到左三分之一，2.2s 才到左边
 float ldt=t-3.35-.4*(1.-xn)*(1.-xn);                            // 变粗、烧白：3.35s 从右边开始，左边晚一点
 float grow=smoothstep(0.,.75,ldt), lthk=smoothstep(-.1,1.25,ldt);   // 亮得快、粗得慢（参考：3.4s 还是 7px 细线，3.6s 约 20px，4.0s 约 30px，4.4s 约 40px）
 float lts=3.30-.34*clamp(p.x,-.4,.16)-.55*clamp(p.x-.16,0.,.5);     // 烧亮的前沿：右边 3.1s，中间 3.35s，左边 3.45s（照参考逐列量的）
 float lhx=exp(-k1sq((p.x-.17)/.2));                               // 细环右脚那一段烧得最快
 float lb=smoothstep(0.,.25,t-lts), lg=smoothstep(.02,.3,t-lts);   // lb=亮度（快：先烧成很亮的三文鱼红） lg=再由红烧到黄白（慢半拍）
 float lbg=max(lb,grow), lgg=max(lg,grow);
 float lI=mix(.085,.36,smoothstep(1.8,3.,t))+.25*smoothstep(3.1,3.5,t)+2.2*lbg+1.*lgg;
 float lx=mix(mix(.4,1.,smoothstep(0.,.7,abs(p.x)))*mix(.7,1.35,rgt),mix(mix(.35,1.5,xn*xn),1.,lbg),smoothstep(2.8,3.4,t));
 lx*=mix(1.,mix(1.5,.6,smoothstep(-.45,.3,p.x)),smoothstep(2.,2.5,t)*(1.-smoothstep(2.9,3.3,t)));   // 2.5s 前后左半段比右半段亮
 float lpat=mix(1.,.25+1.5*smoothstep(.25,.75,n3(vec3(p.x*4.5-t*.3,t*.7,5.))),smoothstep(2.2,2.8,t)*(1.-lbg));   // 烧亮之前一段亮一段暗
 float lump=.7+.4*n3(vec3(p.x*4.+t*.25,t*.35,3.))+.25*n3(vec3(p.x*13.-t*.4,t*.5,13.));           // 亮线粗细一段一段不一样
 float lw=mix(.0016,.0022,smoothstep(2.6,3.4,t))+.0062*lthk*lump*mix(.85,1.3,smoothstep(-.4,.55,p.x));   // 右边比左边粗（照参考逐列量的）
 vec3 lc=mix(mix(vec3(1.,.34,.2),mix(vec3(1.,.22,.14),vec3(1.,.165,.11),lb),smoothstep(1.6,2.4,t)),vec3(1.,.8,.3),max(grow,.8*lg));   // 细的时候一直是红的（外加一点灰底，见下），变粗才烧成黄白
 // 烧粗以后是一条翻滚的热气：一团一团往左滚；上沿毛糙、窜着小火舌，下沿被云顶压着、平一些
 float xs=p.x+.42*t, t1=n3(vec3(xs*4.3,t*.9,7.)), t2=n3(vec3(xs*12.,t*1.9,17.)), t3=n3(vec3(xs*31.,t*3.4+ly*60.,27.)), t4=n3(vec3(xs*77.,t*5.+ly*150.,37.));
 float gz=max(grow,.7*lb);
 float lyw=ly+.0042*smoothstep(3.1,3.5,t)+(.006*(t1-.5)+.0025*(t2-.5))*gz;
 float wU=lw*mix(1.,.62+.6*t1+.55*t2+.3*(t3-.5)+.13*(t4-.5),gz), wD=lw*mix(1.,.85+.4*t2+.15*(t3-.5),gz);   // 上、下半边各自的粗细
 float lwe=lyw>0.?max(wU,.0012):max(wD,.0012);
 float e2=lyw*lyw/(lwe*lwe);
 float core=exp(-mix(e2,pow(e2,1.1),grow));
 float fringe=exp(-e2/mix(3.,2.4,grow));                           // 亮芯外面一圈橙边
 float topred=exp(-k1sq((ly-.0118-.0028*(t1-.5)-.0016*(t2-.5))/(.0012+.0022*t2*t1)))*(.6+.8*smoothstep(.3,.7,n3(vec3(xs*6.,t*.6,47.))))*smoothstep(-.89,-.8,p.x)*(1.-smoothstep(.1,.45,p.x));   // 上沿外面另有一条细红线（左半边明显，往右并进亮线）
 float gas=n3(vec3(xs*13.+2.*t2,lyw*190.+3.*t1,t*1.6))*.6+n3(vec3(xs*37.,lyw*420.+4.*t2,t*2.6+5.))*.4;     // 热气里面一缕亮一缕暗
 float fz=lb*(1.-.65*smoothstep(3.9,4.8,t)), fy=ly+.0016*(t1-.5)*2.+.0022*(t2-.5);                           // 3.2–4.2s 亮线上下裂成几股火丝，一截粗一截细，被风往左扯
 float strand=smoothstep(.42,.78,n3(vec3(xs*5.+fy*120.,fy*310.,t*1.1+3.)))*.65+smoothstep(.45,.8,n3(vec3(xs*13.+fy*260.,fy*620.+3.*t1,t*1.9+8.)))*.5;
 strand*=smoothstep(-.013,-.004,fy)*(1.-smoothstep(.010,.0165,fy))*fz;
 float lh=mix(.006,.004,smoothstep(2.9,3.3,t))+.012*smoothstep(3.3,4.8,t);
 float halo=exp(-abs(lyw)/lh);
 float lAmt=lI*lx*lrev*lpat*mix(mix(.25+.75*smoothstep(1.2,1.8,t),1.,smoothstep(.2,.5,p.x)),1.,max(grow,smoothstep(2.6,3.,t)))*mix(.75,1.,max(grow,lb));   // 细线（近侧盘面最里那条边）：中间那一段晚一点才亮

 surf+=vec3(1.,.74,.5)*lAmt*.05*exp(-d*50.)*smoothstep(2.8,3.6,t)*relief*mix(.35,mix(.55,1.,rgt01),smoothstep(.12,.6,abs(p.x)));    // 表面在亮线下方被照亮（中间弱）
 float kS=mix(20.,14.,smoothstep(3.,3.7,t))+5.*smoothstep(4.2,5.2,t);
 float aR=(.25*smoothstep(2.6,3.1,t)+.05*smoothstep(3.1,3.6,t))*mix(smoothstep(.3,.8,p.x)*(1.-.4*smoothstep(.78,.9,p.x)),smoothstep(.12,.8,p.x),smoothstep(3.5,3.9,t))+.24*smoothstep(3.6,4.4,t)*smoothstep(.12,.8,p.x)+.6*smoothstep(3.6,4.6,t)*smoothstep(.52,.76,p.x)+.035*smoothstep(2.6,3.1,t)*(1.-smoothstep(3.3,3.8,t));
 float aL=(.17*smoothstep(2.6,3.1,t)-.09*smoothstep(3.6,4.3,t))*smoothstep(-.1,-.7,p.x);
 float aL2=(.2*smoothstep(2.6,3.1,t)+.25*smoothstep(3.6,4.1,t)-.15*smoothstep(4.6,5.2,t))*smoothstep(-.64,-.88,p.x);
 surf+=mix(vec3(1.,.8,.62),vec3(1.,.75,.42),smoothstep(3.1,4.,t))*(aR*exp(-d*kS)+aL*exp(-d*mix(28.,10.,smoothstep(3.4,4.1,t))))*(.7+.3*relief)+vec3(1.,.86,.66)*aL2*exp(-d*9.)*(.7+.3*relief);   // 两侧光带脚下的暖光
 float ugR=smoothstep(.42,.6,p.x)*(.2*smoothstep(.2,.5,t)+.2*smoothstep(1.8,2.6,t))*(1.-mix(.75,.5,smoothstep(2.2,2.6,t))*smoothstep(.72,.84,p.x)), ugL=smoothstep(-.42,-.6,p.x)*.09*smoothstep(2.2,2.7,t);
 float ug=(ugR+ugL)*(1.-smoothstep(2.7,3.3,t));                    // 光带脚下：盘面近侧被照亮，贴着横线往下铺一层暖光（右边开场就有，左边 2.3s 起；3s 后交给上面那一段）
 surf+=vec3(1.,.72,.55)*(ug*.6*exp(-d/.012)+(ugR+1.4*ugL+.03*smoothstep(-.25,.45,p.x)*smoothstep(.6,1.6,t))*(1.-smoothstep(2.7,3.3,t))*.17*exp(-d/.04))*(.75+.25*relief);
 surf*=(1.-.2*smoothstep(3.4,3.8,t)*exp(-k1sq((d-.08)/.07)))*k1lut(dw,p.x,t)*(1.+mix(.4,.1,smoothstep(4.1,4.5,t))*smoothstep(3.5,3.8,t)*exp(-k1sq((d-.3)/.08))+.14*smoothstep(3.3,3.6,t)*exp(-k1sq((d-.14)/.045)))*mix(mix(vec3(1.01,.96,.95),vec3(1.04,.93,.99),smoothstep(3.6,4.4,t))*mix(vec3(1.),vec3(1.06,1.02,.72),smoothstep(.25,.6,p.x)*smoothstep(3.3,4.2,t)),mix(vec3(.98,1.,1.09),vec3(1.02,1.,1.),smoothstep(3.9,4.6,t)),smoothstep(.035,.15,d))*mix(vec3(1.),vec3(1.,.985,1.1),smoothstep(.2,.45,d));   // 贴着亮线偏粉褐，往下很快转成灰蓝（照参考量的）
 // 光带旁边贴着一层发蓝的烟：跟着亮的那一段走，里侧（朝细环那边）铺得宽，横向拉丝
 float wS,thS,gS; k1grow(dy<0.&&ly>0.?vec2(pb.x,abs(pb.y)+.0005):pb,t,.1,0.,wS,thS,gS);   // 亮线和盘面之间那十几个像素算“线上方”：上面光带旁的烟一直接到亮线（不然线头上方会露出下面光带的一小条灰杠）
 float q=rho/rhoR-mix(1.41,1.27,rgt01);
 float hzA=pow(wS*gS,.6)*smoothstep(.7,.2,thS)*sides;
 float hz=exp(-q*q/(q<0.?(dy<0.?.0015:mix(.09,.045,rgt01)):mix(.012,mix(.012,.004,smoothstep(1.6,2.,t)),rgt01*up)))*hzA*mix(1.,mix(.1,.4,smoothstep(1.8,2.4,t)),rgt01);   // 左边铺得宽（一直淡到细环），右边只贴着光带
 float hzN=(q<0.?min(1.,exp((q+mix(.05,.07,rgt01))/.035)):exp(-q/.03))*hzA;                // 紧贴光带里沿的一小圈暖光（约 20 像素就淡掉）
 float wpol=k1mist(vec2(p.x*2.6+t*.25,p.y*6.),t,23.);                          // 飘着的软云（不绕圈，不然像指纹）
 hz*=(.3+.5*wpol+.4*n3(vec3(p.x*3.+t*.2,p.y*24.,t*.6)))*mix(.35,1.,smoothstep(.3,1.6,t));
 // 开场右上那一小片亮起来的时候，它和细环之间先腾起一团暖灰的烟（0.3–0.7s 最浓，1s 散掉）
 float rr=rho/rhoR, hp=.03+.128*smoothstep(.15,.85,t);
 float puff=(rr<1.02?2.*exp(-k1sq((1.02-rr)/.09)):1.+exp(-k1sq((rr-1.02)/.03)))*(1.-smoothstep(1.2,1.25,rr))*exp(-1.4*k1sq(p.y/(hp+.035)))*step(0.,p.y)*step(0.,p.x)
           *.13*smoothstep(.2,.4,t)*(1.-.95*smoothstep(.55,.95,t))*(1.-smoothstep(1.2,1.6,t))*.6*smoothstep(.2,1.25,k1wisp(vec2(psi*2.4-t*.25,rr*5.),t*1.5,41.));
 // 合成：发光的东西先被云雾挡、再烧到顶（最亮处是奶黄：蓝通道先封顶），这样被挡暗的地方退回橙红而不是发绿
 float kT=mix(.97,.6,smoothstep(2.2,2.8,t));
 vec3 hb=hotB*pow(T,kT); if(dy<0.){float e0=smoothstep(1.6,2.3,t); hb.g=min(hb.g,hb.r*mix(mix(.29,.13,e0),mix(.72,.6,e0),smoothstep(.2,mix(4.5,6.5,e0),hb.r))); hb.b=min(hb.b,hb.g*mix(1.,.85,e0));}
 float pe=up*rgt01*smoothstep(3.3,4.3,t), rw2=rho/rhoR+.05*(k1n2(vec2(psi*5.-t*.3,rho/rhoR*9.),71.)-.5);
 float gcap=mix(4.08,1.02,pe*smoothstep(1.33,1.47,rw2))*mix(1.,.5,pe*(.5*exp(-k1sq((rw2-1.075)/.035))+.45*exp(-k1sq((rw2-1.36)/.012))));   // 右上：奶黄里夹着一两道桃色，外沿是桃色
 hot+=pe*vec3(3.2,2.5,.8)*exp(-k1sq((rho/rhoR-1.04)/.022));      // 细环和亮带之间不留灰缝
 vec3 hc=k1soft(hb,vec3(4.08,gcap,mix(mix(.3,.45,smoothstep(1.,2.5,t))+.05*smoothstep(3.,4.4,t),mix(1.2,.72,smoothstep(2.8,4.4,t)),min(gW,1.))*mix(1.,.62,min(gY,1.))*(dy<0.?.72:1.)))*pow(T,1.-kT)+k1soft(hot*TR,vec3(4.08,4.08,mix(.45,mix(.8,.58,smoothstep(3.2,4.2,t)),min(aW*thick*smoothstep(2.6,3.4,t),1.))));
 float burn=smoothstep(.6,3.4,hc.g);                               // 烧白的地方看不见雾（不然奶黄会被雾冲成灰白）
 float qi=rho/rhoR-mix(1.335,1.2,rgt01);
 float wl=k1mist(vec2(p.x*2.4+t*.3,p.y*6.5),t,61.);            // 下面两条光带里侧飘着的烟：横着拉的一缕一缕，贴着光带的一小圈偏暖，远一点发蓝灰
 float hzW=(qi<0.?.45*exp(qi/.035)*mix(1.,mix(1.,.5,smoothstep(2.6,2.8,t)),rgt01)+2.*mix(.3,1.,smoothstep(1.2,1.6,t))*mix(1.,mix(.6,.15,smoothstep(2.6,2.8,t)),rgt01)*exp(qi/.15)*smoothstep(.8,1.3,wl):exp(-qi/.03))*pow(wS*gS,.6)*sides*mix(.5,1.,smoothstep(1.8,2.4,t))*(ly<0.?1.:0.);   // 只在亮线以下（亮线和盘面之间那十几个像素里不画，不然线头上方会多出一小条灰杠）
 if(ly<0.){float eh=mix(.35,1.,smoothstep(1.,1.8,t)); hz*=.2*eh; hzN*=.5*eh;}
 // 2.0–2.6s 下面两条光带里侧各贴着一团被照亮的浓烟：右边那团又浓又亮（贴着光带上半截），左边的淡、偏下（照参考的横向剖面量的）
 float af=.59+.2*smoothstep(2.1,2.35,t)+.08*smoothstep(2.35,2.6,t)+.38*smoothstep(2.6,2.85,t);
 float clA=.62*rgt01*smoothstep(.2,.38,aa)*(1.-smoothstep(af-.08,af+.08,aa));
 float clN=max(.39*smoothstep(1.85,2.1,t)+.04*smoothstep(2.1,2.35,t)-.37*smoothstep(2.4,2.62,t)-.06*smoothstep(2.65,2.85,t),0.);
 float clL=(1.-rgt01)*.36*smoothstep(1.9,2.2,t)*smoothstep(.5,.75,aa);
 float hzC=ly<0.&&qi<0.?(clA*(clN*exp(qi/.075)+.05*smoothstep(1.9,2.1,t)*(1.-smoothstep(2.62,2.85,t))*smoothstep(.93,1.,rho/rhoR))+clL*exp(qi/.062)*pow(wS*gS,.6))*(.7+.6*smoothstep(.6,1.3,wl)):0.;
 float qo=rho/rhoR-1.34, hzO=ly<0.&&qo>0.?clA*smoothstep(1.85,2.1,t)*(1.-smoothstep(2.35,2.55,t))*(.13*exp(-qo/.045)+.03*exp(-qo/.25))*(.7+.6*smoothstep(.6,1.3,wl)):0.;
 hz*=mix(1.,mix(1.,.6,smoothstep(.15,.3,p.y)),rgt01*smoothstep(2.5,2.8,t));   // 右上高处那层烟 2.6s 后淡一些（照参考量的）
 float gapL=smoothstep(.98,1.06,rho/rhoR)*(1.-smoothstep(1.25,1.42,rho/rhoR))*(1.-rgt01)*up*smoothstep(2.55,2.85,t)*(1.-F);
 float hgt=smoothstep(.1,.2,ly), fo=1.-(.3+.35*smoothstep(3.3,3.55,t))*rgt01*hgt*smoothstep(1.4,1.7,rho/rhoR)*smoothstep(2.95,3.25,t)*(1.-smoothstep(3.6,4.5,t)), dipR=1.-.4*rgt01*hgt*exp(-k1sq((t-3.35)/.13));   // 右上亮带外面：3–4.4s 雾还没被照亮（参考是暗红的烟）；右边 3.25s 前后整体暗一拍
 vec3 tintO=mix(vec3(1.),vec3(1.18,.93,.9),rgt01*smoothstep(1.4,1.7,rho/rhoR)*smoothstep(2.9,3.2,t)*(1.-smoothstep(3.6,4.4,t)));   // 右上亮带外面的烟被外沿那层红光染暖
 vec3 col=hc+vec3(.86,.9,.98)*tintO*(.24*hz*(1.-.42*(1.-rgt01)*up*smoothstep(2.3,2.6,t)*(1.-smoothstep(3.,3.5,t)))*(1.-.5*F)*(1.-veil)*fo*(1.-burn*smoothstep(3.,3.6,t))+.05*gapL)+vec3(1.,.88,.74)*.2*hzN*(.7+.3*wpol)*(1.-.6*F)*(1.-veil)*(1.-burn)+mix(vec3(1.,.85,.7),vec3(.8,.87,1.),smoothstep(.02,.1,-qi))*.15*hzW*mix(.8,1.3,rgt01)*T+vec3(1.,.93,.86)*puff+mix(vec3(1.,.87,.68),vec3(.95,.93,.93),smoothstep(.02,.09,-qi))*hzC*TS*(1.-burn)+mix(vec3(1.,.5,.48),vec3(.9,.78,.8),smoothstep(.02,.12,qo))*hzO*TS*(1.-burn)+surf*veil;
 {float rq=rho/rhoR, lowE=smoothstep(2.62,2.85,t)*(1.-smoothstep(3.02,3.3,t));   // 2.6–3.1s 镜头贴着云顶扎进一层薄雾：下面两条光带和 U 弧把雾丝照亮（一缕一缕横着飘），随后被云面吞掉
  if(dy<0.&&lowE>0.){
   float lw3=k1mist(vec2(p.x*2.2+t*.5,p.y*5.5-p.x*.8),t*1.3,53.);
   float zone=smoothstep(.6,1.,rq)*(1.-smoothstep(1.3,1.55,rq))+.45*smoothstep(.35,.9,rq)*step(rq,1.);
   float lpch=smoothstep(.35,.75,n3(vec3(p.x*1.8+t*.2,p.y*4.,t*.4+7.)))*mix(1.9,1.1,rgt01);            // 成团出现，左边更浓
   col+=mix(vec3(.9,.93,1.),vec3(1.,.86,.74),exp(-abs(rq-1.2)/.12))*.05*lowE*zone*lpch*smoothstep(.25,.75,-sin(psi))*(1.+1.3*sides*exp(-abs(rq-1.22)/.12))*(.15+.85*smoothstep(.6,1.4,lw3))*(1.-.8*veil)*(1.-.85*burn);
  }}
 {float rq=rho/rhoR;   // 2.1–2.7s 右竖弧两侧先腾起一团灰白的雾（比整体的雾早半秒）
  float hb=(rq<1.?1.1*exp((rq-1.)/mix(.09,.045,smoothstep(.05,.22,p.y))):(.5+.55*smoothstep(1.05,1.2,rq))*(1.-smoothstep(1.25,1.38,rq))*mix(.68,1.,smoothstep(.08,.18,p.y)))*rgt01*smoothstep(0.,.06,p.y)*(1.-smoothstep(.1,.32,p.y));
  col+=mix(vec3(.9,.95,1.),vec3(1.,.93,.86),step(1.,rq))*.11*smoothstep(2.05,2.3,t)*(rq<1.?(1.-.3*smoothstep(3.3,4.,t))*mix(1.,1.-smoothstep(.12,.28,p.y),smoothstep(2.65,2.85,t)):1.-smoothstep(2.65,2.85,t))*hb*(.25+.75*wpol)*(1.-.85*burn);}

 {float rq=rho/rhoR, yb=.055*(1.-smoothstep(2.35,2.85,t));   // 2.3s 起左竖弧两侧也腾起一层灰雾：下沿跟着左上光带的脚往下走，里侧一直留着
  float tp=mix(.26,.15,smoothstep(2.35,2.6,t));
  float vL=(1.-rgt01)*smoothstep(yb-.02,yb+.04,p.y)*(1.-smoothstep(tp-.06,tp+.06,p.y))*smoothstep(2.25,2.7,t);
  float hbL=rq<1.?2.*(1.+.3*smoothstep(2.6,3.1,t))*exp((rq-1.)/.09)*(1.-.6*smoothstep(3.1,3.7,t)):(1.+.4*smoothstep(1.12,1.,rq))*(1.-smoothstep(1.22,1.36,rq))*(1.-.7*smoothstep(2.7,3.2,t));
  col+=vec3(.9,.95,1.)*.048*vL*hbL*(.25+.75*wpol)*(1.-.85*burn);}

 {float gk=up*smoothstep(2.6,3.4,t)*exp(-k1sq(dr/.045)); col.gb*=vec2(1.-.15*gk*(1.-exp(-k1sq(dr/(rw*.9)))),1.-.46*gk*(1.-.3*exp(-k1sq(dr/(rw*.75)))));}          // 细环和它的光晕往金黄走（照参考量的）
 col.b*=1.-.3*pe*smoothstep(1.3,1.42,rho/rhoR)*(1.-smoothstep(1.55,1.75,rho/rhoR));
 // ---- 风：黑烟碎片横着刮过光带和细环，把光带外沿撕破、扯出一面面桃色的烟（照参考：左边 2.2–3.3s，右边 2.8–4.1s） ----
 if(ly>-.002&&t>2.1){
  float rq=rho/rhoR;
  float sh=smoothstep(-.1,.26,gGu.x), out1=smoothstep(1.36,1.5,rq);
  float tau=guR*sh*mix(1.7*smoothstep(.93,1.06,rq),2.2,out1)*mix(1.,.4,smoothstep(1.18,1.24,rq)*(1.-out1))
           +guL*sh*1.5*smoothstep(.9,1.04,rq)*mix(1.,.3,smoothstep(1.28,1.36,rq)*smoothstep(2.6,3.,t));
  float bank=(1.-rgt01)*smoothstep(2.1,2.3,t)*(1.-smoothstep(2.58,2.9,t))*smoothstep(.03,-.03,ly-.058-.09*gGu.x-.03*gGu.z)*smoothstep(.9,1.1,rq);    // 2.4s 左边光带脚下压着一整条黑云
  tau+=3.*bank;
  float fl=guR*smoothstep(1.34,1.46,rq)*exp(-max(rq-1.46,0.)/.1)*smoothstep(-.12,.22,gGu.z)*mix(1.,.25,smoothstep(.06,.3,ly))*smoothstep(3.15,3.55,t);
  float bk=smoothstep(.5,3.,col.g);                             // 烧白的地方被烟盖住 → 退成橙褐，不是柠檬黄
  col=col*(1.-.96*smoothstep(.1,.7,bank))*exp(-tau*mix(vec3(1.),vec3(1.,1.25,mix(.3,1.15,smoothstep(.7,1.9,tau))),bk))+vec3(.9,.95,1.1)*.018*(1.-exp(-tau))*smoothstep(2.4,3.4,t)*(1.-bank);
  float bt=bk*smoothstep(.05,.5,tau); col.g=mix(col.g,min(col.g,col.r*mix(.4,1.,smoothstep(.4,3.2,col.r))),bt); col.b=mix(col.b,max(col.b,col.g*.4),bt);   // 烟边上半明半暗的地方是橙褐，不是芥末黄
  col+=mix(vec3(1.,.34,.17),vec3(1.,.42,.2),smoothstep(3.2,3.7,t))*.7*fl*exp(-.7*tau)*(1.-bk)+vec3(1.,.52,.15)*1.3*smoothstep(.2,.5,p.x)*smoothstep(3.2,3.6,t)*exp(-k1sq((ly-.006)/.012))*step(-.002,ly)*(.7+gGu.z);
 }
 // ---- 雾：拱门里面、光带周围被提亮成灰蓝（线以上） ----
 if(ly>0.){
  float smoke=1.+mix(.05,.75,smoothstep(2.8,3.4,t)*(1.-.85*smoothstep(3.8,4.5,t)))*.95*gGu.y;          // 拱门里的雾：3.6s 前后被风刮出一缕缕往右下斜的丝，之后慢慢平下来
  float ann=exp(-max(abs(rho/rhoR-1.3)-.28,0.)/.3);               // 离两侧光带近的地方更亮
  float fogA=(.1+.12*ann*mix(.7,1.6,rgt))*F*mix(.4,1.,smoothstep(2.8,3.35,t))*fo*dipR*mix(1.,.86,smoothstep(3.6,4.1,t));
  vec3 fc=mix(mix(vec3(.9,1.,1.3),vec3(.76,1.,1.2),F),vec3(1.,1.04,.86),.55*exp(-abs(rho/rhoR-1.22)/.2)*sides);   // 靠近光带的雾被照成暖一点的灰
  col+=fc*tintO*mix(vec3(1.),vec3(1.,.94,.9),rgt01)*fogA*smoke*1.1*(1.-.85*burn);
  // 拱门里面靠近两条竖弧的地方更亮一些（弧光照着雾），比整体的雾来得早
  float ig=exp(-max(1.-rho/rhoR,0.)/.22)*smoothstep(1.15,.95,rho/rhoR)*sides;
  col+=mix(vec3(.86,.95,1.08),vec3(1.1,.98,.72),exp(-abs(dr)/.03))*.085*ig*mix(.75,1.25,rgt)*(.5*smoothstep(2.3,3.,t)+.5*smoothstep(3.7,4.3,t)*mix(1.,.6*smoothstep(3.9,4.5,t),rgt01))*dipR*smoke*(1.-.85*burn);
 }

 // 盘面近侧：镜头比盘面高一点点，近侧这一半盘面被压成贴在横线下面的一条窄带（里圈在上、外圈在下；里圈那条边最亮＝那根细线）。
 //   从右往左慢慢显出来、越来越厚（1s 约 9 像素，2.3s 起约 20 像素），里面是一丝丝横向的细环；横线烧亮以后并进粗亮线
 {float nT=clamp(.0083+.0082*(t-1.1),.006,.02), ns=-ly/nT;
  if(ns>-.3&&ns<1.4){
   vec3 nr=k1rings(ns*19.+3.,p.x*1.3-t*.3,29.);
   float nB=smoothstep(-.05,.1,ns)*(1.-smoothstep(.7,1.05,ns))*mix(1.,.5,clamp(ns,0.,1.))*mix(smoothstep(.35,.75,ns),1.,smoothstep(1.,1.9,t))*1.3;   // 先亮外圈（下沿），再往里（往上）填满
   float lxN=mix(mix(mix(1.,2.4,smoothstep(.1,.35,p.x)),mix(1.6,1.,smoothstep(-.45,.3,p.x)),smoothstep(1.9,2.5,t)),1.1,smoothstep(2.7,3.1,t));
   col+=vec3(1.,.45,.38)*(.022*smoothstep(.7,1.5,t)+.03*smoothstep(1.8,2.6,t)+.05*smoothstep(2.6,3.2,t))*lxN*lrev*nB*exp(-nr.x*.6)*(.55+.7*nr.y+1.2*nr.z)*(1.-.9*grow);
  }
  col+=vec3(1.,.8,.55)*ug*.9*exp(-max(ly,0.)/.012)*step(0.,ly);}        // 光带的脚和横线接上的地方泛一点光
 col+=vec3(.032)*core*lrev*smoothstep(1.2,2.2,t)*(1.-grow);          // 细线自带一点灰底：暗的地方发灰粉，亮的地方才是正红
 float lfine=mix(1.,mix(.45,1.7,smoothstep(.25,.75,gas)),smoothstep(.003,.008,lw));
 float lbead=.75+.5*smoothstep(.3,.7,n3(vec3(p.x*26.+t*2.2,lyw*500.,t*.7)));   // 沿线一粒一粒的亮点往左跑
 col+=k1soft((lc*core*lfine*lbead+vec3(1.,.4,.13)*.5*fringe*max(grow,.8*lb)*(.5+gas)+mix(vec3(1.,.3,.13),vec3(1.,.55,.2),smoothstep(.5,1.,strand))*.42*strand
            +lc*mix(.22,.13,grow)*mix(1.,.6,lb*(1.-grow))*halo*smoothstep(2.4,3.6,t)*(ly<0.?mix(1.,.6,smoothstep(3.6,4.6,t)):1.))*lAmt,vec3(4.08,4.08,mix(.4,.3,xn)+.35*grow*core*smoothstep(.55,.8,gas)));
 col+=mix(vec3(1.4,.95,.55),vec3(1.,.2,.11),smoothstep(-.72,-.6,p.x))*.5*topred*smoothstep(2.9,3.3,t)*mix(1.,.7,smoothstep(4.,4.8,t));
 return min(col,vec3(4.08));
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
// 小飞船在画面上的位置（照参考量的轨迹拟合，误差 < .1 像素；换算到画高 = 1）
vec2 k1shipP(float t){return vec2(-.032059+t*(.042792+t*(-.0004-t*.000047)),.033776+t*(.022307+t*(-.002668+t*.000188)));}
vec4 gShip;
// 整体超采样：每像素 8 个采样（位置按 8 皇后式错开，时间在半个快门里错开当运动模糊）。
// 平均是在“显示亮度”里做的（先过一遍和后期一样的 ACES 曲线，平均完再换回去）：高亮细线的边缘才不会锯齿、发胖。
// 曝光设 6，输出除回去：画面亮度不变，但交给后期的数值全在 0.68 以下 → 后期的光晕/拉丝都不触发，辉光全由本镜头自己画
vec3 k1aces(vec3 x){return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}
vec3 k1acesInv(vec3 y){y=min(y,vec3(.99));vec3 a=2.43*y-2.51,b=.59*y-.03,c=.14*y;return (-b-sqrt(max(b*b-4.*a*c,0.)))/(2.*a);}
// 公共后期的色差：红通道取靠画面中心一点的位置、蓝通道取靠外一点的位置（两侧错开约 1.3 像素，角上近 4 像素），
//   会把两侧光带里 1–3 像素的细纹糊成彩边。这里按相反方向预先错开红、蓝两个通道，抵消掉八成（K1_CA），只留一点镜头味
void main(){
 const vec2 OFF[8]=vec2[8](vec2(1,-3),vec2(-1,3),vec2(5,1),vec2(-3,-5),vec2(-5,5),vec2(-7,-1),vec2(3,7),vec2(7,-7));
 float ca=.004*length((gl_FragCoord.xy-.5*uR)/uR)*K1_CA;
 vec3 acc=vec3(0);
 for(int i=0;i<8;i++){
  vec2 uv=(gl_FragCoord.xy+OFF[i]/16.-.5*uR)/uR.y;
  gShip=vec4(0.); for(int j=0;j<3;j++)gShip+=ringShip(uv+(vec2(h21(vec2(float(j),float(i))),h21(vec2(float(i),float(j)+9.)))-.5)/uR.y*.9,k1shipP(ut),.0258,.5-ut*.15,smoothstep(2.9,3.5,ut),ut)/3.;   // 小飞船每像素 24 个采样
  uv.y=.5-(.5-uv.y)*K1_VS;
  float jt=(float(i)+.5)/8.-.5, tt=ut+K1_T0+jt*K1_SHUT; gTs=ut+K1_T0+jt/48.; gPh=fract((float(i)*3.+.5)/8.);
  // 三个通道必须用循环写（代码里只留一份 k1shade）：直接写三次调用，这台机器的显卡会零星算坏 8×4 像素的小块（实测）
  for(int c=0;c<3;c++){gC=c; vec3 sC=k1aces(k1shade(uv*(1.+ca*float(1-c)),tt)*(1.-gShip.a)+gShip.rgb); if(c==0)acc.r+=sC.r; else if(c==1)acc.g+=sC.g; else acc.b+=sC.b;}
 }
 vec2 vc=(gl_FragCoord.xy/uR-.5)*vec2(1.,.8);
 float vig=1.-K1_VIG*pow(length(vc)*1.4,2.5);
 vec3 av=acc/8.;
 float vk=1./pow(vig,2.2);
 av=mix(av*min(vk,.9745/max(max(av.r,av.g),max(av.b,.02))),min(av*vk,vec3(.9745)),.5);   // 烧到顶的地方红绿补不回来，蓝通道补一半：两侧亮带看着是亮奶白，而不是发闷的黄
 av+=K1_FLOOR*(1.-av);                                            // 黑位：参考的黑是抬起来的暖棕黑（约 15,12,9）
 O=vec4(k1acesInv(av)/6.,1.);
}

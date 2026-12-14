precision highp float;
// ===== 公共后期（总控维护）=====
// 每个镜头在自己的 kN.glsl 里用行首的 //@ 指令调后期；不写就用默认值，默认值跟 12-06 之前的后期逐像素一样：
//   //@exp 1        曝光
//   //@vig .35      暗角强度，0 = 关
//   //@ca 1         色差倍数，0 = 关（1 = 原来的 .004）
//   //@streak 1     亮度 >1.6 时的蓝色横向拖影倍数，0 = 关
//   //@bloom 1      泛光：1 = 原来的按通道减阈值、24 点；
//                         2 = 按亮度减阈值（保原色相，不出黄绿边/橙红纱）、64 点 + 逐像素旋转（无鬼影圈、大高光边不硬）
//   //@bloomsat 1   只对 bloom 2：泛光颜色饱和度，0 = 中性白，1 = 跟原色一样
//   //@grain 1      胶片颗粒倍数，0 = 关
// 转场叠化（shots.json 的 xin）时，两个镜头各自按自己的参数出图，再在显示空间里混合，颗粒只加一次。
uniform vec2 uR; uniform float uT, uFade, uMix;
uniform sampler2D uTex, uTex2;
uniform vec4 uA1, uB1, uA2, uB2;   // A = (exp, vig, ca, streak)   B = (bloom, bloomsat, grain, 0)
out vec4 O;
float h21(vec2 p){vec3 p3=fract(vec3(p.xyx)*.1031);p3+=dot(p3,p3.yzx+33.33);return fract((p3.x+p3.y)*p3.z);}
vec3 aces(vec3 x){return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}
float lum(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
// 按亮度减阈值，保留原色相；sat 控制泛光颜色往中性白靠多少
vec3 bright(vec3 c,float thr,float sat){float l=lum(c);vec3 b=c*(max(l-thr,0.)/max(l,1e-4));return mix(vec3(lum(b)),b,sat);}

vec3 grade(sampler2D T,vec2 uv,vec4 A,vec4 B){
 vec2 c=uv-.5;
 float ca=.004*A.z*length(c);
 vec3 col=vec3(texture(T,uv-c*ca).r,texture(T,uv).g,texture(T,uv+c*ca).b);
 vec3 bl=vec3(0); float asp=uR.y/uR.x;
 bool uhd=uR.y>1080.5;   // 4K：同样的亮度和范围，采样加密；24 点在 4K 下会在小亮点周围留一圈淡淡的重影圆点
 if(B.x<1.5&&uhd){
  for(int i=0;i<384;i++){float a=float(i)*2.39996;float rr=sqrt((float(i)+.5)/16.)/4.9;vec2 o=vec2(cos(a),sin(a))*rr;
   bl+=max(texture(T,uv+o*vec2(.05*asp,.05)).rgb-1.,0.)*.6;
   bl+=max(texture(T,uv+o*vec2(.012*asp,.012)).rgb-.7,0.);}
  col+=bl/384.*.45;
 }else if(B.x<1.5){
  for(int i=0;i<24;i++){float a=float(i)*2.39996;float rr=sqrt(float(i)+.5)/4.9;vec2 o=vec2(cos(a),sin(a))*rr;
   bl+=max(texture(T,uv+o*vec2(.05*asp,.05)).rgb-1.,0.)*.6;
   bl+=max(texture(T,uv+o*vec2(.012*asp,.012)).rgb-.7,0.);}
  col+=bl/24.*.45;
 }else{
  float j=fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))))*6.2831853;   // 逐像素固定旋转（不随时间变，不闪）
  for(int i=0;i<64;i++){float a=float(i)*2.39996+j;float rr=sqrt(float(i)+.5)/7.97;vec2 o=vec2(cos(a),sin(a))*rr;
   bl+=bright(texture(T,uv+o*vec2(.05*asp,.05)).rgb,1.,B.y)*.6;
   bl+=bright(texture(T,uv+o*vec2(.012*asp,.012)).rgb,.7,B.y);}
  col+=bl/64.*.45;
 }
 if(A.w>0.&&uhd){   // 横向拖影同理：步子缩到 1/8，连成一条，不再是一串隔开的重影
  vec3 st=vec3(0); for(int i=-128;i<=128;i++){float f=float(i)/8.;st+=max(texture(T,uv+vec2(f*.014,0.)).rgb-1.6,0.)*(1.-abs(f)/17.);}
  col+=st/8./17.*vec3(.35,.55,1.)*.5*A.w;
 }else if(A.w>0.){
  vec3 st=vec3(0); for(int i=-16;i<=16;i++){st+=max(texture(T,uv+vec2(float(i)*.014,0.)).rgb-1.6,0.)*(1.-abs(float(i))/17.);}
  col+=st/17.*vec3(.35,.55,1.)*.5*A.w;
 }
 col=aces(col*A.x);
 col=pow(col,vec3(1./2.2));
 float l=dot(col,vec3(.299,.587,.114));
 col=mix(col,col*vec3(.92,1.,1.06),smoothstep(.5,0.,l)*.5);   // 暗部偏青
 col=mix(col,col*vec3(1.06,1.,.92),smoothstep(.4,1.,l)*.4);   // 亮部偏暖
 col*=1.-A.y*pow(length(c*vec2(1.,.8))*1.4,2.5);              // 暗角
 return col;
}
void main(){
 vec2 uv=gl_FragCoord.xy/uR;
 vec3 col=grade(uTex,uv,uA1,uB1); float g=uB1.z;
 if(uMix>0.){col=mix(col,grade(uTex2,uv,uA2,uB2),uMix); g=mix(g,uB2.z,uMix);}
 // 胶片颗粒：按 1080 行的格子取，4K 时相邻格平滑过渡，颗粒大小不变；1080p 时正好落在格子中心，跟原来逐像素一样
 vec2 gp=gl_FragCoord.xy*(1080./uR.y)-.5, gi=floor(gp+1e-3), gf=max(gp-gi,0.); float gs=fract(uT*7.)*917.;
 float n0=h21(gi+.5+gs); if(uR.y>1080.5)n0=mix(mix(n0,h21(gi+vec2(1.5,.5)+gs),gf.x),mix(h21(gi+vec2(.5,1.5)+gs),h21(gi+1.5+gs),gf.x),gf.y);
 col+=(n0-.5)*.045*g;
 // 透明度记着"这一点的场景画上了没有"：镜头都写 1，没画上的是 0（scene.html 的 whole 靠它查坏帧）。正常画面全是 1，颜色不受影响
 ivec2 ip=ivec2(gl_FragCoord.xy); float ok=texelFetch(uTex,ip,0).a; if(uMix>0.)ok=min(ok,texelFetch(uTex2,ip,0).a);
 O=vec4(col*uFade,ok);
}

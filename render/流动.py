# 量画面里云/物质往哪流、流多快：参考片 vs 我们（总控维护，12-06）
# 用法：render/流动.sh k2                         → 现渲 4 对静帧（每对相隔 0.04 秒）来量，不用出整段
#       render/流动.sh k2 --clip                   → 用已渲好的 输出/预览/k2.mp4 量（更稳）
#       render/流动.sh k3 --x .5,.9 --y .3,.9      → 换测量区域（画面比例）；--n 5,10 = 横竖各几个点；--t .3,.8 = 静帧取哪几个时刻
#       --ref 只量参考；--from 3.5 --to 5.8 = 只量镜头内这一段（参考和 --clip 都按这个截）
# 注意：参考原片是 24 帧/秒，录屏是 60 帧，每个原片帧停留 4、2、2、2 个录屏帧。按录屏时间差算速度会错，这里一律按 1/24 秒一帧算。
# 输出单位：像素/秒，按 1280×720 画面（横向右为正，竖向下为正）。只收匹配相关度 >0.7 的点，-- 表示量不出来。
# 最后一行把流动拟合成“贴着一层云海飞”：竖 = a·Y²，横 = a·Y·(x-x0)+c，Y = y-地平线
#   a = 前进速度/(离云海高度×焦距)；x0 = 前进方向在画面上的横坐标；c = 镜头水平转动带来的整体平移（= 转速×焦距）
import sys, os, json, subprocess, numpy as np
from PIL import Image, ImageFilter
SRC=os.environ.get('REF','')   # 参考录屏不在仓库里；要用这个工具，把 REF 设成你自己的参考视频路径（1320×732、60 帧的录屏）
a=sys.argv[1:]; shot=a[0]; opt=lambda k,d: a[a.index(k)+1] if k in a else d
D=os.path.dirname(os.path.abspath(__file__)); P=os.path.dirname(D)
s=[x for x in json.load(open(f'{D}/shots.json',encoding='utf8')) if x['id']==shot][0]; dur=s['end']-s['start']
f2=lambda t:[float(x) for x in t.split(',')]
(x0,x1),(y0,y1)=f2(opt('--x','.734,.922')),f2(opt('--y','.208,.792')); nx,ny=[int(v) for v in f2(opt('--n','5,10'))]
T0,T1=float(opt('--from','0')),float(opt('--to',str(dur)))
W,H=1280,720; xs=[int(round(v*W)) for v in np.linspace(x0,x1,nx)]; ys=[int(round(v*H)) for v in (np.linspace(y0**.5,y1**.5,ny)**2)]
work=f'{P}/输出/预览/对比/{shot}_流动'; os.makedirs(work,exist_ok=True)
def prep(im): im=im.convert('L').resize((W,H),Image.LANCZOS); g=lambda r:np.asarray(im.filter(ImageFilter.GaussianBlur(r))).astype(float); return g(2)-g(24)
def match(A,B,cx,cy,w,sx=80,sy=110):
    h=w//2; t=A[cy-h:cy+h,cx-h:cx+h]; t=t-t.mean(); nt=np.sqrt((t*t).sum())+1e-6
    Y0,Y1,X0,X1=max(0,cy-h-sy),min(H,cy+h+sy),max(0,cx-h-sx),min(W,cx+h+sx); S=B[Y0:Y1,X0:X1]; n,m=S.shape; fs=(n+w,m+w)
    cc=np.fft.irfft2(np.fft.rfft2(S,fs)*np.fft.rfft2(t[::-1,::-1],fs),fs)[w-1:n,w-1:m]
    I=np.pad(S,((1,0),(1,0))).cumsum(0).cumsum(1); J=np.pad(S*S,((1,0),(1,0))).cumsum(0).cumsum(1); b=lambda q:q[w:,w:]-q[:-w,w:]-q[w:,:-w]+q[:-w,:-w]
    r=cc/(nt*np.sqrt(np.maximum(b(J)-b(I)**2/(w*w),1e-6))); j=np.unravel_index(r.argmax(),r.shape); return r[j],X0+j[1]+h-cx,Y0+j[0]+h-cy
def flow(pairs,dt):
    o=[]
    for A,B in pairs:
        for y in ys:
            for x in xs:
                w=72 if y<260 else 110; h=w//2
                if x-h<0 or x+h>W or y-h<0 or y+h>H: continue
                c,dx,dy=match(A,B,x,y,w); o.append((x,y,c,dx/dt,dy/dt))
    return np.array(o)
def ref():
    d=f'{work}/参考60帧'; os.makedirs(d,exist_ok=True)
    if not os.listdir(d): subprocess.run(['ffmpeg','-v','error','-y','-ss',str(s['start']),'-t',str(dur),'-i',SRC,'-vf','fps=60,crop=1320:726:0:0,scale=1280:720',d+'/%04d.png'],check=True)
    F=[Image.open(f'{d}/{f}').convert('L') for f in sorted(os.listdir(d))]; A=[np.asarray(x).astype(float) for x in F]
    q=np.array([np.abs(A[i+1]-A[i])[:,320:].mean() for i in range(len(A)-1)]); k=[0]+[i+1 for i in range(len(q)) if q[i]>.2*np.percentile(q,80)]; k=[i for i in k if T0<=i/60<=T1]
    print(f'参考：{len(k)} 个原片帧 / {dur:.1f} 秒'); G=[prep(F[i]) for i in k]; st=max(1,len(G)//60); return flow([(G[i],G[i+1]) for i in range(0,len(G)-1,st)],1/24)
def ours():
    if '--clip' in a:
        d=f'{work}/我们'; os.makedirs(d,exist_ok=True); [os.remove(f'{d}/{f}') for f in os.listdir(d)]
        subprocess.run(['ffmpeg','-v','error','-y','-i',f'{P}/输出/预览/{shot}.mp4','-vf','scale=1280:720',d+'/%04d.png'],check=True)
        G=[prep(Image.open(f'{d}/{f}')) for n,f in enumerate(sorted(os.listdir(d))) if T0<=n/30<=T1]; return flow([(G[i],G[i+1]) for i in range(0,len(G)-1,max(1,len(G)//60))],1/30)
    T=f2(opt('--t',','.join('%.2f'%(T0+(T1-T0)*k) for k in (.12,.35,.58,.80)))); tt=[round(v,2) for t in T for v in (t,t+.04)]
    subprocess.run([f'{D}/r.sh','--shot',shot,'--dir',work,'--at',','.join('%.2f'%t for t in tt)],check=True,stdout=subprocess.DEVNULL)
    G=[prep(Image.open(f'{work}/{shot}_{t:.2f}.jpg')) for t in tt]; return flow([(G[i],G[i+1]) for i in range(0,len(G),2)],.04)
def show(r,n):
    print(f'== {n}  (横,竖) 像素/秒 @1280'); print('        '+' '.join('x=%.2f       '%(x/W) for x in xs))
    for y in ys:
        row=[]
        for x in xs:
            m=(r[:,0]==x)&(r[:,1]==y); g=m&(r[:,2]>.7); row.append('(%+5d,%+5d)'%(np.median(r[g,3]),np.median(r[g,4])) if g.sum()>=max(1,.4*m.sum()) and m.sum() else '      --     ')
        print('y=%.2f '%(y/H),' '.join(row))
    g=r[r[:,2]>.75]; best=None
    for yh in range(-60,int(min(ys))-5,4):
        Y=g[:,1]-yh; z=0*Y; A=np.r_[np.c_[Y*Y,z,z],np.c_[Y*g[:,0],-Y,z+1]]; b=np.r_[g[:,4],g[:,3]]; w=np.ones(len(b)); sc=np.r_[1/(60+.1*abs(g[:,4])),1/(60+.1*abs(g[:,4]))]
        for _ in range(12):
            q=np.linalg.lstsq(A*(w*sc)[:,None],b*w*sc,rcond=None)[0]; e=((A@q-b)*sc); e=np.hypot(e[:len(Y)],e[len(Y):]); u=1/np.sqrt(1+(e/(2*np.median(e)+1e-6))**2); w=np.r_[u,u]
        if best is None or np.median(e)<best[0]: best=(np.median(e),yh,q)
    e,yh,q=best; print('   拟合：a=%.5f  地平线 y=%.3f  前进方向 x0=%.2f  镜头转动平移 c=%+.0f 像素/秒（= %+.2f 画宽/秒）'%(q[0],yh/H,q[1]/q[0]/W,q[2],q[2]/W)); return q[0],yh/H,q[1]/q[0]/W,q[2]
R=show(ref(),'参考')
if '--ref' not in a:
    O=show(ours(),'我们'); print('→ 我们的前进速度是参考的 %.0f%%；地平线 %.3f / 参考 %.3f；前进方向 %.2f / %.2f；转动平移 %+.0f / %+.0f'%(100*O[0]/R[0],O[1],R[1],O[2],R[2],O[3],R[3]))

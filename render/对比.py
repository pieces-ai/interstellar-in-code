# 参考片 vs 我们的画面，同一时刻上下对比（上=参考，下=我们）
# 用法：render/对比.sh k2                 → 输出/预览/对比/k2_对比.jpg（整体镜头语言）
#       render/对比.sh k2 --at 0.5,1.25    → 只比这几个时刻（镜头内秒数）
#       render/对比.sh k2 --fps 10         → 改抽样密度（默认 k1 4、k2 5、k3 2、k4 6 帧/秒）
# 12-06 起参考帧直接从原录屏按精确时刻取（误差 ≤1/60 秒）。
#   旧的 ref原片帧/v2/kN/f_*.jpg 比标注时刻晚：k1/k2 约 0.11 秒、k3 约 0.24 秒、k4 约 0.08 秒，别再拿来对时间。
# 原图：我们的 1920×1080 在 输出/预览/对比/kN_帧/，参考的 1320×726（已裁掉录屏底部黑边）在 输出/预览/对比/kN_参考/（可 1:1 看）
import sys, os, json, math, subprocess
from PIL import Image, ImageDraw
SRC=os.environ.get('REF','')   # 参考录屏不在仓库里；要用这个工具，把 REF 设成你自己的参考视频路径（1320×732、60 帧的录屏）
a=sys.argv[1:]; shot=a[0]
opt=lambda k,d=None: a[a.index(k)+1] if k in a else d
D=os.path.dirname(os.path.abspath(__file__)); P=os.path.dirname(D)
s=[x for x in json.load(open(f'{D}/shots.json',encoding='utf8')) if x['id']==shot][0]; dur=s['end']-s['start']
if opt('--at'): times=[round(float(x),2) for x in opt('--at').split(',')]
else:
    fps=float(opt('--fps',{'k1':4,'k2':5,'k3':2,'k4':6}.get(shot,4)))
    times=[round(min(i/fps,dur-0.01),2) for i in range(math.ceil(dur*fps-1e-9))]
fd=f'{P}/输出/预览/对比/{shot}_帧'; rd=f'{P}/输出/预览/对比/{shot}_参考'
os.makedirs(fd,exist_ok=True); os.makedirs(rd,exist_ok=True)
for t in times:
    f=f'{rd}/{shot}_{t:.2f}.png'
    if not os.path.exists(f) or Image.open(f).size!=(1320,726):   # 录屏最下面 6 行是黑边，裁掉后的 1320×726 才是完整画面，对应我们的 1920×1080
        subprocess.run(['ffmpeg','-v','error','-y','-ss',f'{s["start"]+t:.4f}','-i',SRC,'-vf','crop=1320:726:0:0','-frames:v','1',f],check=True)
subprocess.run([f'{D}/r.sh','--shot',shot,'--dir',fd,'--at',','.join(f'{t:.2f}' for t in times)],check=True,stdout=subprocess.DEVNULL)
W=480; H=270; tiles=[]
for t in times:
    ra=Image.open(f'{rd}/{shot}_{t:.2f}.png').convert('RGB').resize((W,H),Image.LANCZOS)
    rb=Image.open(f'{fd}/{shot}_{t:.2f}.jpg').convert('RGB').resize((W,H),Image.LANCZOS)
    tile=Image.new('RGB',(W,2*H+4),(60,60,60)); tile.paste(ra,(0,0)); tile.paste(rb,(0,H+4))
    d=ImageDraw.Draw(tile); d.text((6,4),f'{t:.2f}s REF',fill=(255,230,0)); d.text((6,H+8),f'{t:.2f}s OURS',fill=(0,230,255))
    tiles.append(tile)
cols=6 if len(tiles)>12 else 4; rows=(len(tiles)+cols-1)//cols
out=Image.new('RGB',(cols*(W+6),rows*(2*H+10)),(0,0,0))
for i,t in enumerate(tiles): out.paste(t,((i%cols)*(W+6),(i//cols)*(2*H+10)))
fn=f'{P}/输出/预览/对比/{shot}_对比.jpg'; out.save(fn,quality=88); print(fn)

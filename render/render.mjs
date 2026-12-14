// 用法：
//   node render.mjs --shot s04 --at 0,0.6,1.2        → 输出/预览/s04_0.00.jpg ...（at 是镜头内秒数）
//   node render.mjs --shot s04 --clip                 → 输出/预览/s04.mp4（只渲染这一个镜头）
//   node render.mjs [--fps 30]                         → 输出/星际穿越_无声.mp4（全片，不带 --shot）
//   node render.mjs --4k --frames 文件夹 [--shot k2]  → 3840×2160 逐帧存成 0000.png…（按全片帧号，已有的跳过，断了再跑就接着渲）；合成和配乐用 4K.sh
// 平时用 r.sh（自动带 node 路径，出片后再出一份手机预览）
// 带 --shot 时只编译这一个镜头（外加它结尾叠化要用的下一个镜头；那个编不过就跳过叠化，不影响出图）。
// 镜头文件行首的 //@ 指令（exp vig ca streak bloom bloomsat grain bands）见 post.glsl 开头的说明。
import {chromium} from 'playwright';
import fs from 'fs'; import path from 'path'; import {spawn} from 'child_process'; import {fileURLToPath} from 'url';
const dir=path.dirname(fileURLToPath(import.meta.url));
const out=path.join(dir,'..','输出');
const a=process.argv.slice(2); const arg=(k,d)=>{const i=a.indexOf(k);return i<0?d:(a[i+1]??true)};
const prev=arg('--dir',null)||path.join(out,'预览'); fs.mkdirSync(prev,{recursive:true}); // --dir 可把单帧/镜头片输出到别的文件夹
const fps=+arg('--fps',30);
const DEF={exp:1,vig:.35,ca:1,streak:1,bloom:1,bloomsat:1,grain:1,bands:0};
const dirs=src=>{const o={};for(const m of src.matchAll(/^[ \t]*\/\/@(\w+)[ \t]+([-+\d.eE]+)/gm))o[m[1]]=+m[2];return o;};
const ALL=JSON.parse(fs.readFileSync(path.join(dir,'shots.json'),'utf8'));
const TOTAL=ALL.at(-1).end;
const load=s=>{const src=fs.readFileSync(path.join(dir,'shots',s.id+'.glsl'),'utf8');const d=dirs(src);
  const post={...DEF,exp:s.exp??1,...d};if(a.includes('--4k'))post.bands=Math.max(48,post.bands);return {...s,src,post,defs:a.includes('--4k')?'#define UHD\n':''};};   // UHD：镜头里只在 4K 用的代码靠它打开
const sid=arg('--shot',null);
const UHD=a.includes('--4k');   // 4K 像素是 4 倍：每帧至少切 48 条，单次提交给显卡的时间跟 1080p 差不多
let shots;
if(sid){const i=ALL.findIndex(x=>x.id===sid); if(i<0){console.error('没有这个镜头: '+sid);process.exit(1);}
  shots=[load(ALL[i])]; const nx=ALL[i+1]; if(nx&&nx.xin)shots.push(load(nx));}
else shots=ALL.map(load);
const common=fs.readFileSync(path.join(dir,'common.glsl'),'utf8'), post=fs.readFileSync(path.join(dir,'post.glsl'),'utf8');
let browser; const LAUNCH={channel:'chrome',headless:true,args:['--disable-domain-blocking-for-3d-apis','--use-angle=metal','--enable-gpu','--ignore-gpu-blocklist','--enable-unsafe-swiftshader=false']};
let page; const nap=ms=>new Promise(r=>setTimeout(r,ms));
async function setup(n=0){   // n>0：显卡报过错，Chrome 会拦住新画布，所以整个浏览器重启
  if(n||!browser){if(browser)await browser.close().catch(()=>{});browser=await chromium.launch(LAUNCH);}
  page=await browser.newPage(); page.on('console',m=>console.log('[page]',m.text()));
  await page.goto('file://'+path.join(dir,'scene.html')+(UHD?'?w=3840&h=2160&png=1':''));
  let list=shots;
  for(;;){
    try{return await page.evaluate(([c,p,s,t])=>window.init(c,p,s,t),[common,post,list,TOTAL]);}
    catch(e){
      // 刚丢过上下文、显卡还没缓过来：等一下重开，不当成编译错误
      if(n<6&&await page.evaluate(()=>window.lost()).catch(()=>true)){await nap(1500*(n+1));return setup(n+1);}
      // 单镜头模式下，叠化要用的下一个镜头编不过：去掉它继续（只是没有叠化）
      if(sid&&list.length>1&&String(e.message).includes(list[1].id+':')){console.warn(`⚠ ${list[1].id} 编译不过，本次不做结尾叠化：`+e.message.split('\n')[0]);list=list.slice(0,1);shots=list;continue;}
      console.error(e.message);process.exit(1);}
  }
}
console.log('GPU:',await setup());
// 取一帧；显卡出错、没画完整（scene.html 的 whole 会查）就等一下、重开页面、切得更细再画，最多 6 次
const grab=async T=>{
  for(let k=0;k<6;k++){
    let why='显卡出错，这帧没画完整'; const d=await page.evaluate(([T,m])=>window.renderAt(T,m),[T,2**Math.min(k,3)]).catch(e=>{why=String(e.message).split('\n')[0];return null;});
    if(d)return Buffer.from(d.split(',')[1],'base64');
    console.warn(`⚠ T=${T.toFixed(3)} ${why}，重开页面重画（第 ${k+1} 次）`); await nap(1000*(k+1)); await setup(1);
  }
  throw new Error(`T=${T} 连续 6 次没画出来`);
};
if(UHD&&arg('--frames',null)){
  const fd=String(arg('--frames')); fs.mkdirSync(fd,{recursive:true});
  const t0=sid?shots[0].start:0, t1=sid?shots[0].end:TOTAL, todo=[];
  for(let i=0;i<Math.round(TOTAL*fps);i++){const T=(i+.5)/fps; if(T>=t0&&T<t1&&!fs.existsSync(path.join(fd,String(i).padStart(4,'0')+'.png')))todo.push(i);}
  const st=Date.now(); console.log(`要渲 ${todo.length} 帧`);
  for(const[k,i]of todo.entries()){const f=path.join(fd,String(i).padStart(4,'0')+'.png'); fs.writeFileSync(f+'.part',await grab((i+.5)/fps)); fs.renameSync(f+'.part',f);
    if(k%10==0||k==todo.length-1)console.log(`${k+1}/${todo.length} 第${i}帧 ${((Date.now()-st)/1000).toFixed(0)}s`);}
}else if(sid&&arg('--at',null)){const s=shots[0];
  for(const t of String(arg('--at')).split(',').map(Number)){const f=path.join(prev,`${sid}_${t.toFixed(2)}.jpg`);fs.writeFileSync(f,await grab(s.start+Math.min(t,s.end-s.start-1e-3)));console.log(f);}
}else{
  let t0=0,t1=TOTAL,file=path.join(out,'星际穿越_无声.mp4');
  if(sid){const s=shots[0];t0=s.start;t1=s.end;file=path.join(prev,sid+'.mp4');}
  const ff=spawn('ffmpeg',['-y','-v','error','-f','image2pipe','-framerate',String(fps),'-c:v','mjpeg','-i','-','-c:v','libx264','-preset','medium','-crf','16','-pix_fmt','yuv420p','-r',String(fps),file],{stdio:['pipe','inherit','inherit']});
  const n=Math.round((t1-t0)*fps); const st=Date.now();
  for(let i=0;i<n;i++){const buf=await grab(t0+(i+.5)/fps);if(!ff.stdin.write(buf))await new Promise(r=>ff.stdin.once('drain',r));if(i%30==0)console.log(`${i}/${n} ${((Date.now()-st)/1000).toFixed(0)}s`);}
  ff.stdin.end();await new Promise(r=>ff.on('close',r));console.log(file);
}
await browser.close();

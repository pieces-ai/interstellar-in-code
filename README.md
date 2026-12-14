# 纯代码复刻《星际穿越》黑洞镜头

![成片预览](截图/预览.webp)

一条 18.7 秒的黑洞短片。**每一个像素都是代码算出来的**：没有用视频模型，没有用三维软件，没有贴图，也没有任何实拍或电影素材。

代码由 Claude 在 Claude Code 里写成，人只负责提要求和看片。

上面的动图是缩小版预览（960 宽，15 帧/秒）。原画质成片：**[下载 1080p 成片（18.7 秒，无声，39MB）](输出/星际穿越_无声.mp4)**

| 镜头 1 · 0–5.8 秒 | 镜头 2 · 5.8–8.2 秒 |
|---|---|
| ![镜头1](截图/k1.jpg) | ![镜头2](截图/k2.jpg) |
| **镜头 3 · 8.2–17.2 秒** | **镜头 4 · 17.2–18.7 秒** |
| ![镜头3](截图/k3.jpg) | ![镜头4](截图/k4.jpg) |

## 这是什么

- 规格：1920×1080，30 帧/秒，561 帧，4 个镜头。
- 画面：四个 GLSL 片元着色器（`render/shots/k1–k4.glsl`），一个镜头一个文件，加一份公共库和一份后期。
- 黑洞：按史瓦西黑洞算。光线在弯曲时空里一步步积分（蛙跳法），光环、拱门、被引力透镜抬起来的吸积盘都是算出来的结果，不是画上去的。
- 出片：无头 Chrome（WebGL2）逐帧渲染，ffmpeg 合成视频。
- 参考：一段 18.7 秒的《星际穿越》混剪录屏。只用来定构图、运动、节奏和颜色，逐帧量出数字再写进代码。

## 怎么做出来的

五个 Claude 会话分工：

- 一个**总控**：拆镜头、定时间线、维护公共库和后期、逐镜验收、拼全片。
- 四个**镜头会话**：一个会话只负责一个镜头，只改自己的那一个文件。

每一轮的做法是：整段出片 → 跟参考同一时刻上下对比 → 1:1 放大看细节 → 量流速和颜色 → 写下具体差距 → 再改。前后一共四轮验收。

完整的过程记录在 **[制作过程.md](制作过程.md)**，包括每一轮被打回的原因、量出来的数字和踩过的坑（比如显卡偶尔交出黑帧怎么查、怎么自动重画）。

## 文件

```
render/
  common.glsl      公共库：黑洞光线积分、吸积盘、噪声、飞船零件
  post.glsl        公共后期：泛光、色差、暗角、颗粒、调色
  shots/k1–k4.glsl 四个镜头
  shots.json       时间线（每个镜头的起止时间和叠化）
  scene.html       渲染页
  render.mjs       渲染器：逐帧取图，坏帧自动重画
  r.sh             入口：出单帧、出单镜头、出全片
  4K.sh            出 3840×2160 版本
  对比.py 流动.py   跟参考对比、量流动速度的工具（需要自备参考视频）
  封面.py           做封面
输出/星际穿越_无声.mp4   成片
截图/                    预览动图、镜头截图、封面
制作过程.md              过程记录
```

## 自己渲一遍

在 macOS（Apple 芯片）上做的，也只在这上面测过。需要 Google Chrome、Node.js 18 以上和 ffmpeg。

```bash
npm install
```

```bash
render/r.sh --shot k1 --at 2.8
```

```bash
render/r.sh --shot k1 --clip
```

```bash
render/r.sh
```

- 第二条出一张单帧，第三条出镜头 1 整段，第四条出全片，结果都在 `输出/` 里。
- 全片在 M5 Pro 上约 3.5 分钟。4K 用 `render/4K.sh`，约 22 分钟，中间帧约占 5GB。
- 别的系统要改 `render/render.mjs` 里的 `--use-angle=metal`。

## 仓库里没有的东西

- **参考录屏、参考帧、对比图和对比视频**：含电影画面，不放。
- **配乐**：成片原本配了音乐，音乐来自参考视频，不是我们的，所以这里只放无声版。
- **4K 成片**：118MB，超过 GitHub 单个文件 100MB 的上限。可以用 `render/4K.sh` 自己渲。

## 说明

- 这是一个出于喜爱做的非商业练习。《星际穿越》（Interstellar）及其画面的权利属于各自的权利人，本项目与电影制作方没有任何关系。
- 镜头 2 飞船近景的大轮廓和各面底色是照参考做的；零件细节、小飞船「九舱环」和「隼」是自己设计的。
- 成片由 AI 生成。
- 暂时没有附开源许可证：可以看、可以学，代码和成片的权利归作者所有。

![封面](截图/封面.png)

---

**In English:** an 18.7-second black hole sequence in the spirit of *Interstellar*, rendered entirely by GLSL fragment shaders — no video model, no 3D package, no textures, no footage. Light rays are integrated through Schwarzschild spacetime, frames are rendered in headless Chrome (WebGL2) and encoded with ffmpeg. The code was written by Claude in Claude Code across five sessions (one coordinator, four shot owners); the full working log is in [制作过程.md](制作过程.md) (Chinese). Fan study, non-commercial, not affiliated with the film.

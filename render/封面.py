"""Make clean Douyin covers (3:4 and 4:3) from one frame of our 4K render."""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FRAME = sys.argv[1]          # 3840x2160 frame from 星际穿越_4K.mp4
OUT = sys.argv[2]            # output prefix
PF = '/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc'
HN = '/System/Library/Fonts/HelveticaNeue.ttc'
SC_SEMI, SC_LIGHT = 11, 15
HN_LIGHT = 7
BG = np.array([14, 12, 8], float)       # the film's own black
SS = 2                                  # draw at 2x, then downsample
RING = (0.4905, 0.385, 0.2925)          # ring centre x, y (of frame w, h) and radius (of frame w), circle-fitted

frame = Image.open(FRAME).convert('RGB')
rng = np.random.default_rng(7)

WARM = (246, 240, 230)
SOFT = (226, 218, 205)
GREY = (176, 167, 153)
DIM = (128, 121, 110)


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def font(path, index, size):
    return ImageFont.truetype(path, size * SS, index=index)


def text_width(text, f, track):
    return sum(f.getlength(ch) for ch in text) + track * (len(text) - 1)


def draw_text(draw, x, top, text, f, fill, track, align='center', width=None):
    """Letter-spaced text. `top` is the top of the ink. With `width`, spacing is
    stretched so the line is exactly that wide."""
    widths = [f.getlength(ch) for ch in text]
    if width is not None and len(text) > 1:
        track = (width - sum(widths)) / (len(text) - 1)
    total = sum(widths) + track * (len(text) - 1)
    x0 = x - total / 2 if align == 'center' else x
    asc_top = min(f.getbbox(ch)[1] for ch in text)
    for ch, w in zip(text, widths):
        draw.text((x0, top - asc_top), ch, font=f, fill=fill)
        x0 += w + track
    return total


def place_frame(W, H, scale_w, cx, cy, fades):
    """Canvas of the film black with the frame scaled to `scale_w` wide, its ring
    centre put at (cx, cy) in canvas pixels; `fades` = (top, bottom, left, right)
    edge fades in canvas pixels (0 = hard edge / bleed)."""
    w, h = W * SS, H * SS
    s = scale_w * SS / frame.width
    fw, fh = round(frame.width * s), round(frame.height * s)
    band = np.asarray(frame.resize((fw, fh), Image.LANCZOS)).astype(float)
    ox = round(cx * SS - RING[0] * fw)
    oy = round(cy * SS - RING[1] * fh)
    base = np.tile(BG, (h, w, 1))
    yy = np.arange(fh)[:, None]
    xx = np.arange(fw)[None, :]
    a = np.ones((fh, fw))
    ft, fb, fl, fr = (v * SS for v in fades)
    if ft: a *= smooth(yy / ft)
    if fb: a *= smooth((fh - 1 - yy) / fb)
    if fl: a *= smooth(xx / fl)
    if fr: a *= smooth((fw - 1 - xx) / fr)
    y0, y1 = max(oy, 0), min(oy + fh, h)
    x0, x1 = max(ox, 0), min(ox + fw, w)
    sub = band[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
    al = a[y0 - oy:y1 - oy, x0 - ox:x1 - ox][..., None]
    base[y0:y1, x0:x1] = base[y0:y1, x0:x1] * (1 - al) + sub * al
    return Image.fromarray(np.clip(base, 0, 255).astype(np.uint8))


def finish(im, W, H):
    im = im.resize((W, H), Image.LANCZOS)
    arr = np.asarray(im).astype(float) + rng.normal(0, 1.1, (H, W, 1))   # film-like grain
    return Image.fromarray(np.clip(arr + 0.5, 0, 255).astype(np.uint8))


# ---------- 3:4 vertical, 1080x1440: ring bleeds off the top, words below ----------
W, H = 1080, 1440
fw = 1350
im = place_frame(W, H, fw, cx=540, cy=285,
                 fades=(0, 150, 0, 0))
d = ImageDraw.Draw(im)
big = font(PF, SC_SEMI, 190)
mid = font(PF, SC_LIGHT, 76)
block = draw_text(d, W * SS / 2, 790 * SS, '纯代码', big, WARM, 26 * SS)
draw_text(d, W * SS / 2, 1025 * SS, '复刻星际穿越', mid, SOFT, 0, width=block)
draw_text(d, W * SS / 2, 1160 * SS, '不是视频模型', font(PF, SC_LIGHT, 40), GREY, 18 * SS)
draw_text(d, W * SS / 2, 1256 * SS, 'CLAUDE', font(HN, HN_LIGHT, 26), DIM, 16 * SS)
finish(im, W, H).save(OUT + '_竖.png')

# ---------- 4:3 horizontal, 1440x1080: words left, ring right ----------
W, H = 1440, 1080
fw = 1240                              # ring diameter = 0.612 * fw ≈ 760
im = place_frame(W, H, fw, cx=1060, cy=575, fades=(170, 150, 330, 0))
d = ImageDraw.Draw(im)
L = 112 * SS
big = font(PF, SC_SEMI, 150)
block = draw_text(d, L, 356 * SS, '纯代码', big, WARM, 18 * SS, align='left')
draw_text(d, L, 556 * SS, '复刻星际穿越', font(PF, SC_LIGHT, 60), SOFT, 0, align='left', width=block)
draw_text(d, L, 664 * SS, '不是视频模型', font(PF, SC_LIGHT, 34), GREY, 12 * SS, align='left')
draw_text(d, L, 744 * SS, 'CLAUDE', font(HN, HN_LIGHT, 22), DIM, 13 * SS, align='left')
finish(im, W, H).save(OUT + '_横.png')
print('ok')

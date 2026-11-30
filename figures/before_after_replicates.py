#!/usr/bin/env python3
# before_after_replicates.py -- before/after mosaic, all 4 replicates, in COLOR and
# GRAYSCALE. Two sections (BEFORE = Day 1 Aug 21, AFTER = Day 27 Sep 17); each is a
# 2x6 block of all 12 cameras (row1 = cams 1-6, row2 = cams 7-12; gap between the two
# replicates in each row: 1-3 | 4-6, 7-9 | 10-12).
#
# Pixel integrity: cells are the checkers-only crops at their NATIVE 638x336 size --
# no resizing/resampling. Color cells are the crops verbatim; grayscale cells use the
# Average method (R+G+B)/3, matching the Olympus `graylin` pipeline (`-grayscale
# Average`), NOT PIL's default luma. Output is lossless PNG; both versions share one
# canvas size.
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

BASE = "/Volumes/samsung/Corinne/SLIPS082026/coral_cams/zero_percent_rotation_roi"
OUTDIR = os.path.dirname(os.path.abspath(__file__))
TIME = "120013"
SECTIONS = [("Before", "Day 1 · Aug 21", "260821"),
            ("After",  "Day 27 · Sep 17", "260917")]
ROWS = [[1,2,3,4,5,6], [7,8,9,10,11,12]]
TRT = {0:("Acrylic",(112,173,71)), 1:("Glass",(224,123,84)), 2:("SLIPS",(91,155,213))}  # manuscript palette: SLIPS blue, glass orange, acrylic green
BG=(255,255,255); INK=(26,37,47); SUBTLE=(90,100,110); BLACK=(0,0,0)

CELL_W=638; CELL_H=336; LBL_H=42          # native crop size, no resampling
COLGAP=8; REPGAP=34; ROWGAP=12; SECGAP=46
LEFT=60; MARGIN=30; TITLE_H=120

def font(sz, bold=False):
    for p in (["/System/Library/Fonts/Supplemental/Arial Bold.ttf"] if bold
              else ["/System/Library/Fonts/Supplemental/Arial.ttf"]) + ["/System/Library/Fonts/Helvetica.ttc"]:
        try: return ImageFont.truetype(p, sz)
        except Exception: pass
    return ImageFont.load_default()
FS = 1.35   # global font scale -- bump all text consistently
F_T=font(round(40*FS),True); F_SUB=font(round(20*FS)); F_C=font(round(21*FS),True); F_SEC=font(round(32*FS),True); F_LEG=font(round(19*FS),True)

def centered(draw, box, text, fnt, fill):
    x0,y0,x1,y1=box; l,t,r,b=draw.textbbox((0,0),text,font=fnt); tw,th=r-l,b-t
    draw.text((x0+(x1-x0-tw)/2-l, y0+(y1-y0-th)/2-t), text, font=fnt, fill=fill)

def load_crop(cam, date):
    p = os.path.join(BASE, f"cam_{cam:02d}", f"A{date}{TIME}.png")
    return Image.open(p).convert("RGB") if os.path.exists(p) else None

def to_gray_average(img):
    a = np.asarray(img, dtype=np.float64)
    g = a.mean(axis=2).round().clip(0,255).astype(np.uint8)   # (R+G+B)/3 == graylin method
    return Image.fromarray(g, "L").convert("RGB")

def col_x(ci):
    return LEFT + ci*(CELL_W+COLGAP) + (REPGAP if ci>=3 else 0)

ROW_UNIT = LBL_H + CELL_H
SEC_H = 2*ROW_UNIT + ROWGAP
GRID_W = col_x(5) + CELL_W
CW = GRID_W + MARGIN
CH = MARGIN + TITLE_H + 2*SEC_H + SECGAP + MARGIN

def build(gray):
    canvas = Image.new("RGB", (CW, CH), BG); draw = ImageDraw.Draw(canvas)
    mode = "grayscale (Average)" if gray else "color"
    centered(draw, (0, MARGIN, CW, MARGIN+60),
             "Biofouling: before vs. after deployment, all replicates", F_T, INK)
    centered(draw, (0, MARGIN+68, CW, MARGIN+98),
             f"autonomous noon port views, 2026  ·  {mode}, native-resolution checkerboard ROI  ·  "
             "cams 1–3 | 4–6 (top), 7–9 | 10–12 (bottom)", F_SUB, SUBTLE)
    lx = CW - MARGIN - 500
    for i in range(3):
        name,col = TRT[i]; bx = lx + i*160
        draw.rectangle([bx,MARGIN+6,bx+26,MARGIN+32], fill=col)
        draw.text((bx+32,MARGIN+5), name, font=F_LEG, fill=INK)

    y0 = MARGIN + TITLE_H
    for si,(sec,sub,date) in enumerate(SECTIONS):
        sec_top = y0 + si*(SEC_H+SECGAP)
        lab = Image.new("RGB", (SEC_H, LEFT-8), BG); ld = ImageDraw.Draw(lab)
        centered(ld, (0,0,SEC_H,LEFT-8), sec, F_SEC, INK)
        canvas.paste(lab.rotate(90, expand=True), (0, sec_top))
        for ri,cams in enumerate(ROWS):
            ry = sec_top + ri*(ROW_UNIT+ROWGAP)
            for ci,cam in enumerate(cams):
                cx = col_x(ci); name,acc = TRT[(cam-1)%3]
                centered(draw, (cx, ry, cx+CELL_W, ry+LBL_H),
                         f"C{cam}  {name}  ({sub})", F_C, acc)
                iy = ry + LBL_H
                im = load_crop(cam, date)
                if im is None:
                    cell = Image.new("RGB",(CELL_W,CELL_H),BLACK)
                else:
                    cell = to_gray_average(im) if gray else im   # native size, no resize
                canvas.paste(cell, (cx, iy))
                draw.rectangle([cx, iy, cx+CELL_W-1, iy+CELL_H-1], outline=acc, width=3)
        xdiv = (col_x(2)+CELL_W + col_x(3))//2
        draw.line([(xdiv, sec_top-2),(xdiv, sec_top+SEC_H+2)], fill=(205,205,205), width=2)

    suffix = "gray" if gray else "color"
    out = os.path.join(OUTDIR, f"before_after_replicates_{suffix}.png")
    canvas.save(out, "PNG")        # lossless
    print(f"saved {out}  ({CW}x{CH})")

build(False)   # color
build(True)    # grayscale (Average)

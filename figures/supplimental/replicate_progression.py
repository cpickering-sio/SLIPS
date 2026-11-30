#!/usr/bin/env python3
# replicate_progression.py -- fouling progression mosaic, one figure PER REPLICATE.
# Each replicate = its 3 cameras (acrylic, glass, SLIPS); rows = treatment,
# columns = date. Cells are the pre-made checkers-only crops in
# zero_percent_rotation_roi/cam_XX/ (uniform size, background already removed),
# rendered in GRAYSCALE. Missing frames (e.g. cam4 Aug 28, cam5 Sep 4) -> black.
# Day-1 (Aug 21) is the RED-outlined reference column. PIL only.
import os
from PIL import Image, ImageDraw, ImageFont

BASE = "/Volumes/samsung/Corinne/SLIPS082026/coral_cams/zero_percent_rotation_roi"
OUTDIR = os.path.dirname(os.path.abspath(__file__))

# monitoring-dive dates (dives 1-5)
DATES = [("260821","Aug 21"), ("260828","Aug 28"), ("260904","Sep 4"),
         ("260910","Sep 10"), ("260917","Sep 17")]
TIME = "120013"
REPLICATES = [[1,2,3], [4,5,6], [7,8,9], [10,11,12]]
TRT = {0:("Acrylic (uncoated)",(41,128,185)),   # (cam-1)%3 == 0
       1:("Glass (uncoated)",  (211,145,20)),   # == 1
       2:("Glass + SLIPS coating",(39,174,96))} # == 2
RED=(200,30,30); BG=(255,255,255); INK=(26,37,47); SUBTLE=(90,100,110); BLACK=(0,0,0)

# cell keeps the crops' native aspect (638x336)
CELL_W=320; CELL_H=round(CELL_W*336/638)
PAD=10; MARGIN=26; ROWLBL_W=60; COLHDR_H=42; TITLE_H=58; REFBAN=24

def font(sz, bold=False):
    for p in (["/System/Library/Fonts/Supplemental/Arial Bold.ttf"] if bold
              else ["/System/Library/Fonts/Supplemental/Arial.ttf"]) + ["/System/Library/Fonts/Helvetica.ttc"]:
        try: return ImageFont.truetype(p, sz)
        except Exception: pass
    return ImageFont.load_default()
F_T=font(26,True); F_SUB=font(15); F_C=font(18,True); F_R=font(16,True); F_REF=font(15,True)

def centered(draw, box, text, fnt, fill):
    x0,y0,x1,y1=box; l,t,r,b=draw.textbbox((0,0),text,font=fnt); tw,th=r-l,b-t
    draw.text((x0+(x1-x0-tw)/2-l, y0+(y1-y0-th)/2-t), text, font=fnt, fill=fill)

def cell_image(cam, day):
    p = os.path.join(BASE, f"cam_{cam:02d}", f"A{day}{TIME}.png")
    if not os.path.exists(p):
        return None
    try:
        im = Image.open(p).convert("L").convert("RGB")   # grayscale
        return im.resize((CELL_W, CELL_H), Image.LANCZOS)
    except Exception:
        return None

def build(rep_idx, cams):
    NC, NR = len(DATES), len(cams)
    GRID_W = NC*CELL_W + (NC-1)*PAD
    GRID_H = NR*CELL_H + (NR-1)*PAD
    grid_left = MARGIN + ROWLBL_W
    grid_top  = MARGIN + TITLE_H + REFBAN + COLHDR_H
    CW = grid_left + GRID_W + MARGIN
    CH = grid_top + GRID_H + MARGIN
    canvas = Image.new("RGB", (CW, CH), BG); draw = ImageDraw.Draw(canvas)

    centered(draw, (0, MARGIN, CW, MARGIN+TITLE_H-20),
             f"Biofouling progression — Replicate {rep_idx}", F_T, INK)
    centered(draw, (0, MARGIN+TITLE_H-22, CW, MARGIN+TITLE_H+2),
             f"autonomous noon port views, 2026  ·  cameras {cams[0]}, {cams[1]}, {cams[2]}  (checkerboard ROI, grayscale)",
             F_SUB, SUBTLE)

    centered(draw, (grid_left, grid_top-COLHDR_H-REFBAN, grid_left+CELL_W, grid_top-COLHDR_H),
             "Day 1 reference", F_REF, RED)
    for ci,(day,lbl) in enumerate(DATES):
        cx = grid_left + ci*(CELL_W+PAD)
        centered(draw, (cx, grid_top-COLHDR_H, cx+CELL_W, grid_top-6), lbl, F_C,
                 RED if ci==0 else INK)

    for ri,cam in enumerate(cams):
        lbl,acc = TRT[(cam-1)%3]
        ly = grid_top + ri*(CELL_H+PAD)
        lab = Image.new("RGB", (CELL_H, ROWLBL_W), BG); ld = ImageDraw.Draw(lab)
        centered(ld, (0,0,CELL_H,ROWLBL_W), lbl, F_R, acc)
        canvas.paste(lab.rotate(90, expand=True), (MARGIN-6, ly))
        for ci,(day,dlbl) in enumerate(DATES):
            cx = grid_left + ci*(CELL_W+PAD)
            im = cell_image(cam, day)
            cell = im if im is not None else Image.new("RGB",(CELL_W,CELL_H),BLACK)
            canvas.paste(cell, (cx, ly))
            draw.rectangle([cx, ly, cx+CELL_W-1, ly+CELL_H-1],
                           outline=(RED if ci==0 else acc), width=(4 if ci==0 else 2))

    draw.rectangle([grid_left-5, grid_top-COLHDR_H-REFBAN-2, grid_left+CELL_W+5, grid_top+GRID_H+5],
                   outline=RED, width=3)
    out = os.path.join(OUTDIR, f"replicate{rep_idx}_progression_gray.png")
    canvas.save(out, "PNG")
    print(f"saved {out}  ({CW}x{CH})")

for i, cams in enumerate(REPLICATES, start=1):
    build(i, cams)

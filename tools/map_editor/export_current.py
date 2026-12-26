# -*- coding: utf-8 -*-
"""把 v0.4.1 当前餐厅布局导出为地图编辑器同结构的 JSON 与俯视 PNG.
数据取自 src/restaurant/restaurant_room.gd 的常量, 改动房间布局后同步这里再重跑.
用法: python export_current.py
"""
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(ROOT, "exports")
os.makedirs(OUT_DIR, exist_ok=True)

BOUNDS = {"minX": -9.0, "maxX": 9.0, "minZ": -11.5, "maxZ": 12.0}

MAP = {
    "name": "67餐厅 v0.4.1 当前平面图",
    "version": 1,
    "grid": 1.0,
    "bounds": BOUNDS,
    "zones": [
        {"id": "z_hall", "type": "zone", "label": "大厅", "x": -8.0, "z": -9.0, "w": 16.0, "h": 17.0, "color": "#2f74bd", "labelX": -7.85, "labelZ": -3.6},
        {"id": "z_porch", "type": "zone", "label": "门廊", "x": -2.8, "z": 8.0, "w": 5.6, "h": 3.65, "color": "#64748b"},
        {"id": "z_reception", "type": "zone", "label": "前台区", "x": 3.0, "z": 3.9, "w": 3.8, "h": 2.1, "color": "#d9a441", "labelX": 3.05, "labelZ": 2.72},
        {"id": "z_kitchen", "type": "zone", "label": "后厨（示意）", "x": -6.5, "z": -11.5, "w": 5.8, "h": 2.5, "color": "#e07b39"},
    ],
    "items": [
        {"id": "i_carpet", "type": "carpet", "label": "红毯", "x": 0.55, "z": 0.3, "w": 1.75, "h": 14.4},
    ],
}

TABLES = [
    ("01", -5.2, 2.2), ("02", -1.7, 2.2), ("03", 4.9, 1.4),
    ("04", -5.2, -1.4), ("05", -1.7, -1.4), ("06", 4.9, -2.2),
    ("07", -5.2, -5.0), ("08", -1.7, -5.0), ("09", 4.9, -5.8),
]
for num, tx, tz in TABLES:
    MAP["items"].append({"id": "i_table_" + num, "type": "table_round", "label": num, "x": tx, "z": tz, "r": 1.02})

MAP["items"] += [
    {"id": "i_reception", "type": "reception", "label": "前台柜台", "x": 3.4, "z": 5.16, "w": 3.0, "h": 0.58},
    {"id": "i_pass", "type": "pass", "label": "出餐口", "x": -6.0, "z": -8.21, "w": 3.8, "h": 0.52},
    {"id": "i_door", "type": "door", "label": "自动玻璃门", "x": -1.1, "z": 7.96, "w": 2.2, "h": 0.28},
    {"id": "i_backdoor", "type": "door", "label": "后厨门", "x": -1.55, "z": -9.08, "w": 1.2, "h": 0.24},
    {"id": "i_sign", "type": "sign", "label": "指示牌", "x": 2.42, "z": 6.38},
    {"id": "i_spawn", "type": "spawn", "label": "玩家出生点", "x": 0.0, "z": 11.25},
    {"id": "i_pickup", "type": "service", "label": "取餐点", "x": -2.55, "z": -7.25},
    {"id": "i_host", "type": "npc", "label": "接待员", "x": 4.9, "z": 4.62},
    {"id": "i_plant_1", "type": "plant", "label": "", "x": -7.2, "z": 6.95},
    {"id": "i_plant_2", "type": "plant", "label": "", "x": 7.2, "z": 7.05},
    {"id": "i_plant_3", "type": "plant", "label": "", "x": -7.25, "z": -8.15},
    {"id": "i_plant_4", "type": "plant", "label": "", "x": 0.95, "z": -8.25},
]

with open(os.path.join(OUT_DIR, "current_map.json"), "w", encoding="utf-8") as f:
    json.dump(MAP, f, ensure_ascii=False, indent=2)

# ------------------------------------------------------------------ PNG 绘制
S = 46
OX, OY = 86, 136
W = int(OX + (BOUNDS["maxX"] - BOUNDS["minX"]) * S + 300)
H = int(OY + (BOUNDS["maxZ"] - BOUNDS["minZ"]) * S + 64)

BG = (11, 21, 36)
PANEL = (16, 29, 48)
GRID = (28, 45, 68)
GRID_MAJOR = (42, 65, 96)
TEXT = (230, 238, 246)
MUTED = (137, 160, 187)
GOLD = (240, 217, 154)

F_REG = "C:/Windows/Fonts/msyh.ttc"
F_BOLD = "C:/Windows/Fonts/msyhbd.ttc"


def font(size, bold=False):
    return ImageFont.truetype(F_BOLD if bold else F_REG, size)


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def X(x):
    return OX + (x - BOUNDS["minX"]) * S


def Y(z):
    return OY + (z - BOUNDS["minZ"]) * S


img = Image.new("RGB", (W, H), BG)
overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)
od = ImageDraw.Draw(overlay)

# 顶栏标题
draw.text((OX, 30), "67餐厅 · 当前平面图", font=font(38, True), fill=TEXT)
draw.text((OX + 2, 88), "v0.4.1  ｜  1 格 = 1 米  ｜  上北（−Z）· 右东（+X）  ｜  数据来源 src/restaurant/restaurant_room.gd",
          font=font(16), fill=MUTED)

# 地图底板
x0, y0 = X(BOUNDS["minX"]), Y(BOUNDS["minZ"])
x1, y1 = X(BOUNDS["maxX"]), Y(BOUNDS["maxZ"])
draw.rounded_rectangle([x0, y0, x1, y1], 12, fill=PANEL)

# 网格
for gx in range(int(BOUNDS["minX"]), int(BOUNDS["maxX"]) + 1):
    col = GRID_MAJOR if gx % 5 == 0 else GRID
    draw.line([X(gx), y0 + 6, X(gx), y1 - 6], fill=col, width=1)
for gz in range(-11, int(BOUNDS["maxZ"]) + 1):
    col = GRID_MAJOR if gz % 5 == 0 else GRID
    draw.line([x0 + 6, Y(gz), x1 - 6, Y(gz)], fill=col, width=1)

# 轴刻度
for gx in range(-8, 9, 2):
    label = str(gx)
    bb = draw.textbbox((0, 0), label, font=font(13))
    draw.text((X(gx) - (bb[2] - bb[0]) / 2, y0 - 22), label, font=font(13), fill=MUTED)
for gz in range(-10, 13, 2):
    label = str(gz)
    bb = draw.textbbox((0, 0), label, font=font(13))
    draw.text((x0 - 12 - (bb[2] - bb[0]), Y(gz) - 9), label, font=font(13), fill=MUTED)


def dashed_rect(xa, ya, xb, yb, color, width=2, dash=10, gap=7):
    def seg(ax, ay, bx, by):
        length = ((bx - ax) ** 2 + (by - ay) ** 2) ** 0.5
        if length <= 0:
            return
        dx, dy = (bx - ax) / length, (by - ay) / length
        pos = 0.0
        while pos < length:
            end = min(pos + dash, length)
            draw.line([ax + dx * pos, ay + dy * pos, ax + dx * end, ay + dy * end], fill=color, width=width)
            pos += dash + gap
    seg(xa, ya, xb, ya)
    seg(xb, ya, xb, yb)
    seg(xb, yb, xa, yb)
    seg(xa, yb, xa, ya)


def chip_label(text, px, py, fg, bg=(11, 21, 36, 200), fsize=18):
    f = font(fsize, True)
    bb = draw.textbbox((0, 0), text, font=f)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    od.rounded_rectangle([px, py, px + tw + 16, py + th + 10], 6, fill=bg)
    draw.text((px + 8, py + 3), text, font=f, fill=fg)


# 区域
ZONE_STYLE = {
    "zone": ("#2f74bd", 46),
    "reception": ("#d9a441", 150),
    "pass": ("#e07b39", 170),
    "door": ("#7dd3fc", 190),
    "carpet": ("#b03a44", 120),
}
for z in MAP["zones"]:
    rgb = hex_rgb(z.get("color", "#2f74bd"))
    od.rounded_rectangle([X(z["x"]), Y(z["z"]), X(z["x"] + z["w"]), Y(z["z"] + z["h"])], 8,
                         fill=rgb + (46,), outline=None)
    dashed_rect(X(z["x"]), Y(z["z"]), X(z["x"] + z["w"]), Y(z["z"] + z["h"]), rgb + (230,), 2)

# 叠填色层
img = Image.alpha_composite(img.convert("RGBA"), overlay).convert("RGB")
draw = ImageDraw.Draw(img)

for z in MAP["zones"]:
    chip_label(z["label"], X(z.get("labelX", z["x"])) + 10, Y(z.get("labelZ", z["z"])) + 8, tuple(min(255, c + 70) for c in hex_rgb(z.get("color", "#2f74bd"))))

# 圆桌
for it in MAP["items"]:
    if it["type"] != "table_round":
        continue
    cx, cy = X(it["x"]), Y(it["z"])
    rr = it.get("r", 1.02) * S
    # 东西两把椅子
    for side in (-1, 1):
        ccx = cx + side * 1.42 * S
        draw.rounded_rectangle([ccx - 11, cy - 12, ccx + 11, cy + 12], 5, fill=(184, 98, 90), outline=(240, 214, 168), width=2)
    draw.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=(245, 239, 226), outline=(201, 164, 90), width=3)
    draw.ellipse([cx - rr + 7, cy - rr + 7, cx + rr - 7, cy + rr - 7], outline=(214, 190, 150), width=1)
    num = it.get("label", "")
    f = font(24, True)
    bb = draw.textbbox((0, 0), num, font=f)
    draw.text((cx - (bb[2] - bb[0]) / 2, cy - (bb[3] - bb[1]) / 2 - 3), num, font=f, fill=(47, 116, 189))

# 矩形家具
for it in MAP["items"]:
    t = it["type"]
    if t not in ("reception", "pass", "door"):
        continue
    rx0, ry0, rx1, ry1 = X(it["x"]), Y(it["z"]), X(it["x"] + it["w"]), Y(it["z"] + it["h"])
    if t == "reception":
        draw.rounded_rectangle([rx0, ry0, rx1, ry1], 6, fill=(217, 164, 65), outline=(255, 232, 170), width=2)
        f = font(17, True)
        bb = draw.textbbox((0, 0), it["label"], font=f)
        draw.text(((rx0 + rx1) / 2 - (bb[2] - bb[0]) / 2, (ry0 + ry1) / 2 - (bb[3] - bb[1]) / 2 - 2), it["label"], font=f, fill=(24, 32, 46))
    elif t == "pass":
        draw.rounded_rectangle([rx0, ry0, rx1, ry1], 6, fill=(224, 123, 57), outline=(255, 210, 160), width=2)
        f = font(17, True)
        bb = draw.textbbox((0, 0), it["label"], font=f)
        draw.text(((rx0 + rx1) / 2 - (bb[2] - bb[0]) / 2, (ry0 + ry1) / 2 - (bb[3] - bb[1]) / 2 - 2), it["label"], font=f, fill=(24, 32, 46))
    else:
        draw.rounded_rectangle([rx0, ry0, rx1, max(ry1, ry0 + 8)], 4, fill=(125, 211, 252), outline=(224, 245, 255), width=1)
        f = font(15, True)
        bb = draw.textbbox((0, 0), it["label"], font=f)
        ly = ry1 + 4 if ry1 < Y(-2) or ry0 > Y(6) else ry0 - 24
        draw.text(((rx0 + rx1) / 2 - (bb[2] - bb[0]) / 2, ly), it["label"], font=f, fill=(125, 211, 252))

# 点状物件
P_STYLE = {
    "spawn": ((52, 211, 153), "▲"),
    "sign": ((250, 204, 21), "◆"),
    "plant": ((74, 222, 128), "●"),
    "npc": ((167, 139, 250), "●"),
    "guard": ((248, 113, 113), "●"),
    "item": ((56, 189, 248), "●"),
    "service": ((251, 146, 60), "●"),
    "label": ((203, 213, 225), "●"),
}
for it in MAP["items"]:
    t = it["type"]
    if t not in P_STYLE:
        continue
    col, glyph = P_STYLE[t]
    px, py = X(it["x"]), Y(it["z"])
    if t == "spawn":
        draw.polygon([(px, py - 13), (px - 11, py + 9), (px + 11, py + 9)], fill=col, outline=(240, 255, 250))
    else:
        draw.ellipse([px - 8, py - 8, px + 8, py + 8], fill=col, outline=(245, 250, 255), width=2)
    if it.get("label"):
        f = font(15, True)
        bb = draw.textbbox((0, 0), it["label"], font=f)
        tw = bb[2] - bb[0]
        lx = px - tw / 2
        ly = py - 28 if t == "spawn" else py - 22
        if t == "sign":
            lx, ly = px + 12, py - 10
        if t in ("npc", "service"):
            lx, ly = px + 12, py - 10
        od2 = ImageDraw.Draw(img)
        od2.rounded_rectangle([lx - 4, ly - 2, lx + tw + 4, ly + 19], 4, fill=(13, 24, 40))
        draw.text((lx, ly - 1), it["label"], font=f, fill=(226, 236, 248))

# 指北针
nx, ny = x1 - 52, y0 + 44
draw.line([nx, ny + 16, nx, ny - 16], fill=GOLD, width=3)
draw.polygon([(nx, ny - 24), (nx - 9, ny - 8), (nx + 9, ny - 8)], fill=GOLD)
draw.text((nx - 9, ny + 20), "北", font=font(16, True), fill=GOLD)

# 右侧图例
lx0 = x1 + 26
draw.text((lx0, y0 + 2), "图 例", font=font(22, True), fill=GOLD)
draw.line([(lx0, y0 + 36), (lx0 + 230, y0 + 36)], fill=(70, 92, 120), width=1)
ly = y0 + 50


def legend_row(color, label, shape="rect"):
    global ly
    if shape == "circle":
        draw.ellipse([lx0, ly, lx0 + 18, ly + 18], fill=color, outline=(245, 250, 255), width=1)
    elif shape == "dash":
        dashed_rect(lx0, ly, lx0 + 18, ly + 18, color, 2, 5, 3)
    else:
        draw.rounded_rectangle([lx0, ly, lx0 + 18, ly + 18], 4, fill=color)
    draw.text((lx0 + 30, ly - 2), label, font=font(16), fill=TEXT)
    ly += 32


legend_row((47, 116, 189), "区域（大厅 / 包间等）", "dash")
legend_row((176, 58, 68), "红毯")
legend_row((245, 239, 226), "圆桌（两位椅）", "circle")
legend_row((217, 164, 65), "前台柜台")
legend_row((224, 123, 57), "出餐口")
legend_row((125, 211, 252), "门")
legend_row((52, 211, 153), "玩家出生点", "circle")
legend_row((250, 204, 21), "指示牌", "circle")
legend_row((167, 139, 250), "NPC / 接待员", "circle")
legend_row((251, 146, 60), "服务点", "circle")
legend_row((74, 222, 128), "绿植", "circle")

ly += 8
draw.line([(lx0, ly), (lx0 + 230, ly)], fill=(70, 92, 120), width=1)
ly += 12
notes = [
    "坐标约定",
    "· 原点 (0,0) 在门与中轴交点附近",
    "· X 向东（右）为正",
    "· Z 向南（下）为正，北 = −Z",
    "· 室内 x∈[-8,8] z∈[-9,8]",
    "· 大厅在门内，前台在进门右手",
    "· 出餐口与后厨门在后墙",
    "· 食客桌 01-09 共 9 张",
]
for i, line in enumerate(notes):
    draw.text((lx0, ly + i * 26), line, font=font(15, True if i == 0 else False),
              fill=GOLD if i == 0 else MUTED)

# 底部注记
draw.text((OX, H - 34), "67餐厅 · 地图编辑器配套导出  ｜  可在 tools/map_editor/index.html 中继续拖拽修改并重新导出 JSON / PNG",
          font=font(14), fill=(100, 122, 148))

out_png = os.path.join(OUT_DIR, "current_map.png")
img.save(out_png)
print("JSON:", os.path.join(OUT_DIR, "current_map.json"))
print("PNG :", out_png, img.size)
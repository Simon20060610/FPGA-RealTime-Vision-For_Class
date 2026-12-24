# -*- coding: utf-8 -*-
"""
SmartVision Guard — Automated Slidesgo-Themed Defense PPTX Builder
  1. Generates high-DPI hardware collages (p1/p2/p3), Quartus Fmax/Resource chart,
     and 4-clock-domain architecture diagram using Pillow + Microsoft YaHei.
  2. Builds a 16-slide 5-member presentation on top of clean_template.pptx
     (preserving Slidesgo vector HUD rings & exact color palette).
"""

import os
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE

BASE = r"d:\05_Prj\haiyunFPGA\FPGA-RealTime-Vision-For_Class\final_prj"
VDIR = os.path.join(BASE, "视频效果")
OUT_DIR = os.path.join(BASE, "答辩材料")
ASSET_DIR = os.path.join(OUT_DIR, "assets")
os.makedirs(ASSET_DIR, exist_ok=True)

# Slidesgo official palette (from template Slide 25)
HEX_NAVY   = (0x2B, 0x3F, 0x58)  # #2b3f58 Primary deep tech navy
HEX_SLATE  = (0x32, 0x4E, 0x73)  # #324e73 Secondary royal slate
HEX_LIGHT  = (0xF2, 0xF2, 0xF2)  # #f2f2f2 Clean canvas
HEX_GRAY   = (0x74, 0x6C, 0x69)  # #746c69 Warm titanium gray
HEX_SILVER = (0xA6, 0xA6, 0xA6)  # #a6a6a6 Cool silver
HEX_CYAN   = (0x86, 0xDB, 0xEE)  # #86dbee Electric HUD cyan
HEX_CYAN_D = (0x0E, 0x8F, 0xB3)  # Darker readable cyan for text/bars
HEX_WHITE  = (0xFF, 0xFF, 0xFF)
HEX_DARK   = (0x1B, 0x26, 0x36)
HEX_GREEN  = (0x16, 0xA3, 0x4A)
HEX_AMBER  = (0xD9, 0x77, 0x06)
HEX_RED    = (0xDC, 0x26, 0x26)
HEX_CARD   = (0xFF, 0xFF, 0xFF)

C_NAVY   = RGBColor(*HEX_NAVY)
C_SLATE  = RGBColor(*HEX_SLATE)
C_LIGHT  = RGBColor(*HEX_LIGHT)
C_GRAY   = RGBColor(*HEX_GRAY)
C_SILVER = RGBColor(*HEX_SILVER)
C_CYAN   = RGBColor(*HEX_CYAN)
C_CYAN_D = RGBColor(*HEX_CYAN_D)
C_WHITE  = RGBColor(*HEX_WHITE)
C_DARK   = RGBColor(*HEX_DARK)
C_GREEN  = RGBColor(*HEX_GREEN)
C_AMBER  = RGBColor(*HEX_AMBER)
C_RED    = RGBColor(*HEX_RED)

FONT_CN = "微软雅黑"


def get_pil_font(size: int, bold: bool = False):
    candidates = (
        [r"C:\Windows\Fonts\msyhbd.ttc", r"C:\Windows\Fonts\simhei.ttf", r"C:\Windows\Fonts\msyh.ttc"]
        if bold
        else [r"C:\Windows\Fonts\msyh.ttc", r"C:\Windows\Fonts\simhei.ttf"]
    )
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def grab_frame(video_name: str, sec: float) -> Image.Image:
    cap = cv2.VideoCapture(os.path.join(VDIR, video_name))
    cap.set(cv2.CAP_PROP_POS_MSEC, sec * 1000.0)
    ok, frame = cap.read()
    cap.release()
    if not ok:
        raise RuntimeError(f"Failed reading {video_name} @ {sec}s")
    return Image.fromarray(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))


def rounded_rect(draw, xy, radius, fill=None, outline=None, width=1):
    draw.rounded_rectangle(xy, radius=radius, fill=fill, outline=outline, width=width)


# ---------------------------------------------------------------------------
# 1. Generate High-DPI Visual Assets
# ---------------------------------------------------------------------------
def build_visual_assets():
    # A. 2x3 Tight Monitor-Cropped 6-in-1 ISP Collage from p1.mp4
    isp_specs = [
        (2.0,  "0 · RAW 彩色原图",        HEX_SLATE),
        (16.0, "1 · GRAY 灰度化",         HEX_GRAY),
        (19.5, "2 · SHARP 拉普拉斯锐化",   HEX_CYAN_D),
        (22.0, "3 · BIN 自适应二值化",     HEX_SLATE),
        (28.0, "4 · SOBEL 灰度边缘检测",   HEX_AMBER),
        (34.0, "5 · MORPH 腐蚀+膨胀开运算", HEX_GREEN),
    ]
    tw, th = 560, 355
    gap = 18
    hdr_h = 44
    W = 3 * tw + 4 * gap
    H = 2 * (th + hdr_h) + 3 * gap
    canvas = Image.new("RGB", (W, H), HEX_LIGHT)
    draw = ImageDraw.Draw(canvas)
    f_lbl = get_pil_font(23, bold=True)

    for idx, (sec, title, col) in enumerate(isp_specs):
        im = grab_frame("p1.mp4", sec)
        # Tight crop around monitor in p1.mp4 (1280x720 -> monitor spans ~x:0..600, y:35..510)
        crop = im.crop((0, 35, 610, 495)).resize((tw, th), Image.Resampling.LANCZOS)
        r, c = divmod(idx, 3)
        x0 = gap + c * (tw + gap)
        y0 = gap + r * (th + hdr_h + gap)
        rounded_rect(draw, [x0 - 2, y0 - 2, x0 + tw + 2, y0 + hdr_h + th + 2], 12, fill=HEX_WHITE, outline=(205, 212, 220), width=2)
        draw.rectangle([x0, y0, x0 + tw, y0 + hdr_h], fill=col)
        draw.text((x0 + 16, y0 + 8), title, font=f_lbl, fill=HEX_WHITE)
        canvas.paste(crop, (x0, y0 + hdr_h))
    canvas.save(os.path.join(ASSET_DIR, "collage_6isp.png"))

    # B. 1x3 Electronic Fence Progression Collage from p2.mp4
    zone_specs = [
        (26.0, "ST:ARMED · 空场布防零噪点",   HEX_GREEN),
        (50.0, "ST:WARN · 外围警戒黄框锁定",  HEX_AMBER),
        (60.0, "ST:ALARM · 核心禁区红框报警", HEX_RED),
    ]
    zw, zh = 560, 350
    zhdr = 46
    ZW = 3 * zw + 4 * gap
    ZH = zh + zhdr + 2 * gap
    zimg = Image.new("RGB", (ZW, ZH), HEX_LIGHT)
    zd = ImageDraw.Draw(zimg)
    for i, (sec, title, col) in enumerate(zone_specs):
        im = grab_frame("p2.mp4", sec)
        crop = im.crop((0, 40, 620, 520)).resize((zw, zh), Image.Resampling.LANCZOS)
        x0 = gap + i * (zw + gap)
        y0 = gap
        rounded_rect(zd, [x0 - 2, y0 - 2, x0 + zw + 2, y0 + zhdr + zh + 2], 12, fill=HEX_WHITE, outline=(205, 212, 220), width=2)
        zd.rectangle([x0, y0, x0 + zw, y0 + zhdr], fill=col)
        zd.text((x0 + 16, y0 + 9), title, font=f_lbl, fill=HEX_WHITE)
        zimg.paste(crop, (x0, y0 + zhdr))
    zimg.save(os.path.join(ASSET_DIR, "collage_zones.png"))

    # C. Cover Hero Image (2-up: p2 ALARM monitor + p3 board WS2812B radar close-up)
    hero = Image.new("RGB", (820, 680), HEX_NAVY)
    hd = ImageDraw.Draw(hero)
    m_im = grab_frame("p2.mp4", 60.0).crop((0, 20, 740, 560)).resize((780, 385), Image.Resampling.LANCZOS)
    b_im = grab_frame("p3.mp4", 27.0).crop((150, 0, 1180, 680)).resize((382, 250), Image.Resampling.LANCZOS)
    r_im = grab_frame("p1.mp4", 34.0).crop((0, 35, 610, 495)).resize((382, 250), Image.Resampling.LANCZOS)
    hero.paste(m_im, (20, 20))
    hero.paste(b_im, (20, 415))
    hero.paste(r_im, (418, 415))
    f_cap = get_pil_font(20, bold=True)
    for bx, by, txt in [(28, 28, "1280×720 实时 HUD & 分级电子围栏"), (28, 423, "AWC_C4MB 8×8 WS2812B 雷达"), (426, 423, "形态学开运算去噪")]:
        tw_px = int(hd.textlength(txt, font=f_cap))
        rounded_rect(hd, [bx, by, bx + tw_px + 20, by + 34], 6, fill=(20, 32, 48))
        hd.text((bx + 10, by + 4), txt, font=f_cap, fill=HEX_CYAN)
    hero.save(os.path.join(ASSET_DIR, "hero_cover.png"))

    # D. Poster frames for embedded videos p1, p2, p3
    grab_frame("p1.mp4", 2.0).save(os.path.join(ASSET_DIR, "poster_p1.jpg"), quality=90)
    grab_frame("p2.mp4", 60.0).save(os.path.join(ASSET_DIR, "poster_p2.jpg"), quality=90)
    grab_frame("p3.mp4", 27.0).save(os.path.join(ASSET_DIR, "poster_p3.jpg"), quality=90)

    # E. High-DPI Performance Dashboard Chart (wide 1840x640 aspect -> exact 3.17" height at 9.10" width!)
    CW, CH = 1840, 640
    ch = Image.new("RGB", (CW, CH), HEX_WHITE)
    cd = ImageDraw.Draw(ch)
    f_h = get_pil_font(28, bold=True)
    f_s = get_pil_font(21, bold=True)
    f_b = get_pil_font(19, bold=False)
    f_v = get_pil_font(20, bold=True)

    # Left panel: EP4CE6F17C8 Resource Utilization
    rounded_rect(cd, [14, 12, 904, CH - 12], 16, fill=(248, 250, 252), outline=(215, 222, 232), width=2)
    cd.text((40, 28), "EP4CE6F17C8 芯片资源占用实测", font=f_h, fill=HEX_NAVY)
    cd.text((40, 68), "Quartus Prime 18.1 布局布线报告 (0 Errors, 全时序收敛)", font=f_b, fill=HEX_GRAY)

    res_items = [
        ("逻辑单元 (LE)",      92, "5,747 / 6,272 (92%)",      HEX_SLATE),
        ("片上存储 (M9K)",     52, "143,578 / 276,480 b (52%)", HEX_CYAN_D),
        ("专用寄存器 (Reg)",   47, "2,928 / 6,272 (47%)",      HEX_NAVY),
        ("锁相环 (PLL)",       50, "1 / 2 (50%)",              HEX_AMBER),
        ("用户引脚 (I/O)",     59, "106 / 180 (59%)",          HEX_GREEN),
        ("硬件乘法器 (DSP)",    0, "0 / 30 (0% · 纯移位加减)",  HEX_SILVER),
    ]
    bx0, bx1 = 40, 872
    bw = bx1 - bx0
    for i, (label, pct, val_txt, col) in enumerate(res_items):
        y = 112 + i * 82
        cd.text((bx0, y), label, font=f_s, fill=HEX_NAVY)
        vw = int(cd.textlength(val_txt, font=f_v))
        cd.text((bx1 - vw, y), val_txt, font=f_v, fill=col if pct > 0 else HEX_GRAY)
        rounded_rect(cd, [bx0, y + 32, bx1, y + 54], 9, fill=(226, 232, 240))
        if pct > 0:
            fw = max(24, int(bw * pct / 100.0))
            rounded_rect(cd, [bx0, y + 32, bx0 + fw, y + 54], 9, fill=col)

    # Right panel: 4-Clock Fmax vs Target Margin (Slow 1200mV 85C)
    rounded_rect(cd, [936, 12, CW - 14, CH - 12], 16, fill=(248, 250, 252), outline=(215, 222, 232), width=2)
    cd.text((964, 28), "四时钟域最高频率 Fmax 实测 (Slow 85°C)", font=f_h, fill=HEX_NAVY)
    cd.text((964, 68), "深蓝 = 目标工作频率   青色 = 实测最高频率 Fmax (TNS = 0.000)", font=f_b, fill=HEX_GRAY)

    clk_items = [
        ("sys_clk (状态机/外设)", 50.0,  75.88, "+6.821 ns"),
        ("clk_75m (VGA + HUD)",  75.0,  93.85, "+2.678 ns"),
        ("cmos_pclk (ISP/检测)", 84.0,  91.29, "+0.951 ns"),
        ("clk_100m (SDRAM)",    100.0, 113.61, "+1.198 ns"),
    ]
    cx0, cx1 = 964, CW - 42
    max_mhz = 128.0
    cw_bar = cx1 - cx0
    for i, (name, req, fmax, slack) in enumerate(clk_items):
        y = 114 + i * 124
        cd.text((cx0, y), name, font=f_s, fill=HEX_NAVY)
        stxt = f"Slack {slack}  (PASS)"
        sw = int(cd.textlength(stxt, font=f_v))
        cd.text((cx1 - sw, y), stxt, font=f_v, fill=HEX_GREEN)
        w_req = int(cw_bar * req / max_mhz)
        rounded_rect(cd, [cx0, y + 32, cx1, y + 58], 7, fill=(226, 232, 240))
        rounded_rect(cd, [cx0, y + 32, cx0 + w_req, y + 58], 7, fill=HEX_SLATE)
        cd.text((cx0 + 10, y + 33), f"目标 {req:.0f} MHz", font=f_b, fill=HEX_WHITE)
        w_fm = int(cw_bar * fmax / max_mhz)
        rounded_rect(cd, [cx0, y + 66, cx1, y + 92], 7, fill=(226, 232, 240))
        rounded_rect(cd, [cx0, y + 66, cx0 + w_fm, y + 92], 7, fill=HEX_CYAN_D)
        cd.text((cx0 + 10, y + 67), f"实测 Fmax {fmax:.2f} MHz", font=f_b, fill=HEX_WHITE)
    ch.save(os.path.join(ASSET_DIR, "chart_perf.png"))

    # F. High-DPI System Architecture Diagram (Clean vector-style block diagram)
    AW, AH = 1680, 560
    ar = Image.new("RGB", (AW, AH), HEX_WHITE)
    ad = ImageDraw.Draw(ar)
    f_box_t = get_pil_font(23, bold=True)
    f_box_b = get_pil_font(18, bold=False)
    f_tag   = get_pil_font(17, bold=True)

    # Clock Domain Zones
    zones = [
        (16,  16, 1080, 310, (240, 249, 255), HEX_CYAN_D, "时钟域 1：cmos_pclk (~84 MHz) — 视频采集 · 6合1抗光照ISP · 8×8入侵引擎"),
        (1105, 16, 1664, 310, (241, 245, 249), HEX_SLATE, "时钟域 2 & 3：SDRAM (100MHz) → VGA HUD (75MHz)"),
        (16,  334, 1664, 544, (248, 250, 252), HEX_NAVY,  "时钟域 4：sys_clk (50 MHz) — 主状态机 FSM · 人机交互 · 声光电多外设 · PC 串口遥测"),
    ]
    for x0, y0, x1, y1, bg, bd, title in zones:
        rounded_rect(ad, [x0, y0, x1, y1], 16, fill=bg, outline=bd, width=3)
        ad.text((x0 + 18, y0 + 10), title, font=f_tag, fill=bd)

    def box(x0, y0, x1, y1, title, lines, fill=HEX_NAVY, tcol=HEX_WHITE):
        rounded_rect(ad, [x0, y0, x1, y1], 12, fill=fill, outline=(255, 255, 255), width=2)
        ad.text((x0 + 14, y0 + 10), title, font=f_box_t, fill=tcol)
        for j, ln in enumerate(lines):
            ad.text((x0 + 14, y0 + 44 + j * 24), ln, font=f_box_b, fill=tcol)

    def arrow(x0, y0, x1, y1, col=HEX_NAVY):
        ad.line([(x0, y0), (x1, y1)], fill=col, width=4)
        if abs(x1 - x0) >= abs(y1 - y0):
            s = 1 if x1 > x0 else -1
            ad.polygon([(x1, y1), (x1 - 12 * s, y1 - 7), (x1 - 12 * s, y1 + 7)], fill=col)
        else:
            s = 1 if y1 > y0 else -1
            ad.polygon([(x1, y1), (x1 - 7, y1 - 12 * s), (x1 + 7, y1 - 12 * s)], fill=col)

    # Top-left boxes (84MHz)
    box(36,  62, 260, 286, "OV5640 采集", ["SCCB + 10ms延时", "50Hz防闪烁/6行BLC", "DVP 8b→RGB565", "1280×720 帧定界"], HEX_SLATE)
    box(306, 62, 668, 286, "6合1 抗光照 ISP 流水线", ["0:RAW  1:GRAY  2:锐化(共享M9K)", "3:512×512帧均值自适应二值化", "4:灰度Sobel(亮度比例自适应)", "5:3×3腐蚀→3×3膨胀开运算"], HEX_NAVY)
    box(714, 62, 1058, 286, "8×8 网格入侵引擎", ["160×90分块 · M9K背景库", "3-bit施密特迟滞防闪烁", "≥44格灯光突变自动自愈", "围栏内目标外接框追踪"], HEX_CYAN_D)
    arrow(260, 174, 306, 174)
    arrow(668, 174, 714, 174)

    # Top-right boxes (100MHz & 75MHz)
    box(1126, 62, 1372, 286, "SDRAM 乒乓缓存", ["wr/rd 异步双FIFO", "双Bank乒乓无撕裂", "读写交替优先级仲裁", "一键/报警定格抓拍"], HEX_SLATE)
    box(1414, 62, 1644, 286, "VGA 720p HUD", ["75MHz 2级流水线", "M9K字库状态栏", "三级电子围栏/追踪框", "右下角8×8小雷达"], HEX_NAVY)
    arrow(1058, 120, 1126, 120, HEX_SLATE)
    arrow(1372, 174, 1414, 174, HEX_NAVY)

    # Bottom row (50MHz)
    box(36,  380, 316, 524, "按键/拨码 & PLL", ["KEY1~5 (20ms消抖)", "SW1~6 + 4路PLL时钟"], HEX_GRAY)
    box(362, 380, 690, 524, "系统安全状态机 FSM", ["DISARM/CALIB/ARMED", "WARN/ALARM 多帧防抖"], HEX_NAVY)
    box(736, 380, 1020, 524, "8×8 WS2812B 点阵", ["实时空间态势雷达图", "状态灯牌 (OK / ! / ×)"], HEX_GREEN)
    box(1062, 380, 1340, 524, "蜂鸣器 + 数码管 + LED", ["分级双音报警(支持静音)", "6位数码管 5-00-2"], HEX_AMBER)
    box(1382, 380, 1644, 524, "USB-UART PC 看板", ["CP2102 115200bps", "Python 实时雷达/日志"], HEX_CYAN_D)

    arrow(316, 452, 362, 452)
    arrow(690, 452, 736, 452)
    arrow(1020, 452, 1062, 452)
    arrow(1340, 452, 1382, 452)
    # Cross-domain vertical arrows (CDC)
    arrow(886, 286, 886, 334, HEX_CYAN_D)
    arrow(526, 380, 526, 310, HEX_NAVY)
    ad.text((898, 294), "CDC 帧快照", font=f_tag, fill=HEX_CYAN_D)
    ad.text((536, 312), "模式/校准控制", font=f_tag, fill=HEX_NAVY)

    ar.save(os.path.join(ASSET_DIR, "arch_diagram.png"))
    print("ALL_ASSETS_GENERATED_OK")


# ---------------------------------------------------------------------------
# 2. Slide Helper Primitives (Matched to 10.00 x 5.625 in Slidesgo Canvas)
# ---------------------------------------------------------------------------
def clear_placeholders(slide):
    for sh in list(slide.placeholders):
        sp = sh._element
        sp.getparent().remove(sp)


def add_textbox(slide, x, y, w, h, text="", font_size=13, bold=False, color=C_NAVY, align=PP_ALIGN.LEFT, line_spacing=1.18):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = tf.margin_right = Inches(0.04)
    tf.margin_top = tf.margin_bottom = Inches(0.02)
    p = tf.paragraphs[0]
    p.alignment = align
    p.line_spacing = line_spacing
    run = p.add_run()
    run.text = text
    run.font.name = FONT_CN
    run.font.size = Pt(font_size)
    run.font.bold = bold
    run.font.color.rgb = color
    return tb


def add_bullets(slide, x, y, w, h, items, font_size=11.5, color=C_DARK, bullet_color=C_CYAN_D, space_after=5):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = tf.margin_right = Inches(0.04)
    tf.margin_top = tf.margin_bottom = Inches(0.02)
    for i, item in enumerate(items):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.space_after = Pt(space_after)
        p.line_spacing = 1.15
        if isinstance(item, tuple):
            lead, body = item
            r0 = p.add_run()
            r0.text = "▸ "
            r0.font.name = FONT_CN
            r0.font.size = Pt(font_size)
            r0.font.bold = True
            r0.font.color.rgb = bullet_color
            r1 = p.add_run()
            r1.text = lead + "："
            r1.font.name = FONT_CN
            r1.font.size = Pt(font_size)
            r1.font.bold = True
            r1.font.color.rgb = C_NAVY
            r2 = p.add_run()
            r2.text = body
            r2.font.name = FONT_CN
            r2.font.size = Pt(font_size)
            r2.font.color.rgb = color
        else:
            r0 = p.add_run()
            r0.text = "▸ " + item
            r0.font.name = FONT_CN
            r0.font.size = Pt(font_size)
            r0.font.color.rgb = color
    return tb


def add_card(slide, x, y, w, h, fill=C_WHITE, border_color=RGBColor(0xD6, 0xDF, 0xEA), accent_top=None):
    sh = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    sh.adjustments[0] = 0.04
    sh.fill.solid()
    sh.fill.fore_color.rgb = fill
    if border_color:
        sh.line.color.rgb = border_color
        sh.line.width = Pt(1.0)
    else:
        sh.line.fill.background()
    if accent_top:
        bar = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(x + 0.08), Inches(y), Inches(w - 0.16), Inches(0.055))
        bar.fill.solid()
        bar.fill.fore_color.rgb = accent_top
        bar.line.fill.background()
    return sh


def add_header(slide, title, subtitle, part_badge, page_num):
    # Top-left accent bar
    bar = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(0.45), Inches(0.28), Inches(0.08), Inches(0.54))
    bar.fill.solid()
    bar.fill.fore_color.rgb = C_CYAN_D
    bar.line.fill.background()

    add_textbox(slide, 0.60, 0.22, 6.9, 0.42, title, font_size=21, bold=True, color=C_NAVY)
    add_textbox(slide, 0.60, 0.62, 7.2, 0.28, subtitle, font_size=10.5, bold=False, color=C_GRAY)

    # Top-right speaker / part pill badge (positioned clear of top-right decorative chevron)
    pill = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(7.28), Inches(0.28), Inches(1.86), Inches(0.36))
    pill.adjustments[0] = 0.45
    pill.fill.solid()
    pill.fill.fore_color.rgb = C_NAVY
    pill.line.fill.background()
    add_textbox(slide, 7.28, 0.32, 1.86, 0.30, part_badge, font_size=10, bold=True, color=C_CYAN, align=PP_ALIGN.CENTER)

    # Subtle bottom footer
    line = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(0.45), Inches(5.30), Inches(9.10), Inches(0.015))
    line.fill.solid()
    line.fill.fore_color.rgb = RGBColor(0xD0, 0xD7, 0xE2)
    line.line.fill.background()
    add_textbox(slide, 0.45, 5.34, 7.0, 0.22, "SmartVision Guard · 成都理工大学 × 海云智消 FPGA 综合实训结课答辩", font_size=8.5, color=C_GRAY)
    add_textbox(slide, 8.60, 5.34, 0.95, 0.22, f"{page_num:02d} / 16", font_size=8.5, bold=True, color=C_SLATE, align=PP_ALIGN.RIGHT)


# ---------------------------------------------------------------------------
# 3. Build Complete 16-Slide Presentation
# ---------------------------------------------------------------------------
def build_presentation():
    prs = Presentation(os.path.join(ASSET_DIR, "clean_template.pptx"))
    L_TITLE = prs.slide_layouts[0]    # TITLE
    L_C1    = prs.slide_layouts[6]    # TITLE_ONLY_1_1 (clean top-left canvas, no chevron collision!)
    L_C2    = prs.slide_layouts[6]    # TITLE_ONLY_1_1 (consistent clean Slidesgo canvas)
    L_END   = prs.slide_layouts[6]    # TITLE_ONLY_1_1 (no baked English credits text!)

    # ========================================================================
    # S01: Cover Slide
    # ========================================================================
    s = prs.slides.add_slide(L_TITLE)
    clear_placeholders(s)
    # Left dark-accent badge
    tag = s.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(0.55), Inches(0.55), Inches(3.85), Inches(0.36))
    tag.adjustments[0] = 0.4
    tag.fill.solid()
    tag.fill.fore_color.rgb = C_NAVY
    tag.line.fill.background()
    add_textbox(s, 0.55, 0.59, 3.85, 0.30, "成都理工大学 × 海云智消 · FPGA 综合实践结课答辩", font_size=9.5, bold=True, color=C_CYAN, align=PP_ALIGN.CENTER)

    add_textbox(s, 0.55, 1.04, 5.05, 0.58, "SmartVision Guard", font_size=33, bold=True, color=C_NAVY)
    add_textbox(s, 0.55, 1.70, 5.05, 0.84, "基于 FPGA 的智慧消防通道 / 危险禁区\n实时视觉监控预警系统", font_size=18.5, bold=True, color=C_SLATE, line_spacing=1.28)

    bar = s.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(0.55), Inches(2.68), Inches(2.2), Inches(0.055))
    bar.fill.solid()
    bar.fill.fore_color.rgb = C_CYAN_D
    bar.line.fill.background()

    add_textbox(
        s, 0.55, 2.86, 5.05, 0.85,
        "全硬件 1280×720 实时视觉闭环 · 6 合 1 抗光照 ISP 流水线\n"
        "8×8 空间态势雷达 · 工业级 HUD 叠层 · Type-C PC 监控看板",
        font_size=11.0, color=C_GRAY, line_spacing=1.35
    )

    add_card(s, 0.55, 3.88, 4.95, 1.24, fill=C_WHITE, accent_top=C_CYAN_D)
    add_textbox(s, 0.70, 3.98, 4.70, 0.26, "小组成员（5 人协同开发 · 串联实训 Day 1 ~ Day 9 全部外设）", font_size=9.8, bold=True, color=C_NAVY)
    add_textbox(
        s, 0.70, 4.28, 4.70, 0.78,
        "成员1：[姓名]（组长/架构）   成员2：[姓名]（采集/缓存）\n"
        "成员3：[姓名]（ISP算法）      成员4：[姓名]（入侵/HUD）\n"
        "成员5：[姓名]（外设/验证）   平台：AWC_C4 EP4CE6F17C8",
        font_size=9.2, color=C_GRAY, line_spacing=1.30
    )

    # Right hero showcase image
    s.shapes.add_picture(os.path.join(ASSET_DIR, "hero_cover.png"), Inches(5.72), Inches(0.65), width=Inches(3.88))

    # ========================================================================
    # S02: Table of Contents (5-Part Defense Roadmap)
    # ========================================================================
    s = prs.slides.add_slide(L_C1)
    clear_placeholders(s)
    add_header(s, "答辩目录与五人汇报路线图", "围绕「分工架构 → 采集缓存 → 算法拓展 → 落地应用 → 联调验证与心得」五部分依次展开", "Part 1 · 成员1", 2)

    parts = [
        ("01", "项目背景、分工与总体架构", "成员 1（组长）", "S01 – S04", "场景痛点 · 5人分工 · 四时钟域与FSM总览", C_NAVY),
        ("02", "前端采集与 SDRAM 帧缓存",  "成员 2",         "S05 – S06", "OV5640竖纹攻坚 · 乒乓缓存 · 仲裁与定格", C_SLATE),
        ("03", "6合1 抗光照 ISP 算法管线", "成员 3",         "S07 – S09", "真二维M9K · 锐化/腐蚀膨胀 · 视频①演示", C_CYAN_D),
        ("04", "入侵检测引擎与 HUD 叠层",  "成员 4",         "S10 – S12", "8×8迟滞防抖 · 灯光自愈 · 视频②演示", C_AMBER),
        ("05", "多外设联动、验证与心得",   "成员 5",         "S13 – S16", "视频③联动 · 实测Fmax · Python看板 · 心得", C_GREEN),
    ]
    for i, (num, title, who, pages, desc, col) in enumerate(parts):
        col_i = i if i < 3 else (i - 3)
        row_i = 0 if i < 3 else 1
        w = 2.92 if row_i == 0 else 4.46
        x = 0.45 + col_i * (w + 0.17)
        y = 1.15 + row_i * 2.02
        h = 1.82
        add_card(s, x, y, w, h, fill=C_WHITE, accent_top=col)
        # Big number pill
        npill = s.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x + 0.16), Inches(y + 0.18), Inches(0.56), Inches(0.42))
        npill.adjustments[0] = 0.25
        npill.fill.solid()
        npill.fill.fore_color.rgb = col
        npill.line.fill.background()
        add_textbox(s, x + 0.16, y + 0.22, 0.56, 0.34, num, font_size=15, bold=True, color=C_WHITE, align=PP_ALIGN.CENTER)

        add_textbox(s, x + 0.80, y + 0.18, w - 0.95, 0.26, f"{who}  ·  {pages}", font_size=9.5, bold=True, color=col)
        add_textbox(s, x + 0.16, y + 0.68, w - 0.32, 0.42, title, font_size=13.5, bold=True, color=C_NAVY)
        add_textbox(s, x + 0.16, y + 1.15, w - 0.32, 0.55, desc, font_size=10, color=C_GRAY, line_spacing=1.25)

    # ========================================================================
    # S03: Part 1 — Project Background & 5-Member Division
    # ========================================================================
    s = prs.slides.add_slide(L_C2)
    clear_placeholders(s)
    add_header(s, "项目背景痛点与五人团队分工", "跳出单一图像展示，面向「智慧消防通道/危险禁区监控」打造全硬件视觉闭环", "Part 1 · 成员1", 3)

    # Left: Pain points -> Solution card
    add_card(s, 0.45, 1.05, 3.30, 4.10, fill=C_WHITE, accent_top=C_NAVY)
    add_textbox(s, 0.60, 1.18, 3.0, 0.34, "为什么要做「落地闭环应用」？", font_size=13.5, bold=True, color=C_NAVY)
    add_bullets(s, 0.60, 1.56, 3.0, 3.45, [
        ("传统实训局限", "Day 8/9 仅做视频或边缘展示，未形成感知→决策→告警闭环"),
        ("真实行业痛点", "消防通道占用、配电室禁区闯入需要低延迟、7×24h 纯硬件边缘监测"),
        ("光照脆弱难题", "固定阈值二值化遇灯光变化即失效，难以在教室/现场稳定运行"),
        ("本方案目标", "串联 Day 2~9 全部板载外设 + 老师拓展算法，做到真正学以致用"),
    ], font_size=10.5, space_after=8)

    # Right: 5-Member Division Table Card
    add_card(s, 3.92, 1.05, 5.63, 4.10, fill=C_WHITE, accent_top=C_CYAN_D)
    add_textbox(s, 4.08, 1.16, 5.3, 0.32, "五人小组职责矩阵（按模块独立负责 · 协同联调）", font_size=13.5, bold=True, color=C_NAVY)

    rows = [
        ("成员 / 角色", "核心负责模块与实训衔接", "主要产出与答辩部分"),
        ("成员1 [姓名]\n组长·总体架构", "顶层集成、PLL 时钟树、按键消抖与 5 态安全 FSM（Day 1–2）", "sys_top / sys_fsm_ctrl\nPart 1 (S01–S04)"),
        ("成员2 [姓名]\n采集与缓存", "OV5640 SCCB/DVP 驱动、竖纹修复、SDRAM 乒乓缓存与定格（Day 6–8）", "cfg_ctrl / sdram_ctrl\nPart 2 (S05–S06)"),
        ("成员3 [姓名]\n视觉 ISP 算法", "M9K 真二维行缓存、6合1 抗光照算法（锐化/自适应二值/Sobel/腐蚀膨胀）", "img_process_top + 视频①\nPart 3 (S07–S09)"),
        ("成员4 [姓名]\n入侵引擎与HUD", "8×8 网格背景差分、迟滞防抖、灯光自愈、VGA 720p HUD 叠层（Day 5）", "detector / hud + 视频②\nPart 4 (S10–S12)"),
        ("成员5 [姓名]\n外设验证与拓展", "WS2812B 雷达、蜂鸣器、数码管、UART+Python看板、仿真与固化（Day 3–4）", "全外设/测试 + 视频③\nPart 5 (S13–S16)"),
    ]
    tbl_shape = s.shapes.add_table(len(rows), 3, Inches(4.06), Inches(1.54), Inches(5.36), Inches(3.46))
    tbl = tbl_shape.table
    tbl.columns[0].width = Inches(1.28)
    tbl.columns[1].width = Inches(2.58)
    tbl.columns[2].width = Inches(1.50)
    for r_i, row in enumerate(rows):
        for c_i, val in enumerate(row):
            cell = tbl.cell(r_i, c_i)
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            cell.fill.solid()
            if r_i == 0:
                cell.fill.fore_color.rgb = C_NAVY
            elif r_i % 2 == 1:
                cell.fill.fore_color.rgb = RGBColor(0xF5, 0xF8, 0xFC)
            else:
                cell.fill.fore_color.rgb = C_WHITE
            p = cell.text_frame.paragraphs[0]
            p.line_spacing = 1.12
            run = p.add_run()
            run.text = val
            run.font.name = FONT_CN
            run.font.size = Pt(9.2 if r_i == 0 else 8.6)
            run.font.bold = (r_i == 0 or c_i == 0)
            run.font.color.rgb = C_WHITE if r_i == 0 else (C_NAVY if c_i == 0 else C_DARK)

    # ========================================================================
    # S04: Part 1 — System Architecture & 4 Clock Domains
    # ========================================================================
    s = prs.slides.add_slide(L_C1)
    clear_placeholders(s)
    add_header(s, "系统总体架构与四时钟域协同设计", "单芯片 EP4CE6F17C8 内实现「感知 → 并行特征提取 → 状态机决策 → 多模态执行」全链路", "Part 1 · 成员1", 4)

    s.shapes.add_picture(os.path.join(ASSET_DIR, "arch_diagram.png"), Inches(0.45), Inches(1.00), width=Inches(9.10))

    # Bottom 4 summary pills
    cards4 = [
        ("5 态安全 FSM", "DISARM → CALIB → ARMED → WARN → ALARM，支持防误报多帧防抖与一键消警", C_NAVY),
        ("PLL 四路时钟树", "50MHz 晶振经 PLL 输出 24M(XCLK) / 100M / 100M_s(SDRAM) / 75M(VGA)", C_SLATE),
        ("全链路 CDC 防护", "异步双 FIFO + 翻转脉冲同步器 + 帧快照门控，73 条同步链 MTBF > 10⁹ 年", C_CYAN_D),
        ("极简物理交互", "4 按键(切视图/一键布防/定格/灵敏度) + 6 拨码开关(HUD/静音/点阵/自动定格)", C_GREEN),
    ]
    for i, (t, d, col) in enumerate(cards4):
        x = 0.45 + i * 2.31
        add_card(s, x, 4.14, 2.18, 1.05, fill=C_WHITE, accent_top=col)
        add_textbox(s, x + 0.10, 4.24, 1.98, 0.25, t, font_size=10.5, bold=True, color=col)
        add_textbox(s, x + 0.10, 4.50, 1.98, 0.64, d, font_size=8.6, color=C_DARK, line_spacing=1.18)

    # ========================================================================
    # S05: Part 2 — OV5640 Capture & Vertical-Stripe Bugfix
    # ========================================================================
    s = prs.slides.add_slide(L_C2)
    clear_placeholders(s)
    add_header(s, "OV5640 视频采集驱动与实机竖纹攻坚", "24MHz XCLK 驱动 + SCCB 254 寄存器初始化 + DVP 双字节拼接 1280×720 RGB565", "Part 2 · 成员2", 5)

    # Left card: OV5640 Acquisition Architecture
    add_card(s, 0.45, 1.05, 4.42, 4.12, fill=C_WHITE, accent_top=C_SLATE)
    add_textbox(s, 0.62, 1.18, 4.1, 0.32, "OV5640 硬件配置与 DVP 采集链路", font_size=13.5, bold=True, color=C_NAVY)
    add_bullets(s, 0.62, 1.56, 4.1, 3.45, [
        ("SCCB 总线配置", "类 I²C 协议（100kHz），写从机 ID 为 8'h78，每条指令 4 字节（ID + 16位地址 + 8位数据），共配置 254 个寄存器"),
        ("时钟与分辨率", "FPGA 输出 24MHz XCLK，片内 PLL 倍频输出 84MHz PCLK，标准 1280×720@30fps RGB565 格式"),
        ("8-bit → RGB565 拼接", "DVP 每 2 个 PCLK 传输 1 像素（首字节 R5G3、次字节 G3B5），有效像素速率 42 MPixel/s"),
        ("精准帧定界 (sop/eop)", "检测 vsync 上升沿启动帧同步，首行首像素拉高 sop、第 720 行末像素拉高 eop，确保每帧严格 921,600 像素"),
    ], font_size=10.2, space_after=8)

    # Right card: Real Hardware Problem-Solving (Vertical Stripes!)
    add_card(s, 5.05, 1.05, 4.50, 4.12, fill=C_WHITE, accent_top=C_RED)
    add_textbox(s, 5.22, 1.18, 4.2, 0.32, "重难点攻坚：实机绿黄竖状条纹根因与修复", font_size=13.5, bold=True, color=C_RED)
    add_bullets(s, 5.22, 1.56, 4.2, 3.45, [
        ("实机现象", "初版上板后 RAW 画面存在周期性绿黄竖纹，且在室内灯光下闪烁，直接干扰后续 Sobel 边缘提取"),
        ("根因定位", "原 cfg_ctrl 写完 0x3008=0x82（芯片软复位）后未等待 5ms 复位时间，导致后续第 2~15 号模拟列校准寄存器（0x3630~0x3704）被丢弃"),
        ("修复① 时序补齐", "在状态机中新增 RST_WAIT 状态，软复位后严格等待 10ms（50万周期）再续发校准寄存器"),
        ("修复② 画质与防闪烁", "BLC 黑电平参考增至 6 行（0x4004=0x06）、锁定 50Hz 室内工频防闪烁（0x3c01=0x80）、增益上限压至 7.5× 并增强内部 CIP 2D 降噪"),
    ], font_size=10.2, bullet_color=C_RED, space_after=8)

    # ========================================================================
    # S06: Part 2 — SDRAM Ping-Pong Buffer, Arbitration & Freeze
    # ========================================================================
    s = prs.slides.add_slide(L_C1)
    clear_placeholders(s)
    add_header(s, "SDRAM 乒乓帧缓存、读写平衡与定格抓拍", "解决摄像头 84MHz 写入与 VGA 75MHz 读取的速率不匹配与跨时钟域撕裂难题", "Part 2 · 成员2", 6)

    sdram_cards = [
        ("01 · 为何必须引入 SDRAM？", C_NAVY, [
            ("容量瓶颈", "单帧 1280×720×16b 需 14.7 Mb，远超 EP4CE6 片上 276 Kb M9K"),
            ("硬件规格", "板载 256Mb (32MB) SDRAM：4 Bank × 8192 行 × 512 列 × 16 位"),
            ("地址映射", "Avalon 总线 24 位地址：{bank[1], row[12:0], bank[0], col[8:0]}"),
        ]),
        ("02 · 异步 FIFO + 读写平衡仲裁", C_SLATE, [
            ("跨时钟域隔离", "wr_fifo（84M→100M）与 rd_fifo（100M→75M）采用双口 DCFIFO"),
            ("512 突发仲裁", "写满 512 触发写突发；读 FIFO 低于 600 触发读突发、高于 1400 停读"),
            ("动态防饥饿", "读写并发时依据 last_flag 交替赋予优先级，配合 waitrequest 握手"),
        ]),
        ("03 · 双 Bank 乒乓与丢帧保护", C_CYAN_D, [
            ("无撕裂乒乓", "Bank 01 与 Bank 10 交替读写：仅当一帧写完且当前帧读完才切换"),
            ("精准丢帧机制", "写完未读完时通过两级同步 wr_finish_flag_r 屏蔽新帧 sop 写入"),
            ("实测带宽裕量", "100MHz 控制器实测 Fmax 达 113.61 MHz，720p@60Hz 零花屏"),
        ]),
        ("04 · 应用拓展：一键/报警定格抓拍", C_GREEN, [
            ("工程痛点", "实时监控中瞬时异常一闪而过，不便现场复盘与对比滤波效果"),
            ("零风险实现", "将 freeze_en 同步至 100MHz 域，门控 Bank 切换与写完成复位"),
            ("双重模式", "支持 KEY4 手动定格/恢复，及 SW4 开启「核心报警自动定格取证」"),
        ]),
    ]
    for i, (t, col, blts) in enumerate(sdram_cards):
        r, c = divmod(i, 2)
        x = 0.45 + c * 4.65
        y = 1.05 + r * 2.10
        add_card(s, x, y, 4.45, 1.96, fill=C_WHITE, accent_top=col)
        add_textbox(s, x + 0.16, y + 0.12, 4.15, 0.30, t, font_size=12.5, bold=True, color=col)
        add_bullets(s, x + 0.16, y + 0.46, 4.15, 1.44, blts, font_size=9.8, bullet_color=col, space_after=4)

    # ========================================================================
    # S07: Part 3 — 6-in-1 ISP Pipeline & Core Engineering Fixes
    # ========================================================================
    s = prs.slides.add_slide(L_C2)
    clear_placeholders(s)
    add_header(s, "6 合 1 抗光照 ISP 流水线与底层架构升级", "保留 Day 9 全部基础算法，修复两处隐藏缺陷，并融入「锐化 + 腐蚀膨胀」拓展", "Part 3 · 成员3", 7)

    # Left: Pipeline Stages Table
    add_card(s, 0.45, 1.05, 4.95, 4.12, fill=C_WHITE, accent_top=C_NAVY)
    add_textbox(s, 0.60, 1.16, 4.65, 0.30, "全流式硬件流水线（总逻辑延迟仅 18 拍 ≈ 0.21 μs）", font_size=12.5, bold=True, color=C_NAVY)

    pipe_rows = [
        ("流水线模块", "算法核 / 硬件实现", "延迟", "M9K"),
        ("RGB565→灰度", "(306R+601G+117B)>>10", "3 clk", "0"),
        ("高斯滤波", "[1 2 1; 2 4 2; 1 2 1]>>4", "4 clk", "4(共享)"),
        ("拉普拉斯锐化*", "5·p22 − 四邻域, 钳位[0,255]", "4 clk", "0(共享)"),
        ("自适应二值化", "中心512×512均值(>>18)动态阈", "1 clk", "0"),
        ("灰度 Sobel", "|Gx|+|Gy| ≥ base + mean/2", "5 clk", "4"),
        ("3×3 腐蚀+膨胀*", "腐蚀(p22且cnt≥4) → 膨胀(|win)", "6 clk", "2"),
    ]
    pt_sh = s.shapes.add_table(len(pipe_rows), 4, Inches(0.58), Inches(1.52), Inches(4.70), Inches(3.48))
    pt = pt_sh.table
    pt.columns[0].width = Inches(1.22)
    pt.columns[1].width = Inches(2.26)
    pt.columns[2].width = Inches(0.58)
    pt.columns[3].width = Inches(0.64)
    for r_i, row in enumerate(pipe_rows):
        for c_i, val in enumerate(row):
            cell = pt.cell(r_i, c_i)
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            cell.fill.solid()
            cell.fill.fore_color.rgb = C_NAVY if r_i == 0 else (RGBColor(0xF5, 0xF8, 0xFC) if r_i % 2 else C_WHITE)
            p = cell.text_frame.paragraphs[0]
            p.alignment = PP_ALIGN.CENTER if c_i >= 2 else PP_ALIGN.LEFT
            run = p.add_run()
            run.text = val
            run.font.name = FONT_CN
            run.font.size = Pt(8.8 if r_i == 0 else 8.4)
            run.font.bold = (r_i == 0 or c_i == 0)
            run.font.color.rgb = C_WHITE if r_i == 0 else (C_CYAN_D if "*" in val else C_DARK)

    # Right: 3 Key Engineering Upgrades
    add_card(s, 5.56, 1.05, 4.00, 4.12, fill=C_WHITE, accent_top=C_CYAN_D)
    add_textbox(s, 5.72, 1.16, 3.7, 0.32, "相比原实训代码的四大核心升级", font_size=13, bold=True, color=C_NAVY)
    add_bullets(s, 5.72, 1.54, 3.7, 3.50, [
        ("真二维 1280px 行缓存", "修复原 shift IP tap_distance=3 仅做 1D 移位的问题；手写双口 M9K 单 RAM 打包两行并做边界复制"),
        ("修复 Sobel bug + 抗光照", "修复原 sobel.v sum_y3 漏赋值缺陷；改为直接对高斯灰度算梯度，且阈值随 frame_mean/2 自动比例伸缩"),
        ("零额外 M9K 锐化拓展", "拉普拉斯锐化与高斯滤波复用同一个 3×3 窗口，增强暗光细节且不增加任何片上 RAM"),
        ("连通保护形态学开运算", "腐蚀条件 p22 && cnt≥4 精准抹除细竖纹与孤立光噪，再膨胀连实目标，为后端提供纯净掩膜；且帧头原子切视图无撕裂"),
    ], font_size=9.7, bullet_color=C_CYAN_D, space_after=7)

    # ========================================================================
    # S08: Part 3 — 6-in-1 Real Hardware Visual Comparison Collage
    # ========================================================================
    s = prs.slides.add_slide(L_C1)
    clear_placeholders(s)
    add_header(s, "6 合 1 ISP 实机效果同场景对比（1280×720）", "通过 KEY2 一键循环切换，实拍验证各算法在真实光照下的处理效果", "Part 3 · 成员3", 8)

    # Exact height 3.30" centered horizontally -> crisp gap above bottom 3 cards!
    s.shapes.add_picture(os.path.join(ASSET_DIR, "collage_6isp.png"), Inches(1.60), Inches(0.98), height=Inches(3.32))

    # Bottom 3 insight callouts
    notes3 = [
        ("拉普拉斯锐化 (Mode 2)", "相比灰度图，罐身「芬达」字迹与金属拉环边缘对比度显著增强", C_CYAN_D),
        ("动态自适应二值化 (Mode 3)", "硬件统计中心 512×512 亮度均值实时跟光，目标主体黑白分明", C_SLATE),
        ("形态学开运算 (Mode 5)", "对比 Mode 4，腐蚀清除背景散点噪点，膨胀将罐身轮廓连成粗实线条", C_GREEN),
    ]
    for i, (t, d, col) in enumerate(notes3):
        x = 0.45 + i * 3.09
        add_card(s, x, 4.44, 2.93, 0.78, fill=C_WHITE, accent_top=col)
        add_textbox(s, x + 0.10, 4.52, 2.75, 0.22, t, font_size=9.5, bold=True, color=col)
        add_textbox(s, x + 0.10, 4.74, 2.75, 0.44, d, font_size=8.4, color=C_DARK, line_spacing=1.15)

    # ========================================================================
    # S09: Part 3 — VIDEO 1 (p1.mp4) Showcase Slide
    # ========================================================================
    s = prs.slides.add_slide(L_C2)
    clear_placeholders(s)
    add_header(s, "实机演示 ①：6 种 ISP 算法实时切换演示", "点击左侧视频播放（p1.mp4，1280×720@60Hz 实拍，KEY2 实时原子切换无花屏）", "Part 3 · 成员3", 9)

    # Left video frame backdrop (PowerPoint COM will embed p1.mp4 right at 0.50, 1.12, 5.85, 3.92)
    add_card(s, 0.45, 1.05, 5.95, 4.06, fill=C_DARK, border_color=C_CYAN_D)
    # Right commentary card
    add_card(s, 6.56, 1.05, 3.00, 4.06, fill=C_WHITE, accent_top=C_CYAN_D)
    add_textbox(s, 6.70, 1.18, 2.72, 0.30, "视频演示看点导览", font_size=13, bold=True, color=C_NAVY)
    add_bullets(s, 6.70, 1.54, 2.72, 3.45, [
        ("00:00 – 00:14", "MODE:RAW 彩色实时预览，顶部状态栏实时显示环境平均亮度 LUMA"),
        ("00:15 – 00:20", "依次切入 GRAY 灰度与 SHARP 拉普拉斯锐化，文字纹理立显锋利"),
        ("00:21 – 00:26", "切入自适应 BIN，无需手动旋钮即可稳定分割易拉罐主体"),
        ("00:27 – 00:38", "对比 SOBEL 与 MORPH 形态学开运算：背景一尘不染、轮廓粗实完整"),
        ("后台并行", "无论切换何种视图，后台检测流水线始终全速运行互不干扰"),
    ], font_size=9.5, bullet_color=C_CYAN_D, space_after=6)

    # ========================================================================
    # S10: Part 4 — 8x8 Grid Intrusion Engine & Auto-Lighting Adaptation
    # ========================================================================
    s = prs.slides.add_slide(L_C1)
    clear_placeholders(s)
    add_header(s, "抗光照 8×8 网格入侵检测与自愈引擎", "纯硬件单遍扫描 + 单 M9K 状态机，攻克「雷达噪点闪烁、灯光变化、框线抖动」三大难题", "Part 4 · 成员4", 10)

    det_cards = [
        ("01 · M9K 打包存储 + 移位雷达", C_NAVY, [
            ("空间划分", "将 1280×720 划分为 8×8 共 64 格（每格 160×90 像素）"),
            ("极省逻辑", "仅用 8 个列累加器 + 行消隐 8 周期流水评估；单块 M9K 存 {score[2:0], bg[6:0]}"),
            ("结构精简", "雷达图改用 2-bit 移位寄存器写入，立省 ~800 LE 且 Fmax 跃升至 91MHz+"),
        ]),
        ("02 · 3-bit 施密特迟滞抗噪滤波", C_CYAN_D, [
            ("双阈值迟滞", "高触发阈 thr（默认 3.1% 变化），低释放阈 thr/2，消除边界抖动"),
            ("持久化积分", "每格每帧命中 +2、清空 -1；积分 ≥5 才点亮雷达，回落至 <2 才熄灭"),
            ("实测效果", "单帧光噪与偶发毛刺无法冲破积分门限，空场实现 100% 零误闪"),
        ]),
        ("03 · 全自动灯光自适应与突变自愈", C_AMBER, [
            ("突变自愈", "若全屏 ≥44 格同步跳变（开关灯/大面积遮光），自动抑制误报并 4 帧内指数重收敛背景"),
            ("1Hz 慢跟踪", "空闲静态网格每秒自动 ±1 跟随日光/色温/自动曝光缓慢漂移"),
            ("双向差分", "采用 |cur − bg| 绝对差，无论闯入物增加边缘还是遮挡背景都能精准检出"),
        ]),
        ("04 · 围栏内平滑阻尼目标追踪框", C_GREEN, [
            ("抗边缘干扰", "追踪框仅聚合黄/红电子围栏内激活网格，彻底屏蔽围栏外桌面杂物拉扯"),
            ("1/4 指数阻尼", "VGA 帧刷新时对框坐标做 cur + (tgt−cur)>>>2 平滑过渡，移动丝滑不跳动"),
            ("质心准星", "硬件右移实时计算外接框中心 (cx, cy)，叠加高对比度白色十字准星"),
        ]),
    ]
    for i, (t, col, blts) in enumerate(det_cards):
        r, c = divmod(i, 2)
        x = 0.45 + c * 4.65
        y = 1.05 + r * 2.10
        add_card(s, x, y, 4.45, 1.96, fill=C_WHITE, accent_top=col)
        add_textbox(s, x + 0.16, y + 0.12, 4.15, 0.30, t, font_size=12.2, bold=True, color=col)
        add_bullets(s, x + 0.16, y + 0.46, 4.15, 1.44, blts, font_size=9.5, bullet_color=col, space_after=4)

    # ========================================================================
    # S11: Part 4 — VGA 720p Industrial HUD & 3-Zone Visual Sequence
    # ========================================================================
    s = prs.slides.add_slide(L_C2)
    clear_placeholders(s)
    add_header(s, "VGA 720p 工业级 HUD 叠层与三级电子围栏", "75MHz 2 级流水线实时叠层，零额外帧缓冲带宽，画面升级为专业安防监控终端", "Part 4 · 成员4", 11)

    s.shapes.add_picture(os.path.join(ASSET_DIR, "collage_zones.png"), Inches(0.45), Inches(0.98), width=Inches(9.10))

    hud_cards = [
        ("同步 M9K 字库顶部状态栏", "512×8 M9K 点阵 ROM 经 2× 放大输出 16×16 清晰字符，实时显示算法模式、状态、灵敏度、累计报警与亮度 LUMA", C_NAVY),
        ("分级电子围栏与闪烁红框", "外围黄色虚线警戒区 + 核心消防通道禁区（SW5 支持 4×4 / 2×2 尺寸切换）；入侵报警时全屏 8px 红色边框快闪", C_RED),
        ("右下角 128×128 迷你雷达", "直接映射 64 格 2-bit 状态，与开发板物理 8×8 WS2812B 点阵 1:1 实时镜像同步；SW1 可随时一键开关 HUD", C_CYAN_D),
    ]
    for i, (t, d, col) in enumerate(hud_cards):
        x = 0.45 + i * 3.09
        add_card(s, x, 3.68, 2.93, 1.48, fill=C_WHITE, accent_top=col)
        add_textbox(s, x + 0.12, 3.80, 2.70, 0.28, t, font_size=10.5, bold=True, color=col)
        add_textbox(s, x + 0.12, 4.10, 2.70, 0.96, d, font_size=9.0, color=C_DARK, line_spacing=1.22)

    # ========================================================================
    # S12: Part 4 — VIDEO 2 (p2.mp4) Showcase Slide
    # ========================================================================
    s = prs.slides.add_slide(L_C1)
    clear_placeholders(s)
    add_header(s, "实机演示 ②：一键布防、分级警戒与平滑追踪报警", "点击左侧视频播放（p2.mp4，完整呈现空场零误报 → 警戒锁定 → 核心报警 → 自动恢复）", "Part 4 · 成员4", 12)

    add_card(s, 0.45, 1.05, 5.95, 4.06, fill=C_DARK, border_color=C_AMBER)
    add_card(s, 6.56, 1.05, 3.00, 4.06, fill=C_WHITE, accent_top=C_AMBER)
    add_textbox(s, 6.70, 1.18, 2.72, 0.30, "视频演示看点导览", font_size=13, bold=True, color=C_NAVY)
    add_bullets(s, 6.70, 1.54, 2.72, 3.45, [
        ("空场静态零噪", "00:26 按 KEY3 布防后，画面保持纯粹黑底与绿色安全围栏，零乱闪"),
        ("外围警戒 (WARN)", "00:48 物体停留在黄色虚线警戒区，平滑黄框+十字准星稳稳锁定"),
        ("核心报警 (ALARM)", "00:36 / 01:00 闯入核心禁区，红框闪烁+右下角雷达飙红+ALM 计数累加"),
        ("丝滑自动恢复", "00:44 移走物体后 0.3s 内自动回落为绿色 ARMED，无残留伪影"),
        ("响应实测", "平均触发响应 ~0.28 秒，兼顾实时性与极高抗干扰稳定性"),
    ], font_size=9.5, bullet_color=C_AMBER, space_after=6)

    # ========================================================================
    # S13: Part 5 — VIDEO 3 (p3.mp4) Board Peripherals Sync Showcase
    # ========================================================================
    s = prs.slides.add_slide(L_C2)
    clear_placeholders(s)
    add_header(s, "实机演示 ③：多外设声光电 1:1 同步联动特写", "点击左侧视频播放（p3.mp4，AWC_C4MB 8×8 WS2812B 雷达 + 6 位数码管 + LED + 监视器同步）", "Part 5 · 成员5", 13)

    add_card(s, 0.45, 1.05, 5.95, 4.06, fill=C_DARK, border_color=C_GREEN)
    add_card(s, 6.56, 1.05, 3.00, 4.06, fill=C_WHITE, accent_top=C_GREEN)
    add_textbox(s, 6.70, 1.18, 2.72, 0.30, "全板载外设闭环联动", font_size=13, bold=True, color=C_NAVY)
    add_bullets(s, 6.70, 1.54, 2.72, 3.45, [
        ("8×8 WS2812B 雷达", "PIN_K6 单总线 50Hz 刷新（GRB行优先），绿/黄安全底图；目标闯入瞬间对应灯珠飙红并跟随移动（SW3可切✓/!/×灯牌）"),
        ("无源蜂鸣器 (PIN_J1)", "PWM 50% 占空比方波：校准“滴-滴”、警戒慢滴、核心禁区急促双音警报（SW2可一键静音）"),
        ("6 位数码管 (共阳)", "复用动态扫描驱动，实时显示「模式-报警次数-灵敏度」(如 5-00-2) 与布防/定格小数点"),
        ("4 路状态 LED", "布防心跳、校准完成、警戒亮灯、核心报警快闪，板端信息一目了然"),
    ], font_size=9.4, bullet_color=C_GREEN, space_after=6)

    # ========================================================================
    # S14: Part 5 — Measured Performance Data & Verification Sign-off
    # ========================================================================
    s = prs.slides.add_slide(L_C1)
    clear_placeholders(s)
    add_header(s, "系统验证、实测性能指标与时序收敛报告", "ModelSim 自动化集成仿真 + Quartus Prime 18.1 全角静态时序签核 + Flash 固化验证", "Part 5 · 成员5", 14)

    s.shapes.add_picture(os.path.join(ASSET_DIR, "chart_perf.png"), Inches(0.45), Inches(1.00), width=Inches(9.10))

    # Bottom 4 KPI highlight tiles
    kpis = [
        ("0.21 μs / 0.28 s", "ISP逻辑延迟 / 端到端报警响应", C_NAVY),
        ("7 / 7 PASS", "ModelSim 仿真含+70光照突变", C_GREEN),
        ("TNS = 0.000", "Slow 85°C / 0°C / Fast 全收敛", C_CYAN_D),
        ("CRC 校验通过", "EPCS16 (M25P16) 脱机上电自启", C_SLATE),
    ]
    for i, (big, sub, col) in enumerate(kpis):
        x = 0.45 + i * 2.31
        add_card(s, x, 4.34, 2.18, 0.86, fill=C_WHITE, accent_top=col)
        add_textbox(s, x + 0.08, 4.44, 2.02, 0.36, big, font_size=14, bold=True, color=col, align=PP_ALIGN.CENTER)
        add_textbox(s, x + 0.08, 4.82, 2.02, 0.30, sub, font_size=8.6, color=C_GRAY, align=PP_ALIGN.CENTER)

    # ========================================================================
    # S15: Part 5 — Engineering Challenges & P1 Bonus PC Dashboard
    # ========================================================================
    s = prs.slides.add_slide(L_C2)
    clear_placeholders(s)
    add_header(s, "重难点攻坚复盘与 P1 拓展（PC 实时看板）", "从发现真实硬件问题到系统性解决，并拓展零额外接线的 Type-C 上位机监控生态", "Part 5 · 成员5", 15)

    # Left: 4 Engineering Challenges Solved
    add_card(s, 0.45, 1.05, 5.15, 4.10, fill=C_WHITE, accent_top=C_NAVY)
    add_textbox(s, 0.62, 1.18, 4.85, 0.32, "实机调试中攻克的四大典型硬件难题", font_size=13, bold=True, color=C_NAVY)
    add_bullets(s, 0.62, 1.56, 4.85, 3.45, [
        ("资源吃紧与时序违例", "初版 LE 达 97%、cmos_pclk 仅 76.7MHz → 将背景库与字库迁入 M9K、雷达改为移位寄存器、HUD 与检测器各增 1 级流水，成功全时钟域正裕量收敛"),
        ("原代码两处隐藏缺陷", "排查并修复了原行缓存 tap_distance=3（伪 2D）及 sobel.v sum_y3 漏赋值问题，边缘提取精度跃升"),
        ("OV5640 竖纹与闪烁", "精准定位软复位缺 10ms 延时导致模拟校准丢失，叠加 6 行 BLC + 50Hz 防闪烁与降噪配置显著净化画质"),
        ("雷达噪点与框线乱抖", "引入强连通腐蚀 + 单格 3-bit 施密特迟滞 + 全局灯光自愈 + 1/4 指数阻尼追踪框，实现全自动免调灯稳态运行"),
    ], font_size=9.7, bullet_color=C_SLATE, space_after=7)

    # Right: P1 Bonus UART + Python Dashboard
    add_card(s, 5.78, 1.05, 3.78, 4.10, fill=C_WHITE, accent_top=C_CYAN_D)
    add_textbox(s, 5.94, 1.18, 3.48, 0.32, "P1 拓展：免接线 PC 端 Python 看板", font_size=13, bold=True, color=C_CYAN_D)
    add_bullets(s, 5.94, 1.56, 3.48, 2.25, [
        ("复用 Type-C 串口", "利用板载 CP2102（PIN_G1, 115200 8N1），无需额外杜邦线即可联机"),
        ("精简遥测协议", "5Hz 上报 ASCII 帧：$SVG,M,S,L,F,C,B,G<32hex>*（仅占 ~160 LE）"),
        ("Windows 零依赖 GUI", "dashboard.py 内置原生 Win32 串口读取与 Tkinter 暗色监控界面，同步显示 8×8 热力图、亮度曲线与带时间戳报警日志"),
    ], font_size=9.6, bullet_color=C_CYAN_D, space_after=6)

    # Mini protocol preview box
    pbox = add_card(s, 5.94, 3.92, 3.46, 1.04, fill=C_DARK, border_color=C_CYAN_D)
    add_textbox(s, 6.06, 4.00, 3.24, 0.24, "实时遥测数据帧示例 & 启动命令：", font_size=8.8, bold=True, color=C_CYAN)
    add_textbox(
        s, 6.06, 4.26, 3.24, 0.64,
        "$SVG,M5,S4,L2,F0,C03,B82,G0000...FF*\n"
        "> python pc_dashboard\\dashboard.py",
        font_size=8.6, color=C_WHITE, line_spacing=1.3
    )

    # ========================================================================
    # S16: Part 5 + Team — Reflections & Q&A Closing
    # ========================================================================
    s = prs.slides.add_slide(L_END)
    clear_placeholders(s)
    add_header(s, "实训收获、心得体会与致谢", "从点亮第一颗 LED 到完成 720p 实时视觉安防终端，真正做到「硬件思维、学以致用」", "Part 5 · 全员", 16)

    refs = [
        ("01 · 硬件并行与流水线思维", "彻底跳出了软件串行编程习惯，切身体会到 FPGA「面积换速度、流水提主频、单遍流式处理」在实时高清视频中的巨大威力。", C_NAVY),
        ("02 · 时序收敛与跨时钟域敬畏", "学会了看懂 Quartus STA 与资源分解报告，通过 M9K 替换、寄存器切分和规范 SDC/CDC 同步，真正把芯片跑稳跑满。", C_SLATE),
        ("03 · 算法必须面向真实物理世界", "纸面算法遇到真实教室灯光、传感器噪点就会失效；只有结合底层寄存器校准、自适应阈值与迟滞滤波，才能做出可落地产品。", C_CYAN_D),
        ("04 · 团队接口协同与工程闭环", "五人按采集、缓存、算法、决策、外设清晰解耦并统一 sop/eop/vld 握手协议，大幅提升联调效率，收获了宝贵的工程协作经验。", C_GREEN),
    ]
    for i, (t, d, col) in enumerate(refs):
        r, c = divmod(i, 2)
        x = 0.45 + c * 4.65
        y = 1.06 + r * 1.54
        add_card(s, x, y, 4.45, 1.40, fill=C_WHITE, accent_top=col)
        add_textbox(s, x + 0.16, y + 0.14, 4.15, 0.28, t, font_size=11.8, bold=True, color=col)
        add_textbox(s, x + 0.16, y + 0.46, 4.15, 0.86, d, font_size=9.5, color=C_DARK, line_spacing=1.22)

    # Closing banner
    banner = add_card(s, 0.45, 4.24, 9.10, 0.90, fill=C_NAVY, border_color=None)
    add_textbox(s, 0.65, 4.34, 8.70, 0.42, "感谢海云智消企业导师与学院老师的悉心指导！", font_size=18, bold=True, color=C_WHITE, align=PP_ALIGN.CENTER)
    add_textbox(s, 0.65, 4.78, 8.70, 0.28, "SmartVision Guard 小组汇报完毕 · 敬请各位评委老师批评指正与提问（Q & A）", font_size=11, bold=True, color=C_CYAN, align=PP_ALIGN.CENTER)

    out_path = os.path.join(OUT_DIR, "SmartVision_Guard_结课答辩PPT.pptx")
    prs.save(out_path)
    print("PPTX_BUILT_OK:", out_path)


if __name__ == "__main__":
    build_visual_assets()
    build_presentation()

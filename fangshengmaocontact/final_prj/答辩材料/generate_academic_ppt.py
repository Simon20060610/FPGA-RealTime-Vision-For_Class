# -*- coding: utf-8 -*-
"""
SmartVision Guard — Academic-PPTX-Skill Defense Deck Builder
Follows Gabberflast/academic-pptx-skill (Communication-First Structured Argument):
  - Pure white content slides (#FFFFFF); dark navy (#1F4E79) Title & Conclusions sandwich
  - Max 3 colors: Primary #1F4E79, Accent #2E75B6, Alert #C0392B (+ neutral grays)
  - Single typeface throughout: Microsoft YaHei (微软雅黑)
  - Complete-sentence Action Titles passing the Ghost Deck Test
  - Persistent Day 1-10 curriculum breadcrumb bar mapping all 5 members chronologically
  - One annotated exhibit per slide (left) + concise >=18-20pt telegraphic bullets (right)
  - In-slide citations, dedicated References slide, and pre-built Q&A Appendix slides
  - Native video embedding (p3.mp4 on S07, p1.mp4 on S13, p2.mp4 on S15) handled via PowerPoint COM
"""

import os
import cv2
from PIL import Image, ImageDraw, ImageFont
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VDIR = os.path.join(BASE, "视频效果")
OUT_DIR = os.path.join(BASE, "答辩材料")
ASSET_DIR = os.path.join(OUT_DIR, "assets_academic")
os.makedirs(ASSET_DIR, exist_ok=True)

# ---------------------------------------------------------------------------
# Strict Academic-PPTX-Skill Palette (Max 3 chromatic colors + neutrals)
# ---------------------------------------------------------------------------
HEX_BG        = (0xFF, 0xFF, 0xFF)  # White content background
HEX_PRIMARY   = (0x1F, 0x4E, 0x79)  # Dark navy — titles, sandwich canvas
HEX_ACCENT    = (0x2E, 0x75, 0xB6)  # Mid-blue — active accents, focal bars
HEX_ALERT     = (0xC0, 0x39, 0x2B)  # Crimson — ALARM / key bug / emphasis
HEX_BODY      = (0x2D, 0x2D, 0x2D)  # Near-black — body text
HEX_MUTED     = (0x6E, 0x6E, 0x6E)  # Muted gray — citations, axis labels
HEX_RULE      = (0xCC, 0xCC, 0xCC)  # Thin divider hairline
HEX_STRIP     = (0xF0, 0xF4, 0xF8)  # Breadcrumb & subtle panel background
HEX_CALLOUT   = (0xEB, 0xF3, 0xFA)  # Light navy-blue callout box
HEX_HIGHLIGHT = (0xFF, 0xF2, 0xCC)  # Warm yellow focal annotation box
HEX_HL_BORDER = (0xD6, 0xA4, 0x00)  # Highlight box border
HEX_HL_TEXT   = (0x7A, 0x52, 0x00)  # High-contrast dark ochre text
HEX_SOFT_RED  = (0xFD, 0xED, 0xEC)  # Subtle alert callout fill
HEX_GRID      = (0xE2, 0xE8, 0xF0)  # Chart grid / bar track
HEX_SUB_LIGHT = (0xB8, 0xD0, 0xE8)  # Subtitle text on dark navy canvas

C_BG        = RGBColor(*HEX_BG)
C_PRIMARY   = RGBColor(*HEX_PRIMARY)
C_ACCENT    = RGBColor(*HEX_ACCENT)
C_ALERT     = RGBColor(*HEX_ALERT)
C_BODY      = RGBColor(*HEX_BODY)
C_MUTED     = RGBColor(*HEX_MUTED)
C_RULE      = RGBColor(*HEX_RULE)
C_STRIP     = RGBColor(*HEX_STRIP)
C_CALLOUT   = RGBColor(*HEX_CALLOUT)
C_HIGHLIGHT = RGBColor(*HEX_HIGHLIGHT)
C_HL_BORDER = RGBColor(*HEX_HL_BORDER)
C_HL_TEXT   = RGBColor(*HEX_HL_TEXT)
C_SUB_LIGHT = RGBColor(*HEX_SUB_LIGHT)
C_WHITE     = RGBColor(0xFF, 0xFF, 0xFF)

FONT_FACE = "微软雅黑"

SECTIONS = [
    "Day 1-2 总控 · 成员1",
    "Day 3-5 外设HUD · 成员2",
    "Day 6-8 采集缓存 · 成员3",
    "Day 9 视觉算法 · 成员4",
    "Day 10 落地验证 · 成员5",
]


def get_font(size: int, bold: bool = False):
    paths = (
        [r"C:\Windows\Fonts\msyhbd.ttc", r"C:\Windows\Fonts\simhei.ttf", r"C:\Windows\Fonts\msyh.ttc"]
        if bold
        else [r"C:\Windows\Fonts\msyh.ttc", r"C:\Windows\Fonts\simhei.ttf"]
    )
    for p in paths:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def grab_frame(video_name: str, sec: float) -> Image.Image:
    cap = cv2.VideoCapture(os.path.join(VDIR, video_name))
    cap.set(cv2.CAP_PROP_POS_MSEC, sec * 1000.0)
    ok, frame = cap.read()
    cap.release()
    if not ok:
        raise RuntimeError(f"Failed reading {video_name} @ {sec}s")
    return Image.fromarray(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))


def rrect(draw, xy, radius=10, fill=None, outline=None, width=2):
    draw.rounded_rectangle(xy, radius=radius, fill=fill, outline=outline, width=width)


def draw_arrow(draw, x0, y0, x1, y1, color=HEX_PRIMARY, width=4, head=12):
    draw.line([(x0, y0), (x1, y1)], fill=color, width=width)
    if abs(x1 - x0) >= abs(y1 - y0):
        s = 1 if x1 > x0 else -1
        draw.polygon([(x1, y1), (x1 - head * s, y1 - 7), (x1 - head * s, y1 + 7)], fill=color)
    else:
        s = 1 if y1 > y0 else -1
        draw.polygon([(x1, y1), (x1 - 7, y1 - head * s), (x1 + 7, y1 - head * s)], fill=color)


def draw_callout_tag(draw, x, y, text, font, fill=HEX_HIGHLIGHT, border=HEX_HL_BORDER, fg=HEX_HL_TEXT, pad_x=14, pad_y=7):
    tw = int(draw.textlength(text, font=font))
    bbox = font.getbbox(text)
    th = bbox[3] - bbox[1]
    rrect(draw, [x, y, x + tw + 2 * pad_x, y + th + 2 * pad_y], radius=8, fill=fill, outline=border, width=2)
    draw.text((x + pad_x, y + pad_y - bbox[1]), text, font=font, fill=fg)
    return x + tw + 2 * pad_x, y + th + 2 * pad_y


def draw_centered_text(draw, box, text, font, fill, line_gap=6):
    x0, y0, x1, y1 = box
    lines = text.split("\n")
    metrics = []
    for ln in lines:
        tw = draw.textlength(ln, font=font)
        bbox = font.getbbox(ln)
        th = bbox[3] - bbox[1]
        metrics.append((ln, tw, th, bbox[1]))
    total_h = sum(m[2] for m in metrics) + line_gap * (len(metrics) - 1)
    cur_y = y0 + (y1 - y0 - total_h) / 2
    for ln, tw, th, top_off in metrics:
        draw.text((x0 + (x1 - x0 - tw) / 2, cur_y - top_off), ln, font=font, fill=fill)
        cur_y += th + line_gap


# ===========================================================================
# 1. Generate Clean Academic High-DPI Exhibits (White Canvas, Annotated!)
# ===========================================================================
def build_academic_exhibits():
    # -----------------------------------------------------------------------
    # Exhibit S04: 4-Clock-Domain Architecture + 5-State Security FSM (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)
    ft = get_font(23, bold=True)
    fm = get_font(20, bold=True)
    fb = get_font(18, bold=False)
    fs = get_font(17, bold=True)

    # Top domain: 84 MHz cmos_pclk
    rrect(d, [14, 14, 1106, 236], 12, fill=HEX_CALLOUT, outline=HEX_ACCENT, width=3)
    d.text((30, 24), "时钟域 1：cmos_pclk (84 MHz) — 前端采集 · 6合1 ISP · 8×8 入侵引擎", font=ft, fill=HEX_PRIMARY)
    b1 = [
        (34,  72, 326, 214, "OV5640 采集", ["SCCB + 10ms 延时", "1280×720 RGB565"]),
        (388, 72, 720, 214, "6合1 抗光照 ISP", ["共享 1280px M9K", "18 拍 (0.21 μs)"]),
        (782, 72, 1086, 214, "8×8 入侵引擎", ["1 块 M9K 背景库", "施密特迟滞 + 自愈"]),
    ]
    for x0, y0, x1, y1, title, lines in b1:
        rrect(d, [x0, y0, x1, y1], 10, fill=HEX_PRIMARY, outline=HEX_PRIMARY, width=1)
        d.text((x0 + 16, y0 + 16), title, font=fm, fill=HEX_BG)
        for k, ln in enumerate(lines):
            d.text((x0 + 16, y0 + 58 + k * 34), ln, font=fb, fill=HEX_SUB_LIGHT)
    draw_arrow(d, 326, 143, 388, 143, HEX_PRIMARY, 4)
    draw_arrow(d, 720, 143, 782, 143, HEX_PRIMARY, 4)

    # Middle domains: 100 MHz SDRAM -> 75 MHz VGA HUD
    rrect(d, [14, 276, 536, 466], 12, fill=HEX_STRIP, outline=HEX_PRIMARY, width=3)
    d.text((30, 286), "时钟域 2：clk_100m (100 MHz)", font=ft, fill=HEX_PRIMARY)
    rrect(d, [34, 328, 516, 448], 10, fill=HEX_BG, outline=HEX_ACCENT, width=2)
    d.text((52, 342), "SDRAM 256Mb 双 Bank 乒乓帧缓存", font=fm, fill=HEX_PRIMARY)
    d.text((52, 382), "wr_fifo / rd_fifo 异步隔离 · 交替仲裁 · 定格门控", font=fb, fill=HEX_BODY)

    rrect(d, [584, 276, 1106, 466], 12, fill=HEX_STRIP, outline=HEX_PRIMARY, width=3)
    d.text((600, 286), "时钟域 3：clk_75m (75 MHz)", font=ft, fill=HEX_PRIMARY)
    rrect(d, [604, 328, 1086, 448], 10, fill=HEX_BG, outline=HEX_ACCENT, width=2)
    d.text((622, 342), "VGA 1280×720@60Hz + 工业级 HUD", font=fm, fill=HEX_PRIMARY)
    d.text((622, 382), "2 级流水线 · M9K 字库 · 电子围栏 · 迷你雷达", font=fb, fill=HEX_BODY)

    draw_arrow(d, 554, 236, 554, 260, HEX_ACCENT, 4, head=8)
    d.line([(554, 256), (275, 256), (275, 276)], fill=HEX_ACCENT, width=4)
    draw_arrow(d, 275, 256, 275, 276, HEX_ACCENT, 4)
    draw_arrow(d, 536, 388, 584, 388, HEX_PRIMARY, 4)
    draw_callout_tag(d, 300, 238, "DCFIFO 异步视频流", fs)

    # Bottom domain: 50 MHz sys_clk & 5-State Security FSM
    rrect(d, [14, 506, 1106, 726], 12, fill=HEX_STRIP, outline=HEX_PRIMARY, width=3)
    d.text((30, 516), "时钟域 4：sys_clk (50 MHz) — 五态安防 FSM · 按键拨码 · 声光电外设 · UART", font=ft, fill=HEX_PRIMARY)

    states = [
        ("DISARM", "撤防待机", HEX_MUTED),
        ("CALIB",  "2帧空场校准", HEX_ACCENT),
        ("ARMED",  "正常布防", HEX_PRIMARY),
        ("WARN",   "外围警戒", HEX_HL_BORDER),
        ("ALARM",  "核心报警", HEX_ALERT),
    ]
    sx = 34
    sw = 186
    sgap = 32
    for i, (st, sub, col) in enumerate(states):
        x0 = sx + i * (sw + sgap)
        rrect(d, [x0, 566, x0 + sw, 654], 10, fill=col, outline=col, width=1)
        draw_centered_text(d, (x0, 572, x0 + sw, 612), st, fm, HEX_BG)
        draw_centered_text(d, (x0, 612, x0 + sw, 648), sub, fb, HEX_BG)
        if i < len(states) - 1:
            draw_arrow(d, x0 + sw + 2, 610, x0 + sw + sgap - 2, 610, HEX_PRIMARY, 3, head=10)

    d.text((34, 676), "外设输出联动：8×8 WS2812B 雷达  |  分级 PWM 蜂鸣器  |  6 位数码管  |  CP2102 PC 看板", font=fb, fill=HEX_BODY)
    draw_arrow(d, 930, 236, 930, 506, HEX_ACCENT, 4)
    draw_callout_tag(d, 744, 470, "翻转同步器 + 帧快照 CDC", fs)
    im.save(os.path.join(ASSET_DIR, "acad_arch_fsm.png"))

    # -----------------------------------------------------------------------
    # Exhibit S05: Annotated Board Peripherals Close-up (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)
    board = grab_frame("p3.mp4", 27.0).crop((140, 20, 1180, 680)).resize((1092, 540), Image.Resampling.LANCZOS)
    im.paste(board, (14, 14))
    d.rectangle([14, 14, 1106, 554], outline=HEX_RULE, width=2)

    # Callouts directly annotating the board components!
    draw_callout_tag(d, 38, 36, "6 位数码管：实时显示 5-00-2 (模式-报警数-灵敏度)", fm)
    draw_callout_tag(d, 560, 488, "8×8 WS2812B：50Hz 刷新 · 20% 限流防拉垮 5V", fm)
    draw_callout_tag(d, 38, 488, "4 LED + KEY1~5 + SW1~6 交互控制", fs, fill=HEX_CALLOUT, border=HEX_ACCENT, fg=HEX_PRIMARY)

    # Bottom concise protocol strip (GRB888 + PWM)
    rrect(d, [14, 574, 548, 726], 10, fill=HEX_STRIP, outline=HEX_ACCENT, width=2)
    d.text((34, 588), "Day 4 · WS2812B 精准单总线时序", font=fm, fill=HEX_PRIMARY)
    d.text((34, 626), "• 像素格式：24-bit GRB888 (高位先发，共 1536 bit/帧)", font=fb, fill=HEX_BODY)
    d.text((34, 662), "• 码型：0码 300/900ns · 1码 600/600ns · 复位 >300μs", font=fb, fill=HEX_BODY)

    rrect(d, [572, 574, 1106, 726], 10, fill=HEX_STRIP, outline=HEX_PRIMARY, width=2)
    d.text((592, 588), "Day 3 · 蜂鸣器 PWM 与共阳数码管", font=fm, fill=HEX_PRIMARY)
    d.text((592, 626), "• 蜂鸣器：频率控音调 / 占空比控音量（SW2 静音）", font=fb, fill=HEX_BODY)
    d.text((592, 662), "• 数码管：1ms 动态扫描（167Hz），小数点示布防/定格", font=fb, fill=HEX_BODY)
    im.save(os.path.join(ASSET_DIR, "acad_periph_board.png"))

    # -----------------------------------------------------------------------
    # Exhibit S06: VGA 720p Industrial HUD 1x3 Annotated Progression (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)
    # Top hero: ALARM monitor close-up showing all 4 HUD layers clearly!
    alarm_im = grab_frame("p2.mp4", 60.0).crop((0, 35, 625, 495)).resize((690, 448), Image.Resampling.LANCZOS)
    im.paste(alarm_im, (14, 14))
    d.rectangle([14, 14, 704, 462], outline=HEX_ALERT, width=3)
    draw_callout_tag(d, 28, 26, "① 顶栏：1 块 M9K 字库状态栏", fs)
    draw_callout_tag(d, 28, 404, "② 分级电子围栏 + 1/4 阻尼追踪框", fs)
    draw_callout_tag(d, 412, 404, "③ 右下 128×128 迷你雷达", fs, fill=HEX_SOFT_RED, border=HEX_ALERT, fg=HEX_ALERT)

    # Right vertical stack: ARMED & WARN comparison
    armed_im = grab_frame("p2.mp4", 26.0).crop((0, 40, 620, 495)).resize((382, 214), Image.Resampling.LANCZOS)
    warn_im  = grab_frame("p2.mp4", 50.0).crop((0, 40, 620, 495)).resize((382, 214), Image.Resampling.LANCZOS)
    im.paste(armed_im, (724, 14))
    d.rectangle([724, 14, 1106, 228], outline=HEX_PRIMARY, width=2)
    draw_callout_tag(d, 736, 24, "ST:ARMED · 空场零噪点", fs, fill=HEX_CALLOUT, border=HEX_ACCENT, fg=HEX_PRIMARY)

    im.paste(warn_im, (724, 248))
    d.rectangle([724, 248, 1106, 462], outline=HEX_HL_BORDER, width=2)
    draw_callout_tag(d, 736, 258, "ST:WARN · 外围警戒黄框", fs)

    # Bottom timing & pipeline bar
    rrect(d, [14, 490, 1106, 726], 12, fill=HEX_STRIP, outline=HEX_ACCENT, width=2)
    d.text((36, 508), "Day 5 → 工业级 VGA HUD 硬件优化路径（75 MHz 像素时钟 · 0 额外 SDRAM 带宽）", font=ft, fill=HEX_PRIMARY)
    steps = [
        ("vga_driver", "1650×750@60Hz\ntx_req 提前 1 拍"),
        ("Stage 1 流水", "场消隐预寄存框坐标\n+ M9K 字库并行查表"),
        ("Stage 2 流水", "围栏/十字准星/小雷达\n像素级优先级合成"),
        ("实测签核", "Slow 85°C Fmax\n64.78 → 93.85 MHz"),
    ]
    for i, (st, desc) in enumerate(steps):
        x0 = 36 + i * 268
        col = HEX_ACCENT if i == 3 else HEX_BG
        tcol = HEX_BG if i == 3 else HEX_PRIMARY
        bcol = HEX_SUB_LIGHT if i == 3 else HEX_BODY
        rrect(d, [x0, 560, x0 + 240, 704], 10, fill=col, outline=HEX_ACCENT, width=2)
        d.text((x0 + 16, 574), st, font=fm, fill=tcol)
        for j, ln in enumerate(desc.split("\n")):
            d.text((x0 + 16, 616 + j * 34), ln, font=fb, fill=bcol)
        if i < 3:
            draw_arrow(d, x0 + 240, 632, x0 + 268, 632, HEX_PRIMARY, 3, head=10)
    im.save(os.path.join(ASSET_DIR, "acad_hud_zones.png"))

    # -----------------------------------------------------------------------
    # Exhibit S08: OV5640 Root-Cause Stripe Fix Diagram + Clean Capture (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)

    # Top problem box (Root Cause)
    rrect(d, [14, 14, 1106, 206], 12, fill=HEX_SOFT_RED, outline=HEX_ALERT, width=3)
    d.text((34, 28), "实机问题诊断：初版画面出现周期性绿黄竖纹", font=ft, fill=HEX_ALERT)
    d.text((34, 72), "1. 排除法定位：HUD 字库与围栏线条无竖纹 → 排除 VGA 电阻网络与 SDRAM 通路", font=fb, fill=HEX_BODY)
    d.text((34, 110), "2. 时序核查：SCCB 写完 0x3008=0x82 软复位后未等待 5ms（手册要求），每寄存器仅 380μs", font=fb, fill=HEX_BODY)
    d.text((34, 148), "3. 根因锁定：紧随其后的 #2~#15 模拟列校准寄存器（0x3630~0x3704）在复位窗内全部丢失！", font=fm, fill=HEX_ALERT)

    # Bottom left: 4-step hardware fix pipeline
    rrect(d, [14, 236, 588, 726], 12, fill=HEX_STRIP, outline=HEX_PRIMARY, width=3)
    d.text((34, 252), "四重寄存器与状态机修复方案", font=ft, fill=HEX_PRIMARY)
    fixes = [
        ("① 新增 RST_WAIT (10 ms)", "软复位 0x3008=0x82 后硬件等待 10ms，\n确保全部 254 寄存器完整生效"),
        ("② BLC 黑电平增至 6 行", "0x4004=0x06（原 2 行），平滑列偏置噪声"),
        ("③ 锁定 50 Hz 室内防闪烁", "0x3C01=0x80 / 0x3C00=0x04 消除日光灯频闪"),
        ("④ 压低增益上限 + CIP 降噪", "模拟增益 15.5× → 7.5×，抑制暗场彩色噪点"),
    ]
    for i, (head, desc) in enumerate(fixes):
        y0 = 304 + i * 102
        rrect(d, [34, y0, 568, y0 + 88], 10, fill=HEX_BG, outline=HEX_ACCENT, width=2)
        d.text((52, y0 + 10), head, font=fm, fill=HEX_PRIMARY)
        for j, ln in enumerate(desc.split("\n")):
            d.text((52, y0 + 42 + j * 24), ln, font=get_font(17, False), fill=HEX_BODY)

    # Bottom right: Clean fixed real capture + capture pipeline
    raw_im = grab_frame("p1.mp4", 2.0).crop((0, 35, 610, 495)).resize((480, 340), Image.Resampling.LANCZOS)
    rrect(d, [612, 236, 1106, 726], 12, fill=HEX_CALLOUT, outline=HEX_ACCENT, width=3)
    d.text((632, 252), "修复后 1280×720 实拍原图", font=ft, fill=HEX_PRIMARY)
    im.paste(raw_im, (620, 298))
    d.rectangle([620, 298, 1100, 638], outline=HEX_PRIMARY, width=2)
    draw_callout_tag(d, 634, 310, "竖纹彻底消除 · 色彩干净通透", fs)
    d.text((632, 654), "DVP 8-bit → 2 拍拼 RGB565 (R5G3+G3B5)", font=fb, fill=HEX_PRIMARY)
    d.text((632, 686), "vsync 同步定界：严格 921,600 像素/帧", font=fb, fill=HEX_BODY)
    im.save(os.path.join(ASSET_DIR, "acad_ov5640_fix.png"))

    # -----------------------------------------------------------------------
    # Exhibit S09: SDRAM 256Mb Ping-Pong & Arbitration Diagram (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)

    # Top: Why SDRAM? Capacity comparison bar
    rrect(d, [14, 14, 1106, 152], 12, fill=HEX_STRIP, outline=HEX_RULE, width=2)
    d.text((34, 26), "为何必须外挂 SDRAM？— 单帧 720p RGB565 容量远超片上 RAM", font=ft, fill=HEX_PRIMARY)
    # Bar 1: On-chip M9K = 276 Kb vs 1 frame = 14.7 Mb (53x!)
    d.text((34, 72), "片上 M9K 总容量：0.27 Mb", font=fb, fill=HEX_MUTED)
    rrect(d, [368, 74, 390, 98], 4, fill=HEX_MUTED)
    d.text((34, 108), "单帧 720p RGB565：14.75 Mb", font=fm, fill=HEX_PRIMARY)
    rrect(d, [368, 110, 770, 134], 4, fill=HEX_ACCENT)
    draw_callout_tag(d, 790, 92, "超出片上容量 53 倍！", fm)

    # Middle: Ping-Pong Double Bank Diagram
    rrect(d, [14, 178, 1106, 468], 12, fill=HEX_CALLOUT, outline=HEX_ACCENT, width=3)
    d.text((34, 192), "256Mb SDRAM（4 Bank × 8192 行 × 512 列 × 16-bit）双 Bank 乒乓机制", font=ft, fill=HEX_PRIMARY)

    rrect(d, [40, 248, 270, 398], 10, fill=HEX_PRIMARY)
    draw_centered_text(d, (40, 262, 270, 312), "wr_fifo (异步)", fm, HEX_BG)
    draw_centered_text(d, (40, 312, 270, 382), "84 → 100 MHz\n满 512 突发写", fb, HEX_SUB_LIGHT)

    # Bank 01 & Bank 10
    rrect(d, [356, 244, 760, 326], 10, fill=HEX_BG, outline=HEX_PRIMARY, width=3)
    d.text((376, 256), "Bank 01（写帧缓冲 wr_bank）", font=fm, fill=HEX_PRIMARY)
    d.text((376, 290), "Avalon 地址：{bank[1], row[12:0], bank[0], col[8:0]}", font=get_font(16, False), fill=HEX_BODY)

    rrect(d, [356, 352, 760, 434], 10, fill=HEX_BG, outline=HEX_ACCENT, width=3)
    d.text((376, 364), "Bank 10（读帧缓冲 rd_bank）", font=fm, fill=HEX_ACCENT)
    d.text((376, 398), "仅在 wr_finish && end_rd_addr 时原子互换", font=get_font(17, True), fill=HEX_ALERT)

    rrect(d, [846, 248, 1076, 398], 10, fill=HEX_PRIMARY)
    draw_centered_text(d, (846, 262, 1076, 312), "rd_fifo (异步)", fm, HEX_BG)
    draw_centered_text(d, (846, 312, 1076, 382), "100 → 75 MHz\n<600 读 / >1400 停", fb, HEX_SUB_LIGHT)

    draw_arrow(d, 270, 286, 356, 286, HEX_PRIMARY, 4)
    draw_arrow(d, 760, 392, 846, 392, HEX_ACCENT, 4)

    # Bottom: 4-State FSM & Arbitration Rules
    rrect(d, [14, 494, 1106, 726], 12, fill=HEX_STRIP, outline=HEX_PRIMARY, width=2)
    d.text((34, 510), "4 状态独热码 FSM 与读写平衡仲裁机制（Avalon-MM + waitrequest 握手）", font=ft, fill=HEX_PRIMARY)
    fsm_nodes = ["IDLE\n仲裁入口", "WRITE\n512突发写", "READ\n512突发读", "DONE\n更新标志"]
    for i, lbl in enumerate(fsm_nodes):
        x0 = 36 + i * 268
        rrect(d, [x0, 562, x0 + 218, 648], 10, fill=HEX_BG, outline=HEX_ACCENT, width=2)
        lines = lbl.split("\n")
        draw_centered_text(d, (x0, 568, x0 + 218, 606), lines[0], fm, HEX_PRIMARY)
        draw_centered_text(d, (x0, 606, x0 + 218, 642), lines[1], fb, HEX_BODY)
        if i < 3:
            draw_arrow(d, x0 + 218, 605, x0 + 268, 605, HEX_PRIMARY, 3)
    d.text((36, 672), "冲突仲裁：wr_flag & rd_flag 同时有效时检查 last_flag → 上次写本次读、上次读本次写，双向绝不饿死！", font=fm, fill=HEX_ACCENT)
    im.save(os.path.join(ASSET_DIR, "acad_sdram_pingpong.png"))

    # -----------------------------------------------------------------------
    # Exhibit S10: Day 8 End-to-End CDC & Freeze Gate Diagram (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)

    # Top: 3-Clock End-to-End Dataflow
    rrect(d, [14, 14, 1106, 344], 12, fill=HEX_STRIP, outline=HEX_PRIMARY, width=3)
    d.text((34, 28), "Day 8 端到端视频流与四类跨时钟域（CDC）安全隔离方案", font=ft, fill=HEX_PRIMARY)

    cols = [
        (34,  82, 348, 316, "84 MHz (cmos_pclk)", "摄像头采集 + ISP\n输出 sop/eop/vld/data\n帧丢弃门控 wr_wrfifo_flag", HEX_CALLOUT),
        (396, 82, 724, 316, "100 MHz (clk_100m)", "SDRAM 控制器\nwr_fifo / rd_fifo 异步隔离\nfreeze_en 门控 Bank 切换", HEX_BG),
        (772, 82, 1086, 316, "75 MHz (clk_75m)", "VGA 720p 显示\n场消隐期锁存 HUD 快照\n60Hz 流畅输出零撕裂", HEX_CALLOUT),
    ]
    for x0, y0, x1, y1, hd, body, bg in cols:
        rrect(d, [x0, y0, x1, y1], 10, fill=bg, outline=HEX_ACCENT, width=2)
        d.rectangle([x0, y0, x1, y0 + 48], fill=HEX_PRIMARY)
        draw_centered_text(d, (x0, y0, x1, y0 + 48), hd, fm, HEX_BG)
        for j, ln in enumerate(body.split("\n")):
            d.text((x0 + 18, y0 + 64 + j * 38), "• " + ln, font=fb, fill=HEX_BODY)
    draw_arrow(d, 348, 200, 396, 200, HEX_PRIMARY, 4)
    draw_arrow(d, 724, 200, 772, 200, HEX_PRIMARY, 4)
    draw_callout_tag(d, 412, 266, "Quartus 评估 MTBF > 10⁹ 年", fs)

    # Bottom: Freeze Capture Mechanism (Zero FIFO Deadlock!)
    rrect(d, [14, 376, 1106, 726], 12, fill=HEX_CALLOUT, outline=HEX_ACCENT, width=3)
    d.text((34, 392), "拓展创新：无死锁一键定格抓拍（KEY4 手动 / SW4 报警自动定格）", font=ft, fill=HEX_PRIMARY)

    rrect(d, [38, 446, 536, 696], 10, fill=HEX_BG, outline=HEX_PRIMARY, width=2)
    d.text((56, 462), "正常实时态（freeze_sync = 0）", font=fm, fill=HEX_PRIMARY)
    d.text((56, 506), "1. 写满 1 帧置位 wr_finish_flag = 1", font=fb, fill=HEX_BODY)
    d.text((56, 548), "2. VGA 读完当前帧 → 互换 wr/rd Bank", font=fb, fill=HEX_BODY)
    d.text((56, 590), "3. 清零 wr_finish_flag，接收下一新帧", font=fb, fill=HEX_BODY)
    d.text((56, 636), "→ 实时 30fps 写入 / 60Hz 乒乓刷新", font=fm, fill=HEX_ACCENT)

    rrect(d, [584, 446, 1082, 696], 10, fill=HEX_BG, outline=HEX_ALERT, width=3)
    d.text((602, 462), "定格抓拍态（freeze_sync = 1）", font=fm, fill=HEX_ALERT)
    d.text((602, 506), "1. 门控禁止 Bank 互换与标志清零", font=fb, fill=HEX_BODY)
    d.text((602, 548), "2. wr_finish_flag 保持 1 → 自动触发丢帧", font=fb, fill=HEX_BODY)
    d.text((602, 590), "3. 新帧在 sop 处直接屏蔽，wr_fifo 零溢出", font=fb, fill=HEX_BODY)
    draw_callout_tag(d, 602, 634, "rd_bank 循环输出定格取证帧 · 零死锁", fs)
    im.save(os.path.join(ASSET_DIR, "acad_cdc_freeze.png"))

    # -----------------------------------------------------------------------
    # Exhibit S11: 6-in-1 ISP Pipeline & Shared 2D M9K Diagram (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)

    d.text((18, 12), "6 合 1 抗光照 ISP 硬件流水线（全链路仅 18 拍 = 0.21 μs @ 84 MHz）", font=ft, fill=HEX_PRIMARY)
    draw_callout_tag(d, 760, 8, "0% DSP · 共享 M9K 零冗余", fs)

    # Row 1: Input -> Gray -> Shared 2D M9K -> Gauss / Sharpen
    def pbox(x0, y0, x1, y1, title, sub, fill=HEX_PRIMARY, fg=HEX_BG, subfg=HEX_SUB_LIGHT, outline=None):
        rrect(d, [x0, y0, x1, y1], 10, fill=fill, outline=outline or fill, width=2)
        d.text((x0 + 14, y0 + 12), title, font=fm, fill=fg)
        for k, ln in enumerate(sub.split("\n")):
            d.text((x0 + 14, y0 + 46 + k * 28), ln, font=get_font(17, False), fill=subfg)

    pbox(14,  68, 214, 198, "RGB565 输入", "模式 0：RAW\n1280×720@84M", HEX_STRIP, HEX_PRIMARY, HEX_BODY, HEX_PRIMARY)
    pbox(258, 68, 488, 198, "灰度化 (3 级)", "模式 1：GRAY\n306R+601G+117B\n>>10 纯移位实现", HEX_PRIMARY)
    pbox(532, 68, 804, 198, "共享真二维 M9K", "1280px 双行打包\n修复 tap=3 1D缺陷\n边界复制防黑边", HEX_ACCENT)
    pbox(848, 68, 1106, 198, "拉普拉斯锐化", "模式 2：SHARP\n5·p22 - 四邻域\n0 额外 M9K 占用!", HEX_CALLOUT, HEX_PRIMARY, HEX_ALERT, HEX_ACCENT)

    draw_arrow(d, 214, 133, 258, 133)
    draw_arrow(d, 488, 133, 532, 133)
    draw_arrow(d, 804, 133, 848, 133)

    # Row 2: Gauss -> Adaptive Bin (Mode 3) & Gray Sobel (Mode 4) -> Morph Erode/Dilate (Mode 5)
    pbox(14,  264, 274, 412, "高斯平滑 (4 级)", "[1 2 1; 2 4 2; 1 2 1]\n>>4 抑制白噪声", HEX_PRIMARY)
    pbox(318, 248, 614, 344, "自适应二值化 · 模式 3", "中心 512×512 均值 >>18 (零除法器)", HEX_STRIP, HEX_PRIMARY, HEX_BODY, HEX_ACCENT)
    pbox(318, 366, 614, 488, "灰度 Sobel (5 级) · 模式 4", "修 sum_y3 bug · 抵消光照 DC\n阈值随 frame_mean/2 缩放", HEX_PRIMARY)
    pbox(658, 366, 1106, 488, "3×3 形态学开运算 · 模式 5", "连通腐蚀 (p22 && cnt≥4) 去孤立噪\n→ 3×3 膨胀连实轮廓 → 馈入入侵引擎", HEX_ACCENT)

    # Connect Shared M9K down to Gauss
    d.line([(668, 198), (668, 228), (144, 228), (144, 264)], fill=HEX_PRIMARY, width=4)
    draw_arrow(d, 144, 228, 144, 264)
    draw_arrow(d, 274, 300, 318, 300)
    draw_arrow(d, 274, 388, 318, 388)
    draw_arrow(d, 614, 427, 658, 427)

    # Bottom summary box: Mode MUX at sop
    rrect(d, [14, 524, 1106, 726], 12, fill=HEX_STRIP, outline=HEX_PRIMARY, width=2)
    d.text((34, 540), "关键硬件创新：为什么这套 6 合 1 管线既快又省资源？", font=ft, fill=HEX_PRIMARY)
    d.text((34, 584), "1. 零额外 RAM 锐化：拉普拉斯锐化与高斯滤波共用同一组 1280px 双口 M9K 行缓存", font=fb, fill=HEX_BODY)
    d.text((34, 624), "2. 连通性保护腐蚀：改 9 选 9 为 p22 && cnt≥4，既清空细竖纹光噪又绝不断裂 1~2px 细轮廓", font=fb, fill=HEX_BODY)
    d.text((34, 664), "3. 帧头原子切换：KEY2 在 din_sop 帧头锁存视图模式，6 视图任意切换零花屏且检测流不间断", font=fb, fill=HEX_BODY)
    im.save(os.path.join(ASSET_DIR, "acad_isp_pipeline.png"))

    # -----------------------------------------------------------------------
    # Exhibit S12: Clean Academic 2x3 6-Mode Real Comparison Collage (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)
    specs = [
        (2.0,  "0 · RAW 彩色原图",        HEX_PRIMARY),
        (16.0, "1 · GRAY 灰度化",         HEX_PRIMARY),
        (19.5, "2 · SHARP 拉普拉斯锐化",   HEX_ACCENT),
        (22.0, "3 · BIN 自适应二值化",     HEX_ACCENT),
        (28.0, "4 · SOBEL 灰度边缘",       HEX_PRIMARY),
        (34.0, "5 · MORPH 腐蚀+膨胀去噪",  HEX_ALERT),
    ]
    tw, th = 352, 276
    hdr = 38
    gap = 18
    f_hd = get_font(20, bold=True)
    for idx, (sec, title, col) in enumerate(specs):
        fr = grab_frame("p1.mp4", sec).crop((0, 35, 610, 495)).resize((tw, th), Image.Resampling.LANCZOS)
        r, c = divmod(idx, 3)
        x0 = 14 + c * (tw + gap)
        y0 = 14 + r * (th + hdr + 22)
        d.rectangle([x0, y0, x0 + tw, y0 + hdr], fill=col)
        d.text((x0 + 12, y0 + 6), title, font=f_hd, fill=HEX_BG)
        im.paste(fr, (x0, y0 + hdr))
        d.rectangle([x0, y0, x0 + tw, y0 + hdr + th], outline=col if idx == 5 else HEX_RULE, width=3 if idx == 5 else 2)

    # Direct "so what" annotation strip at bottom
    draw_callout_tag(d, 14, 676, "关键对比：模式 4 (SOBEL) → 模式 5 (MORPH)，背景散噪归零、目标轮廓粗实连贯", fm)
    im.save(os.path.join(ASSET_DIR, "acad_6isp_collage.png"))

    # -----------------------------------------------------------------------
    # Exhibit S14: 8x8 Grid Intrusion Engine (Schmidt + Light Self-Heal) (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)

    # Left-top: 8x8 Grid zoning schematic
    rrect(d, [14, 14, 540, 412], 12, fill=HEX_STRIP, outline=HEX_PRIMARY, width=2)
    d.text((32, 26), "8×8 网格空间划分（每格 160×90 px）", font=fm, fill=HEX_PRIMARY)
    gx0, gy0, cell = 76, 72, 38
    for r in range(8):
        for c in range(8):
            cx = gx0 + c * cell
            cy = gy0 + r * cell
            if 2 <= r <= 5 and 2 <= c <= 5:
                fill = HEX_SOFT_RED
                bd = HEX_ALERT
            elif 1 <= r <= 6 and 1 <= c <= 6:
                fill = HEX_HIGHLIGHT
                bd = HEX_HL_BORDER
            else:
                fill = HEX_BG
                bd = HEX_RULE
            if (r, c) in [(3, 4), (4, 4), (4, 5)]:
                fill = HEX_ALERT
            d.rectangle([cx, cy, cx + cell - 2, cy + cell - 2], fill=fill, outline=bd, width=2)
    d.text((394, 96), "■ 禁区核心", font=fs, fill=HEX_ALERT)
    d.text((394, 134), "■ 外围警戒", font=fs, fill=HEX_HL_TEXT)
    d.text((394, 172), "■ 外围忽略", font=fs, fill=HEX_MUTED)
    d.text((394, 232), "1 块 M9K", font=fm, fill=HEX_PRIMARY)
    d.text((394, 264), "打包存储 64 格\n背景与状态分值", font=get_font(16, False), fill=HEX_BODY)
    d.text((394, 336), "省 ~800 LE", font=fm, fill=HEX_ACCENT)

    # Right-top: 3-bit Schmidt Hysteresis Plot
    rrect(d, [564, 14, 1106, 412], 12, fill=HEX_STRIP, outline=HEX_ACCENT, width=2)
    d.text((584, 26), "单格 3-bit 施密特迟滞防闪烁曲线", font=fm, fill=HEX_PRIMARY)
    # Axes
    ax0, ay0, ax1, ay1 = 626, 354, 1076, 92
    draw_arrow(d, ax0, ay0, ax1, ay0, HEX_BODY, 3, head=10)
    draw_arrow(d, ax0, ay0, ax0, ay1, HEX_BODY, 3, head=10)
    d.text((ax0 - 44, ay1 - 4), "积分", font=fs, fill=HEX_BODY)
    d.text((ax1 - 44, ay0 + 10), "帧序", font=fs, fill=HEX_BODY)
    # Threshold horizontal lines: y(val) = ay0 - val * 34
    def sy(v): return ay0 - int(v * 34)
    # ON threshold = 5, OFF threshold = 2
    d.line([(ax0, sy(5)), (ax1 - 12, sy(5))], fill=HEX_ALERT, width=2)
    d.text((ax0 + 8, sy(5) - 24), "点亮阈值 ≥ 5 (持续 ~3 帧)", font=get_font(16, True), fill=HEX_ALERT)
    d.line([(ax0, sy(2)), (ax1 - 12, sy(2))], fill=HEX_ACCENT, width=2)
    d.text((ax0 + 166, sy(2) + 8), "熄灭阈值 < 2", font=get_font(16, True), fill=HEX_ACCENT)

    # Curve 1: single-frame noise spike (0 -> 2 -> 1 -> 0) — muted
    pts_noise = [(ax0 + 20, sy(0)), (ax0 + 62, sy(2)), (ax0 + 104, sy(1)), (ax0 + 146, sy(0))]
    d.line(pts_noise, fill=HEX_MUTED, width=4)
    d.text((ax0 + 22, sy(3) - 6), "单帧噪点(不亮)", font=get_font(16, True), fill=HEX_MUTED)

    # Curve 2: real intrusion (0 -> 2 -> 4 -> 6 -> 7 -> 6 -> 5 -> 4 -> 3 -> 2 -> 1)
    pts_real = [
        (ax0 + 168, sy(0)), (ax0 + 205, sy(2)), (ax0 + 242, sy(4)),
        (ax0 + 279, sy(6)), (ax0 + 316, sy(7)), (ax0 + 353, sy(6)),
        (ax0 + 390, sy(4)), (ax0 + 427, sy(1)),
    ]
    d.line(pts_real, fill=HEX_PRIMARY, width=5)
    d.ellipse([ax0 + 273, sy(6) - 6, ax0 + 285, sy(6) + 6], fill=HEX_ALERT)
    draw_callout_tag(d, ax0 + 240, sy(7) - 44, "真目标稳定报警", get_font(16, True))

    # Bottom: Global Illumination Jump Self-Healing + 1Hz Slow Tracking
    rrect(d, [14, 438, 1106, 726], 12, fill=HEX_CALLOUT, outline=HEX_ACCENT, width=3)
    d.text((34, 454), "两级全自动环境光自适应机制（彻底免手动调灯）", font=ft, fill=HEX_PRIMARY)

    rrect(d, [34, 506, 548, 702], 10, fill=HEX_BG, outline=HEX_ALERT, width=2)
    d.text((54, 520), "突变级：教室开关灯全局自愈", font=fm, fill=HEX_ALERT)
    d.text((54, 560), "• 真实入侵：局部 2~28 格激活", font=fb, fill=HEX_BODY)
    d.text((54, 594), "• 灯光突变：全屏 ≥ 44 格（>68%）同帧跳变", font=fb, fill=HEX_BODY)
    draw_callout_tag(d, 54, 636, "自动抑制误报 · 4 帧 (0.13s) 指数重收敛", fs)

    rrect(d, [572, 506, 1086, 702], 10, fill=HEX_BG, outline=HEX_PRIMARY, width=2)
    d.text((592, 520), "缓变级：1 Hz 背景慢速跟踪", font=fm, fill=HEX_PRIMARY)
    d.text((592, 560), "• 应对窗外日光/云影缓慢漂移", font=fb, fill=HEX_BODY)
    d.text((592, 594), "• 空闲网格每 32 帧自动 ±1 跟踪更新", font=fb, fill=HEX_BODY)
    draw_callout_tag(d, 592, 636, "长时挂机零漂移 · 0 人工干预", fs, fill=HEX_CALLOUT, border=HEX_ACCENT, fg=HEX_PRIMARY)
    im.save(os.path.join(ASSET_DIR, "acad_intrusion_engine.png"))

    # -----------------------------------------------------------------------
    # Exhibit S16: Academic Resource & Slow 85°C Fmax Dual Chart (1120x740)
    # -----------------------------------------------------------------------
    W, H = 1120, 740
    im = Image.new("RGB", (W, H), HEX_BG)
    d = ImageDraw.Draw(im)

    # Top panel: Slow 85C Fmax vs Target Clock (primary visual proof!)
    rrect(d, [14, 14, 1106, 392], 12, fill=HEX_BG, outline=HEX_RULE, width=2)
    d.text((34, 26), "四时钟域最高频率 Fmax 实测（Quartus Slow 1200mV 85°C）", font=ft, fill=HEX_PRIMARY)
    draw_callout_tag(d, 748, 22, "全工艺角 PASS · TNS = 0.000 ns", fs)

    # Legend
    d.rectangle([34, 68, 56, 86], fill=HEX_PRIMARY)
    d.text((64, 64), "目标工作频率 (MHz)", font=get_font(17, False), fill=HEX_BODY)
    d.rectangle([280, 68, 302, 86], fill=HEX_ACCENT)
    d.text((310, 64), "实测最高频率 Fmax (MHz)", font=get_font(17, False), fill=HEX_BODY)

    clks = [
        ("sys_clk (状态机/外设)", 50.0,  75.88, "+6.821 ns"),
        ("clk_75m (VGA + HUD)",  75.0,  93.85, "+2.678 ns"),
        ("cmos_pclk (ISP/检测)", 84.0,  91.29, "+0.951 ns"),
        ("clk_100m (SDRAM)",    100.0, 113.61, "+1.198 ns"),
    ]
    x_bar0, x_bar1 = 276, 940
    bw = x_bar1 - x_bar0
    max_f = 125.0
    for i, (name, req, fmax, slack) in enumerate(clks):
        y = 104 + i * 68
        d.text((34, y + 14), name, font=get_font(18, True), fill=HEX_BODY)
        # Track + target bar
        w1 = int(bw * req / max_f)
        d.rectangle([x_bar0, y + 4, x_bar1, y + 26], fill=HEX_GRID)
        d.rectangle([x_bar0, y + 4, x_bar0 + w1, y + 26], fill=HEX_PRIMARY)
        d.text((x_bar0 + w1 + 8, y + 2), f"{req:.0f}", font=get_font(16, True), fill=HEX_PRIMARY)
        # Fmax bar
        w2 = int(bw * fmax / max_f)
        d.rectangle([x_bar0, y + 32, x_bar1, y + 54], fill=HEX_GRID)
        d.rectangle([x_bar0, y + 32, x_bar0 + w2, y + 54], fill=HEX_ACCENT)
        d.text((x_bar0 + w2 + 8, y + 30), f"{fmax:.2f}", font=get_font(16, True), fill=HEX_ACCENT)
        # Slack callout right
        d.text((958, y + 14), f"Slack {slack}", font=get_font(18, True), fill=HEX_PRIMARY)

    # Bottom panel: EP4CE6F17C8 Resource Utilization
    rrect(d, [14, 416, 1106, 726], 12, fill=HEX_BG, outline=HEX_RULE, width=2)
    d.text((34, 428), "EP4CE6F17C8 硬件资源占用（LE 由初版 97% 压降至 92%）", font=ft, fill=HEX_PRIMARY)
    draw_callout_tag(d, 780, 424, "DSP 乘法器 0 / 30 (0%)", fs, fill=HEX_CALLOUT, border=HEX_ACCENT, fg=HEX_PRIMARY)

    res = [
        ("逻辑单元 LE",  92, "5,747 / 6,272 (92%)",      HEX_PRIMARY),
        ("片上存储 M9K", 52, "143,578 / 276,480 b (52%)", HEX_ACCENT),
        ("专用寄存器",   47, "2,928 / 6,272 (47%)",       HEX_ACCENT),
        ("用户引脚 I/O", 59, "106 / 180 (59%)",           HEX_PRIMARY),
        ("硬件乘法器",    0, "0 / 30 (0% · 纯移位加减)",  HEX_MUTED),
    ]
    rx0, rx1 = 216, 770
    rw = rx1 - rx0
    for i, (lbl, pct, val, col) in enumerate(res):
        y = 476 + i * 47
        d.text((34, y + 2), lbl, font=get_font(18, True), fill=HEX_BODY)
        d.rectangle([rx0, y + 4, rx1, y + 28], fill=HEX_GRID)
        if pct > 0:
            d.rectangle([rx0, y + 4, rx0 + int(rw * pct / 100.0), y + 28], fill=col)
        d.text((rx1 + 18, y + 2), val, font=get_font(18, True if pct in (0, 92) else False), fill=col)

    im.save(os.path.join(ASSET_DIR, "acad_perf_chart.png"))
    print("ACADEMIC_EXHIBITS_OK")


# ===========================================================================
# 2. Academic Slide Primitives (10.0" x 5.625" Widescreen, Pure White Canvas)
# ===========================================================================
def set_slide_bg(slide, rgb: RGBColor):
    fill = slide.background.fill
    fill.solid()
    fill.fore_color.rgb = rgb


def add_rect(slide, x, y, w, h, fill=None, line=None, line_pt=1.0, rounded=False):
    st = MSO_SHAPE.ROUNDED_RECTANGLE if rounded else MSO_SHAPE.RECTANGLE
    sh = slide.shapes.add_shape(st, Inches(x), Inches(y), Inches(w), Inches(h))
    if rounded:
        sh.adjustments[0] = 0.08
    if fill is not None:
        sh.fill.solid()
        sh.fill.fore_color.rgb = fill
    else:
        sh.fill.background()
    if line is not None:
        sh.line.color.rgb = line
        sh.line.width = Pt(line_pt)
    else:
        sh.line.fill.background()
    return sh


def add_text(slide, x, y, w, h, text, size=20, bold=False, italic=False,
             color=C_BODY, align=PP_ALIGN.LEFT, valign=MSO_ANCHOR.TOP, line_spacing=1.18):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = valign
    tf.margin_left = tf.margin_right = Inches(0.03)
    tf.margin_top = tf.margin_bottom = Inches(0.02)
    p = tf.paragraphs[0]
    p.alignment = align
    p.line_spacing = line_spacing
    r = p.add_run()
    r.text = text
    r.font.name = FONT_FACE
    r.font.size = Pt(size)
    r.font.bold = bold
    r.font.italic = italic
    r.font.color.rgb = color
    return tb


def add_bullets(slide, x, y, w, h, items, size=18, color=C_BODY, lead_color=C_PRIMARY,
                space_after=12, line_spacing=1.22):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = tf.margin_right = Inches(0.03)
    tf.margin_top = tf.margin_bottom = Inches(0.02)
    for i, item in enumerate(items):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.space_after = Pt(space_after)
        p.line_spacing = line_spacing
        if isinstance(item, tuple):
            lead, body = item
            r0 = p.add_run()
            r0.text = "• "
            r0.font.name = FONT_FACE
            r0.font.size = Pt(size)
            r0.font.bold = True
            r0.font.color.rgb = C_ACCENT
            r1 = p.add_run()
            r1.text = lead + "："
            r1.font.name = FONT_FACE
            r1.font.size = Pt(size)
            r1.font.bold = True
            r1.font.color.rgb = lead_color
            r2 = p.add_run()
            r2.text = body
            r2.font.name = FONT_FACE
            r2.font.size = Pt(size)
            r2.font.color.rgb = color
        else:
            r0 = p.add_run()
            r0.text = "• " + item
            r0.font.name = FONT_FACE
            r0.font.size = Pt(size)
            r0.font.color.rgb = color
    return tb


def add_breadcrumb(slide, active_idx: int):
    bar_h = 0.30
    add_rect(slide, 0.0, 0.0, 10.0, bar_h, fill=C_STRIP)
    sw = 10.0 / len(SECTIONS)
    for i, label in enumerate(SECTIONS):
        active = (i == active_idx)
        add_text(
            slide, i * sw, 0.01, sw, bar_h - 0.04, label,
            size=10.5, bold=active,
            color=C_ACCENT if active else C_MUTED,
            align=PP_ALIGN.CENTER, valign=MSO_ANCHOR.MIDDLE, line_spacing=1.0
        )
        if active:
            add_rect(slide, i * sw + 0.14, bar_h - 0.04, sw - 0.28, 0.04, fill=C_ACCENT)


def add_content_chrome(slide, active_sec: int, action_title: str, citation: str, page_tag: str):
    set_slide_bg(slide, C_BG)
    if active_sec >= 0:
        add_breadcrumb(slide, active_sec)
        title_y = 0.36
    else:
        title_y = 0.22
    # Action title: complete sentence stating the takeaway (19.5pt Bold Chinese fits cleanly in 1-2 balanced lines!)
    add_text(slide, 0.50, title_y, 9.00, 0.70, action_title,
             size=19.5, bold=True, color=C_PRIMARY, valign=MSO_ANCHOR.MIDDLE, line_spacing=1.14)
    # Subtle thin neutral rule (per slide_patterns.md)
    add_rect(slide, 0.50, title_y + 0.73, 9.00, 0.018, fill=C_RULE)
    # Bottom citation + page number (single crisp line)
    add_text(slide, 0.50, 5.25, 7.95, 0.28, citation, size=10.5, color=C_MUTED, valign=MSO_ANCHOR.MIDDLE)
    add_text(slide, 8.50, 5.25, 1.00, 0.28, page_tag, size=10.5, bold=True, color=C_MUTED,
             align=PP_ALIGN.RIGHT, valign=MSO_ANCHOR.MIDDLE)


def add_exhibit_layout(slide, img_path: str, right_header: str, bullets, bullet_size=16,
                       callout_note: str = None):
    # Left exhibit (5.45" x 3.60" exact 1120:740 aspect ratio -> zero distortion!)
    slide.shapes.add_picture(img_path, Inches(0.50), Inches(1.26), width=Inches(5.45), height=Inches(3.60))
    # Right interpretation column (wider 3.40" with crisp telegraphic bullets -> generous whitespace!)
    add_text(slide, 6.12, 1.24, 3.38, 0.36, right_header, size=17.5, bold=True, color=C_ACCENT)
    b_h = 2.62 if callout_note else 3.45
    add_bullets(slide, 6.12, 1.66, 3.38, b_h, bullets, size=bullet_size, space_after=9, line_spacing=1.18)
    if callout_note:
        add_rect(slide, 6.12, 4.30, 3.38, 0.56, fill=C_CALLOUT, line=C_ACCENT, line_pt=1.0, rounded=True)
        add_text(slide, 6.22, 4.34, 3.18, 0.48, callout_note, size=13, bold=True,
                 color=C_PRIMARY, valign=MSO_ANCHOR.MIDDLE, line_spacing=1.14)


def add_video_layout(slide, video_label: str, duration_str: str, right_header: str, bullets,
                     callout_note: str):
    # Left dark frame where PowerPoint COM embeds exact 16:9 video at (0.595, 1.58, 5.26, 2.96)
    add_rect(slide, 0.50, 1.26, 5.45, 3.60, fill=RGBColor(0x16, 0x24, 0x33), line=C_PRIMARY, line_pt=1.5)
    add_text(slide, 0.62, 1.30, 5.20, 0.24, f"实机演示视频 · {video_label}（{duration_str}）",
             size=11.5, bold=True, color=C_SUB_LIGHT)
    add_text(slide, 0.62, 4.56, 5.20, 0.24, "放映时点击视频画面播放（已原生内嵌，支持脱机播放）",
             size=10.5, color=C_SUB_LIGHT, align=PP_ALIGN.CENTER)
    # Right interpretation
    add_text(slide, 6.12, 1.24, 3.38, 0.36, right_header, size=17.5, bold=True, color=C_ACCENT)
    add_bullets(slide, 6.12, 1.66, 3.38, 2.60, bullets, size=16, space_after=9, line_spacing=1.18)
    add_rect(slide, 6.12, 4.30, 3.38, 0.56, fill=C_HIGHLIGHT, line=C_HL_BORDER, line_pt=1.0, rounded=True)
    add_text(slide, 6.22, 4.34, 3.18, 0.48, callout_note, size=13, bold=True,
             color=C_HL_TEXT, valign=MSO_ANCHOR.MIDDLE, line_spacing=1.14)


def style_cell(cell, text, size=14, bold=False, color=C_BODY, fill=None, align=PP_ALIGN.LEFT):
    cell.vertical_anchor = MSO_ANCHOR.MIDDLE
    cell.margin_left = Inches(0.08)
    cell.margin_right = Inches(0.08)
    cell.margin_top = Inches(0.04)
    cell.margin_bottom = Inches(0.04)
    if fill is not None:
        cell.fill.solid()
        cell.fill.fore_color.rgb = fill
    tf = cell.text_frame
    tf.word_wrap = True
    p = tf.paragraphs[0]
    p.alignment = align
    p.line_spacing = 1.12
    r = p.add_run()
    r.text = text
    r.font.name = FONT_FACE
    r.font.size = Pt(size)
    r.font.bold = bold
    r.font.color.rgb = color


# ===========================================================================
# 3. Build Complete 20-Slide Academic Deck (17 Main + 1 Ref + 2 Appendix)
# ===========================================================================
def build_deck():
    prs = Presentation()
    prs.slide_width = Inches(10.0)
    prs.slide_height = Inches(5.625)
    BLANK = prs.slide_layouts[6]

    # -----------------------------------------------------------------------
    # S01: Title Slide (Dark Navy Sandwich Top — Statement-framed Title!)
    # -----------------------------------------------------------------------
    s1 = prs.slides.add_slide(BLANK)
    set_slide_bg(s1, C_PRIMARY)
    add_text(s1, 0.65, 0.74, 8.70, 0.36, "成都理工大学 × 重庆海云智消「信号处理算法综合实践」结课答辩",
             size=15, bold=False, color=C_SUB_LIGHT)
    add_text(
        s1, 0.65, 1.24, 8.70, 1.30,
        "SmartVision Guard：单颗 Cyclone IV FPGA\n实现 720p 抗光照实时视觉监控与声光电预警闭环",
        size=25.5, bold=True, color=C_WHITE, line_spacing=1.28
    )
    add_rect(s1, 0.65, 2.72, 2.40, 0.045, fill=C_ACCENT)
    add_text(
        s1, 0.65, 2.94, 8.70, 0.36,
        "硬件平台：AWC_C4 DVK（EP4CE6F17C8）+ OV5640 + 256Mb SDRAM + VGA + 8×8 WS2812B",
        size=13.5, color=C_SUB_LIGHT
    )
    add_text(
        s1, 0.65, 3.54, 8.70, 1.15,
        "汇报团队（按十天实训教学进程分工接力）：\n"
        "成员 1 [姓名]（组长 · Day 1–2）  ·  成员 2 [姓名]（Day 3–5）  ·  成员 3 [姓名]（Day 6–8）\n"
        "成员 4 [姓名]（Day 9 视觉算法）  ·  成员 5 [姓名]（Day 10 综合落地与验证）",
        size=14.5, color=C_WHITE, line_spacing=1.45
    )
    add_text(s1, 0.65, 5.02, 8.70, 0.32, "2026 年 12 月  ·  中国 · 成都",
             size=13.5, color=C_SUB_LIGHT)

    # -----------------------------------------------------------------------
    # S02 [Member 1 · Day 1-2]: Motivation / Context (SCR Framework)
    # -----------------------------------------------------------------------
    s2 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s2, 0,
        "传统边缘显示缺乏工程闭环，固定阈值在室内光照变化下极易失效",
        "背景依据：成都理工大学-信号处理算法综合实践培养方案（2026）与海云智消智慧消防场景需求",
        "2 / 17"
    )
    # Left column: Situation & Complication
    add_text(s2, 0.50, 1.26, 4.25, 0.36, "现状与核心痛点（Complication）", size=18, bold=True, color=C_ACCENT)
    add_bullets(s2, 0.50, 1.68, 4.25, 3.20, [
        ("缺乏应用闭环", "Day 8–9 仅显示黑白边缘，未联动声光电预警外设。"),
        ("光照极度脆弱", "固定阈值在室内灯光变化时极易误报与漏检。"),
        ("画质底层隐患", "实机竖纹与 1D 行缓存缺陷直接拉低检测精度。"),
    ], size=17.5, space_after=13, line_spacing=1.20)

    # Vertical subtle divider
    add_rect(s2, 4.98, 1.30, 0.015, 3.60, fill=C_RULE)

    # Right column: Resolution direction
    add_text(s2, 5.25, 1.26, 4.25, 0.36, "落地目标（Resolution）", size=18, bold=True, color=C_PRIMARY)
    add_bullets(s2, 5.25, 1.68, 4.25, 2.25, [
        ("场景切入", "面向消防通道占用与禁区闯入，打造低延迟边缘终端。"),
        ("全课融合", "将 Day 2–9 外设、视频通路与拓展算法串联闭环。"),
    ], size=17.5, space_after=13, line_spacing=1.20)
    add_rect(s2, 5.25, 4.02, 4.25, 0.88, fill=C_CALLOUT, line=C_ACCENT, line_pt=1.2, rounded=True)
    add_text(
        s2, 5.40, 4.08, 3.95, 0.76,
        "核心目标：720p@60Hz 实时 · 0% DSP\n开关灯零误报 · 声光电 + PC 看板全闭环",
        size=14.5, bold=True, color=C_PRIMARY, valign=MSO_ANCHOR.MIDDLE, line_spacing=1.28
    )

    # -----------------------------------------------------------------------
    # S03 [Member 1 · Day 1-2]: Engineering Question & 5-Member Day 1-10 Split
    # -----------------------------------------------------------------------
    s3 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s3, 0,
        "核心问题与五人分工：沿 Day 1–10 教学主线接力构建硬件闭环",
        "分工原则：与《信号处理算法综合实践》十天教学进度及 sys_top.v 模块边界严格一一对应",
        "3 / 17"
    )
    # Prominent Question Callout (Academic pattern #3!)
    add_rect(s3, 0.50, 1.22, 9.00, 0.70, fill=C_CALLOUT, line=C_ACCENT, line_pt=1.5, rounded=True)
    add_text(
        s3, 0.66, 1.26, 8.68, 0.62,
        "核心问题：如何在仅 6,272 LE 的单颗 EP4CE6 上串联十天模块，并彻底攻克室内光照干扰？",
        size=17, bold=True, color=C_PRIMARY, align=PP_ALIGN.CENTER, valign=MSO_ANCHOR.MIDDLE
    )

    # Clean 5-row Curriculum-Aligned Team Split Table
    tbl_sh = s3.shapes.add_table(6, 4, Inches(0.50), Inches(2.08), Inches(9.00), Inches(2.98))
    tbl = tbl_sh.table
    tbl.columns[0].width = Inches(1.55)
    tbl.columns[1].width = Inches(1.30)
    tbl.columns[2].width = Inches(4.55)
    tbl.columns[3].width = Inches(1.60)

    headers = ["成员", "对应教学进程", "负责核心模块与项目落地任务", "答辩页码 / 视频"]
    for c, h in enumerate(headers):
        style_cell(tbl.cell(0, c), h, size=13.5, bold=True, color=C_WHITE, fill=C_PRIMARY, align=PP_ALIGN.CENTER)

    rows = [
        ("成员 1 [姓名]\n(组长)", "Day 1 – 2", "项目总体架构、PLL 四时钟树、按键消抖与五态安防状态机 FSM", "S01 – S04"),
        ("成员 2 [姓名]",          "Day 3 – 5", "蜂鸣器 PWM、6 位数码管、8×8 WS2812B 雷达、VGA 720p 与工业 HUD", "S05 – S07 · p3"),
        ("成员 3 [姓名]",          "Day 6 – 8", "OV5640 采集与竖纹攻坚、SDRAM 乒乓仲裁、异步 FIFO 与定格抓拍", "S08 – S10"),
        ("成员 4 [姓名]",          "Day 9",     "真二维 M9K 行缓存、6 合 1 抗光照 ISP（含锐化、形态学腐蚀膨胀）", "S11 – S13 · p1"),
        ("成员 5 [姓名]",          "Day 10 综合", "8×8 入侵引擎、时序签核、ModelSim、Flash 固化、PC 看板与总结", "S14 – S17 · p2"),
    ]
    for r_idx, row in enumerate(rows, start=1):
        bg = C_BG if r_idx % 2 == 1 else C_STRIP
        for c_idx, val in enumerate(row):
            style_cell(
                tbl.cell(r_idx, c_idx), val,
                size=13,
                bold=(c_idx in (0, 1)),
                color=C_PRIMARY if c_idx == 1 else C_BODY,
                fill=bg,
                align=PP_ALIGN.CENTER if c_idx in (0, 1, 3) else PP_ALIGN.LEFT
            )

    # -----------------------------------------------------------------------
    # S04 [Member 1 · Day 1-2]: System Architecture & Day 2 FSM
    # -----------------------------------------------------------------------
    s4 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s4, 0,
        "四时钟域分层架构与五态安防 FSM 实现 84/100/75/50 MHz 解耦",
        "RTL 源码：sys_top.v · key_sw_ctrl.v · sys_fsm_ctrl.v · pll_1.v（EP4CE6F17C8）",
        "4 / 17"
    )
    add_exhibit_layout(
        s4, os.path.join(ASSET_DIR, "acad_arch_fsm.png"),
        "核心设计要点",
        [
            ("四时钟解耦", "单 PLL 生成三路时钟，协同 84MHz 相机与 50MHz 主控。"),
            ("五态闭环", "独立 CALIB 态等 2 帧校准，杜绝半帧基准误报。"),
            ("防抖控场", "20ms 消抖按键与 6 拨码统一控制视图、布防与静音。"),
        ],
        bullet_size=15.5,
        callout_note="下接成员 2：Day 3–5 声光电外设与 VGA HUD"
    )

    # -----------------------------------------------------------------------
    # S05 [Member 2 · Day 3-4]: Buzzer, 7-Seg & WS2812B Spatial Radar
    # -----------------------------------------------------------------------
    s5 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s5, 1,
        "单总线 50Hz WS2812B 雷达联动蜂鸣器与数码管，构成声光电告警",
        "RTL 源码：beep_ctrl.v · seg_hex_driver.v · ws2812_radar.v（Worldsemi WS2812B V5）",
        "5 / 17"
    )
    add_exhibit_layout(
        s5, os.path.join(ASSET_DIR, "acad_periph_board.png"),
        "Day 3–4 外设落地亮点",
        [
            ("分级告警", "PWM 区分校准、警戒慢滴与双音警报（SW2静音）。"),
            ("双模点阵", "SW3 一键切换 8×8 热力雷达与 ✓/!/× 状态灯牌。"),
            ("限流稳电", "全通道限幅 ≤20%，避免 USB 压降干扰相机采集。"),
        ],
        bullet_size=15.5,
        callout_note="实测 50Hz 流畅刷新 · 数码管实时显 5-00-2"
    )

    # -----------------------------------------------------------------------
    # S06 [Member 2 · Day 5]: VGA 720p Timing & Industrial HUD Overlay
    # -----------------------------------------------------------------------
    s6 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s6, 1,
        "75 MHz 两级流水线 HUD 零额外 SDRAM 带宽叠加围栏与迷你雷达",
        "RTL 源码：vga_driver.v · vga_hud_osd.v；实测 clk_75m Fmax = 93.85 MHz（Slack +2.678 ns）",
        "6 / 17"
    )
    add_exhibit_layout(
        s6, os.path.join(ASSET_DIR, "acad_hud_zones.png"),
        "Day 5 显示与 HUD 升级",
        [
            ("零带宽开销", "75MHz 输出端实时叠层，完全不回写 SDRAM。"),
            ("两级流水提频", "1 块 M9K 字库 + 场消隐预寄存，提频至 93.85MHz。"),
            ("阻尼追踪框", "仅锁围栏内目标并经 1/4 指数平滑，框线稳不抖。"),
        ],
        bullet_size=15.5,
        callout_note="右下角 128×128 小雷达与板载点阵 1:1 对应"
    )

    # -----------------------------------------------------------------------
    # S07 [Member 2 · Live Evidence ①]: Embedded Video p3.mp4
    # -----------------------------------------------------------------------
    s7 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s7, 1,
        "实机验证：开发板 8×8 WS2812B 点阵与 VGA 迷你雷达 1:1 实时同步",
        "实机录屏：final_prj/视频效果/p3.mp4（1280×720，37.5 秒，AWC_C4MB 硬件直拍）",
        "7 / 17"
    )
    add_video_layout(
        s7, "p3.mp4 · 板卡多外设联动", "37.5 s",
        "视频观察重点",
        [
            ("0–15 s 布防", "点阵勾勒绿/黄围栏，数码管稳显 5-00-2。"),
            ("15–29 s 联动", "目标闯入禁区，点阵亮起红黄热力斑并告警。"),
            ("29–37 s 同步", "板载 8×8 点阵与屏幕右下小雷达逐格对应。"),
        ],
        callout_note="下接成员 3：Day 6–8 相机采集与 SDRAM 缓存"
    )

    # -----------------------------------------------------------------------
    # S08 [Member 3 · Day 6]: OV5640 Acquisition & Vertical Stripe Root-Cause Fix
    # -----------------------------------------------------------------------
    s8 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s8, 2,
        "软复位后补齐 10 ms 等待与 50 Hz 防闪烁，彻底根除实机绿黄竖纹",
        "RTL 源码：cfg_ctrl.v · iic_intf.v · cmos_capture.v（OmniVision OV5640 Rev.2.03）",
        "8 / 17"
    )
    add_exhibit_layout(
        s8, os.path.join(ASSET_DIR, "acad_ov5640_fix.png"),
        "Day 6 采集与竖纹攻坚",
        [
            ("规范采集", "24MHz XCLK、254 寄存器配置，2 拍拼 RGB565。"),
            ("根因定位", "缺 5ms 复位等待致模拟列校准寄存器被丢弃。"),
            ("四重稳像", "10ms 延时 + 6 行 BLC + 50Hz 防闪烁 + 降增益。"),
        ],
        bullet_size=15.5,
        callout_note="根治竖纹后，后续边缘检测信噪比大幅提升"
    )

    # -----------------------------------------------------------------------
    # S09 [Member 3 · Day 7]: SDRAM Ping-Pong Buffer & Fair Arbitration
    # -----------------------------------------------------------------------
    s9 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s9, 2,
        "双 Bank 乒乓结合 last_flag 交替仲裁，保障 720p@60Hz 全帧无撕裂",
        "RTL 源码：sdram_top.v · sdram_ctrl.v；Intel Avalon-MM SDRAM IP（Fmax = 113.61 MHz）",
        "9 / 17"
    )
    add_exhibit_layout(
        s9, os.path.join(ASSET_DIR, "acad_sdram_pingpong.png"),
        "Day 7 帧缓存架构要点",
        [
            ("大容量底座", "单帧 720p 需 14.75 Mb，外挂 SDRAM 承接。"),
            ("读写平衡", "写满 512 突发、读 <600 触发，冲突交替优先。"),
            ("无撕裂乒乓", "Bank 01/10 读写分离，写完且读完才原子切换。"),
        ],
        bullet_size=15.5,
        callout_note="Avalon-MM waitrequest 自动兼容内部刷新"
    )

    # -----------------------------------------------------------------------
    # S10 [Member 3 · Day 8]: End-to-End CDC & Deadlock-Free Freeze Capture
    # -----------------------------------------------------------------------
    s10 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s10, 2,
        "异步双 FIFO 跨时钟隔离与 Bank 门控，实现无损通路与一键定格抓拍",
        "RTL 源码：wr_fifo.v · rd_fifo.v · sdram_ctrl.v；三工艺角全时序收敛（TNS = 0.000 ns）",
        "10 / 17"
    )
    add_exhibit_layout(
        s10, os.path.join(ASSET_DIR, "acad_cdc_freeze.png"),
        "Day 8 通路打通与拓展",
        [
            ("安全 CDC", "异步双 DCFIFO 隔离 84 → 100 → 75 MHz 时钟域。"),
            ("无死锁定格", "freeze_en 门控切换，复用丢帧防溢出。"),
            ("双模取证", "KEY4 手动定格展示 + SW4 报警自动定格抓拍。"),
        ],
        bullet_size=15.5,
        callout_note="下接成员 4：Day 9 六合一抗光照视觉算法"
    )

    # -----------------------------------------------------------------------
    # S11 [Member 4 · Day 9]: 6-in-1 Anti-Illumination ISP Pipeline
    # -----------------------------------------------------------------------
    s11 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s11, 3,
        "共享 1280px 真二维 M9K 行缓存，18 拍（0.21 μs）并行完成 6 种算法",
        "RTL 源码：img_process_top.v · line_buf_3x3.v · gauss_sharpen_3x3.v · sobel_gray_3x3.v · morph_3x3.v",
        "11 / 17"
    )
    add_exhibit_layout(
        s11, os.path.join(ASSET_DIR, "acad_isp_pipeline.png"),
        "Day 9 核心排坑与创新",
        [
            ("排坑修复", "重写真 2D 行缓存；修原 Sobel sum_y3 漏赋值。"),
            ("抗光照边缘", "灰度 Sobel 消直流光偏，阈值随帧均值自适应。"),
            ("拓展全落地", "0 额外 M9K 锐化 + 腐蚀膨胀，全链路 0% DSP。"),
        ],
        bullet_size=15.5,
        callout_note="全链路延迟仅 18 拍（0.21 μs），单拍满吞吐"
    )

    # -----------------------------------------------------------------------
    # S12 [Member 4 · Day 9 Results]: 6-Mode Live Monitor Collage
    # -----------------------------------------------------------------------
    s12 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s12, 3,
        "同场景实拍对比：自适应二值与形态学开运算彻底滤除散噪并连实轮廓",
        "实拍截图提取自 final_prj/视频效果/p1.mp4（同一场景 1280×720 逐模式硬件实时输出）",
        "12 / 17"
    )
    add_exhibit_layout(
        s12, os.path.join(ASSET_DIR, "acad_6isp_collage.png"),
        "6 模式实测效果解读",
        [
            ("模式 2 锐化", "拉普拉斯增强后罐身“芬达”字迹明显锐利。"),
            ("模式 3 二值", "中心 512×512 均值右移 18 位，无除法稳健分割。"),
            ("模式 4→5", "连通腐蚀清散噪，3×3 膨胀连实目标完整轮廓。"),
        ],
        bullet_size=15.5,
        callout_note="干净的 MORPH 特征流直接赋能下游入侵检测"
    )

    # -----------------------------------------------------------------------
    # S13 [Member 4 · Live Evidence ②]: Embedded Video p1.mp4
    # -----------------------------------------------------------------------
    s13 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s13, 3,
        "帧头 sop 原子切换 6 种算法视图，全分辨率零花屏且后台检测不中断",
        "实机录屏：final_prj/视频效果/p1.mp4（1280×720，46.0 秒，KEY2 循环切换 0~5 视图）",
        "13 / 17"
    )
    add_video_layout(
        s13, "p1.mp4 · 6 合 1 ISP 视图切换", "46.0 s",
        "视频观察重点",
        [
            ("原子无撕裂", "KEY2 切换对齐帧头 sop，6 视图切换零花屏。"),
            ("亮度自跟踪", "顶部 LUMA 随环境光实时更新并驱动阈值。"),
            ("前后端解耦", "前台任意切换视图，后台检测流始终全速运行。"),
        ],
        callout_note="下接成员 5：Day 10 智能入侵引擎与验证总结"
    )

    # -----------------------------------------------------------------------
    # S14 [Member 5 · Day 10]: 8x8 Grid Intrusion Engine
    # -----------------------------------------------------------------------
    s14 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s14, 4,
        "单块 M9K 网格差分结合施密特迟滞与灯光自愈，实现室内环境零误报",
        "RTL 源码：grid_intrusion_detector.v（cmos_pclk Fmax = 91.29 MHz，仅占 1 块 M9K）",
        "14 / 17"
    )
    add_exhibit_layout(
        s14, os.path.join(ASSET_DIR, "acad_intrusion_engine.png"),
        "Day 10 智能决策引擎",
        [
            ("单 M9K 压缩", "64 格背景与分值打包入 1 块 M9K，省 ~800 LE。"),
            ("施密特防抖", "命中 +2 / 回落 -1，持续 ≥3 帧点亮消单帧噪。"),
            ("两级光自愈", "≥44 格突变 0.13s 重收敛 + 空闲 1Hz 慢跟踪。"),
        ],
        bullet_size=15.5,
        callout_note="ModelSim +70 亮度突增 + 噪点实测：0 误报"
    )

    # -----------------------------------------------------------------------
    # S15 [Member 5 · Live Evidence ③]: Embedded Video p2.mp4
    # -----------------------------------------------------------------------
    s15 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s15, 4,
        "空场校准至核心禁区报警实机响应约 0.28 秒，撤离后半秒内自动复归",
        "实机录屏：final_prj/视频效果/p2.mp4（1280×720，65.9 秒，空场布防 → 警戒 → 报警闭环）",
        "15 / 17"
    )
    add_video_layout(
        s15, "p2.mp4 · 分级电子围栏闭环", "65.9 s",
        "视频观察重点",
        [
            ("0–30 s 布防", "KEY3 一键空场学习，ST:ARMED 黑底零误报。"),
            ("30–55 s 警戒", "进黄框切 WARN，平滑追踪框与准星锁定。"),
            ("55–66 s 报警", "入红框 0.28s 触发快闪、计数 +1 与自动复归。"),
        ],
        callout_note="全程免手动调灯，实机闭环稳定可复现"
    )

    # -----------------------------------------------------------------------
    # S16 [Member 5 · Day 10 Results]: Quartus Sign-off, Verification & PC Bonus
    # -----------------------------------------------------------------------
    s16 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s16, 4,
        "EP4CE6 实现 92% LE、0% DSP、四域全角零违例，并拓展 PC 监控看板",
        "实测数据：smart_vision_guard.fit.summary & sta.rpt（Quartus 18.1）；dashboard.py",
        "16 / 17"
    )
    add_exhibit_layout(
        s16, os.path.join(ASSET_DIR, "acad_perf_chart.png"),
        "工程验证与加分拓展",
        [
            ("时序签核", "M9K 迁移使 LE 97%→92%，四域全正 Slack。"),
            ("仿真固化", "ModelSim 7 项全过，已固化 EPCS16 插电自启。"),
            ("PC 看板", "复用 Type-C CP2102，零依赖 Python 同步雷达日志。"),
        ],
        bullet_size=15.5,
        callout_note="详见 Appendix A（三工艺角）与 Appendix B"
    )

    # -----------------------------------------------------------------------
    # S17 [Member 5 · Conclusions & Reflections]: Dark Navy Sandwich Closing!
    # STAYS ON SCREEN DURING Q&A (No empty "Thank You" slide per academic-pptx-skill)
    # -----------------------------------------------------------------------
    s17 = prs.slides.add_slide(BLANK)
    set_slide_bg(s17, C_PRIMARY)
    add_text(s17, 0.55, 0.28, 8.90, 0.42, "结论、实训心得与展望（Conclusions & Reflections）",
             size=19, bold=True, color=C_SUB_LIGHT)
    add_rect(s17, 0.55, 0.74, 8.90, 0.035, fill=C_ACCENT)

    takeaways = [
        ("1. 全课贯通落地：", "串联 Day 1–10 全模块，在单颗 EP4CE6（0% DSP、TNS = 0）实现 720p 视觉预警闭环。"),
        ("2. 攻克真实痛点：", "依次解决 OV5640 竖纹、2D 行缓存缺陷、室内灯光突变误报与追踪框抖动四大难题。"),
        ("3. 核心实训收获：", "建立硬件并行流水线思维、STA 时序签核意识，以及按清晰接口五人协同的工程规范。"),
        ("4. 局限与后续展望：", "强镜面反光与遮挡仍会影响纯边缘特征；未来可融合帧间光流或轻量化目标分类。"),
    ]
    tb = s17.shapes.add_textbox(Inches(0.55), Inches(0.92), Inches(8.90), Inches(3.55))
    tf = tb.text_frame
    tf.word_wrap = True
    for i, (lead, body) in enumerate(takeaways):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.space_after = Pt(12)
        p.line_spacing = 1.22
        r1 = p.add_run()
        r1.text = lead
        r1.font.name = FONT_FACE
        r1.font.size = Pt(17.5)
        r1.font.bold = True
        r1.font.color.rgb = C_WHITE
        r2 = p.add_run()
        r2.text = body
        r2.font.name = FONT_FACE
        r2.font.size = Pt(17.5)
        r2.font.color.rgb = RGBColor(0xE6, 0xF0, 0xFA)

    add_rect(s17, 0.55, 4.70, 8.90, 0.018, fill=C_ACCENT)
    add_text(
        s17, 0.55, 4.82, 6.60, 0.54,
        "成都理工大学 × 海云智消「信号处理算法综合实践」  ·  SmartVision Guard 小组\n"
        "代码与文档：FPGA-RealTime-Vision-For_Class / final_prj",
        size=12.5, color=C_SUB_LIGHT, line_spacing=1.25
    )
    add_text(
        s17, 7.20, 4.90, 2.25, 0.40,
        "欢迎各位评委提问指正",
        size=15, bold=True, color=C_WHITE, align=PP_ALIGN.RIGHT, valign=MSO_ANCHOR.MIDDLE
    )

    # -----------------------------------------------------------------------
    # S18: References Slide (Mandatory per academic-pptx-skill)
    # -----------------------------------------------------------------------
    s18 = prs.slides.add_slide(BLANK)
    add_content_chrome(
        s18, -1,
        "参考文献与技术资料（References）",
        "SmartVision Guard 结课答辩参考文献清单（IEEE / 技术手册规范）",
        "Ref"
    )
    refs = [
        "[1] Intel Corporation, Cyclone IV Device Handbook (Vol. 1–3) & Quartus Prime 18.1 Timing Analyzer User Guide, San Jose, CA, USA, 2018.",
        "[2] OmniVision Technologies, Inc., OV5640 5-Megapixel (2592×1944) Color CMOS QSXGA Image Sensor Datasheet (Rev. 2.03) & SCCB Functional Specification.",
        "[3] Micron Technology, Inc., 256Mb: ×16 Synchronous DRAM (4 Bank × 8192 × 512 × 16-bit) Architecture and Timing Datasheet.",
        "[4] Worldsemi Co., Limited, WS2812B Intelligent Control LED Integrated Light Source Datasheet (Rev. V5), Timing & Reset Specification.",
        "[5] R. C. Gonzalez and R. E. Woods, Digital Image Processing, 4th ed. New York, NY, USA: Pearson, 2018. (Sobel gradient, Laplacian sharpening & 3×3 morphology).",
        "[6] 重庆海云智消科技有限公司, 《AWC_C4 DVK 开发板用户手册》及《成都理工大学-信号处理算法综合实践项目式培养方案》, 2026.",
    ]
    tb = s18.shapes.add_textbox(Inches(0.50), Inches(1.12), Inches(9.00), Inches(3.90))
    tf = tb.text_frame
    tf.word_wrap = True
    for i, ref in enumerate(refs):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.space_after = Pt(8)
        p.line_spacing = 1.20
        r = p.add_run()
        r.text = ref
        r.font.name = FONT_FACE
        r.font.size = Pt(12.5)
        r.font.color.rgb = C_BODY

    # -----------------------------------------------------------------------
    # S19: Appendix A — CDC & Multi-Corner STA Sign-off Detail (Pre-built Q&A)
    # -----------------------------------------------------------------------
    s19 = prs.slides.add_slide(BLANK)
    set_slide_bg(s19, C_BG)
    add_text(s19, 0.50, 0.16, 9.00, 0.28, "Appendix A — 跨时钟域（CDC）与三工艺角静态时序签核明细",
             size=12.5, italic=True, color=C_MUTED)
    add_text(s19, 0.50, 0.46, 9.00, 0.52,
             "四时钟域在 Slow 85°C / Slow 0°C / Fast 0°C 全角实现零建立与零保持违例",
             size=18.5, bold=True, color=C_PRIMARY, valign=MSO_ANCHOR.MIDDLE)
    add_rect(s19, 0.50, 1.02, 9.00, 0.018, fill=C_RULE)

    t1 = s19.shapes.add_table(5, 6, Inches(0.50), Inches(1.22), Inches(9.00), Inches(2.68)).table
    w_cols = [1.45, 0.98, 1.32, 1.18, 1.12, 2.95]
    for idx, cw in enumerate(w_cols):
        t1.columns[idx].width = Inches(cw)
    h1 = ["时钟域", "目标频率", "Slow 85°C Fmax", "Setup Slack", "Hold Slack", "跨时钟域（CDC）与核心负载"]
    for c, h in enumerate(h1):
        style_cell(t1.cell(0, c), h, size=12, bold=True, color=C_WHITE, fill=C_PRIMARY, align=PP_ALIGN.CENTER)

    d1 = [
        ("sys_clk",   "50 MHz",  "75.88 MHz",  "+6.821 ns", "+0.452 ns", "主控 FSM / 外设；翻转同步器收发帧事件"),
        ("clk_75m",   "75 MHz",  "93.85 MHz",  "+2.678 ns", "+0.452 ns", "VGA + 2 级 HUD；rd_fifo + 场消隐锁存"),
        ("cmos_pclk", "84 MHz",  "91.29 MHz",  "+0.951 ns", "+0.433 ns", "采集/6合1 ISP/8×8 引擎；wr_fifo 异步出队"),
        ("clk_100m",  "100 MHz", "113.61 MHz", "+1.198 ns", "+0.452 ns", "SDRAM 乒乓仲裁；freeze_en 两级打拍门控"),
    ]
    for r_i, row in enumerate(d1, 1):
        bg = C_BG if r_i % 2 == 1 else C_STRIP
        for c_i, val in enumerate(row):
            style_cell(t1.cell(r_i, c_i), val, size=12, bold=(c_i in (0, 2, 3)),
                       color=C_PRIMARY if c_i in (0, 3) else C_BODY, fill=bg,
                       align=PP_ALIGN.LEFT if c_i == 5 else PP_ALIGN.CENTER)

    add_rect(s19, 0.50, 4.10, 9.00, 0.96, fill=C_CALLOUT, line=C_ACCENT, line_pt=1.0, rounded=True)
    add_text(
        s19, 0.65, 4.14, 8.70, 0.88,
        "• 多工艺角签核：Slow 0°C 最小 Setup +1.674 ns，Fast 0°C 最小 Hold +0.101 ns，全角 TNS = 0.000 ns。\n"
        "• 端到端与固化：ModelSim（tb_smart_vision_guard.v）7 项测试全过，已烧录 EPCS16（.jic）实现自启动。",
        size=11.5, color=C_PRIMARY, valign=MSO_ANCHOR.MIDDLE, line_spacing=1.26
    )
    add_text(s19, 0.50, 5.25, 7.95, 0.28, "数据来源：final_prj/prj/output_files/smart_vision_guard.sta.summary & smart_vision_guard.sta.rpt",
             size=10.5, color=C_MUTED, valign=MSO_ANCHOR.MIDDLE)
    add_text(s19, 8.50, 5.25, 1.00, 0.28, "App A", size=10.5, bold=True, color=C_MUTED, align=PP_ALIGN.RIGHT, valign=MSO_ANCHOR.MIDDLE)

    # -----------------------------------------------------------------------
    # S20: Appendix B — On-Board Controls & Demo Quick Reference (Pre-built Q&A)
    # -----------------------------------------------------------------------
    s20 = prs.slides.add_slide(BLANK)
    set_slide_bg(s20, C_BG)
    add_text(s20, 0.50, 0.16, 9.00, 0.28, "Appendix B — 开发板上板实操与演示控制速查表",
             size=12.5, italic=True, color=C_MUTED)
    add_text(s20, 0.50, 0.46, 9.00, 0.52,
             "5 独立按键与 6 滑动开关覆盖全部视图切换、布防校准与现场演示需求",
             size=19, bold=True, color=C_PRIMARY, valign=MSO_ANCHOR.MIDDLE)
    add_rect(s20, 0.50, 1.02, 9.00, 0.018, fill=C_RULE)

    # Left table: Keys
    t_k = s20.shapes.add_table(6, 2, Inches(0.50), Inches(1.20), Inches(4.30), Inches(3.15)).table
    t_k.columns[0].width = Inches(1.15)
    t_k.columns[1].width = Inches(3.15)
    style_cell(t_k.cell(0, 0), "按键 / 引脚", 12, True, C_WHITE, C_PRIMARY, PP_ALIGN.CENTER)
    style_cell(t_k.cell(0, 1), "功能说明（低有效 · 20ms 消抖）", 12, True, C_WHITE, C_PRIMARY, PP_ALIGN.LEFT)
    k_rows = [
        ("KEY1 (E15)", "全系统异步复位"),
        ("KEY2 (E16)", "循环切换 6 视图：RAW→GRAY→SHARP→BIN→SOBEL→MORPH"),
        ("KEY3 (M15)", "一键空场学习并布防；布防中再按撤防/消警"),
        ("KEY4 (M16)", "一键定格抓拍 / 恢复实时（FREEZE）"),
        ("KEY5 (F8)",  "切换 4 档灵敏度（S:1~S:4，默认 S:2）"),
    ]
    for r_i, (k, fn) in enumerate(k_rows, 1):
        bg = C_BG if r_i % 2 == 1 else C_STRIP
        style_cell(t_k.cell(r_i, 0), k, 11.5, True, C_PRIMARY, bg, PP_ALIGN.CENTER)
        style_cell(t_k.cell(r_i, 1), fn, 11.5, False, C_BODY, bg, PP_ALIGN.LEFT)

    # Right table: Switches
    t_s = s20.shapes.add_table(7, 3, Inches(5.00), Inches(1.20), Inches(4.50), Inches(3.15)).table
    t_s.columns[0].width = Inches(1.08)
    t_s.columns[1].width = Inches(1.74)
    t_s.columns[2].width = Inches(1.68)
    style_cell(t_s.cell(0, 0), "开关", 12, True, C_WHITE, C_PRIMARY, PP_ALIGN.CENTER)
    style_cell(t_s.cell(0, 1), "拨上 = 0（默认）", 12, True, C_WHITE, C_PRIMARY, PP_ALIGN.CENTER)
    style_cell(t_s.cell(0, 2), "拨下 = 1", 12, True, C_WHITE, C_PRIMARY, PP_ALIGN.CENTER)
    s_rows = [
        ("SW1 (M9)",  "开启 VGA HUD 叠层", "纯净算法画面"),
        ("SW2 (N12)", "开启蜂鸣器告警",     "蜂鸣器静音"),
        ("SW3 (N9)",  "8×8 空间态势雷达",  "绿✓/黄!/红×灯牌"),
        ("SW4 (P14)", "报警保持实时视频",   "报警自动定格抓拍"),
        ("SW5 (P11)", "标准禁区（4×4）",    "紧凑禁区（2×2）"),
        ("SW6 (P6)",  "二值化正极性",       "二值化反极性"),
    ]
    for r_i, (sw, up, dn) in enumerate(s_rows, 1):
        bg = C_BG if r_i % 2 == 1 else C_STRIP
        style_cell(t_s.cell(r_i, 0), sw, 11.5, True, C_PRIMARY, bg, PP_ALIGN.CENTER)
        style_cell(t_s.cell(r_i, 1), up, 11.5, False, C_BODY, bg, PP_ALIGN.LEFT)
        style_cell(t_s.cell(r_i, 2), dn, 11.5, False, C_BODY, bg, PP_ALIGN.LEFT)

    add_rect(s20, 0.50, 4.54, 9.00, 0.54, fill=C_STRIP, line=C_RULE, line_pt=0.8, rounded=True)
    add_text(
        s20, 0.65, 4.58, 8.70, 0.46,
        "板载指示：6 位数码管 [模式 0-5]-[报警次数 00-99]-[灵敏度 1-4]；LED0 布防心跳 / LED1 已校准 / LED2 警戒 / LED3 报警。",
        size=12, bold=True, color=C_PRIMARY, valign=MSO_ANCHOR.MIDDLE
    )
    add_text(s20, 0.50, 5.25, 7.95, 0.28, "参考：final_prj/README.md 与 AWC_C4MB 原理图引脚定义", size=10.5, color=C_MUTED, valign=MSO_ANCHOR.MIDDLE)
    add_text(s20, 8.50, 5.25, 1.00, 0.28, "App B", size=10.5, bold=True, color=C_MUTED, align=PP_ALIGN.RIGHT, valign=MSO_ANCHOR.MIDDLE)

    out_pptx = os.path.join(OUT_DIR, "SmartVision_Guard_结课答辩PPT.pptx")
    prs.save(out_pptx)
    print(f"ACADEMIC_PPTX_SAVED: {out_pptx} ({len(prs.slides)} slides)")


if __name__ == "__main__":
    build_academic_exhibits()
    build_deck()

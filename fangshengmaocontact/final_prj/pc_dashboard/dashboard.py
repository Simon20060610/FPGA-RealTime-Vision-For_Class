#!/usr/bin/env python3
"""
SmartVision Guard — Real-Time FPGA Security & Spatial Radar PC Dashboard (P1 Bonus)
  - Connects directly to AWC_C4MB onboard CP2102 USB-UART (115200 8N1) via Type-C cable
  - Zero external dependencies required on Windows (uses pyserial if installed, else native Win32 API)
  - Includes built-in --demo mode for offline UI preview
  - Parses FPGA telemetry packets:
      $SVG,M<0-5>,S<0-4>,L<1-4>,F<0-1>,C<00-99>,B<00-FF>,G<32-hex>*
"""

import argparse
import ctypes
import datetime
import math
import queue
import re
import sys
import threading
import time
import tkinter as tk
from tkinter import ttk

MODES = ["RAW RGB", "GRAYSCALE", "SHARPEN", "ADAPT BIN", "GRAY SOBEL", "MORPH OPEN"]
STATES = ["DISARM", "CALIB", "ARMED", "WARN", "ALARM"]
STATE_COLORS = ["#3b82f6", "#c084fc", "#22c55e", "#facc15", "#ef4444"]


# ---------------------------------------------------------------------------
# Zero-Dependency Serial Reader (pyserial OR native Windows Win32 COM API)
# ---------------------------------------------------------------------------
def list_com_ports():
    try:
        import serial.tools.list_ports  # type: ignore
        return [p.device for p in serial.tools.list_ports.comports()]
    except Exception:
        pass

    ports = []
    if sys.platform == "win32":
        import winreg
        try:
            key = winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"HARDWARE\DEVICEMAP\SERIALCOMM")
            i = 0
            while True:
                try:
                    _, val, _ = winreg.EnumValue(key, i)
                    ports.append(val)
                    i += 1
                except OSError:
                    break
            winreg.CloseKey(key)
        except OSError:
            pass
    return sorted(ports)


class Win32Serial:
    """Minimal native Win32 115200 8N1 serial reader (no pyserial required)."""

    class DCB(ctypes.Structure):
        _fields_ = [
            ("DCBlength", ctypes.c_uint32),
            ("BaudRate", ctypes.c_uint32),
            ("flags", ctypes.c_uint32),
            ("wReserved", ctypes.c_uint16),
            ("XonLim", ctypes.c_uint16),
            ("XoffLim", ctypes.c_uint16),
            ("ByteSize", ctypes.c_uint8),
            ("Parity", ctypes.c_uint8),
            ("StopBits", ctypes.c_uint8),
            ("XonChar", ctypes.c_char),
            ("XoffChar", ctypes.c_char),
            ("ErrorChar", ctypes.c_char),
            ("EofChar", ctypes.c_char),
            ("EvtChar", ctypes.c_char),
            ("wReserved1", ctypes.c_uint16),
        ]

    class COMMTIMEOUTS(ctypes.Structure):
        _fields_ = [
            ("ReadIntervalTimeout", ctypes.c_uint32),
            ("ReadTotalTimeoutMultiplier", ctypes.c_uint32),
            ("ReadTotalTimeoutConstant", ctypes.c_uint32),
            ("WriteTotalTimeoutMultiplier", ctypes.c_uint32),
            ("WriteTotalTimeoutConstant", ctypes.c_uint32),
        ]

    def __init__(self, port: str, baud: int = 115200):
        self.k32 = ctypes.windll.kernel32
        dev = f"\\\\.\\{port}"
        GENERIC_READ = 0x80000000
        OPEN_EXISTING = 3
        self.h = self.k32.CreateFileW(dev, GENERIC_READ, 0, None, OPEN_EXISTING, 0, None)
        if self.h in (-1, 0, ctypes.c_void_p(-1).value):
            raise OSError(f"Cannot open {port} (check driver or close other serial monitor)")

        dcb = self.DCB()
        dcb.DCBlength = ctypes.sizeof(self.DCB)
        if not self.k32.GetCommState(self.h, ctypes.byref(dcb)):
            self.close()
            raise OSError("GetCommState failed")
        dcb.BaudRate = baud
        dcb.ByteSize = 8
        dcb.Parity = 0
        dcb.StopBits = 0
        dcb.flags = 0x0001  # fBinary = 1
        if not self.k32.SetCommState(self.h, ctypes.byref(dcb)):
            self.close()
            raise OSError("SetCommState failed")

        to = self.COMMTIMEOUTS(50, 0, 100, 0, 0)
        self.k32.SetCommTimeouts(self.h, ctypes.byref(to))
        self.buf = b""

    def readline(self) -> bytes:
        chunk = ctypes.create_string_buffer(256)
        nread = ctypes.c_uint32(0)
        while b"\n" not in self.buf:
            ok = self.k32.ReadFile(self.h, chunk, 256, ctypes.byref(nread), None)
            if not ok:
                raise OSError("ReadFile failed")
            if nread.value == 0:
                return b""
            self.buf += chunk.raw[: nread.value]
        line, self.buf = self.buf.split(b"\n", 1)
        return line + b"\n"

    def close(self):
        if getattr(self, "h", None):
            self.k32.CloseHandle(self.h)
            self.h = None


def open_serial_port(port: str, baud: int = 115200):
    try:
        import serial  # type: ignore
        return serial.Serial(port, baud, timeout=0.2)
    except Exception:
        if sys.platform == "win32":
            return Win32Serial(port, baud)
        raise RuntimeError("Please install pyserial: pip install pyserial")


PACKET_RE = re.compile(
    r"\$SVG,M(\d),S(\d),L(\d),F(\d),C(\d{2}),B([0-9A-Fa-f]{2}),G([0-9A-Fa-f]{32})\*"
)


def parse_packet(line: str):
    m = PACKET_RE.search(line)
    if not m:
        return None
    mode = int(m.group(1))
    state = int(m.group(2))
    sens = int(m.group(3))
    freeze = int(m.group(4))
    alm_cnt = int(m.group(5))
    luma = int(m.group(6), 16)
    ghex = m.group(7)
    # 32 hex chars -> 64 cells * 2-bit (nibble i = {cell[2i+1], cell[2i]})
    grid = [0] * 64
    for i, ch in enumerate(ghex):
        nib = int(ch, 16)
        grid[2 * i] = nib & 0x3
        grid[2 * i + 1] = (nib >> 2) & 0x3
    return {
        "mode": min(mode, 5),
        "state": min(state, 4),
        "sens": sens,
        "freeze": freeze,
        "alm_cnt": alm_cnt,
        "luma": luma,
        "grid": grid,
    }


# ---------------------------------------------------------------------------
# Industrial Dark-Theme Dashboard GUI
# ---------------------------------------------------------------------------
class DashboardApp:
    def __init__(self, root: tk.Tk, init_port: str = "", demo_mode: bool = False):
        self.root = root
        self.root.title("SmartVision Guard — FPGA 实时视觉监控与态势雷达看板")
        self.root.geometry("920x600")
        self.root.configure(bg="#0f172a")

        self.data_q: queue.Queue = queue.Queue()
        self.stop_evt = threading.Event()
        self.worker = None
        self.last_state = -1
        self.pkt_count = 0

        self._build_ui()
        self._refresh_ports(select=init_port)

        if demo_mode:
            self._start_demo()
        elif init_port:
            self._connect_serial()

        self.root.protocol("WM_DELETE_WINDOW", self._on_close)
        self._poll_queue()

    def _build_ui(self):
        # Top control bar
        top = tk.Frame(self.root, bg="#1e293b", pady=8, padx=12)
        top.pack(fill="x")

        tk.Label(
            top, text="SmartVision Guard", font=("Segoe UI", 14, "bold"),
            fg="#38bdf8", bg="#1e293b"
        ).pack(side="left", padx=(0, 16))

        tk.Label(top, text="串口:", fg="#cbd5e1", bg="#1e293b", font=("Segoe UI", 10)).pack(side="left")
        self.port_var = tk.StringVar()
        self.port_combo = ttk.Combobox(top, textvariable=self.port_var, width=10, state="readonly")
        self.port_combo.pack(side="left", padx=6)

        tk.Button(top, text="刷新", command=self._refresh_ports, bg="#334155", fg="white", relief="flat", padx=8).pack(side="left", padx=3)
        self.btn_conn = tk.Button(top, text="连接 FPGA", command=self._toggle_connect, bg="#0284c7", fg="white", relief="flat", padx=10)
        self.btn_conn.pack(side="left", padx=4)
        self.btn_demo = tk.Button(top, text="模拟演示", command=self._start_demo, bg="#475569", fg="white", relief="flat", padx=10)
        self.btn_demo.pack(side="left", padx=4)

        self.lbl_conn = tk.Label(top, text="未连接", fg="#94a3b8", bg="#1e293b", font=("Segoe UI", 10))
        self.lbl_conn.pack(side="right")

        # Main body: Left 8x8 Radar + Right Telemetry & Event Log
        body = tk.Frame(self.root, bg="#0f172a", padx=14, pady=12)
        body.pack(fill="both", expand=True)

        # Left column: 8x8 Spatial Radar
        left = tk.Frame(body, bg="#1e293b", padx=14, pady=12)
        left.pack(side="left", fill="y", padx=(0, 12))

        tk.Label(
            left, text="8×8 空间态势实时雷达 (同步板载 WS2812B)",
            fg="#e2e8f0", bg="#1e293b", font=("Segoe UI", 11, "bold")
        ).pack(anchor="w", pady=(0, 8))

        self.radar_canvas = tk.Canvas(left, width=360, height=360, bg="#020617", highlightthickness=1, highlightbackground="#334155")
        self.radar_canvas.pack()

        self.cells = []
        cell_sz = 42
        pad = 12
        for r in range(8):
            for c in range(8):
                x0 = pad + c * cell_sz
                y0 = pad + r * cell_sz
                rect = self.radar_canvas.create_rectangle(
                    x0 + 2, y0 + 2, x0 + cell_sz - 2, y0 + cell_sz - 2,
                    fill="#0f172a", outline="#334155", width=1
                )
                self.cells.append(rect)

        # Legend
        leg = tk.Frame(left, bg="#1e293b", pady=10)
        leg.pack(fill="x")
        for color, txt in [("#ef4444", "核心禁区入侵"), ("#facc15", "外围警戒"), ("#06b6d4", "外围移动"), ("#14532d", "核心安全区")]:
            tk.Label(leg, bg=color, width=2).pack(side="left", padx=(6, 2))
            tk.Label(leg, text=txt, fg="#cbd5e1", bg="#1e293b", font=("Segoe UI", 9)).pack(side="left", padx=(0, 6))

        # Right column: KPI cards + Luma Bar + Event Log
        right = tk.Frame(body, bg="#0f172a")
        right.pack(side="left", fill="both", expand=True)

        cards = tk.Frame(right, bg="#0f172a")
        cards.pack(fill="x")
        self.var_state = tk.StringVar(value="DISARM")
        self.var_mode = tk.StringVar(value="RAW RGB")
        self.var_alm = tk.StringVar(value="00")
        self.var_sens = tk.StringVar(value="2")
        self.var_frz = tk.StringVar(value="LIVE")
        self.var_luma = tk.StringVar(value="128")

        self.lbl_state_val = self._make_card(cards, "系统状态", self.var_state, "#3b82f6", 0, 0)
        self._make_card(cards, "ISP 算法视图", self.var_mode, "#38bdf8", 0, 1)
        self._make_card(cards, "累计入侵报警", self.var_alm, "#f87171", 0, 2)
        self._make_card(cards, "抗光照灵敏度", self.var_sens, "#facc15", 1, 0)
        self._make_card(cards, "画面采集状态", self.var_frz, "#22c55e", 1, 1)
        self._make_card(cards, "环境平均亮度", self.var_luma, "#cbd5e1", 1, 2)

        for col in range(3):
            cards.grid_columnconfigure(col, weight=1)

        # Event Log
        log_frame = tk.Frame(right, bg="#1e293b", padx=10, pady=10)
        log_frame.pack(fill="both", expand=True, pady=(12, 0))

        hdr = tk.Frame(log_frame, bg="#1e293b")
        hdr.pack(fill="x", pady=(0, 6))
        tk.Label(hdr, text="实时安防事件日志", fg="#e2e8f0", bg="#1e293b", font=("Segoe UI", 11, "bold")).pack(side="left")
        tk.Button(hdr, text="清空日志", command=self._clear_log, bg="#334155", fg="white", relief="flat", padx=8).pack(side="right")

        self.log_text = tk.Text(log_frame, bg="#020617", fg="#cbd5e1", font=("Consolas", 10), relief="flat", state="disabled")
        self.log_text.pack(fill="both", expand=True)

    def _make_card(self, parent, title, var, color, r, c):
        f = tk.Frame(parent, bg="#1e293b", padx=12, pady=10)
        f.grid(row=r, column=c, sticky="nsew", padx=4, pady=4)
        tk.Label(f, text=title, fg="#94a3b8", bg="#1e293b", font=("Segoe UI", 9)).pack(anchor="w")
        lbl = tk.Label(f, textvariable=var, fg=color, bg="#1e293b", font=("Segoe UI", 16, "bold"))
        lbl.pack(anchor="w", pady=(4, 0))
        return lbl

    def _log(self, msg: str):
        ts = datetime.datetime.now().strftime("%H:%M:%S")
        self.log_text.configure(state="normal")
        self.log_text.insert("end", f"[{ts}] {msg}\n")
        self.log_text.see("end")
        self.log_text.configure(state="disabled")

    def _clear_log(self):
        self.log_text.configure(state="normal")
        self.log_text.delete("1.0", "end")
        self.log_text.configure(state="disabled")

    def _refresh_ports(self, select: str = ""):
        ports = list_com_ports()
        self.port_combo["values"] = ports
        if select and select in ports:
            self.port_var.set(select)
        elif ports:
            self.port_var.set(ports[0])

    def _stop_worker(self):
        self.stop_evt.set()
        if self.worker and self.worker.is_alive():
            self.worker.join(timeout=0.5)
        self.worker = None
        self.stop_evt.clear()

    def _toggle_connect(self):
        if self.worker and self.worker.is_alive():
            self._stop_worker()
            self.btn_conn.configure(text="连接 FPGA", bg="#0284c7")
            self.lbl_conn.configure(text="已断开", fg="#94a3b8")
            self._log("已断开串口连接")
        else:
            self._connect_serial()

    def _connect_serial(self):
        port = self.port_var.get().strip()
        if not port:
            self._log("未检测到可用 COM 口，请检查 Type-C 线与 CP210x 驱动")
            return
        self._stop_worker()

        def reader():
            ser = None
            try:
                ser = open_serial_port(port, 115200)
                self.data_q.put(("status", f"已连接 {port} @ 115200"))
                while not self.stop_evt.is_set():
                    raw = ser.readline()
                    if not raw:
                        continue
                    pkt = parse_packet(raw.decode("ascii", errors="ignore"))
                    if pkt:
                        self.data_q.put(("pkt", pkt))
            except Exception as exc:
                self.data_q.put(("err", str(exc)))
            finally:
                if ser:
                    try:
                        ser.close()
                    except Exception:
                        pass

        self.worker = threading.Thread(target=reader, daemon=True)
        self.worker.start()
        self.btn_conn.configure(text="断开", bg="#dc2626")

    def _start_demo(self):
        self._stop_worker()
        self.btn_conn.configure(text="停止演示", bg="#dc2626")
        self.lbl_conn.configure(text="模拟演示中 (无需硬件)", fg="#38bdf8")
        self._log("启动离线演示模式 — 模拟目标从外围进入核心消防通道禁区")

        def demo_loop():
            step = 0
            alm = 0
            while not self.stop_evt.is_set():
                grid = [0] * 64
                angle = step * 0.25
                cx = int(round(3.5 + 2.6 * math.cos(angle)))
                cy = int(round(3.5 + 2.6 * math.sin(angle * 0.7)))
                in_core = 2 <= cx <= 5 and 2 <= cy <= 5
                in_warn = (1 <= cx <= 6 and 1 <= cy <= 6) and not in_core
                for dr in (-1, 0):
                    for dc in (-1, 0):
                        r, c = max(0, min(7, cy + dr)), max(0, min(7, cx + dc))
                        if 2 <= r <= 5 and 2 <= c <= 5:
                            grid[r * 8 + c] = 3
                        elif 1 <= r <= 6 and 1 <= c <= 6:
                            grid[r * 8 + c] = 2
                        else:
                            grid[r * 8 + c] = 1
                state = 4 if in_core else (3 if in_warn else 2)
                if state == 4 and step % 15 == 0:
                    alm = (alm + 1) % 100
                pkt = {
                    "mode": (step // 25) % 6,
                    "state": state,
                    "sens": 2,
                    "freeze": 0,
                    "alm_cnt": alm,
                    "luma": int(120 + 40 * math.sin(step * 0.1)),
                    "grid": grid,
                }
                self.data_q.put(("pkt", pkt))
                step += 1
                time.sleep(0.2)

        self.worker = threading.Thread(target=demo_loop, daemon=True)
        self.worker.start()

    def _update_view(self, pkt):
        self.pkt_count += 1
        st = pkt["state"]
        self.var_state.set(STATES[st])
        self.lbl_state_val.configure(fg=STATE_COLORS[st])
        self.var_mode.set(MODES[pkt["mode"]])
        self.var_alm.set(f"{pkt['alm_cnt']:02d}")
        self.var_sens.set(f"Level {pkt['sens']}")
        self.var_frz.set("FREEZE" if pkt["freeze"] else "LIVE")
        self.var_luma.set(f"{pkt['luma']:3d} / 255")

        # Update 8x8 spatial radar cells
        grid = pkt["grid"]
        for r in range(8):
            for c in range(8):
                idx = r * 8 + c
                lv = grid[idx]
                in_core = 2 <= r <= 5 and 2 <= c <= 5
                in_warn = (1 <= r <= 6 and 1 <= c <= 6) and not in_core
                if st == 0:
                    fill = "#1e3a8a" if in_core else "#0f172a"
                elif lv == 3:
                    fill = "#ef4444"
                elif lv == 2:
                    fill = "#facc15"
                elif lv == 1:
                    fill = "#06b6d4"
                else:
                    fill = "#14532d" if in_core else ("#422006" if in_warn else "#0f172a")
                self.radar_canvas.itemconfig(self.cells[idx], fill=fill)

        if st != self.last_state:
            if st == 4:
                self._log(f"⚠️ 核心消防通道禁区入侵报警! 累计次数={pkt['alm_cnt']:02d}, 环境亮度={pkt['luma']}")
            elif st == 3:
                self._log(f"⚡ 目标进入外围警戒区 (LUMA={pkt['luma']})")
            elif st == 2 and self.last_state in (3, 4):
                self._log("✓ 禁区已清空，恢复正常布防监控")
            elif st == 2:
                self._log("✓ 空场环境学习完成，已进入布防监控状态")
            elif st == 0 and self.last_state != -1:
                self._log("系统已撤防")
            self.last_state = st

    def _poll_queue(self):
        try:
            while True:
                kind, payload = self.data_q.get_nowait()
                if kind == "pkt":
                    self._update_view(payload)
                elif kind == "status":
                    self.lbl_conn.configure(text=payload, fg="#22c55e")
                    self._log(payload)
                elif kind == "err":
                    self.lbl_conn.configure(text="连接失败", fg="#ef4444")
                    self.btn_conn.configure(text="连接 FPGA", bg="#0284c7")
                    self._log(f"串口错误: {payload}")
        except queue.Empty:
            pass
        self.root.after(40, self._poll_queue)

    def _on_close(self):
        self._stop_worker()
        self.root.destroy()


def main():
    parser = argparse.ArgumentParser(description="SmartVision Guard PC Telemetry Dashboard")
    parser.add_argument("--port", default="", help="Serial port (e.g. COM3)")
    parser.add_argument("--demo", action="store_true", help="Run built-in offline simulation demo")
    args = parser.parse_args()

    root = tk.Tk()
    DashboardApp(root, init_port=args.port, demo_mode=args.demo)
    root.mainloop()


if __name__ == "__main__":
    main()

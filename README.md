# FPGA Real-Time Vision

## Repository guide

| Contributor | Projects and resources |
|---|---|
| [Simon20060610](Simon’s_Version/README.md) | [Lab guide](Simon’s_Version/vision/README.md) and [Day 14 Quartus project](Simon’s_Version/day14/prj/top.qpf) |
| [fangshengmaocontact](fangshengmaocontact/) | [SmartVision Guard (Team Final Project)](fangshengmaocontact/final_prj/README.md), [Quartus project](fangshengmaocontact/final_prj/prj/smart_vision_guard.qpf), Days 1–9 ([Day 1](fangshengmaocontact/day1/)–[Day 9](fangshengmaocontact/day9/)) and [course documents](fangshengmaocontact/docs/) |

The overview and build instructions below cover Simon’s implementation.

## Overview

FPGA Real-Time Vision is a real-time image acquisition and processing system developed for the *Signal Processing Algorithm Comprehensive Practice* course at Chengdu University of Technology (CDUT).

The Cyclone IV E FPGA captures RGB565 video from an OV5640 camera, buffers frames in external SDRAM, and drives a **1280 × 720 VGA display**. The FPGA processes every pixel in hardware. A host PC builds the design, programs the board, and reads diagnostic counters over JTAG.

[Hardware and software setup](#getting-started) · [Lab guide](Simon’s_Version/vision/README.md) · [Day 14 Quartus project](Simon’s_Version/day14/prj/top.qpf)

## Features

- Configure the OV5640 over SCCB and read its chip ID.
- Assemble two 8-bit DVP samples into each 16-bit RGB565 pixel.
- Use asynchronous FIFOs to cross the camera, SDRAM, and display clock domains.
- Alternate between two SDRAM frame buffers to keep the displayed frame separate from the frame being written.
- Switch between live color, grayscale, binary thresholding, Sobel edges, and Gaussian smoothing at a frame boundary.
- Inspect capture errors, FIFO underflows, and memory traffic over JTAG.

### Video pipeline

```text
OV5640 → DVP capture → Write FIFO → SDRAM → Read FIFO → Pixel processing → VGA
          Camera PCLK              100 MHz                75 MHz
```

The [SDRAM controller](Simon’s_Version/ov5640_video2/rtl/sdram/sdram_ctrl.v) arbitrates reads and writes in groups of 512 words. On the display side, [two line buffers](Simon’s_Version/day12/rtl/window.v) and pixel shift registers form a 3 × 3 grayscale window. The [filter stage](Simon’s_Version/day13/rtl/edge_filter.v) computes the Sobel gradient magnitude approximation `|Gx| + |Gy|` and a Gaussian-weighted average. The [display pipeline](Simon’s_Version/day11/rtl/view.v) aligns the selected result with VGA sync and blanking signals.

## Hardware Platform

| Component | Tested configuration |
|---|---|
| FPGA | Altera Cyclone IV E, EP4CE6F17C8 |
| Camera | OV5640, 8-bit DVP, RGB565 |
| External memory | 16-bit SDRAM |
| Display | VGA, 1280 × 720 active pixels |
| Programmer | USB-Blaster II over JTAG |

## Development Environment

The tested workflow uses Windows, Intel Quartus Prime Lite 18.1, Python 3, and Git. The RTL is written in Verilog HDL. ModelSim runs the SystemVerilog testbench.

The [build](Simon’s_Version/vision/build.py) and [programming](Simon’s_Version/vision/board.py) scripts expect Quartus executables in `C:/intelFPGA_lite/18.1/quartus/bin64`. Update both paths if your installation differs.

## Getting Started

Open PowerShell at the root of the `main` branch. The first command enters the [Simon implementation](Simon’s_Version/README.md). Keep the directory structure intact because the daily projects share RTL and IP files.

```powershell
Set-Location -LiteralPath "Simon’s_Version"
python vision/build.py 14
python vision/board.py 14 --load
python vision/board.py 14
```

`build.py` generates the SOF programming file locally. `board.py 14 --load` loads it into volatile FPGA memory. Repeat the download after a power cycle. The final command reads board status without reprogramming the FPGA.

Expect a live color image, `id 5640`, `pll 1`, `cfg 1`, and an advancing `frames` counter. To try edge detection and then return control to the physical buttons, run these commands in order.

```powershell
python vision/board.py 14 --mode sobel
python vision/board.py 14 --mode keys
```

## Project Objectives

- Implement camera acquisition, frame buffering, image processing, and video output in one FPGA design.
- Use pipelining and parallel arithmetic to process a continuous pixel stream.
- Verify the design through simulation, hardware diagnostics, and visual comparison of processing modes.

## Project Status

**The integrated Day 14 design and the standalone Day 9 SDRAM test have run on hardware.** The camera returned `0x5640` on three consecutive downloads. A short capture measured approximately 30 camera frames per second. All five live processing modes produced visible output.

The SDRAM test completed 262 passes over 256 KiB with zero mismatches after a startup delay was added. ModelSim checks passed for button logic, grayscale conversion, window alignment, Sobel magnitude, and Gaussian smoothing.

Remaining checks include testing each physical button and verifying BMP import. The current poster is generated in RTL. See the [lab guide](Simon’s_Version/vision/README.md) for test conditions and limitations.

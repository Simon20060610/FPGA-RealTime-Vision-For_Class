# OV5640 Lab Guide

[Project overview](../README.md) · [System top level](../day11/rtl/sys_top.v) · [Button controller](../day14/rtl/controls.v)

## Lab index

Days 5–14 share the pin assignments, PLL, camera register table, capture logic, SDRAM controller, and VGA timing from the second classroom reference design. Keep the relative paths between projects intact. Individual lesson notes are in Chinese.

- [Day 5 — VGA timing and moving color bars](../day5/README.md)
- [Day 6 — Pixel art and character display](../day6/README.md)
- [Day 7 — SCCB and sensor identification](../day7/README.md)
- [Day 8 — DVP capture](../day8/README.md)
- [Day 9 — SDRAM data integrity](../day9/README.md)
- [Day 10 — Dual FIFOs and frame buffering](../day10/README.md)
- [Day 11 — Live video integration](../day11/README.md)
- [Day 12 — Grayscale and the sliding window](../day12/README.md)
- [Day 13 — Sobel and binary thresholding](../day13/README.md)
- [Day 14 — Button controls and system verification](../day14/README.md)

## Build and program

From the directory containing `vision/`, build the integrated design, program it over JTAG, and inspect the status samples.

```powershell
python vision/build.py 14
python vision/board.py 14 --load
python vision/board.py 14
```

On Windows, the scripts temporarily map non-ASCII paths to an available drive letter using `subst`. When opening the project directly in Quartus 18.1, use an ASCII-only path.

By default, the board script loads the Day 14 SOF for video labs and selects the requested lesson’s mode. To use a separately compiled lesson, run `python vision/build.py 12` followed by `python vision/board.py 12 --own --load`. Only the Day 9 and Day 14 builds were tested on hardware.

The optional command `python vision/board.py base --load` requires the original classroom SOF on your machine. Routine builds do not require `setup.py` or `adapt.py`. These scripts regenerate project settings and overwrite three RTL wrappers, respectively.

## Display controls

Run `python vision/board.py 14 --mode gray` to select grayscale. Replace `gray` with `raw`, `binary`, `sobel`, `blur`, `bars`, or `poster` to try other outputs. **Use `--mode keys` to release the software override** before testing the buttons.

| Button | Expected behavior |
|---|---|
| KEY1 | Reset the system |
| KEY2 | Cycle through color, grayscale, binary, Sobel, and Gaussian modes |
| KEY3 / KEY4 | Raise or lower the threshold by 8 |
| KEY5 | Restore color mode and threshold 96 |

Binary mode compares luminance with the threshold. Sobel mode compares gradient magnitude with twice the threshold. The first two rows and columns are black in windowed modes while the 3 × 3 neighborhood fills.

## Reading board status

| Field | Interpretation |
|---|---|
| `id` | Expected OV5640 identity is `5640`. |
| `pll`, `cfg` | Clock lock and configuration sequence completion. Check the ID separately. |
| `frames`, `bad` | Completed frames and frames with unexpected line lengths or row counts. Intentional frame skips are excluded from `bad`. |
| `under` | Display frames with at least one FIFO underflow. |
| `wr`, `rd` | Groups of 512 accepted writes or returned read words. |

Compare several samples. These counters cross clock domains and indicate trends. The underflow counter wraps at 8, and the other activity counters wrap at 256. During one 1.11-second sample, `frames` advanced from 134 to 168, `bad` stayed at 1, and `under` stayed at 0. One or two malformed frames appeared at startup in repeated tests.

## Standalone SDRAM test

**This test overwrites 256 KiB of SDRAM and interrupts video.** Watch for increasing `passes` and zero `errors`. The final command reloads the previously built Day 14 design.

```powershell
python vision/build.py 9
python vision/board.py 9 --load
python vision/board.py 9
python vision/board.py 14 --load
```

## Simulation and hardware results

Run `vsim -c -do run.do` from `vision/` with ModelSim on your PATH. Look for `PASS controls gray window sobel blur`.

- The tested Day 14 build used 2,772 of 6,272 logic elements. Worst setup slack was +1.052 ns under the project constraints. External board-level I/O delays were not fully characterized.
- The first build produced video but returned ID `0000`. After enabling the SDA weak pull-up and revising the display pipeline, three downloads returned `5640`. The individual effect of the pull-up was not isolated.
- The VGA output uses 1280 × 720 active pixels. The USB capture device recorded 640 × 480 images. Captures and board logs are archived locally.
- Physical button testing and BMP import verification remain open.

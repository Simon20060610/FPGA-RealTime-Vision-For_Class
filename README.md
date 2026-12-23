# FPGA Real-Time Vision

[Day5–14 实板操作、每日任务与实测记录](vision/README.md)

## Overview

An FPGA-based real-time image acquisition and processing system developed as part of the Signal Processing Algorithm Comprehensive Practice at Chengdu University of Technology (CDUT).

The project aims to implement a complete hardware-level image processing pipeline on the Cyclone IV FPGA platform, integrating camera acquisition, frame buffering, digital image processing, and VGA video output.

## Features

- OV5640 camera configuration via SCCB
- Real-time image acquisition via DVP
- SDRAM frame buffering
- Asynchronous FIFO and clock domain crossing (CDC)
- RGB565 image processing
- RGB-to-grayscale conversion
- 3×3 sliding window and line buffering
- Hardware-accelerated Sobel edge detection
- Image thresholding and binarization
- VGA output at 1280×720 resolution
- Pipelined and parallel RTL architecture

## Hardware Platform

- FPGA: Altera Cyclone IV
- Camera: OV5640
- External Memory: SDRAM
- Display Interface: VGA

## Development Environment

- Verilog HDL
- Quartus Prime
- ModelSim / QuestaSim
- Visual Studio Code
- Python and OpenCV
- Git

## Project Objectives

- Explore FPGA-based real-time digital image processing.
- Implement image processing algorithms directly in hardware.
- Develop efficient parallel and pipelined architectures.
- Establish a complete FPGA development, simulation, verification, and deployment workflow.

## Project Status

Day 9 and Day 14 verified on hardware. Run commands from the directory containing vision/.

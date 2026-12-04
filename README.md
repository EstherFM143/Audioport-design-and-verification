# SoC Audioport - RTL Design, Verification and ASIC Implementation

**Digital Techniques 3 | University of Oulu | 2026**

## Project Overview

Design, verification and ASIC prototype implementation of a stereo audio processing IP for System-on-Chip (SoC) integration. The project covers SystemVerilog RTL development, functional and formal verification, high-level synthesis (HLS), and physical implementation.

## Technical Implementation

- **Control Unit:** APB memory-mapped interface, register bank, FIFO buffers and interrupt handling.
- **I2S Unit:** Serial audio transmission, clock generation and stereo audio data serialization.
- **CDC Unit:** Clock domain crossing, reset synchronization and asynchronous data transfer.
- **DSP Unit:** 57-tap FIR filtering, fixed-point arithmetic and audio amplitude scaling using SystemC and Catapult HLS.
- **Design Verification:** SystemVerilog assertions (SVA), black-box and white-box verification, formal verification, UVM testbenches and coverage analysis.
- **ASIC Implementation:** Logic synthesis, DFT, scan chains, ATPG, equivalence checking, place and route, static timing analysis and power analysis.

## Key Implementation Results

- ATPG test coverage: 99.61%.
- Successful gate-level and post-layout equivalence checking.
- Post-layout setup slack: +11.27 ns (system clock domain).
- Estimated average post-layout power consumption: 3.26 mW.

## Tools and Technologies

SystemVerilog · SystemC · UVM · SVA · QuestaSim · JasperGold · Catapult HLS · Synopsys Design Compiler · Formality · Cadence Innovus · PrimeTime · PrimePower

**Project Status:** Prototype implementation completed.

# CHIP-8 Display Verification Testbench

## Files

- `chip8_display_tb.v` — Verilog simulation testbench.
- `README.txt` — This document.

## Purpose

This testbench verifies a proposed CHIP-8 display subsystem consisting of:

1. A 64 x 32 monochrome framebuffer.
2. A pixel-write interface driven by the CHIP-8 clock.
3. A VGA display controller driven by the FPGA's 27 MHz clock.
4. VGA horizontal/vertical synchronization and RGB output.

Pixel values:
- `0` = black / OFF
- `1` = white / ON

## Proposed DUT interface

The testbench instantiates a module named `chip8_display` with these ports:

| Port | Direction | Width | Description |
|---|---|---:|---|
| `clk_chip` | Input | 1 | CHIP-8 framebuffer-write clock |
| `clk_vga` | Input | 1 | FPGA/VGA clock (27 MHz) |
| `rst` | Input | 1 | Reset |
| `clear` | Input | 1 | Clear framebuffer |
| `pixel_we` | Input | 1 | Write-enable for one pixel |
| `pixel_x` | Input | 6 | Pixel X coordinate, 0 to 63 |
| `pixel_y` | Input | 5 | Pixel Y coordinate, 0 to 31 |
| `pixel_data` | Input | 1 | Pixel value: 0 black, 1 white |
| `inspect_x` | Input | 6 | Verification coordinate X |
| `inspect_y` | Input | 5 | Verification coordinate Y |
| `inspect_pixel` | Output | 1 | Pixel stored at inspection coordinate |
| `hsync` | Output | 1 | VGA horizontal sync |
| `vsync` | Output | 1 | VGA vertical sync |
| `rgb` | Output | 3 | VGA RGB output |
| `vga_x` | Output | 10 | VGA horizontal scan coordinate |
| `vga_y` | Output | 10 | VGA vertical scan coordinate |

The `inspect_*` ports are intended as simulation/debug access ports. They do not have to be connected to physical FPGA pins.

## Tests included

1. **Reset:** checks that selected framebuffer pixels are black after reset.
2. **White pixel writing:** writes a white pixel and reads it back.
3. **Black pixel writing:** overwrites a pixel with black and reads it back.
4. **Independent pixel storage:** checks that writes at separate coordinates do not alter neighbouring pixels.
5. **Corner pixel verification:** checks all four framebuffer corners.
6. **Checkerboard pattern:** writes an alternating black/white pattern over the full framebuffer and checks selected locations.
7. **Pixel overwriting:** writes white and then black to the same coordinate.
8. **Framebuffer clearing:** clears the framebuffer and checks representative locations.
9. **Independent clock operation:** holds the CHIP-8 clock low and checks that the VGA scan coordinate continues changing.
10. **Horizontal sync:** measures the active-low horizontal sync pulse.
11. **VGA pixel output:** checks that a selected white framebuffer pixel produces white RGB output at its expected scaled VGA coordinate.
12. **Vertical sync:** measures the active-low vertical sync pulse.

## Timing assumptions used by VGA tests

The VGA-related tests assume:

- Active resolution: 640 x 480.
- Total timing: 800 pixel clocks per line and 525 lines per frame.
- Horizontal sync: 96 pixel clocks, active low.
- Vertical sync: 2 lines, active low.
- Framebuffer scaling: each 64 x 32 source pixel occupies 10 x 15 VGA pixels.
- White output: `rgb = 3'b111`.
- Black output: `rgb = 3'b000`.

These are testbench assumptions, not universal VGA requirements. The DUT must use matching timing and scaling for these checks to pass. A 27 MHz clock with 800 x 525 total timing produces approximately 64.3 Hz refresh.

## Important design and verification notes

- The testbench is not the display hardware. It is simulation-only code.
- The DUT (`chip8_display`) must be implemented separately with the interface above.
- The testbench does not implement the framebuffer or VGA controller.
- The proposed framebuffer is written in the CHIP-8 clock domain and read in the VGA clock domain. The DUT must handle this clock-domain crossing safely. A suitable dual-clock memory or another safe architecture may be required.
- The testbench's VGA tests depend on the DUT exposing `vga_x` and `vga_y` and providing combinational or suitably timed RGB output.
- The horizontal and vertical sync checks assume active-low sync pulses and the exact widths described above.
- The clock-independence test uses Verilog `force` and `release` for simulation. This is not a hardware clock-gating recommendation.
- The CHIP-8 clock is accelerated in simulation to reduce run time. The VGA clock is set to approximately 27 MHz.
- The checkerboard test performs 2,048 individual pixel writes and may take some simulation time.

## Running in Gowin

1. Create or open the Gowin project.
2. Add the actual `chip8_display` design source to the project.
3. Add `chip8_display_tb.v` as a simulation testbench.
4. Ensure the DUT module name and port names match the proposed interface.
5. Configure the simulator to use `chip8_display_tb` as the simulation top.
6. Run the behavioral simulation.
7. Inspect the console PASS/FAIL messages and waveforms.

Gowin Programmer is used to program the FPGA. It does not execute Verilog testbenches. Use the simulation capability in the Gowin EDA toolchain (or its supported simulator) to run this file.

## Scope limitations

This testbench checks basic framebuffer writes, clearing, selected framebuffer reads, clock independence, selected VGA RGB output, and sync pulse widths.

It does not fully verify every VGA line/frame boundary, all 2,048 pixel locations after every operation, active-video blanking, or all possible clock-domain crossing hazards. It also does not test CHIP-8 sprite XOR drawing or collision detection; those belong in a testbench for the upstream CHIP-8 drawing logic unless that functionality is explicitly included inside the display DUT.

Before treating the testbench as final project verification, align the DUT interface and exact VGA timing/scaling with these assumptions and extend the checks to cover the full frame timing and active-video boundaries.

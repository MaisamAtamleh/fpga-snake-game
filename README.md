# Snake Game on FPGA (Verilog, Basys3)

A complete, real-time Snake game implemented **entirely in hardware** on a Digilent Basys3 board (Xilinx Artix-7).
The player steers the snake with a **PS/2 keyboard**, the game is drawn on a **VGA monitor**, and the score is shown on the **seven-segment display**.

Built for the *Laboratory in FPGA* course at Tel Aviv University (final grade: 99).

| Start screen | Gameplay | Game over |
|---|---|---|
| ![Start screen](docs/images/start_screen.jpg) | ![Gameplay](docs/images/gameplay_long_snake.jpg) | ![Game over](docs/images/game_over.jpg) |

## Why it's interesting
- **Whole system integration:** keyboard input, game logic, graphics and display controllers working together in one design.
- **Verified before it touched the board:** three self-checking testbenches, all passing (see [Verification](#verification)).
- **Timing closed at 100 MHz** with 2.196 ns of positive slack (WNS), with a pipelined graphics path and a two-flop clock-domain-crossing synchronizer.

## Features
- Snake moves on a 40 × 30 cell grid and grows when it eats food
- Wall and self-collision detection, with a game-over screen
- Pseudo-random food placement (16-bit LFSR) that never lands on the snake
- Anti-reverse rule: the snake can't turn straight back into itself
- Start screen, game-over screen and restart from the keyboard (Enter)
- Score shown on screen and on the four-digit seven-segment display

## Architecture
![Block diagram](docs/images/architecture.jpg)

| Module | Role |
|---|---|
| `Snake_Top` | Top level: power-on reset, movement-tick generator, wiring |
| `Ps2_Interface` | Receives 11-bit PS/2 frames (start, 8 data, parity, stop) |
| `Key_Sync` | Two-flop synchronizer into the 100 MHz domain, make/break decoding, key → direction |
| `Snake_Game` | Main FSM: snake body (FIFO + occupancy bitmap), movement, collisions, food (LFSR), score |
| `VGA_Interface` | 640 × 480 VGA timing using a pixel-enable (single clock domain, no derived clock) |
| `Drawer`, `Screen_Divider`, `Cell_Features`, `Text_Overlay`, `Font_ROM` | Pipelined graphics engine: grid, snake head with direction-aware eye, food, text screens |
| `Bin_To_Bcd` | Binary → BCD with the double-dabble (shift-and-add-3) algorithm |
| `Seg_7_Display` | Time-multiplexed four-digit seven-segment driver |

**Design decisions**
- *One clock domain.* Everything runs at 100 MHz; VGA uses a 50 MHz pixel-enable instead of a second clock, which keeps timing analysis simple.
- *Next move computed one cycle early.* The game registers the next head position before the movement tick, shortening the critical combinational path.
- *Safe clock-domain crossing.* The asynchronous PS/2 clock is declared in the constraints and crossed with a two-flop synchronizer.

## Verification
Three self-checking testbenches print `PASS`/`FAIL` for every check:

| Testbench | What it checks | Result |
|---|---|---|
| `Snake_Game_tb` | Start screen, anti-reverse rule, eating and scoring, food respawn inside the board and off the snake, self-collision, all four walls, restart | 14 / 14 pass |
| `Key_Sync_tb` | Every one of the 256 possible scan codes, make and break | 256 / 256 pass |
| `Drawer_tb` | Pixel colours for walls, grid, snake, head eye, food, text on start and game-over screens | 21 / 21 pass |

Run them with [Icarus Verilog](https://steveicarus.github.io/iverilog/):
```bash
bash sim/run_tests.sh
```

## Build on the board
1. Create a Vivado project for part `xc7a35tlcpg236-2L` (Basys3, as used in this project).
2. Add all files in `rtl/` as design sources and `constraints/basys3_snake.xdc` as the constraint file.
3. Set `Snake_Top` as the top module, then run synthesis, implementation and generate the bitstream.
4. Connect a USB/PS2 keyboard and a VGA monitor, program the board, and press **Enter**.

**Controls:** `8` up, `5` down, `4` left, `6` right, `Enter` start / restart.

## Results
- Runs in real time on the Basys3 with all timing constraints met (WNS = 2.196 ns at 100 MHz)
- Score displayed on both the monitor and the seven-segment display

![Seven-segment score](docs/images/score_7segment.jpg)

## Repository structure
```
rtl/           Verilog design sources
sim/           Self-checking testbenches and test script
constraints/   Basys3 pin and timing constraints (.xdc)
docs/images/   Screenshots and block diagram
```

## Team
Malak Abu Shkara and Maisam Atamleh, Tel Aviv University.

**Tools:** Verilog HDL, Xilinx Vivado, Icarus Verilog, Basys3 (Artix-7)

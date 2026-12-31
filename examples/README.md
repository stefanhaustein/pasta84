<p align="center"><a href="../README.md">Compiler Manual</a> | <a href="../docs/rtl-reference.md">Library Reference</a></p>

![Logo](../docs/images/logo.jpg)

# PASTA/80 & PASTA/84 Example Code

The `examples` folder contains programs demonstrating PASTA/80 and PASTA/84, starting from [hello.pas](hello.pas) (the default file opened by the IDE) and organized alphabetically into category directories (`apps/`, `basics/`, `fractals/`, `games/`, `graphics/`, `platform/`, and `sprites/`). In packaged target distributions and the Web IDE, IR4(th) examples are also staged under `examples/ir4/`, and hardware-specific upstream examples under `platform/` are omitted.

## Target Requirements

Programs compiled with PASTA/84 run across all IR4(th) targets (Agon Light, Amiga, Atari TT/Falcon, C64, CP/M, MSX2, RISC-V, Web VM, Commander X16 / X16GS, ZX Spectrum, ZX81, ZX Spectrum Next, and macOS/Linux) according to the capabilities listed in the Requirements column:

- **`-`**: Console/CRT only (fits on every target, including 16K ZX81).
- **Files**: Requires filesystem support (all targets except ZX Spectrum 48K/128K and ZX81).
- **Graphics**: Uses portable graphics (`graph.pas` or `Plot`/`Draw`); runs on Agon, Amiga, Atari, C64, MSX2, Spectrum, Web, X16/X16GS, and ZX Next (with coarse text-cell graphics on CP/M 80x24 and ZX81 64x48).
- **Tiles / Sprites / Sound / Joystick**: Uses the corresponding portable RTL units (`tiles.pas`, `sprites.pas`, `sound.pas`, `joystick.pas`).
- **`>16K` / `>48K` / `80-col`**: Memory or screen-width limits. `>16K` exceeds a 16K ZX81 (either its 15.4 KB code cap below `$8000` or 16 KB total RAM; `gfx` and `hat` compile on ZX81 with a 32K RAM pack). `>48K` exceeds C64 (~49 KB) and ZX Spectrum 48K (~39 KB). On C64, `boing`, `maze`, and `wire3d` require `ir4c --compact`.
- **Platform-specific (`platform/`)**: Upstream PASTA/80 examples targeting specific hardware (Agon VDP, Z80 assembly, or ZX Spectrum internals).

## Starter

| Example | Description | Requirements |
|---|---|---|
| [hello](hello.pas) | Prints "Hello, Pascal!" in eight foreground/background color combinations. Default IDE starter file. | - |

## Applications (`apps/`)

| Example | Description | Requirements |
|---|---|---|
| [calc](apps/calc.pas) | Calculator for real-valued expressions with parentheses, E-notation, and functions like `Sin` and `Cos`. | >16K |
| [hexdump](apps/hexdump.pas) | Prints a hex dump of a file named on the command line. | Files |
| [mc](apps/mc/mc.pas) | MicroCalc, the spreadsheet that came with Turbo Pascal 3 (multi-file project). [2] | Files, >48K, 80-col |
| [timer](apps/timer.pas) | Simple timer using `Delay`. | - |

## Basics (`basics/`)

| Example | Description | Requirements |
|---|---|---|
| [anagrams](basics/anagrams.pas) | Prints all anagrams of a word using recursion. | - |
| [breakpoints](basics/breakpoints.pas) | Shows breakpoints set with `Debug`. Start it in the debugger to see how it works. | - |
| [bubble](basics/bubble.pas) | Sorts random numbers with bubble sort. | - |
| [colors](basics/colors.pas) | Shows all combinations of text and background colors. | - |
| [crt](basics/crt.pas) | Prints colored text at random places on the screen. | - |
| [fact](basics/fact.pas) | Calculates factorials iteratively. | - |
| [fibo](basics/fibo.pas) | Calculates the first 25 Fibonacci numbers. | - |
| [jacques](basics/jacques.pas) | Plays "Frere Jacques". | Sound |
| [knight](basics/knight.pas) | Finds all tours of a knight on a 5x5 board. | - |
| [pq](basics/pq.pas) | Solves quadratic equations with the pq formula. | - |
| [primes](basics/primes.pas) | Calculates the first 1000 prime numbers. | - |
| [quick](basics/quick.pas) | Sorts random numbers with Quicksort. | - |
| [rot13](basics/rot13.pas) | Encrypts text with ROT13. | - |
| [speedtest](basics/speedtest.pas) | Simple nested integer arithmetic benchmark loop. | - |
| [squares](basics/squares.pas) | Calculates square numbers. | - |

## Fractals (`fractals/`)

| Example | Description | Requirements |
|---|---|---|
| [barnsley](fractals/barnsley.pas) | Draws the Barnsley fern fractal. | Graphics |
| [hilbert](fractals/hilbert.pas) | Draws a Hilbert curve with recursive turtle graphics. | Graphics |
| [mandelbrot](fractals/mandelbrot.pas) | Draws the Mandelbrot set. | Graphics |
| [sierpinski](fractals/sierpinski.pas) | Draws the Sierpinski triangle. | Graphics |

## Games (`games/`)

| Example | Description | Requirements |
|---|---|---|
| [2048](games/2048.pas) | The sliding tile puzzle game 2048. | - |
| [animals](games/animals.pas) | Animal guessing game that learns new animals, similar to "Pangolins" from the ZX Spectrum manual. | Files |
| [ants](games/ants/ants.pas) | Subterranean digging and falling-sand puzzle game with switchable ants, boulders, water, lava, and gas. | Tiles, >16K, optional Joystick |
| [dicer](games/dicer.pas) | Rolls six-sided dice (recognizing 6 times 3D6 as D&D stats). | - |
| [empire](games/empire/empire.pas) | Galactic Empire strategy game (multi-file project). | >48K |
| [life](games/life.pas) | Interactive Conway's Game of Life (`wasd`, pause, toggle, quit). | - |
| [tiledrop](games/tiledrop.pas) | Falling-block puzzle game with keyboard and joystick controls. [3] | Tiles, >16K, optional Joystick |
| [towers](games/towers.pas) | Solves the Towers of Hanoi with seven discs, sound, and binary move counter lights. [1] | Graphics, Sound, >16K |

## Graphics (`graphics/`)

| Example | Description | Requirements |
|---|---|---|
| [boing](graphics/boing.pas) | Animated 3D Boing ball demo with shadow and bounce sound. | Graphics, Sprites, Sound, >16K |
| [gfx](graphics/gfx.pas) | Demonstrates basic graphics primitives (`Plot`, `Draw`, `Circle`). | Graphics, >16K |
| [hat](graphics/hat.pas) | Draws the classic 3D "hat" from 1980s computer magazines. | Graphics, >16K |
| [knight8](graphics/knight8.pas) | Draws an 8x8 knight's tour by Warnsdorff's rule, with sound, and maps where the rule succeeds. [1] | Graphics, Sound, >16K |
| [maze](graphics/maze.pas) | Generates and draws a random maze by recursive backtracking. | Graphics, >16K |
| [ulam](graphics/ulam.pas) | Draws the Ulam spiral of primes, clicking for each pair of twin primes. [1] | Graphics, Sound |
| [wire3d](graphics/wire3d.pas) | Rotating 3D wireframe spaceships with backface culling. | Graphics, >16K |

## Platform-Specific (`platform/`)

Upstream PASTA/80 examples demonstrating target-specific hardware or Z80 assembly (not staged into PASTA/84 cross-target packages):

| Example | Description | Requirements |
|---|---|---|
| [agon/screen](platform/agon/screen.pas) | Explores Agon VDP screen modes, with `info` and interactive `try` commands. | Agon (upstream PASTA/80) |
| [z80/divmod](platform/z80/divmod.pas) | Calls an external Z80 assembly function using the `register` calling convention. | Z80 asm |
| [zx/beepfx](platform/zx/beepfx.pas) | Plays sound effects with Shiru's BeepFX player, linked in as assembly. | ZX Spectrum |
| [zx/zxattrs](platform/zx/zxattrs.pas) | Shows the ZX Spectrum's screen attributes and border cycling. | ZX Spectrum |
| [zx/zxsum](platform/zx/zxsum.pas) | Exchanges data between ZX BASIC and Pascal via the printer buffer. | ZX Spectrum 48K/128K |

## Sprites (`sprites/`)

Sample TGA sprites (`bug.tga`, `orb.tga`, `ship.tga`, `shot.tga`) that can be opened and edited in the `tela` sprite editor directly from `pano` (`Ctrl+L`).

## Licensing

The examples are public domain, with three exceptions:

1. Written by Fern and published under the MIT License, Copyright (c) 2026 Melissa O'Neill.
2. Copyright Borland International, donated to the public domain for non-commercial use only.
3. Original PASTA/80 Pascal version Copyright (c) 2026 Mike Dailly, published under the MIT License (adapted and optimized for PASTA/84).

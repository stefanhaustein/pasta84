<p align="center"><a href="../README.md">Compiler Manual</a> | <a href="../docs/rtl-reference.md">Library Reference</a></p>

![Logo](../docs/images/logo.jpg)

# PASTA/80 Example Code

The `examples` folder contains programs that show what PASTA/80 can do, from the canonical "Hello, world" to games, fractals and sound. The table lists which platforms each example runs on. Compiling an example for a platform it does not support stops with an error message that names the supported ones.

| Example | Description | CP/M | 48K | 128K | Next | Agon |
|---|---|:-:|:-:|:-:|:-:|:-:|
| [2048](games/2048.pas) | The sliding tile puzzle game 2048. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [anagrams](basics/anagrams.pas) | Prints all anagrams of a word, using recursion. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [animals](games/animals.pas) | Animal guessing game that learns new animals, similar to "Pangolins" from the ZX Spectrum manual. | ✓ | | | ✓ | ✓ |
| [barnsley](fractals/barnsley.pas) | Draws the Barnsley fern fractal. | | ✓ | ✓ | ✓ | ✓ |
| [beepfx](basics/beepfx.pas) | Plays sound effects with Shiru's BeepFX player, linked in as assembly. | | ✓ | ✓ | ✓ | |
| [breakpoints](basics/breakpoints.pas) | Shows breakpoints set with `Debug`. Start it in the debugger to see how it works. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [bubble](basics/bubble.pas) | Sorts random numbers with bubble sort. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [calc](apps/calc.pas) | Calculator for real-valued expressions with parentheses, E-notation and functions like `Sin` and `Cos`. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [colors](basics/colors.pas) | Shows all combinations of text and background colors. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [crt](basics/crt.pas) | Prints colored text at random places on the screen. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [dicer](games/dicer.pas) | Rolls six-sided dice for you (recognizing 6 times 3D6 as D&D stats). | ✓ | ✓ | ✓ | ✓ | ✓ |
| [divmod](basics/divmod.pas) | Adds an assembly function and makes it available to Pascal with the `register` calling convention. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [empire](games/empire/empire.pas) | Galactic Empire strategy game. | ✓ | | | | |
| [fact](basics/fact.pas) | Calculates factorials, the iterative way. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [fibo](fibo.pas) | Calculates the first 25 Fibonacci numbers. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [gfx](graphics/gfx.pas) | Shows some of the available graphics primitives. | | ✓ | ✓ | ✓ | ✓ |
| [hat](graphics/hat.pas) | Draws the classic 3D "hat" from the 1980s computer magazines. | | ✓ | ✓ | ✓ | ✓ |
| [hello](hello.pas) | A simple "Hello, world". | ✓ | ✓ | ✓ | ✓ | ✓ |
| [hexdump](apps/hexdump.pas) | Prints a hex dump of a file named on the command line. | ✓ | | | | ✓ |
| [hilbert](fractals/hilbert.pas) | Draws a Hilbert curve with recursive turtle graphics. | | ✓ | ✓ | ✓ | ✓ |
| [jacques](basics/jacques.pas) | Plays "Frère Jacques". | | ✓ | ✓ | ✓ | ✓ |
| [knight](basics/knight.pas) | Finds all tours of a knight on a 5x5 board. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [knight8](graphics/knight8.pas) | Draws a knight's tour of the 8x8 board by Warnsdorff's rule, with sound, and maps where the rule succeeds.¹ | | ✓ | ✓ | ✓ | |
| [life](games/life.pas) | Conway's Game of Life. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [mandelbrot](fractals/mandelbrot.pas) | Draws the Mandelbrot set. | | ✓ | ✓ | ✓ | ✓ |
| [maze](graphics/maze.pas) | Draws a random maze by recursive backtracking. | | ✓ | ✓ | ✓ | ✓ |
| [mc](apps/mc/mc.pas) | MicroCalc, the small spreadsheet that came with Turbo Pascal 3.² | ✓ | | | | ✓ |
| [pq](basics/pq.pas) | Solves quadratic equations with the pq formula. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [primes](basics/primes.pas) | Calculates the first 1000 prime numbers. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [quick](basics/quick.pas) | Sorts random numbers with Quicksort. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [rot13](basics/rot13.pas) | Encrypts text with ROT13. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [screen](basics/screen.pas) | Explores the Agon's screen modes, with `info` and interactive `try` commands. | | | | | ✓ |
| [sierpinski](fractals/sierpinski.pas) | Draws the Sierpinski triangle. | | ✓ | ✓ | ✓ | ✓ |
| [squares](basics/squares.pas) | Calculates some square numbers. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [timer](apps/timer.pas) | A simple timer using `Delay`. | ✓ | ✓ | ✓ | ✓ | ✓ |
| [towers](games/towers.pas) | Solves the Towers of Hanoi with seven discs, with sound and binary move counter lights.¹ | | ✓ | ✓ | ✓ | |
| [ulam](graphics/ulam.pas) | Draws the Ulam spiral of primes, clicking for each pair of twin primes.¹ | | ✓ | ✓ | ✓ | |
| [zxattrs](basics/zxattrs.pas) | Shows the ZX Spectrum's screen attributes. | | ✓ | ✓ | ✓ | |
| [zxsum](basics/zxsum.pas) | Exchanges data between ZX BASIC and Pascal. | | ✓ | ✓ | | |

The examples are public domain, with two exceptions:

1. Written by Fern and published under the MIT License, Copyright (c) 2026 Melissa O'Neill.
2. Copyright Borland International, donated to the public domain for non-commercial use only.

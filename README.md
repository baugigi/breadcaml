**[English]** / [Italiano](LEGGIMI.md)

# The BreadCaml Project [PRE-RELEASE]
*Piero Furiesi <p.furiesi@tiscali.it>*

## OCaml for the Commodore 64

**BreadCaml allows you  to compile OCaml programs on Linux  systems and generate
native code for Commodore 64.**

## Overview

The BreadCaml Project provides the `bcamlc`, `bcamlnat` and `bcamlopt`
cross-compilers for GNU/Linux systems. They generate standalone programs for
the Commodore 64, and let the developer choose between size and speed:

* `bcamlc` generates standalone bytecode files with the associated interpreter:
  the smallest programs;
* `bcamlnat` translates the OCaml bytecode into native 6502 code: faster
  programs;
* `bcamlopt` compiles OCaml to real 6502 code with a 6502 port of `ocamlopt`
  (OCaml 4.14.5), with proper register allocation (see below).

In all cases, the generated `.PRG` files contain a BASIC loader at the
beginning, so that they can be simply loaded and run with the usual `LOAD
"MYPROG.PRG",8` and `RUN` commands.

In  addition  to the  compilers,  the  BreadCaml  Project includes  a  specially
modified   distribution  of   the   OCaml  Standard   Library,  the   `bcamlppx`
preprocessor, and libraries dedicated to graphics and sound, plus a small
relational database on disk (`sqllib`, with SQL statements translated at
compile time by `bcamlppx`).

## `bcamlopt`: the `ocamlopt` back end

Not to be confused with `bcamlnat` (the original native code generator, which
was called `bcamlopt` before version 0.3.0), `bcamlopt` is based on a 6502 port
of `ocamlopt` (OCaml 4.14.5) and compiles OCaml to real 6502 code, with proper
register allocation. It is a driver (an OCaml program, `src/bcamlopt/`) that
compiles each unit with the 6502 `ocamlopt`, runs the tree shaker, the optional
size outliner and the register promotion, and assembles with ACME. Its main
options:

* `-O size`: shared prologues/epilogues, outlining of repeated sequences, tail
  merging. The standard library must be built for it (`OCAML6502_OSIZE=1`).
  Typical gain: the program's own code is 3-4 times smaller; the whole `.prg`
  (runtime included) 7-10% smaller than the default mode on the benchmarks.
* `-no-exn-msg`: do not print uncaught exceptions (about 290 bytes less; the
  exit code is still 2).
* `-fix-fmul`: use corrected versions of the BASIC ROM float multiply (which is
  wrong when a byte of the multiplier is zero) and of the routines that use it
  (about 520 bytes more).
* `-no-xy`: disable the promotion of short-lived cells to the X/Y registers.
* `-stack-end`, `-stack-pages`: memory layout (default stack end `$A000`,
  8 pages; the heap lies between the end of the code and the stack).
* `-kernal-off`, `-stack-hi`: run with the Kernal and BASIC ROMs banked out
  (RAM at `$A000-$BFFF` and `$E000-$FFFF`), optionally with the stack in high RAM.

Limits: frames up to 700 bytes, blocks up to 255 words, no `Nativeint`, no
`Format`; `Int32` and `Int64` are available. See [`GUIDE.md`](GUIDE.md)
(section [3.8](GUIDE.md#38-limits-of-bcamlopt)).

## Installation

See [INSTALL.md](INSTALL.md).

## Documentation

The  installation  procedure  generates  manual pages  for  the  `bcamlc`,  `bcamlnat`
and `bcamlopt` compilers, the StdLib modules (`man 3bc  module-name`), and  for the
`bcamlppx` preprocessor.

## Further documentation

The [`GUIDE.md`](GUIDE.md) is the reference guide of the project: the
differences from standard OCaml (15-bit integers, PETSCII, size limits), the
options and optimizations of the compilers, the libraries, the preprocessor, the
guidelines for writing GC-safe primitives in assembly, and the development
environment (including the Merlin setup).

## License

See [LICENSE-en](LICENSE-en).

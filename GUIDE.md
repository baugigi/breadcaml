# The BreadCaml Guide

Reference guide of the BreadCaml Project (version 0.3.2-alpha): how the
compilers `bcamlc`, `bcamlnat` and `bcamlopt` differ from standard OCaml, their
options and optimizations, the libraries, the preprocessor, how to write
primitives in 6502 assembly, and the development environment. Chapters
[1](#1-overview) to [4](#4-the-standard-library) are for every user, chapters
[5](#5-the-c64-hardware-library) to [7](#7-the-preprocessor-bcamlppx) for the
users of the libraries and of the preprocessor, chapters
[8](#8-writing-primitives-heap-allocation-and-gc-safety) to
[11](#11-symbol-namespace) for the authors of primitives,
[chapter 12](#12-development-environment) for those who build BreadCaml or set
up an editor.

## Index

* **[1. Overview](#1-overview)**
    * [1.1 Components](#11-components)
    * [1.2 Choosing a compiler](#12-choosing-a-compiler)
    * [1.3 Building a program](#13-building-a-program)
* **[2. Differences from standard OCaml](#2-differences-from-standard-ocaml)**
    * [2.1 Classes and objects](#21-classes-and-objects)
    * [2.2 Integers](#22-integers)
    * [2.3 Floats](#23-floats)
    * [2.4 Chars and strings](#24-chars-and-strings)
    * [2.5 Tuples, records and arrays](#25-tuples-records-and-arrays)
    * [2.6 Variants and polymorphic variants](#26-variants-and-polymorphic-variants)
    * [2.7 Functions and recursive definitions](#27-functions-and-recursive-definitions)
    * [2.8 External primitives](#28-external-primitives)
    * [2.9 Program termination](#29-program-termination)
* **[3. Compilers and optimization](#3-compilers-and-optimization)**
    * [3.1 Optimization flags (`-O`)](#31-optimization-flags--o)
    * [3.2 Direct calls and the peephole optimizer](#32-direct-calls-and-the-peephole-optimizer)
    * [3.3 Static initialization (`-O static-init`)](#33-static-initialization--o-static-init)
    * [3.4 Sorting options and size options](#34-sorting-options-and-size-options)
    * [3.5 Garbage collection and runtime facilities](#35-garbage-collection-and-runtime-facilities)
    * [3.6 The `ocamlopt` back end: `bcamlopt`](#36-the-ocamlopt-back-end-bcamlopt)
    * [3.7 Options of `bcamlopt`](#37-options-of-bcamlopt)
    * [3.8 Limits of `bcamlopt`](#38-limits-of-bcamlopt)
    * [3.9 Memory layout, the Kernal banked out, user primitives](#39-memory-layout-the-kernal-banked-out-user-primitives)
    * [3.10 Writing code that compiles small: avoiding throw-away allocations](#310-writing-code-that-compiles-small-avoiding-throw-away-allocations)
    * [3.11 Where the code of a large program goes (`bcamlopt -O size`)](#311-where-the-code-of-a-large-program-goes-bcamlopt--o-size)
* **[4. The standard library](#4-the-standard-library)**
    * [4.1 Reference version and compatibility](#41-reference-version-and-compatibility)
    * [4.2 Modules available](#42-modules-available)
    * [4.3 `Printf`](#43-printf)
    * [4.4 `Smallint`](#44-smallint)
    * [4.5 Sorting](#45-sorting)
    * [4.6 Hashing](#46-hashing)
    * [4.7 Submodules and ASCII](#47-submodules-and-ascii)
    * [4.8 `Int32` and `Int64`](#48-int32-and-int64)
    * [4.9 `Array.fill` and other rewritten functions](#49-arrayfill-and-other-rewritten-functions)
    * [4.10 `Sys`: arguments and configuration](#410-sys-arguments-and-configuration)
* **[5. The `C64` hardware library](#5-the-c64-hardware-library)**
    * [5.1 Organization](#51-organization)
    * [5.2 Saturating arguments](#52-saturating-arguments)
    * [5.3 Inline hardware access (`bcamlnat`)](#53-inline-hardware-access-bcamlnat)
    * [5.4 Memory, screen and graphics layouts](#54-memory-screen-and-graphics-layouts)
    * [5.5 Bytes without conversions (`Smallint`)](#55-bytes-without-conversions-smallint)
    * [5.6 Known fixes to remember](#56-known-fixes-to-remember)
* **[6. The SQL library `sqllib`](#6-the-sql-library-sqllib)**
* **[7. The preprocessor `bcamlppx`](#7-the-preprocessor-bcamlppx)**
    * [7.1 PETSCII and ASCII literals](#71-petscii-and-ascii-literals)
    * [7.2 Patterns](#72-patterns)
    * [7.3 Constant folding](#73-constant-folding)
    * [7.4 Polymorphic variants](#74-polymorphic-variants)
    * [7.5 SQL statements (`[%sql "..."]`)](#75-sql-statements-sql-)
    * [7.6 Conditional compilation by compiler](#76-conditional-compilation-by-compiler)
    * [7.7 CAD commands (`[%cad "..."]`)](#77-cad-commands-cad-)
* **[8. Writing primitives: heap allocation and GC safety](#8-writing-primitives-heap-allocation-and-gc-safety)**
    * [8.1 The root set](#81-the-root-set)
    * [8.2 Rules, in short](#82-rules-in-short)
    * [8.3 What `caml_alloc` does and returns](#83-what-caml_alloc-does-and-returns)
    * [8.4 Why only the live stack counts](#84-why-only-the-live-stack-counts)
    * [8.5 Examples](#85-examples)
    * [8.6 Checklist before each `JSR caml_alloc`](#86-checklist-before-each-jsr-caml_alloc)
    * [8.7 Checklist after `JSR caml_alloc`](#87-checklist-after-jsr-caml_alloc)
* **[9. Calling BASIC ROM routines (floating point and others)](#9-calling-basic-rom-routines-floating-point-and-others)**
    * [9.1 Always call them through `+caml_JSR_BASROM`](#91-always-call-them-through-caml_jsr_basrom)
    * [9.2 Operands read by the ROM must not be in `$A000-$BFFF`](#92-operands-read-by-the-rom-must-not-be-in-a000-bfff)
    * [9.3 Float operands: use `caml_float_unop` / `caml_float_binop`](#93-float-operands-use-caml_float_unop--caml_float_binop)
    * [9.4 Zero page used by the ROM routines](#94-zero-page-used-by-the-rom-routines)
    * [9.5 Errors raised by the ROM never come back](#95-errors-raised-by-the-rom-never-come-back)
    * [9.6 Where to copy the data passed to ROM routines](#96-where-to-copy-the-data-passed-to-rom-routines)
    * [9.7 Checklist for ROM calls](#97-checklist-for-rom-calls)
* **[10. Other conventions](#10-other-conventions)**
    * [10.1 Integers are 15 bits](#101-integers-are-15-bits)
    * [10.2 At most 256 primitives per program](#102-at-most-256-primitives-per-program)
    * [10.3 Purity and `ocamlclean`](#103-purity-and-ocamlclean)
    * [10.4 Polymorphic comparison is expensive](#104-polymorphic-comparison-is-expensive)
    * [10.5 Primitives that do not return](#105-primitives-that-do-not-return)
    * [10.6 Interrupt handlers in assembly (`C64.Hw.Irq`, `C64.Hw.Nmi`)](#106-interrupt-handlers-in-assembly-c64hwirq-c64hwnmi)
    * [10.7 RAM expansion: REU, RAD and clones (`C64.Reu`)](#107-ram-expansion-reu-rad-and-clones-c64reu)
    * [10.8 Character user interface (`C64.Ui`)](#108-character-user-interface-c64ui)
    * [10.9 Vector graphics (`C64.Vec`)](#109-vector-graphics-c64vec)
* **[11. Symbol namespace](#11-symbol-namespace)**
    * [11.1 Zero-page registers of the abstract machine (ZAM2)](#111-zero-page-registers-of-the-abstract-machine-zam2)
    * [11.2 Other zero-page symbols](#112-other-zero-page-symbols)
    * [11.3 Constants and macros of the runtime](#113-constants-and-macros-of-the-runtime)
    * [11.4 Prefix `caml_`](#114-prefix-caml_)
* **[12. Development environment](#12-development-environment)**
    * [12.1 Building BreadCaml](#121-building-breadcaml)
    * [12.2 Tools](#122-tools)
    * [12.3 Editors and Merlin](#123-editors-and-merlin)

## 1. Overview

### 1.1 Components

The BreadCaml Project provides cross-compilers that run on GNU/Linux and turn
OCaml programs into Commodore 64 programs (`.prg` files starting with a BASIC
loader, so that they are loaded and started with the usual `LOAD "NAME",8` and
`RUN`):

* **`bcamlc`** generates a standalone bytecode file together with its
  interpreter: the smallest programs.
* **`bcamlnat`** generates native 6502 code from the bytecode (a translator
  from the OCaml virtual machine instructions): faster programs.
* **`bcamlopt`** is a driver (`bcamlopt`, written in OCaml, source in `src/bcamlopt/`) around a
  6502 port of `ocamlopt` (OCaml 4.14.5): real 6502 code with register
  allocation, tree shaking of the library and optional size optimizations.
* **`bcamlppx`** is the preprocessor shared by the three compilers (PETSCII
  literals, constant folding, polymorphic variants, SQL statements).

They come with a modified distribution of the OCaml standard library, the
`C64` hardware library (graphics, sound, disk, user port...) and the SQL
library `sqllib`. The compilers, the preprocessor and the libraries have
manual pages (`man bcamlc`, `man 3bc module-name`...).

### 1.2 Choosing a compiler

All three compile the same language and use the same library, with the
differences in [section 2](#2-differences-from-standard-ocaml) and the options in [section 3](#3-compilers-and-optimization). As a rule of thumb:
`bcamlc` for the smallest program, `bcamlnat` for speed with a mature code
generator, `bcamlopt` when the generated code must be as good as the back end
allows and the program's own code size matters (the program's code is 3-4 times
smaller with `-O size`, and the whole `.prg` 7-10% smaller than with the default
mode on the benchmarks). `bcamlopt` does not yet have all the features of the
others (see [3.8](#38-limits-of-bcamlopt)). The options of each compiler are listed by `-help`.

### 1.3 Building a program

`bcamlc` and `bcamlnat` take the source files and produce the `.prg` (with
`-keep` the assembly given to the ACME cross-assembler is kept). They also
write a database of polymorphic variant tags, `<output>.db`, used by the
preprocessor (see [7.4](#74-polymorphic-variants)). `bcamlopt` compiles each unit with the 6502 `ocamlopt`,
shakes the library units that the program does not use, and assembles
the result. A program started with `RUN:REM arg1, "arg 2"` finds its arguments
in `Sys.argv` (see [4.10](#410-sys-arguments-and-configuration)); `Sys.executable_name` is the name of the output file.

## 2. Differences from standard OCaml

### 2.1 Classes and objects

Not implemented: they would be excessively expensive in terms of memory.

### 2.2 Integers

`int` values are **15-bit** integers, limited to the interval `[-16384, 16383]`.
Literals out of range are rejected at compile time. A raw 16-bit quantity (a
cycle count, an address) that is shifted into an `int` silently wraps: the
library functions return scaled values or split them in two (for instance
`Sound.frame_cycles` returns half the cycles of a frame). Addresses of the
upper half of the memory therefore cannot be written as `int` literals: see
`Hw.Mem.peek_at` (page and offset) and the constant folding of [7.3](#73-constant-folding).
`string_of_int`, `Int.to_string` and the integers of `Printf` are as in OCaml,
within the 15-bit range, with no leading space for positive numbers.

### 2.3 Floats

Floats use the _C64 "MFLP" representation_, with a 32-bit mantissa (about 9
decimal digits, relative precision about 1e-10) and an 8-bit exponent (range
2.9e-39 to 1.7e+38), and rely on the BASIC ROM routines for most operations. `nan`, `inf`
and `-inf` exist; `erf`, `erfc`, `next_after`, `succ`, `pred` and `expm1` are
written in assembly, as are the conversions from and to `Int32` and `Int64`;
`Int64.div` and `rem` are primitives. A float overflow is raised as the OCaml
exception it corresponds to.

`string_of_float` and `Float.to_string` use the BASIC `FOUT` routine, so the
result has at most 9 significant digits (OCaml: 12); it is then made to look
like OCaml's: no leading space, a final `.` for integral values (`3.`), the
exponent as in `1e+10`, `0.5` instead of `.5`, and `inf`, `-inf` and `nan` for
the special values. `float_of_string` accepts only leading blanks (not blanks
inside a number) and works also on strings in any part of the memory, as the
text is first copied where the ROM can read it (see [chapter 9](#9-calling-basic-rom-routines-floating-point-and-others)).

Some consequences of the 32-bit mantissa and of `FOUT` that differ from OCaml:

* `string_of_float` prints at most 9 significant digits, and the last one may be
  an artifact of the rounding to 32 bits (`string_of_float 3.14159265358979` is
  `"3.14159266"`).
* The exponent form is used for non-zero values with `x >= 1e9` or `abs x < 0.01`
  (`1e+09`, `1.23456789e+09`, `1e-03`, `1.5e-05`), and the exponent has at
  least two digits. OCaml switches at `1e15` and does not print `1e-03` but
  `0.001`. Values below `1e9` are printed in positional form (`999999999.`).
* Two floats whose relative difference is below about 1e-10 are equal: `1.0 +.
  1e-12 = 1.0` and `0.1 +. 0.2 = 0.3` are both `true`. Comparisons with a
  tolerance should use values well above that.
* An operation whose result is out of the range gives `infinity` (overflow) or
  `0.` (underflow), also when it is folded at compile time (`bcamlopt`).
* `float_of_string` accepts `e` and `E` for the exponent and requires a digit
  after it (`"1e"` raises `Failure`, as in OCaml); it does not accept `_` or
  hexadecimal floats.
* `Random.float bound` and `Random.State.float` return `0 <= x < bound` with 28
  random bits, from the same fast generator as `Random.int`.

### 2.4 Chars and strings

OCaml interprets `char` values with ASCII and ISO/IEC 8859-1, the Commodore 64
uses the PETSCII character sets. The preprocessor converts every string and
character literal of the source to PETSCII, and the library is based on PETSCII
too; the original OCaml definitions are provided by the modules `Char.Ascii`,
`Bytes.Ascii` and `String.Ascii` (useful for serial links with other systems).
In format strings (`printf`, ...) the directives (`%d`, `%5.2f`, `@[<hov 2>`...)
are *not* converted, so that the OCaml compiler can still parse the format;
`[%petscii "..."]` and `[%ascii "..."]` change this (see [7.1](#71-petscii-and-ascii-literals)). The names of the
exceptions, which are ASCII in the object code, are converted by
`Printexc.to_string`; a `\n` in a message of the library is a `\r`, so that a
newline is shown on the screen.

The maximum string length is `509` characters: the maximum block is 255 words,
i.e. 509 characters plus the trailing null byte.

### 2.5 Tuples, records and arrays

Tuples, records and arrays are limited to `255` elements, the maximum block
size; unboxed float arrays have at most `85` elements. The `Bigarray` module is
not implemented: for larger arrays (up to `16320` elements) use `LargeArray`.
A single block holds at most 255 words (the size is an 8-bit field of the
header). The size of `Array.make` and similar is checked at run time.

### 2.6 Variants and polymorphic variants

A variant type may have at most `246` non-constant and `32768` constant
constructors. Polymorphic variant tags are converted into 63-bit or 31-bit
integers by the OCaml compiler's hash function, so the preprocessor remaps
them to tags whose hash is a 15-bit integer; a global database keeps this
transformation consistent across all the compilation units. At most `32768`
distinct polymorphic variant tags can be used across all compilation units.
`bcamlopt` hashes the labels to 15 bits itself, so it needs no database (see
[7.4](#74-polymorphic-variants)).

### 2.7 Functions and recursive definitions

The number of arguments plus the size of the environment of a function cannot
exceed `128`, and a `let rec ... and ...` admits no more than `127` values:
both limits come from the block size.

With `bcamlopt` the limit of a `let rec ... and ...` is lower: the information
word of a closure has 7 bits for the offset of the environment, which must start
within the first `127` words of the closure, and each function of the group takes
3 words (4 if it has more than one argument). A group can then have at most
**42** functions of one argument, or **32** of two arguments; with more,
`bcamlopt` stops with the error "Too many functions in a recursive definition".
Split the group (for instance, group the functions that really call each other)
or use `bcamlc`/`bcamlnat`, whose limit is `127`.

### 2.8 External primitives

A program can call at most `256` external primitives (only the ones that it
really calls: those whose calls the compiler replaces with inline code take no
slot); if the program needs more, refactor them by parameterization. The
`C_CALL` convention of BreadCaml is: the environment is not pushed on the stack;
all the arguments but the first are pushed; the result is left in the
accumulator by the primitive. The primitive must leave the pushed arguments on
the stack: it is `C_CALL` itself that pops them after the primitive returns (so
a primitive must never adjust `SP`). Chapters [8](#8-writing-primitives-heap-allocation-and-gc-safety) to [11](#11-symbol-namespace) explain how to write a
primitive.

### 2.9 Program termination

`exit n` ends the program and returns to the BASIC prompt, leaving `n`
(sign-extended to 16 bits) in the SYS register storage area, i.e. in
`PEEK(780)` (low byte) and `PEEK(781)` (high byte); normal termination leaves
`0`. Functions registered with `at_exit` are run by `exit` and at normal
termination (via `Std_exit`), but _not_ when the program ends with an uncaught
exception: in that case the exception is printed, the exit code is `2`, and open
disk files (see `C64.Disk`) are not closed. Catch exceptions in the main
program, or close files explicitly, if this matters.

## 3. Compilers and optimization

### 3.1 Optimization flags (`-O`)

Each optimization has its own flag: `-O <flag>` enables it, `-O no-<flag>`
disables it, and the options are processed in order; each enabled flag defines
an ACME symbol `caml_O_*` in the generated assembly. `-O time` and `-O size` are
two sets of flags, and only the flags that exist for the compiler are kept.

* **`bcamlc`** (default `-O size`): `static-init` and `fast-sort` in `-O time`;
  `static-init`, `small-sort`, `cmn-stk2blk` and `cmn-frame` in `-O size`.
* **`bcamlnat`** (default `-O time`): `static-init`, `fast-path`, `direct-call`,
  `fused-instr`, `kdiv-smint`, `inline-hw`, `inline-hwvar`, `inline-sm`,
  `fused-for`, `ccall-direct` and `fast-sort` in `-O time`; `static-init`,
  `fused-instr`, `small-sort`, `cmn-growstk`, `cmn-stk2blk` and `cmn-frame` in
  `-O size`.
* **`bcamlopt`**: `-O size` (see [3.7](#37-options-of-bcamlopt)).

`bcamlc -help` and `bcamlnat -help` list the flags of each compiler.

### 3.2 Direct calls and the peephole optimizer

`-O direct-call`: calls to functions known at compile time skip the closure
machinery. `-O fused-instr` enables a pass that works on the bytecode before
code generation:

* fusion of constant operands into the instructions that use them (`OFFSETINT`,
  `EQI`/`NEQI`, `ANDI`/`ORI`/`XORI`, the `PUSHACC`/`PUSHENVACC` forms) and fused
  compare-and-branch instructions;
* removal of the useless `caml_ensure_stack_capacity` calls (the stack of a
  BreadCaml program has a fixed size);
* native instructions for the `Smallint` primitives `add`, `sub`, `neg`, `succ`,
  `pred`, `msb`, `logand`, `logor`, `logxor` and `lognot`, faster than the `int`
  ones (`of_int` of a literal is computed at compile time); the primitives whose
  calls are all replaced are not linked.

The multiplication, division and modulo of integers use the smaller operand as
multiplier or divisor and have fast paths in `-O time`. With `-O kdiv-smint`
(`bcamlnat -O time`), `Smallint.div` and `Smallint.rem` of a variable by a
literal from `1` to `255` are done inline with the routines of `divide.asm`
(several times faster than the generic division, a few bytes larger each).

### 3.3 Static initialization (`-O static-init`)

The code of a module builds, when the program starts, a closure for each
function, pushes the constants and gathers them in a block. With
`-O static-init` (`bcamlc` and `bcamlnat`, in `-O time` and `-O size`) what is
known at compile time is stored in the global data instead: closures without
free variables, integer constants and blocks whose fields are constants or such
closures (the pass is `staticinit.ml`, it works on the code left by
`ocamlclean`). The code keeps only what has to be computed. The program is
smaller (6% for a program of 24 KB, `snake_sm`) and starts sooner; the direct
calls are kept.

A block is stored only if the global that holds it is set once and read only
with field accesses (`GETGLOBAL g; GETFIELD i`, as a module is): a reference, a
mutable record, an array, or a module that is passed as a value is built at run
time, so that the garbage collector, that does not look into the blocks outside
the heap, never needs to see a modification. Closures with free variables are
built at run time. A function that reads a global before the code of its module
has set it (that is not valid OCaml) finds the value anyway.

### 3.4 Sorting options and size options

* **`-O fast-sort`** (default of `bcamlnat`): `Array.sort_int`, `sort_string`,
  `sort_float` and the `LargeArray` ones are specialized routines, about twice
  as fast (for example `sort_int` on 255 elements: 244 against 522 jiffies);
  descending order does not reverse the array, the routine patches its own
  comparisons. **`-O small-sort`** lets the assembler choose, from a size model,
  between specialized routines and the shared engine, whichever gives the
  smaller program (specialized routines are used only if the program is smaller
  that way: one or two types of sort).
* **Size options of the runtime** (part of `-O size`): `cmn-growstk` is one
  subroutine to grow the stack with the overflow check (−50 bytes);
  `cmn-stk2blk` one subroutine to copy words from the stack into a new block
  (−32 bytes); `cmn-frame` loops to move the return frame and the trap frame
  (−20 bytes). The closure entry sequence (`APPLY`, `APPTRM1`, `RETURN`) is
  always shared (−36 bytes).

### 3.5 Garbage collection and runtime facilities

* **Mark-and-compact** garbage collector (the default) or the Cheney
  **stop-and-copy** one, selected with `-gc mark_and_compact|stop_and_copy`;
  the globals stay out of the heap. [Chapter 8](#8-writing-primitives-heap-allocation-and-gc-safety) describes both from the point of
  view of a primitive writer, and the header comment of `memory_mc.asm` the
  phases of the first.
* **Custom literals**: `Int32` and `Int64` constants are supported, and the
  table of the custom operations is linked only when needed.
* **Routine data in the low memory zone** (`stdlib_nooverlap.asm`), so that the
  data needed while the BASIC ROM is banked in does not end up under it.
* **`-showmem`** prints the memory map of the program: code, globals, heap,
  stack, and the tables of the primitives (`Prim.jumptbl` is the table of the
  external primitives, two bytes per entry).
* **`-keep`** (the same option in `bcamlc`, `bcamlnat` and `bcamlopt`) keeps the
  temporary assembly file given to `acme` (also if it fails) and prints its name.

### 3.6 The `ocamlopt` back end: `bcamlopt`

`bcamlopt` is a driver written in OCaml (`src/bcamlopt/`, built by the main Makefile) and uses a 6502 port of `ocamlopt`,
built by the BreadCaml build from the bundled OCaml 4.14.5 sources with the files of
`src/ocaml/ocaml-4.14.5-6502/` (see [12.1](#121-building-breadcaml)). It compiles every unit to 6502
assembly with proper register allocation, with the standard library compiled
the same way (the library must be built for `-O size` with `OCAML6502_OSIZE=1`),
runs the tree shaker (functions, data and module fields that the program does not
use, also in the startup code), the optional size outliner and the register
promotion, and assembles the result with ACME.

Files on the command line: `.ml` sources, `.mli` interfaces, and `.asm` files
with the primitives of the program (see [3.9](#39-memory-layout-the-kernal-banked-out-user-primitives)); `.c` files, that the bytecode
compilers need for the prototypes of the primitives, are accepted and ignored.
The libraries are given with `-lib c64` and `-lib sql` (the units of the `C64`
library and of `sqllib`, compiled for the 6502 by `make` in `src/natlib` and
installed in `<libdir>/native/{size,time}/{std,c64,sql}`; `sql` needs `c64`).
`-lib DIR` also accepts a directory with the units of another library, and
`-asmlib DIR` a directory with its assembly primitives (those of `C64` and
`sqllib` are found in `<libdir>`). `-stdlib DIR` is the directory of the
precompiled native standard library; the default is the one of the installation.
The libraries come in two variants, `size` (used by `-O size`: compiled with
`OCAML6502_OSIZE=1` and `-inline 0`) and `time` (all the other cases); the
variant must be the one of the program. `bcamlopt` adds `-nostdlib`, `-I` for the
library directories and `-ppx 'bcamlppx -nodb'` to the options of `ocamlopt`.

### 3.7 Options of `bcamlopt`

| Option | Effect |
|---|---|
| `-O size` | smaller programs, at the cost of speed: the optimizations are listed after the table |
| `-no-exn-msg` | do not print uncaught exceptions (about 290 bytes less; the exit code is still 2) |
| `-fix-fmul` | use corrected versions of the BASIC ROM float multiply and of the routines that use it (about 520 bytes more; see below) |
| `-no-xy` | disable the promotion of short-lived cells to the X/Y registers |
| `-no-shake` | disable the tree shaker |
| `-mem ADDR` | address of the last byte of the memory used by the program (the end of the stack), as in `bcamlc` |
| `-stack-end ADDR`, `-stack-pages N` | memory layout: end of the stack and its size in pages (default 8) |
| `-gc mark_and_compact` | the garbage collector (the only one for now) |
| `-showmem` | print the memory map (see [3.5](#35-garbage-collection-and-runtime-facilities)) |
| `-kernal-off`, `-stack-hi` | banking out of the Kernal and stack in the high RAM (see [3.9](#39-memory-layout-the-kernal-banked-out-user-primitives)) |
| `-keep` | keep the temporary files (the assembly given to ACME) |
| `-ocamlopt-flags FLAGS` | more options for the 6502 `ocamlopt` (also `BCAMLOPT_FLAGS`), e.g. `-ppx 'bcamlppx -nodb'` |
| `-db FILE` | accepted for compatibility with `bcamlc`, ignored |

With **`-O size`** `bcamlopt` applies:

* shared prologues and epilogues
* merging of identical functions
* outlining of repeated instruction sequences (calls to functions that can install an exception handler are never outlined)
* tail merging
* the passes of `src/bcamlopt/size.ml` (each can be disabled for bisecting with `BCAMLSIZE_OFF=copy,chain,alias,bit`):
    * copy loops for runs of 6-byte float-cell copies
    * table search loops for chains of `cmp #K : beq` comparisons
    * removal of `caml_ol*` single-`jmp` trampolines and BIT-chained `caml_enter_N` prologue stubs
* a peephole pass (`BCAMLPEEP_OFF=A..H` disables single rules):
    * `ldy #N` + `iny`s merged
    * dead or repeated `lda`
    * `clc : lda : adc #0`
    * runs of `lsr` and of 16-bit `asl`/`rol` shifts; 4+ repeated 16-bit shifts become a loop on X when X is free
* an allocation site of 5 bytes, `jsr caml_ad0` (or `caml_ad247`, or `lda #tag : jsr caml_ad`) followed by the two descriptor bytes: the routine allocates, calls the collector itself and retries, and returns after the descriptor (`BCAMLSIZE_OFF=ad`; about 40 cycles more per allocation, 4% of the code of the SQL library)
* a shared `caml_gcr` stub for the remaining `bcc : jsr caml_gcm : !byte ... : jmp retry` sequences (`BCAMLSIZE_OFF=gcr`)
* `caml_data_segments` reduced to the module block of each unit, the only static data that points into the heap (`seg`; also in `-O time`; the rest of the data of a unit is not scanned by the GC)
* sharing of identical constant `!word` tables (`data`)
* constant integer fields of a module are also stored statically in its data block
* `-O lax` (combinable: `-O size,lax`) additionally uses the stable illegal 6510 opcode `lax` (`lda M : tax` and `ldx M : txa` -> `lax M`; also with code in between, `lda M : <code> : tax` -> `lax M : <code>`, and dually for `ldx`, `!cpu 6510` around the units): the program no longer runs on a 65C02 or 65816 and needs an emulator with LAX. The code in between must be straight code of the common instructions, with no `jsr`, `rts`, `rti` or `brk`, it may branch or jump only to local labels inside it that nothing else refers to, it must not write `A` nor read or write `X` (for `ldx`: not read or write `A`, not write `X`), and, if it changes the flags `N` or `Z`, the instruction after the transfer must be one that sets them without reading them (`lda`, `adc`, `inx`, ...); `M` is a zero page or absolute address, with `,y` or `(zp),y` (`lda` only), never an immediate value

The program's own code is 3-4 times smaller.

### 3.8 Limits of `bcamlopt`

* A function whose stack frame is larger than **700 bytes** is rejected by the
  compiler ("frame larger than 700 bytes is not implemented yet"). Frames of
  256 to 700 bytes work, with slower addressing. Split such a function, or use
  fewer simultaneously live values.
* `nativeint` is not implemented (as in `bcamlc`): the module `Nativeint` does
  not exist; use `int32`, `int64` or `int`.
* `Int32` and `Int64` are boxed custom blocks with the arithmetic and the
  conversions (`to_string`, `of_string`, `of_int`, `to_int`, `of_float`,
  `to_float`, shifts, `compare`, `hash`); `format` is not implemented, as in
  `bcamlc`.
* A single block holds at most 255 words. `Format` is not available.

### 3.9 Memory layout, the Kernal banked out, user primitives

**Layouts.** By default the program, its heap and its stack lie in the RAM
below the BASIC ROM, with the stack ending at `$A000`. The heap is the area
between the end of the globals and the bottom of the stack. If the program reaches
`$A000` (`-mem` above `$9FFF`) the BASIC ROM is kept banked out and switched on
only around the calls to its routines.

**`-kernal-off`** runs the program with the Kernal and BASIC ROMs both banked out
(CPU port `$35`: RAM everywhere, I/O visible at `$D000`), so that the RAM
`$A000-$BFFF` and `$E000-$FFFF` is available. Every call to a ROM routine of the
runtime and of the `C64` library is wrapped (the ROM is switched on around it;
the data passed to the ROM never live in the hidden RAM); the interrupt handlers
of the program, in low RAM, run the Kernal ones with a fake interrupt frame
and return to the program with the ROM off again (keyboard scanning, jiffy clock
and cursor continue to work); the overhead is about 0.4% of the CPU time and
negligible for the Kernal wrappers, while the BASIC wrapper adds about 6.5% on
float-intensive code. The RAM is not contiguous because of the I/O area at
`$D000-$DFFF`: the heap ends at `$D000` (or at `-mem`).

**`-no-exn-msg`** is accepted by `bcamlc` and `bcamlnat` too (it removes the code that
prints an uncaught exception; the exit code is still 2).

**`-fix-fmul`** is accepted by all three compilers. The multiply routine of the BASIC
ROM (`FMULT`, `$BA28`) has a known bug: when a byte of the multiplier mantissa is zero
and a lower byte is not, its shortcut (`MLTPLY` jumping to `MULSHF`) may shift nine bits
instead of eight, so that `x *. y` and `y *. x` can differ in the last bits and
`1.0 *. x -. x` is not always 0. With the option, every use of the float multiply by the
library goes through a corrected copy that keeps the shortcut but sets the carry before
it (`SEC`, then the ROM shift routine `MULSHF`, `$B983`), so zero bytes stay fast; the same is done for all the ROM routines that call the multiply:
`exp`, `log`, `sin`, `cos`, `tan`, `atan`, `sqrt`, `**` and the polynomials of `erf`.
The corrected routines are linked only with the option (about 520 bytes, less if the
program uses few of them) and are checked bit-exact against the ROM with the
four calls patched. The routine that prints floats (`FOUT`, i.e. `string_of_float`,
`Printf` `%f`) also multiplies by the ROM routine and is *not* replaced: its output
can in principle be affected in the last printed digit.
Assembly code that calls the ROM float routines itself should call the corrected
ones, see `+caml_JSR_FP` in `stdlib_floats.asm`.

**`-kernal-off`** and **`-stack-hi`** are accepted by `bcamlc` and `bcamlnat` too,
with both garbage collectors (`-gc stop_and_copy` too: its heap ends at `$D000`
with `-stack-hi`). In them `-stack N` gives the pages of the stack (at most 31 with
`-stack-hi`), and `-mem` must stay below `$D000`.

**`-stack-hi`** (requires `-kernal-off`) puts the stack in `$E000-$FFF9`
(`-stack-pages` pages from `$FFFA` down), leaving the heap everything below
`$D000`. With `Sys.heap_start`, `Sys.heap_end`, `Sys.stack_start` and
`Sys.stack_end` (see [4.10](#410-sys-arguments-and-configuration)) a program knows where its memory is.

**Semantics with `-kernal-off`.** `Hw.Mem.peek_view` reads what the CPU sees: with
the ROMs off it returns the RAM, not the ROM, above `$A000`; `Sys.kernal_off`
tells which case applies. The poke protection of `Hw.Mem.poke` covers the memory
of the program.

**Third graphics layout.** With `-kernal-off` the VIC bank 3 can be used:
`Gfx.BmapE000 Gfx.Scr0000` has the screen at `$C000`, the sprite pointers at `$C3F8`, the sprite
data in `$C400-$CFFF` (blocks 16..63) and the bitmap at `$E000-$FF3F`
(see [5.4](#54-memory-screen-and-graphics-layouts)); build with `-kernal-off -mem 0xBFFF`, not with `-stack-hi`.

**User primitives and libraries.** The `.asm` files given on the command line
are included as they are, with the same symbols as for `bcamlc` (chapters [8](#8-writing-primitives-heap-allocation-and-gc-safety)-[11](#11-symbol-namespace));
`-lib` and `-asmlib` link the `C64` and SQL libraries. Interrupt handlers
written in assembly are registered with `C64.Hw.Irq` and `C64.Hw.Nmi` ([section 10.6](#106-interrupt-handlers-in-assembly-c64hwirq-c64hwnmi)).

### 3.10 Writing code that compiles small: avoiding throw-away allocations

On a 6502 an allocation is not only a runtime cost: every allocation site in the code costs bytes. Each one is a bump of the heap pointer, a test, a call to the GC stub (`jsr caml_gcrN` followed by a two-byte descriptor of the live registers) and the stores that fill the new block, one `ldy #n : sta (z),y` group per word. A tuple, a cons cell, a closure, a `Some`, a boxed float or a partial application costs a few tens of bytes of code each time it is written in the source, not once. The compiler cannot undo this: it never turns a data structure built at run time into a loop. So, when size or speed matters, write the code so that the intermediate data never exists.

**Example: `near_wall` of the `snake` program.** The first version checks the eight neighbours of a cell by building a list of eight pairs and walking it:

```ocaml
let near_wall x y =
  let px = pred x and sx = succ x and py = pred y and sy = succ y in
  let rec f_aux = function
    | (x',y') :: cells -> is_wall x' y' || f_aux cells
    | [] -> false in
  f_aux [(px, sy);   (x, sy);   (sx, sy);
         (px,  y);              (sx,  y);
         (px, py);   (x, py);   (sx, py);]
```

It allocates 16 blocks (8 pairs and 8 cons cells) on every call, and the generated function is about 250 bytes of straight-line code. The same test with two nested counters (written as one tail-recursive function, so no closure, no `ref` and no tuple is needed) allocates nothing:

```ocaml
let near_wall x y =
  let rec go dx dy =
    if dy > 1 then false
    else if dx > 1 then go (-1) (dy + 1)
    else ((dx <> 0 || dy <> 0) && is_wall (x + dx) (y + dy)) || go (dx + 1) dy in
  go (-1) (-1)
```

The program shrinks from 17525 to 17193 bytes with `-O size` (332 bytes, with the same results on all the cells of a test grid). The result is also faster, because the garbage collector is no longer invoked for blocks that live for a few microseconds.

**Rules of thumb:**

* **Look at where the allocations are.** In the `.asm` file (option `-keep` of `bcamlopt`, which leaves it in `<output>.bcamlopt/prog.asm`) every allocation site has a `.A<n>` label followed by `jsr caml_ad0` / `caml_ad247` / `caml_ad` (or `jsr caml_gcr<N>`): counting them per function shows where the code is spent.
* **Do not build a list or an array only to iterate over it.** Use `for` loops or a tail-recursive function with integer counters, as above. A list or tuple whose elements are all constants is different: it is emitted once as static data and costs nothing at run time (arrays are mutable, so they are always allocated).

    **Wrong**

    ```ocaml
    let sum_to n =
      let l = List.init n (fun i -> i + 1) in      (* n cons cells and a closure *)
      List.fold_left (+) 0 l
    ```

    **Right**

    ```ocaml
    let sum_to n =
      let s = ref 0 in
      for i = 1 to n do s := !s + i done;           (* nothing allocated *)
      !s
    ```

* **Do not return tuples or records from small functions.** The caller allocates, the callee fills it and the caller takes it apart again. Return one integer (two small values can be packed with shifts), split the function in two, or write the results in a mutable record or in global `ref`s that already exist.  A tuple that is built and immediately taken apart in the same function may be optimized away by `ocamlopt`, but one that crosses a function call is not.

    **Wrong**

    ```ocaml
    let divmod a b = (a / b, a mod b)              (* the caller gets a pair *)
    let () = let q, r = divmod 17 5 in print_int (q + r)
    ```

    **Right**

    ```ocaml
    let div_mod_sum a b = a / b + a mod b           (* only what is needed *)
    let () = print_int (div_mod_sum 17 5)
    ```

* **Avoid closures and partial applications in the hot paths.** A local function that uses variables of the enclosing function, `List.iter (fun ...)`, `Array.iter`, `List.map` and the like allocate a closure at each call, and a partial application (`f x` when `f` takes two arguments) allocates one too. A top-level function with the free variables as extra parameters, or a loop, does not. Passing the needed values as arguments of a local `let rec` that never escapes (as `dx` and `dy` above) is the cheapest form.

    **Wrong**

    ```ocaml
    let add_all n l = List.map (fun x -> x + n) l   (* closure on n, at each call *)
    let inc = (+) 1                                 (* partial application *)
    ```

    **Right**

    ```ocaml
    let rec add_all n = function                     (* n is an argument: no closure *)
      | [] -> []
      | x :: r -> (x + n) :: add_all n r
    let inc x = x + 1
    ```

* **Do not capture a `ref` in a closure.** A `ref` that stays inside a function is kept in a register; if a closure uses it, it becomes a heap block. Pass the value and return the new one, or use a mutable field of a record that exists anyway.

    **Wrong**

    ```ocaml
    let count l =
      let n = ref 0 in
      List.iter (fun x -> if x > 0 then incr n) l;  (* n is a heap block *)
      !n
    ```

    **Right**

    ```ocaml
    let rec count_pos acc = function                (* the value is passed along *)
      | [] -> acc
      | x :: r -> count_pos (if x > 0 then acc + 1 else acc) r
    let count l = count_pos 0 l
    ```

* **Optional arguments allocate.** `?color` receives a `Some c` that the caller builds at each call: in a hot path use a plain argument.

    **Wrong**

    ```ocaml
    let repeat ?(times = 1) c = for _ = 1 to times do print_char c done
    let () = repeat ~times:3 'a'                    (* builds Some 3 *)
    ```

    **Right**

    ```ocaml
    let repeat times c = for _ = 1 to times do print_char c done
    let () = repeat 3 'a'
    ```

* **Strings are allocated by `^`, `string_of_int`, `String.sub`, `Printf`, `Bytes.to_string`.** Print the pieces with several `print_string` calls instead of concatenating them, and use `Bytes` in place of repeated `^` when building a text.

    **Wrong**

    ```ocaml
    let show n = print_string ("n = " ^ string_of_int n ^ "\n")
    ```

    **Right**

    ```ocaml
    let show n = print_string "n = "; print_int n; print_newline ()
    ```

* **Constant constructors and small integers do not allocate.** An enumeration (`type dir = Up | Down | ...`), a `bool`, a `char` or an `int` is a single tagged word. Representing a pair of small values as two arguments or as one integer (`x + 40 * y`) is almost always smaller than a pair.
* **Annotate the types of integers in comparisons** (`(x : int) = y`): `compare` and `=` on a type the compiler does not know go through the polymorphic functions, which are far larger than a `cmp`.

    **Wrong**

    ```ocaml
    let max3 a b c = if a > b then (if a > c then a else c) else if b > c then b else c
                                                (* 'a -> 'a -> 'a -> 'a: polymorphic compare *)
    ```

    **Right**

    ```ocaml
    let max3 (a : int) (b : int) (c : int) =
      if a > b then (if a > c then a else c) else if b > c then b else c
    ```

* **Check the effect.** The compiler is deterministic, so a change can be measured directly: compile with `-O size` before and after and compare the size of the `.prg`.

### 3.11 Where the code of a large program goes (`bcamlopt -O size`)

The measurements below come from `sqllib` (1560 lines of OCaml: `Pager`, `Btree`, `Table`, `Sql`) compiled with `bcamlopt -O size`, and from small programs that repeat one construct. They show what to look for when a program does not fit in memory. All the sizes are bytes of 6502 code.

**Anatomy of `sqllib`.** The linked test program (`Sql` with the standard library and `C64`) has about 50 KB of code:

| part | bytes |
|---|---|
| code of the four `sqllib` modules (316 functions) | 24 400 |
| shared routines made by the outlining (`caml_ol<n>`, 1134 of them) | 9 200 |
| shared function tails and epilogues (`caml_tm<n>`, 143) | 4 200 |
| standard library (what is reachable) | 6 000 |
| `C64` library | 3 000 |
| runtime and test | 3 500 |

The code of a function is no longer a sequence of `lda`:`sta`: with `-O size` it is mostly a sequence of `jsr` to the shared routines (7200 calls, 3 bytes each, 21 KB in all). A dead store, a redundant load or a bad register choice is therefore not where the bytes go (a global liveness analysis of the zero-page registers found 8 removable stores in 600). The bytes are proportional to the number of *operations written in the source*, and every operation has a price that depends on its kind. That is the reason why the rules of [3.10](#310-writing-code-that-compiles-small-avoiding-throw-away-allocations) pay: they remove operations, not instructions.

**What one statement costs.** Average marginal size of one statement of each kind, repeated ten times with different constants in the same function (the outlining shares what is identical, so a statement repeated verbatim costs less):

| construct | bytes |
|---|---|
| `x := i + k` (constant or variable, 16 bits) | 7 |
| `a.(i)` with `Array.unsafe_get` | 7 |
| call of a function with 3 arguments (result used) | 10 |
| `raise Not_found` under a test | 10 |
| `print_int n` | 12 |
| `x := i * y` (call to the multiplication routine) | 16 |
| `s ^ "lit"` | 16 |
| record field `r.p <- r.q + i` | 14 |
| closure that captures one variable | 14 |
| `a.(i + k)` with bounds check, read | 24 |
| `a.(i + k) <- x` with bounds check | 22 |
| `i / 10` or `i mod 10` (call to the division routine) | 23 |
| `if i < y then ... else ...` (signed 16-bit comparison) | 24 |
| `failwith "text"` under a test | 25 |
| `Some x`, a tuple, a cons cell (allocation site) | 27-28 |
| `Bytes.set` / `Bytes.get` with check | 29 / 31 |
| `for j = 0 to 3 do ... done` with a body of one array access | 47 |
| `try ... with Not_found -> ...` (trap frame) | 50 |
| `compare a b` on values of unknown type | 65 |
| `assert (c)` (it carries the file name and the position) | 40 |

Whole programs, same function with two forms (the difference includes the library routines that the first form needs):

| form 1 | form 2 | bytes saved |
|---|---|---|
| `Printf.printf "%d:%d\n" i (i+1)`, 6 times | `print_int i; print_char ':'; ...` | 6564 |
| `List.fold_left (+) 0 [a; b; c; d]` | `a + b + c + d` | 492 |
| `Array.iteri (fun j x -> ...) a` with a closure | a `for` loop | 834 |
| `try find i with Not_found -> -1` | the function returns -1 | 148 |
| four `a.(i+k)` reads | four `Array.unsafe_get` | 248 |
| `compare x y` and `x = y` on untyped values | `(x : int)` annotated | 84 |
| three multiplications (one by a variable) | shifts and additions | 128 |
| `x / 10`, `x mod 10` | shifts and masks, when the divisor is a power of two | 330 |
| optional argument `?(k = 1)` | plain argument | 98 |
| `fun ... -> ...` capturing a local `ref` | the loop inline (`ref` stays in a register) | 0 |

**Options of `ocamlopt` and their effect.** Measured on the 92 programs of the test suite compiled with `-O size` (sum of the sizes and of the cycles), and on `sqllib` (`-unsafe` only). `-inline 0` is the default of `-O size`; the others can be added with `-ocamlopt-flags`:

| option | size | time | note |
|---|---|---|---|
| `-inline 0` (default with `-O size`) | reference | reference | |
| `-inline 3` | +1.3% | -0.4% | |
| `-inline 10` (the `ocamlopt` default is 10) | +4.5% | -0.5% | not worth it |
| `-unsafe` | -0.6% (sqllib: -1.2%) | -2.6% | no bounds checks: an out-of-range index is no longer `Invalid_argument`; 4 tests of the suite that rely on it fail |
| `-noassert` | the 40 bytes of each `assert` | | `assert` disappears |
| `-compact`, `-no-insn-sched`, `-nodynlink`, `-opaque`, `-inline-toplevel` | none | none | the generated assembly is identical |
| `-no-float-const-prop` | +0.1% | +0.1% | |
| `-linscan` | | | breaks 14 tests: do not use |

The options for `flambda` (`-O2`, `-O3`, `-rounds`, `-inline-*-cost`) have no effect: the 6502 compiler is the classic one.

**Rules that follow, in order of the saving they give in `sqllib`-sized programs:**

* **Do not use `Printf` where `print_string`/`print_int` do** (6.5 KB for six calls; most of it is the `Printf` code itself, which one call is enough to link).
* **Bounds checks cost 17 bytes per access.** `Array.get`, `Bytes.get`, `Bytes.set`, `String.get` and `a.(i)` all check the index and keep the `caml_ml_array_bound_error` branch. In a module whose indexes are known to be valid (the pages and slots of a table, a buffer with its own length), use `Array.unsafe_get`/`unsafe_set` and `Bytes.unsafe_get`/`unsafe_set`, or compile the module with `-unsafe`, and test the indexes once, where they come from. `sqllib` has 111 checked accesses, about 2 KB.
* **Use ordinary variants, not polymorphic ones, in code that matches on them.** A match on `` `A ``/`` `B `` compares the 16-bit hash of the tag; an ordinary constructor compares a small tag. Replacing the two polymorphic variants of `Sql.do_select` with a declared type saved 124 bytes (1.3% of the `Sql` module) with no change of behaviour.
* **One allocation site per operation.** A function that returns an option, a tuple or a record is paid twice: 27-28 bytes for the allocation, plus the code that takes the result apart in each caller.
* **Share the error paths.** `failwith "text"` is 25 bytes and every text is a separate string. Define `let err s = failwith s` once and call it (the call is 10 bytes), or use one exception with an integer code and let one handler print the message. `assert` is worse: 40 bytes each.
* **Do not repeat `try ... with` in small functions.** A trap frame costs 50 bytes. Put the handler at the outer level, where one handler covers a whole operation.
* **Division and multiplication are calls.** By a power of two use `lsl`, `lsr`, `land` (the arithmetic version `asr` for negative numbers).
* **Make the comparisons `int`.** A comparison written for a polymorphic or non-annotated type costs 65 bytes against 24.
* **`-O size` compiles with `-inline 0`** (unless `-ocamlopt-flags` contains `-inline`): the inlining of `ocamlopt` copies the body of small functions at every call, which only costs bytes here. The libraries of the `size` variant (`src/natlib`) are compiled with `-inline 0` too: with the whole of `sqllib` and the standard library compiled so, the linked test is 4.3% smaller (45 347 to 43 403 bytes).

The costs in the table change a little with the compiler version; to find the cost of your own construct repeat the experiment: put ten different instances in a function, compile with `-O size`, then with two instances, and divide the difference by eight.

## 4. The standard library

### 4.1 Reference version and compatibility

The reference version is **OCaml 4.14.5**; the changes to the original files are
marked in the sources (`(*--` and `--*)` enclose the original code that has been
commented out, `(*++` and `++*)` delimit new code, `{i {b BreadCaml Note} ...}`
marks the notes added to the documentation), and the modules that exist only in
BreadCaml live in `src/stdlib/added/`. The library is nearly compatible with
the OCaml `Stdlib`, but some modules are unimplemented, only partially
implemented, or exhibit significant differences: consult the `Stdlib`
documentation (`man 3bc`).

### 4.2 Modules available

`Arg` (lean: no `Buffer`, brackets instead of braces in the usage text, because
PETSCII has no braces; no argument files), `Fun`, `Printexc` (reduced: the
backtrace is a stub and the printer is kept in a reference), `Stream` (the
buffer reads one character at a time with `input_char`, as `input` does not
exist, so a keyboard channel never waits for more than needed), `Genlex`,
`Lazy`, `Printf` ([4.3](#43-printf)), `LargeArray` (arrays of up to 16320 elements),
`Smallint` ([4.4](#44-smallint)), `Int32` and `Int64` ([4.8](#48-int32-and-int64)). `exit` and `at_exit` exist (see [2.9](#29-program-termination)).

### 4.3 `Printf`

`Printf` is a compact reimplementation with the formatting routines in assembly
(including `%f`, which uses the BASIC ROM routines where possible). It does not
support the conversions of `int32`, `int64` and `nativeint`, `%#d`, `%e`, `%E`,
`%h`, `%H`, `%(` and `%{`, which raise `Invalid_argument`. The precision of `%f`
can be 100 at most. Messages and escapes use PETSCII (see [2.4](#24-chars-and-strings)).

### 4.4 `Smallint`

The `Smallint` module (a BreadCaml addition) has 8-bit unsigned integers, stored
in the high byte of the word (the low byte is the tag of the immediate values),
with an arithmetic modulo 256 written in assembly that works directly on that
byte: `of_int`, `to_int`, `add`, `sub`, `mul`, `div`, `rem`, `neg`, `succ`,
`pred`, the bit operations, the shifts, `msb`, the signed comparison and the
`Smallint.(a + b)` operators.

A smallint is not an `int` nor a `char`, and its conversions are not free:
convert from and to `int` once, at the beginning and at the end. The comparison
operators of the module are monomorphic and unsigned; those of the standard
library are wrong for the ordering when a smallint is greater than 127, so do not
use them (`open Smallint` is discouraged: write `Smallint.(a < b)` or
`module S = Smallint`). The optimizations of [3.2](#32-direct-calls-and-the-peephole-optimizer) apply (`-O fused-instr`,
`kdiv-smint`, `inline-sm`).

### 4.5 Sorting

`Array.sort` and `Array.stable_sort` (and the `LargeArray` ones) have a smaller
implementation (binary heap sort, top-down merge sort): the order of equal
elements after `sort` may differ from OCaml's (it is unspecified anyway).
`Array.sort_int`, `sort_string` and `sort_float` (also in `LargeArray`; optional
argument `~desc`) are BreadCaml additions written in assembly: use them to sort
integers, strings and floats (3.4 describes the speed and size options).
`Bytes.sort` (`BytesLabels.sort`, with `?desc` and `?signed`) is a counting sort
in assembly.

### 4.6 Hashing

`Hashtbl.hash` and its variants use a hash function made for the 6502 (xor,
additions and shifts, no multiplications) and return a value in `[0, 16383]`:
they differ from those of the native OCaml compiler. As in OCaml, only a bounded
part of a value is hashed (at most `meaningful` and `total` nodes, both limited
to `255`); moreover the blocks still to be visited are kept in a queue of `16`,
so a very wide and deep structure is hashed only partially. Hash tables are never
randomized. `Int32` and `Int64` values hash correctly.

### 4.7 Submodules and ASCII

`Char.Ascii`, `Bytes.Ascii` and `String.Ascii` are aliases of the units
`CamlinternalCharAscii`, `CamlinternalBytesAscii` and
`CamlinternalStringAscii`, where their documentation is. The same is done for the
other submodules: `Array.Floatarray`, `Char.Control`, `Char.Common`,
`Char.ShiftedOnly`, `Char.UnshiftedOnly`, `Char.Shifted`, `Char.Unshifted`,
`Float.Array`, `Random.State` and `Smallint.Vec` are aliases of the units
`CamlinternalFloatarray`, `CamlinternalControl`, `CamlinternalCommon`,
`CamlinternalShiftedOnly`, `CamlinternalUnshiftedOnly`, `CamlinternalShifted`,
`CamlinternalUnshifted`, `CamlinternalArray`, `CamlinternalState` and
`CamlinternalVec`. A program that does not use a submodule does not carry it in
the bytecode (a program that uses only `Float.Array.create` and `length` is
about 2.9 KB smaller). `Smallint.t` and `Random.State.t` are equal to the types
of those units (`CamlinternalVec.elt`, `bytes ref`), but their representation
must not be relied upon.

### 4.8 `Int32` and `Int64`

Boxed custom values with arithmetic and conversions; `to_string` and `of_string`
are written in assembly, and so are the conversions from and to `float`.
`Nativeint` does not exist.

### 4.9 `Array.fill` and other rewritten functions

`Array.fill` and the array primitives were rewritten in assembly; `Array.sort`
and `stable_sort` are described in 4.5, `Printf` in 4.3, `Hashtbl.hash` in 4.6.

### 4.10 `Sys`: arguments and configuration

* `Sys.argv` is read from the start line `RUN:REM arg1, "arg 2", arg3` (the line
  must be exactly `RUN`, `:`, `REM` followed by the arguments, separated by
  commas; the unquoted ones are trimmed, a quoted one is taken verbatim);
  otherwise there are no arguments. `Sys.executable_name` is the name of the output file.
* `Sys.os_type` tells the Kernal release; `Sys.word_size` is 16 and
  `Sys.int_size` 15 (`Sys.max_string_length` is 509, `Sys.max_array_length` 255).
* **Configuration of the program** (non-standard, useful for `C64.Hw` and other
  modules): `Sys.heap_start`, `Sys.heap_end`, `Sys.stack_start` and
  `Sys.stack_end` are pairs `(page, offset)`, like the arguments of
  `Hw.Mem.peek_at` (an `int` has only 15 bits): the first address of the heap, the
  address that follows its last byte, the lowest address of the stack and the one
  that follows its highest byte. `Sys.kernal_off` is `true` for a program built
  with `-kernal-off` ([3.9](#39-memory-layout-the-kernal-banked-out-user-primitives)). They cost nothing in a program that does not use them.

## 5. The `C64` hardware library

### 5.1 Organization

The hardware libraries live in the `C64.*` namespace (`c64lib.cma`), with the
low-level API isolated in `C64.Hw.*`. There is **one compilation unit per
submodule**, with `c64.ml` as a facade of aliases, so that `ocamlclean` and the
tree shaker drop what a program does not use (also the submodules of `C64.Hw`
and `C64.Mcu`: `C64_hw_mem`, `C64_mcu_gpio`, ...). The library covers the user
port (the C64 as a microcontroller), the Kernal (`C64.Hw.Kernal`), `C64.Disk`
and `C64.Sd2iec` for files and directories on disk images and SD2IEC, graphics,
screen, sprites and sound. The register names and constants live in
`c64defs.asm`, extended with every register that a library needs.

### 5.2 Saturating arguments

Out-of-range values are clamped to the nearest edge of the interval instead of
raising an exception, so that the unsafe primitives become safe and the calls
from OCaml stay direct, without argument checks. Direct screen primitives and a
faster `locate` for the hires and multicolor modes follow from this.

### 5.3 Inline hardware access (`bcamlnat`)

* **`-O inline-hw`** (`-O time`): the calls of `Hw.Mem.peek_view`,
  `unsafe_poke`, `poke`, `Hw.Vic`, `Hw.Sid`, `Hw.Cia1`, `Hw.Cia2` and `Hw.Color`
  `peek` and `poke`, and of their `peek8`/`poke8` variants, whose address (or
  register offset) is an integer literal become a single load or store, about
  ten times faster than the call (a few bytes larger each). The value written can
  be any expression. `Mem.poke` (that checks the address at run time) is inlined
  only for the I/O area `$D000-$DFFF`: use `Mem.unsafe_poke` for other
  addresses. `peek_ram`, `peek_at` and `poke_at` are never inlined. The address
  must be a literal, or an expression on literals that the preprocessor folds
  ([7.3](#73-constant-folding)), like `0xD020 - 0x10000`.
* **`-O inline-hwvar`** (`-O time`): the same when the address is computed at run
  time, for `Hw.Mem.peek_view`, `peek8_view`, `unsafe_poke`, `unsafe_poke8` and
  for `peek`, `peek8`, `poke`, `poke8` of `Hw.Vic`, `Hw.Sid`, `Hw.Cia1` and
  `Hw.Cia2`: about 65 cycles saved per call, 6 to 20 bytes larger each.
  `Mem.poke` and `Mem.poke8` (they check the address), `Color` and the other
  primitives are not inlined.
* **`-O inline-sm`** (`-O time`): `Smallint.to_int`, `of_int` and
  `to_signed_int` are inline too (4 to 7 bytes larger each).

### 5.4 Memory, screen and graphics layouts

`Hw.Mem.peek_view` shows the memory as the CPU sees it, `peek_ram` the RAM only;
with `-kernal-off` ([3.9](#39-memory-layout-the-kernal-banked-out-user-primitives)) the two agree above `$A000`, and `Sys.kernal_off` tells
which case applies. In `$A000-$BFFF` `peek_ram` (and `peek ~ram:true`) switches off only the BASIC ROM, for a few
cycles and without SEI: IRQs and NMIs go on as usual and `Nmi.block` is not needed; elsewhere it switches all the
ROMs off and an NMI would find `$FFFA` in RAM, hence `Nmi.block` (it saves the NMI vector in use, the Kernal's or the stub of the `[%nmi]` handlers, and `Nmi.unblock` puts it back; both clear the CIA 2 interrupt mask, so a program with `[%nmi]` handlers must enable them again afterwards). `Hw.Mem.blit_ram` / `blit_at_ram` copy as `blit`
but read the RAM under the BASIC ROM, with the same protection (a long copy leaves the clock and the keyboard running). Addresses are given as (page, offset) pairs where an `int`
cannot hold them ([2.2](#22-integers)).

The graphics module `Gfx` has the 28 layouts of the VIC-II banks as a variant, named
by the address of the bitmap, with the position of the screen matrix as argument:
`Bmap2000` (bank 0), `Bmap4000` and `Bmap6000` (bank 1, bitmap at offset 0 or at
`$2000`), `BmapA000` (bank 2) and `BmapE000` (bank 3); for instance
`Gfx.init (Gfx.BmapA000 Gfx.Scr0000)` is the screen at `$8000` and the bitmap at `$A000`.
The old `Gfx.bank1`, `bank2` and `bank3` are deprecated aliases of `Bmap6000 Scr0000`,
`BmapA000 Scr0000` and `BmapE000 Scr0000`. The layout of bank 3 has the screen at `$C000`, the
sprite pointers at `$C3F8`, the sprite data in `$C400-$CFFF` (blocks 16 to 63)
and the bitmap at `$E000-$FF3F`; the I/O area `$D000-$DFFF` is not touched.
It is incompatible with `-stack-hi`, and the program must be built with
`-kernal-off -mem 0xBFFF` ([3.9](#39-memory-layout-the-kernal-banked-out-user-primitives)). The table of the layouts is in the
documentation of `Gfx` (`man 3bc C64`).
The type allows only valid layouts, but the memory of the program is known at run time
only, so `Gfx.init` checks the layout against the options of the program, read with `Sys`
(`Sys.heap_start`, `Sys.heap_end`, `Sys.stack_start`, `Sys.stack_end`,
`Sys.kernal_off`): if the screen matrix or the bitmap fall on the code, the heap or the
stack (for instance `BmapA000` in a program built without `-mem 0x7FFF`), or if
`BmapE000` is used without `-kernal-off`, it raises `Invalid_argument` instead of
drawing over the memory of the program. The `Sprite.define` functions do the same
for the block they are going to write.

### 5.5 Bytes without conversions (`Smallint`)

The functions of `C64` with `Smallint.t` and `Smallint.Vec.t` work on bytes with
no conversion from and to `int`: `peek8` and `poke8` of `Hw.Mem`, `Hw.Vic`,
`Hw.Sid`, `Hw.Cia1`, `Hw.Cia2` and `Hw.Color`, `Hw.Mem.fill8_at`, `Hw.Mem8`
(`peek`, `fill`, `to_vec`, `of_vec`: a module of its own, so that it is linked
only if used), `Sprite.define_vec` and `Disk.input_smallint`, `input_vec`,
`output_smallint` and `output_vec`.

### 5.6 Known fixes to remember

`Sound.frame_cycles` returns half the cycles of a frame so that it fits in 15
bits (PAL/NTSC detection); `clamp` does not link the polymorphic comparisons;
`Pulse.out` rejects values that would wrap to a negative number. These are
properties of the library, listed because the same pitfalls apply to your own
primitives ([10.1](#101-integers-are-15-bits)).

## 6. The SQL library `sqllib`

`sqllib.cma` (to be linked after `c64lib.cma`) is a small relational database on
a D64/D81 disk image, made of `Pager` (pages with an undo journal), `Btree`,
`Table` and `Sql`. `Sql` is the abstract syntax of SQL as an OCaml data type
(`Sql.stmt`; `Sql.Q` has the operators for the conditions): the statements are
OCaml data, so the program has no lexer and no parser. They can also be written
in SQL with `[%sql "..."]`, translated at compile time by `bcamlppx` ([7.5](#75-sql-statements-sql-)). The
limits of the implementation are in the documentation of `Sql`.

## 7. The preprocessor `bcamlppx`

### 7.1 PETSCII and ASCII literals

All string and character literals are converted to PETSCII ([2.4](#24-chars-and-strings)). The
directives of format strings are not converted; `[%petscii "..."]` and
`[%ascii "..."]` force the conversion of the literal they enclose, in either
direction. `man bcamlppx` has the details. A text such as `"100% done"` or
`"50% sure"` is not taken for a format directive when the `%` is followed by a
space.

### 7.2 Patterns

`[%ascii? ...]` and `[%petscii? ...]` can be used as patterns in a `match`, with
character and string constants, intervals and or-patterns.

### 7.3 Constant folding

`ocamlc` does not compute the operations on constants, and its integer literals
have 63 bits whereas BreadCaml integers have 15: `0xD020` does not fit, so
`Hw.Mem.peek (0xD020 - 0x10000)` would be rejected by the assembler. The
preprocessor computes, with exact arithmetic, the expressions whose operands are
integer literals, and replaces them by the result if it is a valid BreadCaml
integer: the operators `+ - * / mod land lor lxor lsl lsr asr`, `min`, `max`, and
the functions `~- ~+ lnot succ pred abs` (also nested: `(1 lsl 3) lor 2`).

Not folded: an operand or a result out of range (the expression keeps its
run-time meaning), a division by 0, a shift amount outside 0..14, `lsr` of a
negative number, literals with a suffix (`5l`, `5L`, `5n`), and everything inside
a local open (`M.(...)`, `let open M in ...`), where the operators may be those
of `M`. The operators must be the `Stdlib` ones: a global `open M` that redefines
`+` on integers is not seen by the preprocessor. Since the address becomes a
literal, `-O inline-hw` applies to it ([5.3](#53-inline-hardware-access-bcamlnat)).

### 7.4 Polymorphic variants

The tags are remapped to 15-bit hashes ([2.6](#26-variants-and-polymorphic-variants)). `bcamlc` and `bcamlnat` keep the
tags already assigned in a database file (`-db FILE`, by default the output name
with the `.db` suffix) that must be the same for every unit of the program and of
the libraries it uses; `bcamlppx -nodb` (used with `bcamlopt`) computes the
15-bit hashes directly and needs no database.

### 7.5 SQL statements (`[%sql "..."]`)

The preprocessor reads, at compile time on the host, the text of
`[%sql "SELECT title FROM books WHERE year >= :i(y)"]` and replaces it with the
expression that builds the statement with the functions of `Sql` (a value of
type `Sql.stmt`).

* **Statements**: `CREATE TABLE t (c INT, d CHAR(n), ...)`,
  `CREATE [UNIQUE] INDEX ON t (c, ...)`, `DROP TABLE t`,
  `INSERT INTO t VALUES (v, ...)`, `SELECT` (`*`, columns, `COUNT( * )`, `SUM`,
  `MIN`, `MAX`; `FROM t [JOIN u ON a = b] [WHERE ...] [ORDER BY c [ASC|DESC]]
  [LIMIT n]`), `UPDATE t SET c = e, ... [WHERE ...]`, `DELETE FROM t [WHERE ...]`,
  `BEGIN`, `COMMIT`, `ROLLBACK`.
* **Expressions**: integers, `'strings'` (a quote is written twice), columns (`c`
  or `t.c`), `+` and `-`; **conditions**: `= <> < <= > >=`, `LIKE 'pattern'`,
  `AND`, `OR`, `NOT` and parentheses. Keywords are not case sensitive, names are.
* **Values of the program**: `:i(e)` (`e` is an `int`), `:s(e)` (a `string`) or
  `:v(e)` (a `Table.value`); `:i` also works after `LIMIT` and `:s` after `LIKE`.
* **Limits**: only the statements above (no `GROUP BY`, subqueries, ...); a text
  that is not a string literal is not translated, so the statement must be written
  in the source and cannot be built at run time; a syntax error is reported as a
  compile-time error on the whole literal, with the position of the character in
  the message. The generated code refers to the modules `Sql` and `Table` by name
  (`Sql.Select`, `Sql.cref`, `Table.I`, ...): do not hide them with a local module
  of the same name. The statements are built with the constructors and the records
  of `Sql` and not with its functions (`Sql.select ~where ...`): the code is about
  1.8% smaller on a program of 11 statements (no calls, the constant parts are
  static data), and the functions are not linked if the program does not use them.
  The values are the same ones that the functions build.

### 7.6 Conditional compilation by compiler

The floating attributes `[@@@if COND]`, `[@@@elif COND]`, `[@@@else]` and
`[@@@endif]`, in implementations and in interfaces, keep or drop the items they
delimit before anything else is done to them (the strings of the condition are
not translated to PETSCII); they can be nested. A condition is made of
`backend = "name"`, `backend <> "name"`, `not`, `&&`, `||`, `true` and `false`,
where the name is the compiler that is running: `"bcamlc"`, `"bcamlnat"` or
`"bcamlopt"` (the libraries of the bytecode compilers are compiled once and
shared by `bcamlc` and `bcamlnat`: for them the name is `"bytecode"`):

```ocaml
[@@@if backend = "bcamlopt"]
let swap_bytes x = ((x land 255) lsl 8) lor (x lsr 8)
[@@@else]
external swap_bytes : int -> int = "my_swap_bytes"
[@@@endif]
```

`bcamlppx` takes the name from its option `-backend NAME`, which the three
compilers pass; a preprocessor used by hand must pass it too. Since the choice is
made before typing, it can differ in types, in `external` declarations and in
whole modules (for instance, `Sys.mli` and the library of `bcamlopt` use it).

`Sys.backend_type` is `Bcamlnat | Bcamlc | Bcamlopt | Other of string`.
In a program built by `bcamlopt` it is a constant that `ocamlopt` folds at
compile time: `if Sys.backend_type = Sys.Bcamlopt then a else b` keeps only one
of the two branches, and so does a `match`. In `bcamlc` and `bcamlnat` the
value is read at start-up (`Sys.conf 9`), so the test is done at run time.

### 7.7 CAD commands (`[%cad "..."]`)

`[%cad "LINE 0,0 100,50"]` is a command in the style of AutoCAD (lines, circles,
arcs, polygons, tangents, copies, transformations, areas and hatching) that
`bcamlppx` reads and computes on the host, at compile time, with floating point
numbers rounded to integers only at the end. The expression is replaced by calls
of `C64.Vec.load` (or, for a command with non-constant points or a single
segment, of `C64.Vec.add`) with the coordinates already computed (and it returns
the index of the first segment), so the program contains neither a parser nor any geometry,
and it works with all three compilers. The entities can be named
(`let a = [%cad "..."]`) and used by the next commands (`:e a`); with `HIDDEN`
they exist only in the preprocessor, as operands of other commands. The compiler
prints the total of the segments that the program adds.

The commands need `C64.Vec.init` to have prepared the scene (an arena of 9 bytes
per segment), and the segments are drawn and transformed by the functions of
`C64.Vec`: see [10.9](#109-vector-graphics-c64vec) for the scene and its cost, and
[10.9.1](#1091-cad-commands-computed-by-the-compiler-cad-) for the commands.

## 8. Writing primitives: heap allocation and GC safety


BreadCaml has two garbage collectors, chosen when the program is built with
`-gc`: **mark-and-compact** (the default; `memory_mc.asm`) and **stop-and-copy**
(Cheney[^1]; `memory_sc.asm`). Any call to `caml_alloc` may trigger a collection,
and with either collector a collection **moves every live block**. A primitive is
GC-safe if, at the moment of each `caml_alloc` call, it follows the rules below,
which hold for both collectors: they have the same roots and the same view of the
values in them, and differ only in how they work.

The audience of chapters [8](#8-writing-primitives-heap-allocation-and-gc-safety) to [11](#11-symbol-namespace) is the author of custom primitives (6502
assembly, ACME); they apply to all the compilers. Sections 8.1-8.7 are about heap
allocation and GC safety, [chapter 9](#9-calling-basic-rom-routines-floating-point-and-others) about calling BASIC ROM routines (including
where to copy the data passed to them), [chapter 10](#10-other-conventions) collects the remaining
conventions (integers, primitive table, purity, exit) and [chapter 11](#11-symbol-namespace) the reserved
symbol namespace.

| | mark-and-compact (default) | stop-and-copy |
|---|---|---|
| heap | one space, about 8/9 of the area between the globals and the stack holds data (the rest is the block map and a table)[^3] | two semi-spaces: only half of the area is usable |
| moving | live blocks slide down, **keeping their order** in memory | live blocks are copied to the other half in the order they are reached |
| zero page used by the collector | `GC`..`GC+9` (`$3E-$47`), `BLK`, `HEAP` (restored) | `GC`..`GC+7` (`$3E-$45`), `BLK`, `HEAP` |

Do not rely on the order of blocks in memory after an allocation, even though
mark-and-compact preserves it: the program may be built with the other
collector. `TMP` is never touched by either of them.


Two per-declaration attributes complete the section. `[@@prim_in ("bcamlopt", "%identity")]`
on an `external` replaces its primitive when the backend matches. It is needed only for the
`%` primitives (`%identity`, `%bytes_safe_get/set`, used by `Smallint` and `CamlinternalVec`),
which OCaml recognises only as the first name; to rename an ordinary primitive for bcamlopt
the two-name form of OCaml is enough: the first name is for the bytecode compilers, the second
for bcamlopt (the `c64_hw_*` modules use it: `"caml_nonstd_hw_vic_poke8" "caml_nonstd_hw_vic_poke"`,
so that the 8-bit `peek8`/`poke8` become the plain-int `peek`/`poke`).
`[@@val_in "bcamlopt"]` in an interface turns the `external` into a `val`, so that the
implementation can define it as an ordinary (inlinable) function. In bcamlopt a
`Smallint.t` is thus an ordinary int in 0..255 and no `caml_nonstd_smallint_*` primitive
is linked; the interface is unchanged. A difference: `Vec.get` out of bounds raises
`Invalid_argument` in bcamlopt, while the bytecode primitive does not check.

### 8.1 The root set

The collector updates the following locations (the *roots*):

| Root                                   | Notes                                       |
|----------------------------------------|---------------------------------------------|
| `ACCU`                                 | the accumulator                             |
| `ENV`                                  | the current environment / closure           |
| Caml stack, from `SP` up to `caml_stack_end` | the **live** part only (see [8.4](#84-why-only-the-live-stack-counts))        |
| Global table and global data           | scanned block by block                      |

Everything else is **not** a root and is **not updated**: `TMP`, `BLK`, `HEAP`,
the A/X/Y registers, other zero-page cells, the hardware stack (page 1), `PC`,
`XARGS`, `TRAPSP`, and any pointer you copied somewhere.

A 16-bit word in a root is interpreted by the collector as follows:

* **lsb = 1**: tagged integer, ignored;
* **lsb = 0** and **outside** the heap: ignored (code, static data, atoms, stack
  addresses such as `TRAPSP` frames);
* **lsb = 0** and **inside** the heap: pointer to **field 0** of a block (or to
  an infix block[^2]), which will be moved and updated.

So a root must never hold an arbitrary even value that happens to fall in the
heap range.

### 8.2 Rules, in short

1. **Before `caml_alloc`, every heap value you will still need afterwards must
   be reachable from a root**, and every root must hold a *valid value*: a
   tagged integer, or a pointer to field 0 of a block, or `caml_atom0`.
2. **Never keep, across a `caml_alloc`, a heap pointer in `TMP`, `BLK`, A/X/Y,
   another zero-page cell, or on the hardware stack** (`PHA`...). After the call
   it may be stale. `C = 1` on return means a GC happened. Reload such pointers
   from `ACCU`, `ENV` or `SP[i]` after the call.  (Non-pointer data in `TMP`
   survives: the collector does not use `TMP`.)
3. **`ACCU` must hold a valid value at the call.** In particular it must not be
   an *interior* pointer (e.g. to any *n*th field in a block, *n > 0*), nor a
   pointer whose high byte you decremented to access the block header (`DEC
   ACCU+1` `LDY #$FE` `LDA (ACCU),Y`...).  Restore it **before** `JSR
   caml_alloc`.
4. **Do not pop the primitive's arguments before allocating and then use them.**
   Arguments stay on the Caml stack until the primitive returns (`CCALL` pops
   them afterwards). A slot popped with `INC SP` lies *below* `SP`: it is dead,
   not scanned, not updated. Read `SP[i]` again **after** the allocation if you
   need the pointer. The same holds for any value you push: it is live only
   while it is at an address >= `SP`.
5. **The new block must be initialised with valid values before the next
   `caml_alloc`** if its tag is `< No_scan_tag` (251): the collector scans its
   fields. A tagged integer (e.g. `Val_zero`) is enough. Blocks with a
   non-scanned tag (`String_tag`, `Double_tag`, `Custom_tag`, ...) need only a
   correct size; their contents are not read.
6. **The new block must be reachable from a root before the next `caml_alloc`**
   *if you still need it*: `JSR caml_load_newblk` (ACCU := BLK) or store it into
   a stack slot. `BLK` is **not** a root. A block that is not reachable is
   simply collected.
7. **Size**: `X = 1..255` words. For zero-size use the atom (`caml_mkatom0`);
   never call `caml_alloc` with `X = 0`. Strings: at most 509 bytes.
8. **Pointers kept in roots must point to field 0** of a block. The only allowed
   exception is an *infix* pointer produced by `CLOSUREREC`

### 8.3 What `caml_alloc` does and returns

```asm
        ;; in:  A = tag, X = size (words, > 0)
        JSR caml_alloc
        ;; out: BLK = &Field(new,0),  A = X = size,  Y = 0,
        ;;      C = 1 iff a garbage collection took place,
        ;;      the header (tag, size) is written; the fields are NOT initialised.
```

* It clobbers the zero-page bytes starting at `GC` ($3E-$45; mark-and-compact
  also uses `$46-$47`, see [11.2](#112-other-zero-page-symbols)).
* `Y` is **not** required to be 0 on entry (e.g. `CLOSURE` calls it with `Y` =
  high byte of the code pointer): `caml_alloc` loads `Y = 0` before starting a
  collection, because the collector's loops rely on it. Anything *you* call
  that is not `caml_alloc` follows its own contract.
* If there is no room even after a collection it raises `Out_of_memory` (it does
  not return).
* There is no write barrier: the collector is not generational, so storing into
  a field of an old block needs no special action.

### 8.4 Why only the live stack counts

The collector scans the stack from `SP` to `caml_stack_end` (exclusive). The
area below `SP` is **dead** and is neither scanned nor updated. Never rely on
it, and never leave in the live area a word that is neither a tagged integer, a
valid pointer, nor an out-of-heap value.

### 8.5 Examples

Each example is a small, self-contained primitive. In all of them the Caml
arguments follow the usual convention: first argument in `ACCU`, the others on
the Caml stack (`SP[0]`, `SP[1]`, ...), popped by `CCALL` **after** the
primitive returns. `Y = 0` on entry.

**8.5.1 — clone a block (header access via hi-byte decrement of `ACCU`)**

`caml_clone`: `ACCU` = a block with at least one field (not an atom); returns a
shallow copy. The size and tag live in the two bytes just before field 0, which
the code reaches with `(ACCU),Y` and `Y = $FF/$FE` after decrementing `ACCU+1`.

**Wrong**

```
caml_clone
        LDY # -1                ;Y = $FF
        DEC ACCU + 1            ;ACCU+1 decremented: (ACCU),Y with Y = $FF/$FE
        LDA (ACCU),Y            ;  reaches the header (access to the size field)
        TAX                     ;X := size
        DEY
        LDA (ACCU),Y            ;A := tag
        LDY # 0
        JSR caml_alloc          ;WRONG: ACCU still has its hi byte decremented,
                                ;  so it is NOT a pointer to field 0 of a block.
                                ;  If a GC runs, the collector follows a bogus
                                ;  pointer (or misses the source block).
        TXA
        ASL
        TAY
        JSR caml_blkcpy         ;(Copies from ACCU: also wrong after the GC)
        JMP caml_load_newblk
```

**Right**

```
caml_clone
        LDY # -1
        DEC ACCU + 1            ;Temporary hi-byte decrement, only to read the
        LDA (ACCU),Y            ;  header: size...
        TAX                     ;X := size
        DEY
        LDA (ACCU),Y            ;...and tag, A := tag
        INC ACCU + 1            ;RESTORE ACCU before allocating (INC does not
        LDY # 0                 ;  change A): ACCU = pointer to field 0 again
        JSR caml_alloc          ;ACCU is a valid root: updated if a GC runs
        TXA                     ;A := size (caml_alloc returns A = X = size)
        ASL
        TAY                     ;C:Y := 2 * size = no. of bytes to copy
        JSR caml_blkcpy         ;Copy from ACCU (post-GC address) to BLK
        JMP caml_load_newblk    ;ACCU := the copy
```

**8.5.2 — box element 1 of a float array (internal pointer to field n, n > 0)**

`caml_second_float`: `ACCU` = float array (at least 2 elements); returns a new
boxed float holding element 1. Element 1 starts at `Field(ACCU, 3)`, i.e. 6
bytes (`2 * Double_wosize`) after the start of the block.

**Wrong**

```
caml_second_float
        LDA ACCU
        CLC
        ADC # 2 * Double_wosize ;ACCU := &Field(ACCU,3): the pointer is used as
        STA ACCU                ;  an internal pointer to field n, n > 0
        BCC +
        INC ACCU + 1
+       LDX # Double_wosize
        LDA # Double_tag
        JSR caml_alloc          ;WRONG: ACCU does not point to field 0 of a
                                ;  block. If a GC runs, it treats ACCU as the
                                ;  start of a block (reads a bogus header) and
                                ;  the array is not updated correctly.
        +caml_move_float ACCU, BLK
        JMP caml_load_newblk
```

**Right**

```
caml_second_float
        LDX # Double_wosize
        LDA # Double_tag
        JSR caml_alloc          ;ACCU = start of the array: valid root,
                                ;  updated by the GC if one runs
        LDA ACCU                ;Only NOW build the internal pointer to
        CLC                     ;  Field(ACCU,3): no allocation follows
        ADC # 2 * Double_wosize
        STA ACCU
        BCC +
        INC ACCU + 1
+       +caml_move_float ACCU, BLK  ;Float(BLK) := Float(&Field(ACCU,3))
        JMP caml_load_newblk    ;ACCU := the new box (overwrites the internal
                                ;  pointer)
```

**8.5.3 — build a pair (argument pointer cached in `TMP`, argument slot popped)**

`caml_pair`: `ACCU` = `a`, `SP[0]` = `b`; returns the pair `(a, b)`.

**Wrong**

```
caml_pair
        LDA (SP),Y              ;1) b is copied into TMP before the
        STA TMP                 ;   allocation: TMP is not a root, so it
        INY                     ;   is stale if a GC runs
        LDA (SP),Y
        STA TMP + 1
        LDA SP                  ;2) The primitive pops b's slot itself: the
        CLC                     ;   slot is now below SP (dead, not scanned
        ADC # 2                 ;   nor updated), and CCALL will pop it AGAIN
        STA SP                  ;   after the return, corrupting the stack
        BCC +
        INC SP + 1
+       LDX # 2
        LDA # 0
        LDY # 0
        JSR caml_alloc          ;WRONG: b may have moved; TMP keeps the old
		                        ;  address.
        ...                     ;Store ACCU and TMP in the new block
```

**Right**

```
caml_pair
        LDX # 2
        LDA # 0
        JSR caml_alloc          ;a is in ACCU and b is in SP[0] (a live stack
                                ;  slot): both are roots, both are updated
        LDA ACCU                ;Field(new,0) := a  (read after the allocation)
        STA (BLK),Y             ;Y = 0 after caml_alloc
        INY
        LDA ACCU + 1
        STA (BLK),Y
        LDY # 0
        LDA (SP),Y              ;Field(new,1) := b, read from the stack AFTER
        LDY # 2                 ;  the allocation (post-GC address)
        STA (BLK),Y
        LDY # 1
        LDA (SP),Y
        LDY # 3
        STA (BLK),Y
        LDY # 0
        JMP caml_load_newblk    ;ACCU := (a, b); CCALL pops b's slot afterwards
```

**8.5.4 — build the list `[x; y]` (new block only in `TMP`, uninitialised field across a second allocation)**

`caml_two_list`: `ACCU` = x, `SP[0]` = y; returns `[x; y]` (two cons cells,
tag 0, size 2;`[]` is `Val_zero`).

**Wrong**

```
caml_two_list
        LDX # 2
        LDA # 0
        JSR caml_alloc          ;cell1
        LDA BLK
        STA TMP                 ;1) cell1 addr. kept only in TMP/BLK: not roots!
        LDA BLK + 1
        STA TMP + 1
        LDA ACCU                ;Field(cell1,0) := x
        STA (BLK),Y
        INY
        LDA ACCU + 1
        STA (BLK),Y             ;2) Field(cell1,1) left uninitialised!
        LDX # 2
        LDA # 0
        LDY # 0
        JSR caml_alloc          ;WRONG: 1) cell1 is not reachable from any root,
                                ;  so a GC discards it and TMP becomes stale;
                                ;  2) even if it were reachable, the collector
                                ;  would scan its uninitialised Field(1) as if
                                ;  it were a pointer.
```

**Right**

```
caml_two_list
        LDX # 2
        LDA # 0
        JSR caml_alloc          ;cell1 (fields not yet valid, but no allocation
                                ;  happens before they are filled)
        LDA ACCU                ;Field(cell1,0) := x
        STA (BLK),Y
        INY
        LDA ACCU + 1
        STA (BLK),Y
        INY
        LDA # <Val_zero         ;Field(cell1,1) := [] : a valid placeholder
        STA (BLK),Y             ;  (tagged integer) until the real tail exists
        INY
        LDA # >Val_zero
        STA (BLK),Y
        LDY # 0
        JSR caml_load_newblk    ;ACCU := cell1: now a root (and fully valid)
        LDX # 2
        LDA # 0
        JSR caml_alloc          ;cell2. A GC may run: ACCU (cell1) is updated
        LDY # 0
        LDA (SP),Y              ;Field(cell2,0) := y, read from SP[0] after
        STA (BLK),Y             ;  the allocation
        INY
        LDA (SP),Y
        STA (BLK),Y
        INY
        LDA # <Val_zero         ;Field(cell2,1) := []
        STA (BLK),Y
        INY
        LDA # >Val_zero
        STA (BLK),Y
        LDY # 2                 ;Field(cell1,1) := cell2, with cell1 reloaded
        LDA BLK                 ;  from ACCU (updated by the GC)
        STA (ACCU),Y
        INY
        LDA BLK + 1
        STA (ACCU),Y
        LDY # 0
        RTS                     ;ACCU = cell1 = [x;y]
```

**8.5.5 — wrap a value (pointer saved on the 6502 hardware stack)**

`caml_wrap`: `ACCU` = v;returns a new 1-field block (tag 0) containing v.

**Wrong**

```
caml_wrap
        LDA ACCU
        PHA                     ;v saved on the hardware stack (page 1):
        LDA ACCU + 1            ;  not a root, never updated by the GC
        PHA
        LDX # 1
        LDA # 0
        JSR caml_alloc          ;WRONG: if a GC runs, the saved copy of v
        PLA                     ;  is stale (old address)
        STA (BLK),Y             ;(Y = 0: this stores the hi byte first: also a
        ...                     ;  bug, kept here only for brevity)
```

**Right**

```
caml_wrap
        LDX # 1
        LDA # 0
        JSR caml_alloc          ;ACCU = v is a root: updated if a GC runs
        LDA ACCU                ;Read v AFTER the allocation
        STA (BLK),Y             ;Field(new,0) := v   (Y = 0)
        INY
        LDA ACCU + 1
        STA (BLK),Y
        LDY # 0
        JMP caml_load_newblk    ;ACCU := the new block
```

### 8.6 Checklist before each `JSR caml_alloc`

- [ ] `ACCU` and `ENV` hold valid values (integers or pointers to field 0).
- [ ] No `DEC ACCU+1`-style shifted or interior pointer is in any root.
- [ ] Every argument I still need is still on the stack at an address >= `SP`.
- [ ] No heap pointer is cached in `TMP`, `BLK`, A/X/Y, other zero-page cells or
      on the hardware stack.
- [ ] If a block I allocated earlier is still needed, it is in `ACCU` or on the
      stack, and its fields (tag < 251) already hold valid values.
- [ ] `X` is in `1..255`.

### 8.7 Checklist after `JSR caml_alloc`

- [ ] Reload every needed heap pointer from `ACCU`, `ENV` or `SP[i]` (the cached
      copies may be stale; `C = 1` tells you a GC ran).
- [ ] Initialise the new block's fields before any further allocation.
- [ ] Put the new block in `ACCU` (`caml_load_newblk`) or on the stack as soon
      as it must survive another allocation.

## 9. Calling BASIC ROM routines (floating point and others)

The floating point primitives rely on the routines of the C64 BASIC ROM
(`C64_FADDT`, `C64_FMULT`, `C64_EXP`, `C64_FCOMP`, `C64_GIVAYF`, `C64_FOUT`...,
see `c64defs.asm`). A custom primitive may call them too, but the following
rules must be observed. (KERNAL routines, e.g. `C64_CHROUT`, are always visible
and are called with a plain `JSR`: the rules below concern the BASIC ROM only.)

### 9.1 Always call them through `+caml_JSR_BASROM`

```
        +caml_JSR_BASROM C64_EXP        ;never: JSR C64_EXP
```

If the program, stack included, reaches `$A000` (`caml_stack_end > C64_BASROM`,
flag `caml_basic_rom_overlap` set by the loader), the BASIC ROM is kept
*switched off* and the RAM under it is visible. The macro switches the ROM on
around the call, using a wrapper in safe memory if the calling code itself
lies in `$A000-$BFFF`. If there is no overlap it expands to a plain `JSR`.
In every case `A` and the status flags returned by the ROM routine reach the
caller unchanged, and `X`, `Y` are not touched by the wrapper. The expansion
has a size which depends on the address where it is assembled (3, 9 or 15
bytes): do not assume it in branch distances.

### 9.2 Operands read by the ROM must not be in `$A000-$BFFF`

With the ROM switched on, a ROM routine that *reads* an address in
`$A000-$BFFF` reads the ROM, not the RAM under it. A float block, or a string,
passed by address (`MOVFM`, `FADD`/`FSUB`/`FMUL`/`FDIV`/`FCOMP`/`FPWRT` with
`A`/`Y` = address, `FIN`, `STROUT`...) may be there. Under
`!ifdef caml_basic_rom_overlap`, copy the operand to the zero page first and
pass the address of the copy (as `caml_compare_val_double_tag` does for
`FCOMP`):

```
!ifdef caml_basic_rom_overlap {
        LDY # 4                         ;copy the 5 bytes of the float
-       LDA (.V2),Y                     ; to TMP + 8 .. TMP + 12
        STA TMP + 8,Y
        DEY
        BPL -
        LDA # TMP + 8                   ;A/Y = address of the copy
        LDY # 0
} else {
        LDY .V2 + 1                     ;A/Y = address of the float
        LDA .V2
}
        +caml_JSR_BASROM C64_FCOMP
```

Writing is not a problem: stores always go to the RAM (`MOVMF` into a heap block
is fine). Remember that the GC may move the block: the copy must be made from
a pointer reloaded from `ACCU`/`SP[i]` (see sections [8.2](#82-rules-in-short)-[8.7](#87-checklist-after-jsr-caml_alloc)). Where to put the
copy is the subject of 9.6.

### 9.3 Float operands: use `caml_float_unop` / `caml_float_binop`

A float block is 6 bytes: the 5 bytes of the C64 MFLPT number and a *flag byte*
(`Float_flag`): 0 finite, `Fl_pinf`, `Fl_ninf`, `Fl_nan` (see `loader.asm`).
The ROM knows nothing of infinity and nan, so `caml_float_unop` (copy `ACCU` to
FAC) and `caml_float_binop` (copy `SP[0]` to FAC and `ACCU` to ARG) return
`C = 1` if an operand is special: the primitive must then handle that case
without calling the ROM (`JMP caml_float_special1` / `caml_float_special2` for
the standard operations, or its own code). Skeleton of a unary primitive:

```
!ifdef caml_PRIM__my_exp {
my_exp
        JSR caml_float_unop             ;FAC := ACCU; C=1 if inf or nan
        BCC @fin
        LDX # Fu_EXP                    ;special value: standard behaviour of exp
        JMP caml_float_special1         ; (or write your own code and RTS)
@fin    LDX # Fo_EXP                    ;if the ROM overflows: return +infinity
        STX caml_float_overflow__op
        +caml_JSR_BASROM C64_EXP
        JMP caml_float_alloc_result     ;new float := FAC, ACCU := new float
}
```

`caml_float_alloc_result` allocates the result and copies FAC into it; the GC
does not touch FAC/ARG, so allocating between the ROM operation and `MOVMF` is
safe. Both `unop` and `binop` must be called **directly** from the primitive
(one `JSR` level): they save the CPU stack pointer that the overflow handler
will restore (see [9.5](#95-errors-raised-by-the-rom-never-come-back)), so nothing may be left on the hardware stack between
that call and the ROM call.

### 9.4 Zero page used by the ROM routines

The FP routines of the ROM clobber, besides FAC/ARG: `$12`, `$22-$2A`, `$47`
(`FOUT` overwrites it), and the whole area from `TMP + 9` (`$56`)
to `TMP + 37` (`$72`): `FAC` is at `TMP + 20 .. TMP + 26`, `ARG` at
`TMP + 28 .. TMP + 34`. The table at the top of `stdlib_floats.asm` lists every
location. Consequently:

- do not keep anything across a ROM call in `TMP + 9 ... TMP + 37`: `TMP + 0 .. 8`
  and `TMP + 10 .. 14` are not touched by the arithmetic routines (the
  PETSCII conversion routines, `FIN`/`FOUT`, use `TMP + 15 .. 19`);
- the runtime registers (`ACCU`, `SP`, `ENV`, `TRAPSP`, `XARGS`, `GC`, `HEAP`,
  `BLK`) are not used by the ROM FP routines, with the sole exception of
  `FOUT`, which overwrites `$47`.

### 9.5 Errors raised by the ROM never come back

The loader redirects the BASIC error vector (`C64_IERROR`) to `caml_syserr`.
If a ROM routine fails, control goes to `caml_syserr` with the error number in
`X`, and **does not return to the primitive**:

| BASIC error | Result |
|---|---|
| DIVISION BY ZERO | `Division_by_zero` |
| ILLEGAL QUANTITY | `Invalid_argument "ILLEGAL QUANTITY"` |
| OUT OF MEMORY | `Out_of_memory` |
| OVERFLOW | see below |
| any other | `Sys_error` with the BASIC message |

The exception is raised with the CPU stack reset to its value at program start
(`caml_hw_stack_ptr`): so, before a ROM call, do not leave anything that must be
undone on the hardware stack or in memory (e.g. an `SEI`, a modified vector, a
bank switch...).

**OVERFLOW.** If `caml_float_overflow__op` holds a known operation (`Fo_ADD`,
`Fo_MUL`, `Fo_POW`, `Fo_EXP`, `Fo_STR`), `caml_float_overflow` computes the
infinity with the right sign, restores the CPU stack pointer saved by
`caml_float_unop`/`binop` and returns +-infinity *to the caller of the
primitive*. With `Fo_NONE` it returns to `caml_syserr`, which raises
`Sys_error "OVERFLOW"`. The contract is:

- `caml_float_unop` and `caml_float_binop` set `caml_float_overflow__op` to
  `Fo_NONE` and save the stack pointer: a primitive whose operation has no
  rule for the sign of infinity just calls the ROM (the error is raised);
- a primitive whose operation matches one of the `Fo_*` rules sets
  `caml_float_overflow__op` after `unop`/`binop`, as in the skeleton above;
- a primitive that calls a ROM routine which may overflow **without** going
  through `unop`/`binop` (nor `float_of_string`) MUST set both
  `caml_float_overflow__op` (to `Fo_NONE`, normally) and `caml_float_overflow__sp`
  (`TSX : STX caml_float_overflow__sp`, executed in the primitive itself: the
  `INX : INX` in `unop`/`binop` account for their own return address).
  `caml_float_overflow__op` is reset only after an overflow has been handled,
  not after a normal return: a stale value would make the handler use a stale
  stack pointer.

### 9.6 Where to copy the data passed to ROM routines

Never leave a ROM operand, or the buffer a ROM routine writes to, in the
primitive's own code or data area (`!fill`, `!byte`...: if the program reaches
`$A000` they may lie under the ROM, and the ROM would read itself), nor in the
heap or the global data (same problem, and the GC moves them). Use a scratch
area in RAM that is always visible and that satisfies all of the following:

1. it is **below `$A000`** and outside the program: zero page and pages 1-3
   qualify, the program starts at `$0801`;
2. it is **not written by the ROM routine** you are about to call ([8.4](#84-why-only-the-live-stack-counts));
3. it is **not in use** by the runtime, the standard library or data that must
   survive the call.

The areas, from the smallest:

| Area | Size | Use and caveats |
|---|---|---|
| zero page cells of `TMP` that the FP routines leave alone ([8.4](#84-why-only-the-live-stack-counts)) | a few bytes | enough for one 5-byte float operand. |
| low page 1, above the ROM's own output | 10-16 bytes | the ROM builds the `FOUT` result at `$0100` and uses the area above it for conversions: use it only when no `FOUT` result is needed (`stdlib_format.asm` keeps two 5-byte floats at `$0110` and `$0115`). This relies on the CPU stack, which grows down from the top of the page, not reaching it: keep `JSR` nesting shallow. |
| BASIC input buffer, `C64_BUF` (`$0200-$0258`) | 89 bytes | the natural place for strings passed to `FIN`/`STROUT`-like routines (up to 88 characters + the terminating 0). It holds the command line read by `Sys.argv` until module `Sys` is initialised (`caml_nonstd_sys_argv`), so do not overwrite it before that; the float conversions in `stdlib_floats.asm` already use it. |
| `$02A7-$02FF` | 89 bytes | **in use**: the runtime saves the zero page there at start and restores it at exit (78 bytes with bcamlopt, 35 with bcamlc and bcamlnat); do not use it for scratch data. |

| cassette buffer, `C64_TBUFFR` (`$033C-$03FB`) | 192 bytes | not used by the runtime, the standard library or c64lib; free unless the program does tape I/O. The best choice for large or long-lived scratch data. |

Procedure: reload the source pointer from a root (`ACCU`, `SP[i]`) *after* any
`caml_alloc`, copy to the scratch area, pass its address (`A`/`Y`, or `$7A/$7B`
for `FIN`), call the ROM routine with `+caml_JSR_BASROM`. If the routine writes
a result into the area, allocate the heap block **first**, then copy the result
into it with the pointer reloaded again.

### 9.7 Checklist for ROM calls

- [ ] `+caml_JSR_BASROM`, never a bare `JSR`, for BASIC ROM routines.
- [ ] Memory operands copied to a scratch area ([8.6](#86-checklist-before-each-jsr-caml_alloc)) under
      `caml_basic_rom_overlap`, from pointers reloaded after any `caml_alloc`;
      never to the primitive's own code/data area, the heap or the globals.
- [ ] Float arguments loaded with `caml_float_unop`/`caml_float_binop`, called
      directly from the primitive; special values handled when `C = 1`.
- [ ] `caml_float_overflow__op` set for the operation (or left `Fo_NONE`).
- [ ] ROM multiply and the routines that use it (`EXP`, `LOG`, `SIN`, `COS`, `TAN`,
      `ATN`, `SQR`, `FPWRT`, `POLY1`, `POLY2`) called through `+caml_JSR_FP rom, fix`,
      so that `-fix-fmul` can replace them.
- [ ] Nothing kept in `TMP + 9 .. TMP + 37`, `$12`, `$22-$2A`, `$47-$48` across
      the call; nothing on the hardware stack to be undone after it.

## 10. Other conventions

### 10.1 Integers are 15 bits

`Val_int` values range from -16384 to 16383. A raw
16-bit quantity (a cycle count, an address, a word read from the hardware) that
is shifted into `Val_int` silently wraps if it exceeds that range: return a
scaled value (e.g. `Sound.frame_cycles` returns half of the cycles of a frame,
at most 10140) or split it into two results. In OCaml code the assembler
rejects literals out of range (`BGTINT n p: n out of range`).

### 10.2 At most 256 primitives per program

`CCALL` receives the primitive's index
in a single byte and uses it to read the low/high address tables. The primitives
declared with `external` in the linked modules count, plus those that the
compiler generates itself (string and array accessors, polymorphic comparison,
...). The primitives that the program never calls (because `bcamlnat`
replaced every call with inline code, see `-O inline-hw`, `inline-hwvar`,
`inline-sm`, `kdiv-smint`) have no entry in the table and are not counted: the
others are numbered consecutively. The `Prim.jumptbl` line of `-showmem` is the
table (two bytes per entry).

### 10.3 Purity and `ocamlclean`

`ocamlclean` may delete a call whose result is not
used, only for the primitives listed as free of side effects
(`Prim.no_side_effect`, see `ocamlclean-prim.patch`). Add a new primitive there
only if it neither changes memory or hardware state nor *consumes* anything
(keyboard, input stream, collision registers that clear when read), and does not
raise exceptions the program could depend on.

### 10.4 Polymorphic comparison is expensive

`<`, `=`, `compare`... on a type the
compiler does not know to be `int`/`char` call `caml_compare_val`, about 1 KB of
code. Annotate the types (`(x : int)`) in library code; `tools/polycmp` lists the
places where the compiler generates a generic comparison.

### 10.5 Primitives that do not return

`caml_sys_exit` shows the pattern: put the
exit code in `C64_SAREG/C64_SXREG`, restore the CPU stack pointer
(`LDX caml_hw_stack_ptr : TXS`) and `JMP caml_end`. Do the same for a primitive
that must abandon the current computation; anything left on the hardware stack
is discarded.

A program that uses only the standard library gets a shorter exit: `caml_end`
(loader.asm) resets the VIC, SID, CIA and the Kernal vectors (`RESTOR`,
`IOINIT`, `VICINIT`) and restores the VIC colors and memory control only if the
program can have changed them, i.e. if it links a routine of c64lib
(`tools/mkdepends` sets `caml_AUX__caml_hw_exit` from the used primitives), has
assembly files of its own or IRQ handlers, or uses `-kernal-off`. The BASIC
program pointer (`$7A/$7B`) is not saved: `float_of_string` restores it by
itself. An assembly routine of the user that calls `FIN` or `CHRGET` must do the
same.

### 10.6 Interrupt handlers in assembly (`C64.Hw.Irq`, `C64.Hw.Nmi`)

An interrupt handler is an assembly routine of the program; OCaml only tells the
runtime which routine serves which source. There is no way to call an OCaml
function from an interrupt: the interpreter, the collector and the compiled
code are not reentrant, and a handler that allocates or raises cannot be made
safe. So the handler is a plain `JSR`/`RTS` routine, as fast as you write it, the
same on `bcamlc`, `bcamlnat` and `bcamlopt`.

```ocaml
let () = [%irq "my_irq"] C64.Hw.Irq.Raster      (* handler: label my_irq *)
```

`[%irq "label"]` is an extension of the BreadCaml preprocessor (`bcamlppx`): it
stands for a function `C64.Hw.Irq.source -> unit` that registers the routine `label`;
`[%nmi "label"]` is the same for the NMI sources, of type `C64.Hw.Nmi.source -> unit`.
The compiler adds a small routine, `caml_irq__label`, that gives the address of
`label` to the runtime, and the assembler resolves it: `label` must be a global
label of an `.asm` file on the command line (not in a `!zone`'s local namespace,
so not starting with `.` or `@`). With `bcamlc`/`bcamlnat` the `[%irq "..."]` must
be in a `.ml` file given on the command line (the compiler looks for them there to
give the host linker a dummy definition). The name is limited to letters, digits
and `_`.

`C64.Hw.Irq.clear s` removes the routine from the source `s`. The sources of
`C64.Hw.Irq` are `Cia1_a` (timer A of the CIA 1, that is the system tick at 60/50
Hz), `Cia1_b`, `Raster`, `Sprite_bg`, `Sprite_sprite`, `Light_pen`; those of
`C64.Hw.Nmi` are `Cia2_a` and `Cia2_b` (the CIA 2 timers, on the NMI line), with
`C64.Hw.Nmi.clear`. One routine per source. (`C64.Irq` is still there as a
deprecated alias of `C64.Hw.Irq`; the constructors `Cia2_a` and `Cia2_b` have moved
to `C64.Hw.Nmi`, and `[%irq] ... Cia2_a` becomes `[%nmi] ... C64.Hw.Nmi.Cia2_a`.)

The runtime chains a stub to the IRQ vector (`$0314`) and, if a CIA 2 source is
registered, to the NMI vector (`$0318`): it reads (and so acknowledges) the ICR of the CIA,
acknowledges the bits of `$D019` that it serves, calls the routines of the sources
that have fired, and goes on to the Kernal handler, so the keyboard scan and the
clock keep working. The RESTORE key still goes to the Kernal. The vectors are put
back when the program ends. The stub does **not** program the hardware: the timer,
the ICR mask of the CIA (`C64.Hw.Cia1`, `C64.Hw.Cia2`), `$D01A` and the raster line
of the VIC (`C64.Hw.Vic`) are set by the program. An interrupt that is enabled with
no routine registered is not acknowledged and blocks the machine; the other way
round, mask the interrupt before `clear`.

The routine runs in interrupt context, with the I flag set, and may change A, X
and Y. It must not use the heap or OCaml values, nor the memory of the runtime
(see the zero page map of the compiler in use), and must be short: it delays the
main program and the other interrupts. Data for the program go in an area of the
routine's own, read by the program with a primitive of yours ([chapter 8](#8-writing-primitives-heap-allocation-and-gc-safety)), that
masks the interrupts (`SEI` ... `PLP`) during a multi-byte reading; a flag byte
can serve as a semaphore. In a program that does not allocate memory in an
interrupt there is nothing else to worry about: the GC never sees the routine.

Cost: about 750 bytes (`bcamlopt`), 870 bytes (`bcamlnat`) or 930 bytes (`bcamlc`)
for the stubs and the registration (measured on a program that registers one
routine and prints a string, against the same program without the registration),
a few more for each `[%irq]` or `[%nmi]` in the program, nothing if `C64.Hw.Irq` and
`C64.Hw.Nmi` handlers are not used.

A complete example, with a raster routine timed to the cycle (split screen: bitmap
on top, text below), is in `examples/irq/`: `splitscreen.asm` and `splitscreen.ml`.
It shows how to wait for a raster line inside the routine, why the CIA 1 timer
interrupt must be switched off in such a program, and how long the stub takes to
call the routine (about 2 raster lines on VICE).

#### 10.6.1 Music in the background (GoatTracker)

The music of a program can be composed with [GoatTracker 2](https://sourceforge.net/projects/goattracker2/)
(GPL-2-or-later, like BreadCaml) and played by its own player, which the
relocator (`gt2reloc`) packs with the tune at the address you give it. BreadCaml
does not include or change GoatTracker: it is only a build tool. The player is called by an
interrupt routine, once per frame, and the OCaml program goes on with its work:

* the player has an `init` at its first address (`A` = subtune, from 0) and a `play`
  at that address + 3, which must be called once per frame; with the options of the
  relocator for sound effects (and volume) there are two more entries, at + 6 and + 9
  (the readme of GoatTracker, section 5.1, describes them);
* it uses **two consecutive zero page bytes**, that you choose when you pack it.
  The runtime of the three compilers does not use `$F7-$F8` (nor `$F9-$FA`): they are
  the RS-232 buffer pointers of the Kernal, which matter only if the program opens the
  RS-232 channel. With those two bytes the player needs no zero page swap and
  costs nothing but the cycles of one `play` per frame;
* the player goes **above the heap**, where the default `-mem` leaves room: `$C000`.

`examples/sound/` has the three small routines of the glue (`gtmusic.asm`):
`music_install` copies the tune from the program to its address (the `.prg` is
not padded up to `$C000`), `music_init` calls `init`, and `music_irq` is the handler
registered with `[%irq "music_irq"] C64.Hw.Irq.Cia1_a` (the system tick, 50/60 Hz: the
Kernal goes on with the keyboard and the clock). Call `init` **before** registering
the handler. The relocator is run on your computer, for example
`gt2reloc song.sng tune.prg -Z F7 -W C0` (the options listed here are those of `ltreloc`, a
relocator of the same family: check them with the help of your `gt2reloc`), and the file goes into the program with
`!pseudopc MUSIC_BASE { !binary "tune.prg",,2 }` (the first two bytes of a `.prg` are its
load address). The tune in the example is a **stand-in** (a note every 16 frames, read
through the zero page pointer, to show that the pointer and the runtime do not
interfere): it is not a GoatTracker player, and no real GoatTracker tune was run. The output of
`gt2reloc` and the player entries come from the documentation of GoatTracker.

Measured on VICE with the stand-in: the OCaml program (the primes below 500, five times)
and the music run together with `bcamlc`, `bcamlnat` and `bcamlopt`, the result is the
same and the player is called 591, 318 and 134 times during the work (the slower
the compiler, the longer it takes). The sound itself was not heard: the SID registers
cannot be read back.

### 10.7 RAM expansion: REU, RAD and clones (`C64.Reu`)

The REC chip of the Commodore REU 1700/1750/1764 and of the compatible units
(CLD Super 1750, CMD 1750/1750XL, the RAD cartridge, that emulates a REU of up to
16 MB) copies blocks between the C64 memory and a RAM that the CPU cannot see.
`C64.Reu` programs its registers (`$DF00-$DF0A`) and works like a block device: the
data are copied to and from the memory of the program; code is not run from the
REU and objects are not allocated in it (no overlays, no virtual heap). A transfer
is atomic for the program and for the GC: it takes place inside a primitive, while
the address of a `bytes` is valid.

```ocaml
module R = C64.Reu
let () =
  if R.detect () then begin
    let n = R.banks () in                      (* 64 KB banks: 2, 4, 8 ... 256 *)
    let a = R.addr ~bank:1 ~page:0 ~off:0 in
    R.stash_bytes a (Bytes.of_string "hello");  (* RAM -> REU *)
    let b = Bytes.create 5 in
    R.fetch_bytes a b;                          (* REU -> RAM *)
    ...
  end
```

* **Addresses.** OCaml integers have 15 bits, so a C64 address is a pair
  `~page ~off` (as in `C64.Hw.Mem.*_at`) and a REU address is an abstract
  `C64.Reu.addr`, built with `addr ~bank ~page ~off` (bank 0..255, 64 KB each;
  `add` moves it by up to 16383 bytes). One transfer is at most 16383 bytes. The
  size of the REU is given in banks (the size in KB would not fit in 15 bits).
* **Operations.** `stash` (C64 to REU), `fetch` (REU to C64), `swap`, `verify`;
  the `_bytes` versions work on a `bytes`. `fetch` and `swap` write into the C64
  memory and raise `Invalid_argument` below the end of the stack and heap, like
  `Hw.Mem.poke`.
* **Detection.** `detect` writes patterns in the registers `$DF02-$DF08` and reads
  them back; it does not start a DMA and does not touch `$DF1B-$DF1F`, where the UCI
  of the 1541 Ultimate overlaps the REC. `banks` probes the first byte of banks 1,
  2, 4... (it assumes a power of two size, as all the units have) and restores the
  bytes. A read of an address with no memory returns the last value that went
  through the data latch of the REC, so the probe empties the latch before it reads.
* **What the DMA sees.** What the CPU sees, with the BASIC ROM switched off for the
  duration of the transfer: a bitmap in `$A000-$BFFF` is stashed from the RAM under
  the ROM, and a `fetch` writes there too. The I/O area is visible (`~page:0xD8`
  is the color RAM, whose high nibbles are meaningless); the Kernal ROM is seen
  if it is on, so use `-kernal-off` for a bitmap in bank 3. The
  chapter on interrupts ([10.6](#106-interrupt-handlers-in-assembly-c64irq)) applies: the CPU is stopped for about one cycle per byte,
  so 8000 bytes delay an IRQ by less than half a PAL frame (19656 cycles); move
  the large blocks in the vertical blanking.
* **`Reu.Store`** reserves `count` consecutive slots of `slot_size` bytes in the
  REU (a linear arena, no `free`; `Store.release ()` forgets everything). With
  `slot_size = 256` it is a RAM disk (block `i` is slot `i`). `put`, `get`, `swap`
  and `verify` move a slot from and to the C64 memory (`~page ~off`), the `_part`
  versions a range of it (which may span several slots: one DMA moves `n` slots),
  `put_bytes` and `get_bytes` a `bytes`.
* **`Reu.Gfx`** keeps whole pictures in a slot of 10240 bytes (bitmap 8000, screen
  matrix 1000, color RAM 1000): `save`, `restore`, and `flip`, that exchanges the
  displayed picture with the slot in one DMA per area (a page flip, with no copy
  loop). The layout is the one given to `C64.Gfx.init`; `~color:false` leaves
  the color RAM alone.
* **`Reu.Sprite`** keeps sprite definitions in slots of 64 bytes (`define` fills a
  slot from an array of 63 bytes) and copies them to the block `blk` of the VIC bank
  of `C64.Sprite.setup` with `load` (or `n` consecutive slots to `n` consecutive
  blocks), `save` or `swap`. For an animation `load` the next frame in the block the
  sprite shows: the pointer does not change.

The module is tested on VICE 3.10 with REUs of 128 KB to 16 MB, with and without
the unit (`detect` is `false`, `banks` is 0, `Store.create` raises `Failure`), on
`bcamlc`, `bcamlnat` and `bcamlopt`. Not verified on real hardware: the contents
of the registers after a verify error, the latch behaviour of units without
DRAM at the probed address, and the color RAM transfers.

**The same store on an SD2IEC (`C64.Ramdisk`).** With a mounted image dedicated to
the program (a DNP of up to 16 MB, or a D81), `C64.Ramdisk` gives the slots of
`Reu.Store` on its blocks: `Ramdisk.open_ Ramdisk.Dnp`, then `Store.create`,
`put_bytes`, `get_bytes`, `verify_bytes`, and `Ramdisk.close ()`. The IEC bus is
some orders of magnitude slower than the DMA, so a write-back cache of a few blocks
(`~cache`, 256 bytes of heap each) sits in front of the drive; what is still in it
is lost if the program ends without `flush`, `close` or `Store.release`. The module
does not use the block allocation map or the directory of the image: a file in it
would be corrupted. Tested on VICE with a 1581 image (`bcamlc` and `bcamlopt -O size`);
not verified on a real SD2IEC, nor with a DNP (the size of the image, found by trying
the tracks, and the error of a track beyond its end).

### 10.8 Character user interface (`C64.Ui`)

`C64.Ui` builds text mode interfaces on the 40x25 screen: windows that overlap,
a single row menu (`bar`), a pull down menu (`pull`), a menu bar with pull downs
(`menu`), dialog boxes (`dialog`, `confirm`), pop-ups (`popup`, `message`) and
input fields with a controlled content (`input`, `input_int`). It is small on
purpose: four assembly primitives work on rectangles of the screen RAM and of
the color RAM (fill, reverse video, save, restore); everything else is OCaml on
top of them and of `C64.Screen.print_at`. From the ROM it takes the line graphics
of the frames (screen codes `$40 $5D $70 $6E $6D $7D`, present in both character
sets) and the keyboard (`C64.Key.wait`, that is Kernal GETIN).

```ocaml
open C64
let () =
  Screen.clear ();
  match Ui.menu [| "File", [| "New"; "Open"; "Quit" |];
                   "Help", [| "About" |] |] with
    Some (0, 2) -> ()                                 (* File / Quit *)
  | Some (1, 0) -> Ui.message ~title:"About" "BreadCaml\nUi demo"
  | _ ->
      if Ui.confirm "Delete the file?" then begin
        match Ui.input_int ~min:1 ~max:99 ~init:10 10 12 4 with
          Some n -> ignore n
        | None -> ()
      end
```

* **Overlapping windows.** `open_` saves the rectangle under the window
  (`2 * w * h` bytes of heap: text and colors) and `close` puts it back, so the
  windows are a stack: `close` of a window that is not the last one raises
  `Invalid_argument`. Menus, dialogs, messages and input fields open and close
  their own windows, or save and restore their rectangle, before returning.
* **Rectangles.** Every rectangle must lie within the screen, else
  `Invalid_argument` (the primitives themselves do not check: the checks are in
  `c64_ui.ml`). A string longer than the window is cut.
* **Keys.** Cursors, RETURN, RUN/STOP; also the first letter of an item (or of a
  button) selects it. In the fields DEL erases to the left, INST under the
  cursor, HOME goes to the start. Keys are PETSCII codes: an unshifted letter
  is `65..90` (what the literal `"a"` is after the preprocessor) so the strings
  returned by `input` are in the same case as the literals of the program.
* **Fields.** `~filter` is one of `any`, `digits`, `letters`, `alnum`, `hex` or a
  function of yours; `~accept` decides if RETURN is accepted (`input_int` uses it
  for `~min`/`~max`); the field scrolls if `maxlen > width`.
* **Comparisons.** The module compares only integers ([10.4](#104-polymorphic-comparison-is-expensive)), but remember that
  `= Some (0, 2)` in your own code is a polymorphic comparison.

The module is tested with scripted key presses (the keyboard buffer is filled
before each call) on VICE, with `bcamlc` and `bcamlopt`
(`testsuite/c64lib/tests/t_c64_20..23`). Not provided on purpose: shadows,
windows that are raised without being closed, mouse or joystick input, 80
columns.

### 10.9 Vector graphics (`C64.Vec`)

`C64.Vec` keeps a scene of line segments in a block of plain RAM (the *arena*,
9 bytes per segment, up to 7281), outside the OCaml heap, and moves, rotates,
scales and draws it with assembly primitives. Coordinates are 16-bit integers
(the API takes and gives -16384..16383, the range of an `int` and of `Gfx.line`);
the coefficients of the matrices are Q8.8 (step 1/256, +-127.99).

```ocaml
module V = C64.Vec  module M = V.Mat
let () =
  V.init ~page:0x90 ~off:0 ~segments:64;      (* arena at $9000 *)
  ignore (V.add 100 50 220 50);               (* x1 y1 x2 y2 *)
  let m = M.create () in
  M.identity m; M.rotate_about m 30 160 100;  (* 30 degrees, clockwise on screen *)
  ignore (V.draw m ())                        (* the scene is not changed *)
```

A `Mat.t` is 12 bytes, `x' = a*x + b*y + e`, `y' = c*x + d*y + f`. `translate`,
`scale` (in 1/256), `rotate` (degrees, quarter-wave table of 91 entries) set the
matrix and `Mat.mul dst a b` composes them (aliasing is allowed). `V.transform m`
applies a matrix to the scene (all the segments, the selected ones, or a range)
and `V.draw m` draws it through the matrix without changing it, with the clipping
of `Gfx.line`: a coordinate beyond -16384..16383 is clamped (the result of `draw`
is the number of segments in which that happened).

**Precision.** The two products of a coordinate (16x16 bits, in 32) are added and
rounded *once*, half up, then the translation is added and the result is saturated
to +-32767. Translations, mirrors, scalings by exact factors and rotations by
multiples of 90 degrees are exact. Any other transformation rounds to the nearest
pixel, so applying it many times to the same scene accumulates about half a pixel
of error each time: compose the matrices and apply the result once, or keep the
scene and draw it through the matrix. The coefficients have a step of 1/256 too: the
sine of 1 degree is 4/256 instead of 4.47/256, so rotations by a few degrees are
coarse (15, 30, 45 degrees are fine). It is a choice made for speed and size, for
didactic uses such as a small CAD.

**Cost.** The multiplication is a shift-and-add on the magnitudes; it does nothing
for a zero coefficient or value, it replaces a coefficient of +-1.0 (identity,
translations, quarter turns, mirrors) with a shift of the value, and it skips the
8 steps of a zero byte of the coefficient (a coefficient below 1 has a zero high
byte). In the demo the linked Vec is 1180 bytes of assembly and 3345 of OCaml code
and data (2769 + 576); a program that uses fewer functions links less.

Measured on VICE (PAL), 32 segments, for the operations of `examples/graph/vecdemo.ml`
(timed with CIA 2, two timers in cascade that count the cycles of the CPU), in
milliseconds for one call:

| operation | `bcamlopt -O size` | `bcamlc` |
|---|---|---|
| `Vec.add`, one segment | 14.2 | 42.5 |
| `Mat.rotate_about` (with `Mat.identity`) | 43 | 87 |
| `transform`, general rotation | 198 (about 6.2 ms per segment) | 203 |
| `transform`, translation | 79 | 84 |
| `transform`, quarter turn | 88 | 93 |
| `draw`, general rotation | 516 | 519 |
| `draw`, translation | 480 | 483 |

The times of `Vec.add` include the evaluation of its arguments (here reads of two
arrays and sums), and those of `draw` are mostly `Gfx.line`. The address of a
segment is computed once per call, with shifts and no product: an earlier version
multiplied by the segment size for every byte, and `add` took 37 ms with
`bcamlopt` and 88 ms with `bcamlc` for the same segment. A scene of 204 segments
(`examples/graph/cadhatch.ml`) is built in 7.9 s with `bcamlc`, 4.5 s with
`bcamlnat` and 2.6 s with `bcamlopt -O size` (it was 18.0, 10.4 and 7.6 s) when
it is added segment by segment with `Vec.add`; with the table of `Vec.load` that
`[%cad]` emits (10.9.1) the same scene takes 0.18, 0.16 and 0.15 s.

A general rotation of a scene of tens of segments takes a fraction of a second
and `Gfx.line` is more than half of a `draw`: the module is meant for scenes of
tens of segments or for non-real-time work (CAD). The work is in assembly:
`transform` and `draw` take the same time in `bcamlc` and in `bcamlopt`, and in
`-O size` and `-O time`; `rotate_about` is OCaml code. Not measured on real
hardware. The figures of the earlier editions of this guide were taken with the
jiffy clock (`$A1-$A2`), which in these runs did not agree with the cycle counter
(in a run of about 15 s it counted 2.6 s): use the CIA for timing.

#### 10.9.1 CAD commands computed by the compiler (`[%cad "..."]`)

`[%cad "..."]` adds to the scene of `C64.Vec` the entity described by a command in
the style of AutoCAD, and returns the index of its first segment. The compiler
reads the text on the host and computes every point there, with floating point
numbers rounded to integers only at the end: the program contains the calls of
`Vec.add` or `Vec.load` with the coordinates already computed, no parser and no
geometry. It works with all three compilers.

A command whose points are all constants and that makes at least two segments is
emitted as `C64.Vec.load "table" n`, one call per string of at most 509 bytes:
the table lists the polylines of the command (a record is a count of vertices,
plus 128 if the polyline is closed, and the vertices as 16 bit numbers) and an
assembler primitive writes the segments straight into the scene, in the same
order as the `Vec.add` calls they replace (so the result, the index of the first
segment, does not change). The table is linked only by the programs that use it.
Commands with `:i(...)` points stay as `Vec.add` calls. Measured on the examples
`examples/graph/cad*.ml`: the screens are identical, the program is shorter (for
`cadhatch`, 16273 to 13971 bytes with `bcamlc`, 28363 to 17299 with `bcamlnat`,
20593 to 18735 with `bcamlopt -O size`) and the scene is built 40 to 50 times
faster (CIA timing, `cadhatch`: 7.9 to 0.18 s with `bcamlc`).

```ocaml
let () = V.init ~page:0x90 ~off:0 ~segments:32      (* before any command *)
let a = [%cad "LINE 0,0 100,0 100,50 CLOSE"]
let l = [%cad "LINE 0,100 100,0"]
let p = [%cad "POINT INT(:e a,:e l)"]               (* (100,0), at compile time *)
let n = [%cad "LINE END(:e a,1) @30<45 PER(:e a) .X MID(:e l) 7"]
```
Commands: `POINT p`, `LINE p p {p} [CLOSE]` (a point is a degenerate segment; a line of
n points makes n-1 segments, n with `CLOSE`), and the arcs and circles:

```
ARC p p p                                 three points: start, a point of the arc, end
ARC C c S p E p    ARC C c S p A angle    centre, start, then the end point or the angle
ARC S p C c E p    ARC S p C c A angle    (the same, with the start first)
CIRCLE [C] c [R] r    CIRCLE [C] c D d    CIRCLE 3P p p p    CIRCLE 2P p p
SPLINE p p p {p} [CLOSE]                  B-spline of the points as control points
RECTANGLE p p [R r]                       opposite corners; R: rounded corners
POLYGON n c r [I|C] [ANGLE a]             regular polygon, n = 3..64 sides
POLYGON n EDGE p p                        the same, on the side p p
ELLIPSE c p d    ELLIPSE c p RATIO k      centre, end of a semi-axis, other semi-axis
ELLIPSE AXIS p p d|RATIO k                the two ends of an axis instead
COPY e BY dx,dy    COPY e FROM p TO p     a copy of the entity e (:e name), moved
ROTATE e ABOUT p angle                    a copy turned, counterclockwise
SCALE e ABOUT p factor                    a copy scaled about p (factor > 0)
MIRROR e p p                              the mirror image about the line p p
ARRAY R e rows cols dx,dy                 rows x cols copies of e
ARRAY P e c n angle                       n copies of e turned about c
UNION e e {e}   INTERSECT e e {e}         the area of all, of the common part
SUBTRACT e e {e}                          the first without the others
BOUNDARY p IN e {e} | IN ALL              the closed area that contains p
HATCH e [ANGLE a] [SPACING s] [CROSS]     parallel lines inside a closed entity or region
HIDDEN command                            computed, never added to the scene
```
An arc or circle is **flattened by the compiler** into segments (it is an entity of
`Vec` like the others): the step makes the distance between the chord and the arc at
most half a pixel, with at least 4 segments per quarter of a turn; a trailing
`NSEG n` sets the number of segments of the arc (of the whole circle). Each segment
uses one of the segments of `Vec.init ~segments`. An arc goes from its start to its
end **counterclockwise on the screen**, like in AutoCAD, and a positive `A` angle
is counterclockwise too (`A` is between -360 and 360, not 0; a negative one is clockwise); the angles of `@dist<angle` are
clockwise, as before. Their points must be constants (no `:i(...)`).

`SPLINE` is the uniform cubic B-spline (continuous with its first and second
derivatives) that has the points as control points, flattened in the same way, with
the same half-pixel tolerance. An open spline starts at the first point and ends at
the last, tangent to the first and to the last leg of the control polygon; the other
control points attract the curve but it does not pass through them. With `CLOSE` the
spline is periodic (at least three points either way). `NSEG n` gives the segments
of each span (one span per leg) instead of the automatic choice.

`RECTANGLE`, `POLYGON` and `ELLIPSE` are closed lines. `RECTANGLE` with `R` rounds the
corners with arcs of radius `r` (at most half the shorter side; `NSEG n` is per corner),
and without `R` accepts `:i(...)` corners. In `POLYGON n c r` the polygon is
inscribed in the circle of radius `r` (`I`, the default) or circumscribed about it
(`C`); `ANGLE a` turns the first vertex (the middle of the first side if
circumscribed) counterclockwise from the right, 0 by default. `POLYGON n EDGE p p`
builds it on the side from the first point to the second, on its left looking at the
screen. `ELLIPSE c p d` has the centre, the end of one semi-axis and the length `d` of
the other one (`RATIO k`: `k` times the first); `AXIS` gives the two ends of an axis.
The polygon, rectangle and ellipse, like any entity, can be bound with `let` and used
in the snaps.

`COPY`, `ROTATE`, `SCALE`, `MIRROR` and `ARRAY` start from an entity (`:e name`) and make a
new one: the original is left as it is, in the scene and for the snaps. `COPY` moves
the copy by the displacement, or by the vector from the first point to the second
(the points can be snaps: `COPY :e a FROM CEN(:e c) TO 100,50`). `ROTATE` turns it
counterclockwise on the screen about the point, like the `A` angle of `ARC` (`@d<a`
stays clockwise). `SCALE` multiplies the distances from the point by the factor.
`MIRROR` reflects it about the line through the two points; an arc keeps its start
and end points, so its direction is reversed. An arc or a circle remains one (and is
flattened again with the automatic number of segments, not the `NSEG` of the
original); a line, a spline or an ellipse is copied vertex by vertex, so a big
`SCALE` shows its facets. Only `COPY` of a line, a rectangle or a point accepts
`:i(...)` numbers (they are added to the coordinates at run time); the others need
constants.

`ARRAY R` makes `rows` x `cols` copies, the columns `dx` apart along x and the rows
`dy` apart along y. `ARRAY P` makes `n` copies turned about the centre `c`: if the
angle is 360 they are `angle/n` apart all around, else `angle/(n-1)` apart from the
original to the last one; every copy is turned. The first copy of both is in the
place of the original, so the model of an array is usually `HIDDEN`, to avoid
drawing it twice. An array has no points of its own: the snaps on it are an error
(the value is the index of its first segment; the segments of one array are
contiguous, so `V.transform` with `~first` and `~count` moves all of them).

`UNION`, `INTERSECT`, `SUBTRACT` and `BOUNDARY` make a **region**: one or more closed
loops, a loop inside another one is a hole (a ring is two loops). The operands of the
first three are closed entities with constant points (rectangles, polygons,
circles, ellipses, closed splines, other regions); `SUBTRACT :e a :e b :e c` is `a`
without `b` and `c`. `BOUNDARY p IN :e a :e b ...` cuts all the entities of the list at
their crossings, also the open ones (lines, arcs), and gives the closed area that
contains the point `p`; `IN ALL` takes every entity with constant points defined
so far, `HIDDEN` ones included. If `p` is not inside a closed area the error lists
the loose ends nearest to it, which is usually where the gap is.

The computation is done on the polygons that are drawn: the vertices are rounded to the
pixel first, and what is closer than half a pixel is taken as one point, so a gap or
a sliver below that size is closed and touching or coincident edges are not a problem.
The result has no collinear vertices, so it takes fewer segments than the sum of the
operands. A region can be bound with `let` and used with `INT`, `APP`, `PER`, `NEA`
(on its edges) and `END`, `MID` (on its vertices, loop after loop); it cannot be
copied, turned, scaled or mirrored (do it to the operands and build it again), and
`CEN`, `QUA`, `TAN` need an arc. The cost is only in the compiler: the program
gets the segments of the result.

`HATCH :e area [ANGLE a] [SPACING s] [CROSS]` fills a closed entity or a region with
parallel lines, clipped to it with the even-odd rule, so the holes of a region stay
empty. `ANGLE` is in degrees, counterclockwise on the screen, 0 is horizontal
(default 45); `SPACING` is the distance in pixels between the lines (at least 1,
default 4); `CROSS` adds the lines at 90 degrees. The lines lie on the multiples of
the spacing from the origin, so two hatches of the same angle and spacing in
adjacent areas fit together. `HATCH` does not draw the boundary (draw the shape with
its own command) and leaves out a line that would lie on it. Each line is one
segment of the scene, 9 bytes of the arena, and one call in the program: a dense
hatch of a large area is expensive in both (an error above 7281 segments), so choose the
spacing for the area; the compiler prints the total at the end. Like an array it is
a group of contiguous segments (the value is the index of the first one), cannot be
`HIDDEN` and has no snaps. The points and the numbers must be constants.

`HIDDEN` before any command (`let g = [%cad "HIDDEN CIRCLE 160,100 40"]`) computes
the entity and registers it under its name, so that `:e g` gives points to the other
commands, but adds no segment to the scene: it takes no room in the arena, at compile
time or at run time. Its value is `()`, it needs constant points and a `let` name.

When it finishes, the compiler prints how many segments the `[%cad]` commands of the
file add to the scene (each command counted once: one run through a loop adds them
again): `Vec.init ~segments` must be at least that. The computation is
done by the compiler, so the program pays only for the segments. A point `p` is `x,y`, `@dx,dy` or
`@dist<angle` (relative to the previous point of the command), `.X p y`, `.Y p x`,
or an object snap: `MID(e)` (line of one segment), `NOD(e)` (a point), `END(e,k)`
(vertex *k*, 0 is the start), `INT(e,e[,k])` and `APP(e,e[,k])` (the *k*-th
intersection, real or of the infinite lines), `PER(e[,p])`, `NEA(e[,p])` (without
`p`, the previous point of the command), `M2P(p;p)`, `FROM(p,@rel)`,
`TK(p{,@rel})`, and, on arcs and circles, `CEN(e)` (the centre), `QUA(e,k)` (the
*k*-th quadrant point that lies on the arc, in the order right, down, left, up) and
`TAN(e[,p][,k])` (the point where the tangent from `p`, by default the previous point
of the command, touches the circle of `e`; `k` = 0 is the tangent on the left looking
from `p` to the centre, 1 the other; it must lie on the arc, and `p` outside the circle).
`END(arc,0)` and `END(arc,1)` are the start and the end of an arc (a circle has no
`END`), `MID(arc)` is its middle point. `INT`, `PER` and `NEA` work on the flattened
segments of an arc or circle, that is on what is drawn; `APP` does not accept them.
Angles are in degrees and turn clockwise on the screen like those of `Mat.rotate`.

**Entities.** `:e name` refers to the entity bound earlier in the *same file* by
`let name = [%cad "..."]` (also a local `let ... in`); the names are resolved in
the order of the source, the last definition wins. The reference is to the entity
*as it was defined*: a later `Vec.transform` does not change the point that the
compiler already computed. The commands run when the `let` runs, so `Vec.init`
must come first.

**Numbers computed by the program.** `:i(expr)` or `:i name` stands for an `int` in
place of any number (not in the distance or angle of `@d<a`). A point that
contains one is computed at run time, with the operations that need no
trigonometry or division: `x,y`, `@dx,dy`, `.X`, `.Y`, `M2P`, `FROM`, `TK`, and
`MID`, `END`, `NOD` of any entity (read with `Vec.coord`). `INT`, `APP`, `PER`
and `NEA` need constant points and entities, and the compiler says so. The int
arithmetic of the program has 15 bits: the sums can overflow like any other.

```ocaml
let c = [%cad "CIRCLE 90,100 45"]
let t = [%cad "LINE 270,100 TAN(:e c,0)"]           (* a tangent from (270,100) *)
let a = [%cad "ARC C 90,100 S 165,100 A 90"]        (* a quarter, counterclockwise *)
let r = [%cad "LINE CEN(:e a) END(:e a,1)"]         (* the radius to its end *)
```
The example `examples/graph/cadfan.ml` draws a fan of 28 lines and rotates it until a
key is pressed; `examples/graph/cadarcs.ml` draws circles, arcs, tangents and
quadrant points, `examples/graph/cadspline.ml` an open and a closed B-spline,
`examples/graph/cadshapes.ml` rectangles, polygons, an ellipse and a hidden circle,
`examples/graph/cadcopies.ml` copies, rotations, mirror images and arrays,
`examples/graph/cadregions.ml` union, intersection, subtraction and boundary of areas,
`examples/graph/cadhatch.ml` hatches of a ring, a union, a circular segment and adjacent areas.

### 10.10 Code overlays (`C64.Overlay`, `bcamlc` and `bcamlnat` only)

A procedure can be kept out of the program image and loaded from disk only when
it is called, so several procedures share the same RAM area.

```ocaml
let square = [%overlay "square.ovl" (fun () -> res := !arg * !arg)]
let () = arg := 3; C64.Overlay.call square
```
`[%overlay "file" (fun () -> body)]` has type `C64.Overlay.t`. The compiler
places the body in a block of its own, assembled at the address of a reserved
area placed after the program, and writes the file next to the `.prg`
(the name has at most 16 characters of `A-Z a-z 0-9 . _ -`). The area is as large as
the largest overlay; the compiler computes it. `C64.Overlay.call` loads the file
with the Kernal (device `C64.Disk.default_device`) unless the overlay is already
resident, then runs it. Rules:

- the function is `unit -> unit`; pass arguments and results through global `ref`s;
- overlays cannot call each other: `call` while an overlay runs raises
  `C64.Overlay.Error`; the main program is the orchestrator;
- closures created inside the body stay in the resident program;
- the body must be a plain function literal; `bcamlopt` rejects `[%overlay]`;
- the `.ovl` files must come from the same build as the `.prg`. This is **not** checked,
  by design: an overlay contains absolute addresses of the resident code and data, so
  a file left over from another build runs wrong code or crashes. Always copy the
  `.prg` and all the `.ovl` files produced by one compilation to the disk together,
  and never mix files of different builds (not even after a change in a library or
  in the compiler options);
- the Kernal must be on during `call` (it is, unless you switched it off yourself).
- ACME prints "Segment starts inside another one" warnings for the overlay blocks; they are expected.

The program file contains the area (zero-filled or with the last overlay), so it
is as large as the program plus the largest overlay. A full example is in
`examples/overlay/overlays.ml`.

## 11. Symbol namespace

The runtime, the libraries and the compiler-generated code are assembled
together with your primitive in a single ACME symbol space. A symbol of yours
that has the same name as one of the following is either a hard "Symbol already
defined" error or, worse, a silent redefinition (`!set`, `=` in another pass).
Keep your symbols out of these names.

### 11.1 Zero-page registers of the abstract machine (ZAM2)

The *Use* column says what a primitive may do with the location: **RW** =
read and write; **RO** = read only (never modify it); **N/A** = not for
primitives (the runtime owns it: do not read it, do not write it, and do not
expect it to keep a value of yours).

| Symbol | Address | Use | Meaning |
|---|---|---|---|
| `ACCU` `ACCU+1` | `C64_FREKZP` (`$FB-$FC`) | RW | accumulator: on entry the first argument (a value), on exit the result (a value); a GC root (updated if a GC runs) |
| `SP` `SP+1` | `C64_FREKZP + 2` (`$FD-$FE`) | RO | Caml stack pointer: `(SP),Y` reads the following arguments (`SP[0]` = second argument, at `Y = 0` and `1`, `SP[1]` at `Y = 2` and `3`, ...); the call glue pops them, the primitive must not change `SP` |
| `ENV` `ENV+1` | `$4A-$4B` | RO | environment / current closure; a GC root, must be left as found |
| `XARGS` | `$4C` | N/A | number of extra arguments of an application in progress |
| `TRAPSP` `TRAPSP+1` | `$48-$49` | N/A | trap pointer (exception handlers) |
| `PC` `PC+1` | `$30-$31` | N/A | program counter (bytecode build only, `-Dcaml_BCAMLC`) |
| `caml_interp_fetch` | `$2F-$3D` | N/A | fetch-execute loop, copied into zero page (bytecode build only) |

### 11.2 Other zero-page symbols

| Symbol | Address | Use | Meaning |
|---|---|---|---|
| `GC` .. `GC+8` | `$3E-$46` | N/A | collector workspace (also used by `caml_alloc`, which clobbers it: nothing of yours may live there) |
| | `$47-$48` | N/A | used by `C64_FOUT` |
| `HEAP` `HEAP+1` | `$49-$4A` | N/A | heap pointer |
| `BLK` `BLK+1` | `$4B-$4C` | RO | address of field 0 of the block just allocated by `caml_alloc`: write the fields through `(BLK),Y`, but do not modify `BLK` and do not trust it after another allocation (it is not a root; reload it with `JSR caml_load_newblk`) |
| `TMP` `TMP+1`... | `$4D` and up | RW | scratch area towards the BASIC floating-point zone (see `stdlib_floats.asm`); the collector never touches it, but it is **not** a root: a heap pointer kept there is stale after a GC. BASIC ROM floating-point routines do clobber it |

Every other zero-page name is a `C64_*` symbol of `c64defs.asm`. The whole
`C64_*` namespace is reserved: if you need a hardware address that is missing,
add it to `c64defs.asm` instead of defining it in your file.

### 11.3 Constants and macros of the runtime

* Integers: `Val_zero`, `Val_one`, `Val_false`, `Val_true`, `Val_unit`, and the
  macro `Val_Int`.
* Block tags and layout: `Abstract_tag`, `Closure_tag`, `Custom_tag`,
  `Double_array_tag`, `Double_tag`, `Forward_tag`, `Infix_tag`, `Lazy_tag`,
  `No_scan_tag`, `Object_tag`, `String_tag`, `Double_wosize`, `Float_flag`,
  `Fl_nan`, `Fl_ninf`, `Fl_pinf`.
* Standard exceptions, as the index to give to `+caml_raise`: `Out_of_memory`,
  `Sys_error`, `Failure`, `Invalid_argument`, `End_of_file`, `Division_by_zero`,
  `Not_found`, `Match_failure`, `Stack_overflow`, `Sys_blocked_io`,
  `Assert_failure`, `Undef_rec_module`. Do not use these names for your own
  symbols.
* Float tables of `stdlib_floats.asm`: every symbol that starts with `Fb_`,
  `Fo_`, `Ft_` or `Fu_` (e.g. `Ft_ZERO`, `Fu_NEG`).
* The opcode macros of the native back-end: **every name made of `i` plus two
  lower-case hexadecimal digits** (`i00` ... `iff`, e.g. `i0a`, `ide`, `iad`) is a
  macro that `bcamlnat` calls as `+i4a`. A label or a variable `ide` is not
  allowed; `Ide` or `idx` are.

### 11.4 Prefix `caml_`

All the names starting with `caml_` are reserved to the runtime, the libraries
and the compiler: routines, macros (`+caml_NEXT`, `+caml_raise`,
`+caml_grow_stack`, `+caml_JSR_BASROM`...), data, the flags `caml_PRIM__<name>`
and `caml_AUX__<name>` (set by the compiler and by `depends.asm`), the labels
`caml_XXXX` (4 hexadecimal digits) generated for every bytecode address, and the
symbols `caml_glob_*`, `caml_stack_*`, `caml_program`, `caml_externals_*`,
`caml_std_exn`, `caml_exn_no`, `caml_atom0`.

The whole `caml_*` prefix is reserved, also to avoid clashes with names that
future versions of BreadCaml may introduce. No name with this prefix is
available for custom primitives, not even `caml_nonstd_*`: it is reserved to
the `external`s of the standard library and of c64lib that are not in the
original OCaml, and `tools/mkproto -p caml_nonstd_` relies on it to generate the C file with the prototypes that the
linker needs. Give your primitives names with a prefix of your own (for
instance `mylib_`), and generate the prototypes for your files with
`tools/mkproto` and the appropriate arguments: `-p TAG FILE` selects the global
labels that start with `TAG`, `-c TAG FILE` those followed by a comment `;TAG`.
Everything else in your file should be local:

* inside a `!zone` of your own (the name must not start with `caml_`), use
  `.name` for the symbols and `@name` for labels;
* use anonymous labels (`+`, `-`) for short jumps.

A prefix of your choice (for instance a short abbreviation of your library) is
safe, as long as the names are not among the reserved ones above.


[^1]: See the [Cheney's algorithm](https://en.wikipedia.org/wiki/Cheney%27s_algorithm)
page on Wikipedia.

[^3]: Mark-and-compact marks the live blocks by pointer reversal
(Deutsch-Schorr-Waite, no stack), builds a bit map with one bit per 2-byte
word of data, and slides the live blocks down, updating every pointer. Its
header comment in `memory_mc.asm` describes the phases and the heap layout.

[^2]: `CLOSUREREC` creates a single block containing several functions; a
pointer to the *k*-th function is an *infix pointer*, i.e., a pointer to an
*infix block* (tag `Infix_tag`, whose size field is the offset in words from the
start of the closure block). Such pointers may appear in `ENV`, `ACCU` and on
the stack. The collector moves the main block and recomputes the infix pointer.

## 12. Development environment

### 12.1 Building BreadCaml

`./configure` checks the prerequisites and `make` builds everything (do not use
`make -j`: the library directories are built in order). The build is
self-sufficient: it unpacks and builds the OCaml 4.14.5 release bundled in
`src/ocaml/` (the tarball `ocaml-4.14.5.tar.gz`, checked against
`ocaml-4.14.5.tar.gz.sha256`) and the bundled OByteLib and ocamlclean, so no
`opam` switch is needed, and later installations of OCaml packages cannot break
the compilers. The same OCaml release is the reference of the standard library
([4.1](#41-reference-version-and-compatibility)). The files in `src/ocaml/ocaml-4.14.5-6502/` (see `src/ocaml/README.md`) are copied over
that source and add the 6502 back end to it; it only changes code guarded by `Config.architecture = "6502"`, and
the modified files carry the markers of [4.1](#41-reference-version-and-compatibility) and the library header. See
`INSTALL.md` for the details, the options and the installation.

### 12.2 Tools

* `tools/polycmp file.ml...` lists the polymorphic comparisons that the compiler
  generates, so that they can be avoided with type annotations (each one links
  `caml_compare_val`, about 1 KB).
* `tools/mkproto` generates the C file with the prototypes of the primitives
  that the bytecode linker needs (see [11](#11-symbol-namespace)).
* `tools/mkdepends` computes the dependencies among the assembly files.
* `tools/sync_stdlib_docs` brings the documentation of the standard library in
  line with the reference OCaml release.
* `-keep` and `-showmem` (3.5) show the generated assembly and the
  memory map; they are the first tools for reducing the size of a program.

### 12.3 Editors and Merlin

Any editor will do, but completion, type info and error checking as you type are
provided by [Merlin](https://ocaml.github.io/merlin/) (or by `ocaml-lsp-server`,
which is built on it) once it knows where the BreadCaml standard library is.
Merlin can be installed with `opam` (`opam install merlin`, plus
`ocaml-lsp-server` for the LSP clients) and must be built for the same OCaml
release as BreadCaml (4.14.x), otherwise it cannot read the `.cmi` files of the
library.

Put a `.merlin` file in the project folder. An example, with the paths of your
installation (the one printed by `bcamlc -where` is the library directory, and
`bcamlppx` is the preprocessor installed with the compilers):

```
STDLIB /usr/local/lib/breadcaml
S .
B .
FLG -ppx "/usr/local/bin/bcamlppx -nodb"
```

`STDLIB` points to the BreadCaml library (the sources of the standard library are
there too, so "jump to definition" works), `S .` is the folder of the sources and
`B .` the one of the compiled files. The `FLG -ppx` line is the one that
`bcamlopt` uses: it makes Merlin run the preprocessor in its `-nodb` mode, which
needs no database of polymorphic variants. It also does for sources that are
compiled with `bcamlc` or `bcamlnat`, because Merlin runs the preprocessor only
to handle the extension nodes correctly.

The `[%petscii ...]` and `[%ascii ...]` extension nodes, the renamed polymorphic
variants and the folded integer constants are the work of `bcamlppx`. Without the
`FLG -ppx` line Merlin does not run it: it flags the extension nodes as
"Uninterpreted extension" and does not see the PETSCII strings and the folded
constants; it is harmless.

Suggestions for other tools:

* **Emacs**: `tuareg` + `merlin`.
* **VS Code**: the "OCaml Platform" extension (it runs `ocamllsp`).
* **Vim/Neovim**: the `merlin` plugin, or an LSP client with `ocamllsp`.
* `ocamllsp` reads `.merlin` through the `dot-merlin-reader` package.

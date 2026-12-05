# BreadCaml 0.2.17-alpha — Release notes

This release collects everything added since **0.2.0-alpha**: a new optimization framework for `bcamlopt`/`bcamlc`, a second garbage collector, a much larger standard library, the `C64` hardware library, and a long list of fixes. The notes are grouped by kind of change, not by date.

## New features

### Compiler options and optimizations

- **Per-optimization `-O` flags** (`bcamlopt` and `bcamlc`). `-O <flag>` enables an optimization, `-O no-<flag>` disables it; the option is repeatable and processed in order. Each enabled flag defines an ACME symbol (`caml_O_*`) in the generated assembly. `-O time` is the set of speed optimizations (the default of `bcamlopt`), `-O size` the set of those that never enlarge the program (the default of `bcamlc`, which now accepts `-O` too). Flags: `fast-path`, `direct-call`, `fused-instr`, `fast-sort`, `small-sort`, `cmn-growstk`, `cmn-stk2blk`, `cmn-frame`. They replace the earlier `-osize`/`-otime` options.
- **Direct calls** (`-O direct-call`): calls to functions known at compile time skip the closure machinery.
- **Peephole optimizer** (`-O fused-instr`), a new compiler pass that works on the bytecode before code generation:
  - fusion of constant operands into the instructions that use them (`OFFSETINT`, `EQI`/`NEQI`, `ANDI`/`ORI`/`XORI`, `PUSHACC`/`PUSHENVACC` forms);
  - fused compare-and-branch instructions;
  - removal of the useless `caml_ensure_stack_capacity` calls (the stack of a BreadCaml program has a fixed size);
  - native instructions for the `Smallint` primitives (`SMADD`, `SMSUB`, `SMNEG`, `SMSUCC`, `SMPRED`, `SMMSB`); primitives whose calls are all replaced are no longer linked.
- **Faster arithmetic in the runtime**: `MULINT`, `DIVINT`, `MODINT` use the smaller operand as multiplier/divisor and have fast paths in `-O time`.
- **Faster sorts** (`-O fast-sort`, default of `bcamlopt`): `Array.sort_int`, `sort_string`, `sort_float` and the `LargeArray` ones are specialized routines, up to about twice as fast (for example `sort_int` on 255 elements: 244 against 522 jiffies). Descending order no longer reverses the array: the routine patches its own comparisons. `-O small-sort` lets the assembler choose, from a size model, between specialized routines and the shared engine, whichever gives the smaller program.
- **Size options for the runtime** (part of `-O size`):
  - `cmn-growstk`: one subroutine to grow the stack with the overflow check (−50 bytes);
  - `cmn-stk2blk`: one subroutine to copy words from the stack into a new block (−32 bytes);
  - `cmn-frame`: loops to move the return frame and the trap frame (−20 bytes);
  - the closure entry sequence (`APPLY`, `APPTRM1`, `RETURN`) is now always shared (−36 bytes).
- **`-keep-asm`**: keeps the temporary assembly file given to `acme` (also if it fails) and prints its name.
- **`ocamlclean`**: the patch that marks side-effect-free primitives is kept up to date with every added primitive.

### Runtime and memory

- **Mark-and-compact garbage collector**, as an alternative to the Cheney stop-and-copy one. Selected with `-gc mark_and_compact|stop_and_copy`; the globals stay out of the heap. Described in `GC_MARK_COMPACT.md`.
- **Custom literals**: `Int32` and `Int64` constants are supported and link the custom operations table only when needed.
- **Routine data in the low memory zone** (`stdlib_nooverlap.asm`), so that data needed while the BASIC ROM is banked in does not end up under it.
- **`Sys.argv`** from the start line `RUN:REM args` (comma-separated string arguments); **`Sys.executable_name`** is the output file name.
- **`exit` and `at_exit`**; `Stdlib.exit n` leaves `n` in the 6502 registers' save area.

### Standard library

OCaml 4.14.4 is the reference version; changes to original files are marked in the source, and BreadCaml-only modules live in `src/stdlib/added/`.

- **New or newly available modules**: `Arg`, `Fun`, `Printexc` (reduced), `Stream`, `Genlex`, `Printf` and `Lazy` support.
- **`Printf`**: a compact reimplementation, with the formatting routines in assembly (including `%f`), using BASIC ROM routines where possible. Not supported: `int32`/`int64`/`nativeint` conversions, `%#d`, `%e`, `%E`, `%h`, `%H`, `%(` and `%{`.
- **`Smallint`** (new): 8-bit unsigned integers with arithmetic modulo 256, written in assembly: `of_int`, `to_int`, `add`, `sub`, `mul`, `div`, `rem`, `neg`, `succ`, `pred`, bit operations, shifts, `msb`, signed comparison, and the `Smallint.(a + b)` operators.
- **`Bytes.sort`** (`BytesLabels.sort`, with `?desc` and `?signed`): a counting sort in assembly (606 bytes above the base in `-O time`).
- **`Array.sort_int`, `sort_string`, `sort_float`** (and in `LargeArray`, with `~desc`), plus a smaller `Array.sort`/`stable_sort` (binary heap sort, top-down merge sort).
- **`Char.Ascii`, `Bytes.Ascii`, `String.Ascii`** for ASCII-compatible text (serial links with other systems); `Array.fill` rewritten.
- **Submodules as aliases of units** (`Char.Control`, `Char.Shifted`, `Float.Array`, `Random.State`, `Smallint.Vec`, ...): a program that does not use a submodule does not carry it in the bytecode (a program that uses only `Float.Array.create` and `length` is now about 2.9 KB smaller).
- **`Hashtbl.hash` and variants** with a hash function made for the 6502 (no multiplications); hash values lie in `[0, 16383]`.
- **Floats**: `nan` and `±inf`; `erf`, `erfc`, `next_after`, `succ`, `pred` and `expm1` in assembly; `Int32`/`Int64` to float conversions; `Int64.div`/`rem` as primitives; `string_of_float` and `Float.to_string` now look like OCaml's (no leading space, final `.` for integral values, OCaml-style exponent).
- **`Int32` and `Int64`**: `to_string` and `of_string` in assembly.
- **`Printexc`**: exception names are printed in PETSCII; the backtrace is a stub and the printer is kept in a ref.
- **`Arg`**: made lean (no `Buffer`), brackets instead of braces in usage text.
- **`LargeArray`** for arrays up to 16320 elements.

### `C64` hardware library

Hardware libraries live in the `C64.*` namespace, with the low-level API isolated in `C64.Hw.*`.

- **User port** support (the C64 as a microcontroller), **Kernal** access (`C64.Hw.Kernal`), **`C64.Disk`** and **`C64.Sd2iec`** for files and directories on disk and SD2IEC.
- **Graphics and screen**: faster `locate` for hires/multicolor, direct screen primitives callable from OCaml without argument checks.
- **Saturating arguments**: out-of-range values are clamped to the nearest edge of the interval instead of raising an exception, so that the unsafe primitives become safe and OCaml calls stay direct.
- **One compilation unit per submodule**, with `c64.ml` as an alias facade, so that `ocamlclean` drops what a program does not use: also the submodules of `C64.Hw` and `C64.Mcu` (`C64_hw_mem`, `C64_mcu_gpio`, ...).
- **`c64defs.asm`** extended with the missing registers and constants.
- The **snake** example was ported to the `C64` library.

### SQL library

`sqllib.cma` (to be linked after `c64lib.cma`): a small relational data base on a D64/D81 disk image, made of `Pager` (pages with an undo journal), `Btree`, `Table` and `Sql` (the abstract syntax of SQL as an OCaml data type; `Sql.Q` has the operators for the conditions). The statements can also be written in SQL with `[%sql "..."]`, translated at compile time by `bcamlppx`: the program has no parser. The limits of the implementation are in the documentation of `Sql`.

### Preprocessor (`bcamlppx`)

- Format-string directives (`%d`, `%5.2f`, `@[<hov 2>`) are not converted to PETSCII, so that OCaml can still parse the format; `[%petscii "..."]` and `[%ascii "..."]` change this.
- `[%ascii? ...]` and `[%petscii? ...]` patterns in `match`, with char/string constants, intervals and or-patterns.

### Tools, build and documentation

- **`./configure`** can install the missing prerequisites (`opam`, OCaml 4.14.x, OByteLib), as it already did for ACME.
- **`tools/polycmp`** lists the polymorphic comparisons that the compiler generates, to avoid them with type annotations.
- **Documentation**: `PRIMITIVES_GUIDELINES.md` (including the reserved `caml_*` and `caml_nonstd_*` namespace), a development environment section, a size-reduction guide, man pages and `CAVEATS-LIMITATIONS-NOTES.md` updated for every option and module above.

## Bug fixes

### Floating point

- A float overflow handled once left a stale operation code, so that a later ROM-raised overflow could be misreported; it is now reset.
- The `FADDT` BASIC ROM routine read the zero flag left by an unrelated instruction.
- The operands of the BASIC ROM routines used by `Printf` were placed in the code area, where they could be overwritten by the ROM when the code overlaps it; they now live in page 1.
- `float_of_string` failed with strings located above the BASIC ROM, and accepted blanks inside a number (`"1 2"` gave 12): only leading blanks are accepted now.
- `expm1` passed a wrong constant (−1) to the BASIC ROM.
- `next_after` rewritten on top of the BASIC ROM routines.

### Memory and garbage collection

- A program started again in the same session found the heap pointers and semi-spaces swapped by the previous run; they are reinitialized at start.
- The collector could be entered with `Y` not zero (for example from `CLOSURE`).
- The mark-and-compact heap table size was one chunk off.
- `Obj.tag` of statically allocated data returned a wrong tag.
- `Int32`/`Int64` hashing and the linking of the custom operations table when only constants exist.

### Standard library

- `Stream` could not work, because `input` does not exist in BreadCaml: the buffer now reads one character at a time with `input_char`, so that a keyboard channel does not wait for more than needed.
- `Printf`/`Format`: `Close_tag` and character escaping used a deprecated or wrong function; `\n` in library messages is now `\r`, so that a newline is shown on screen.
- `Printexc` printed escaped strings through a function that is not exported.
- `string_of_int` printed a leading space for positive numbers; it now matches OCaml (also `Int.to_string` and `Printexc`).
- `Arg` printed braces in usage text, which PETSCII does not have; reading and writing argument files, not available in BreadCaml, was removed; `exit` is restored now that it exists.
- `Genlex` and `Format` warnings and type errors fixed.

### `C64` library

- `frame_cycles` did not fit in 15 bits, so that the PAL/NTSC detection could fail.
- `clamp` linked the polymorphic comparison functions.
- `Pulse.out` accepted a value that wrapped to a negative number in 15 bits.

### Preprocessor and build

- `bcamlppx` took text such as `"100% done"` or `"50% sure"` for a format directive when the `%` was followed by a space.
- `mkdepends` was confused by nested braces in `!ifdef` blocks and by a closing brace in indented code.
- Stale files and directories removed; license headers added to files that lacked them.

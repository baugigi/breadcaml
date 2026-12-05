# CAVEATS - LIMITATIONS - NOTES:

* **STANDARD LIBRARY:**
  The  BreadCaml  version is  nearly  compatible  with the  OCaml
  Stdlib,  but some  modules  are  unimplemented, only  partially
  implemented, or exhibit significant differences.  
  Please consult the BreadCaml `Stdlib` documentation.

* **CLASSES AND OBJECTS:**
  _not implemented_, as they  would be excessively expensive in
  terms of required memory.

* **INTEGERS:**
  BreadCaml `int`  values are represented as  15-bit integers, so
  they are limited to the `[-16384, 16383]` interval.

* **FLOATS:**
  BreadCaml uses  the _C64 "MFLP" representation_,  with a 24-bit
  mantissa  and  an  8-bit  exponent, and  relies  on  BASIC  ROM
  routines for most operations.  
  See  the `Stdlib`  and `Float`  modules documentation  for more
  info.  
  `string_of_float`  and  `Float.to_string`  use  the  BASIC  `FOUT`
  routine,  hence  the  result  has  at  most  9  significant digits
  (OCaml: 12); it is then made look like the OCaml one (no leading
  space, a final `.` for integral values as in `3.`, exponent as in
  `1e+10`, `0.5` instead of `.5`; `inf`, `-inf` and `nan` for the
  special values).  
  `string_of_int`, `Int.to_string` and the integers of `Printf` are
  as in OCaml, within the 15-bit range.

*  **CHARS AND  STRINGS:**
  since  OCaml  interprets  `char`  values ​​using  the  ASCII  and
  ISO/IEC 8859-1 standards, whereas the Commodore 64 uses PETSCII
  character sets, the BreadCaml  preprocessor converts all string
  and character literals in the source code to PETSCII.  
  The BreadCaml  library is also  based on the  PETSCII standard;
  the   original  OCaml   definitions   are   provided  via   the
  `Char.Ascii` and `String.Ascii` modules.  
  `Char.Ascii`, `Bytes.Ascii` and `String.Ascii` are aliases of the
  units `CamlinternalCharAscii`, `CamlinternalBytesAscii` and
  `CamlinternalStringAscii`, where their documentation is.  
  The same is done for the other submodules of the standard library:
  `Array.Floatarray`, `Char.Control`, `Char.Common`, `Char.ShiftedOnly`,
  `Char.UnshiftedOnly`, `Char.Shifted`, `Char.Unshifted`, `Float.Array`,
  `Random.State` and `Smallint.Vec` are aliases of the units
  `CamlinternalFloatarray`, `CamlinternalControl`, `CamlinternalCommon`,
  `CamlinternalShiftedOnly`, `CamlinternalUnshiftedOnly`,
  `CamlinternalShifted`, `CamlinternalUnshifted`, `CamlinternalArray`,
  `CamlinternalState` and `CamlinternalVec`: a program that does not use
  a submodule does not carry it in the bytecode. Note that `Smallint.t`
  and `Random.State.t` are equal to the types of those units
  (`CamlinternalVec.elt`, `bytes ref`), but their representation must not
  be relied upon.  
  In format strings (`printf`, ...) the directives (`%d`, `%5.2f`,
  `@[<hov 2>`, ...) are  *not* converted, so that the OCaml compiler
  can still parse the format; `[%petscii "..."]` and `[%ascii "..."]`
  change this behaviour. See the BreadCaml Guide (§2.2) and
  `man bcamlppx` for the details.  
  The names of the exceptions, which are ASCII in the object code,
  are converted by `Printexc.to_string`.  
  `Printf` is a compact reimplementation: it does not support the
  conversions of `int32`, `int64` and `nativeint`, `%#d`, `%e`, `%E`,
  `%h`, `%H`, `%(` and `%{`, which raise `Invalid_argument`.  
  The precision of `%f` can be 100 at most.  
  The maximum string  length is `509` characters,  as the maximum
  BreadCaml block  size is 255  words (i.e., 509  characters plus
  the trailing null byte).

* **TUPLES, RECORDS, ARRAYS:**
  limited  to  a  maximum  `255` elements,  due  to  the  maximum
  BreadCaml block  size. Unboxed  float arrays  may have  no more
  than `85` elements.  
  The  OCaml `Bigarray`  module  is not  implemented; for  larger
  arrays (up to `16320` elements), see the `LargeArray` module.
  `Array.sort`  and `Array.stable_sort`  (and the `LargeArray` ones)
  have a smaller implementation (binary heap sort, top-down merge
  sort): the order of equal elements after `sort` may differ from
  OCaml's (it is unspecified anyway). `Array.sort_int`,  `sort_string`
  and `sort_float` (also in `LargeArray`; optional argument `~desc`)
  are BreadCaml additions, written in assembly: use them to sort
  integers, strings and floats. With `-O fast-sort` (the default of
  `bcamlopt`) each of them is a routine of its own, specialized for the type
  and about twice as fast; with `-O small-sort` (`bcamlc`, `-O size`) the
  specialized routines are used only if the program is smaller that way
  (one or two types of sort), otherwise the sorts share a smaller engine.

* **SMALL INTEGERS:**
  the `Smallint` module (a BreadCaml addition) has 8-bit unsigned
  integers, stored in the high byte of the word (the low byte is the tag of
  the immediate values), with an arithmetic modulo 256 and fast operations
  written in assembly that work directly on that byte (`Smallint.(a + b)`,
  `msb`, signed comparison...). A smallint is not an `int` nor a `char`, and
  its conversions are not free: convert from and to `int` once, at the
  beginning and at the end. The comparison operators of the module are
  monomorphic and unsigned; those of the standard library are wrong for the
  ordering when a smallint is greater than 127, so do not use them (`open
  Smallint` is discouraged: write `Smallint.(a < b)` or `module S =
  Smallint`).
  With `-O fused-instr` (`bcamlopt`) the calls of `add`, `sub`, `neg`,
  `succ`, `pred`, `msb`, `logand`, `logor`, `logxor` and `lognot` become native
  instructions, faster than the `int` ones, and `of_int` of a literal is
  computed at compile time.
  With `-O kdiv-smint` (`bcamlopt -O time`) `Smallint.div` and
  `Smallint.rem` by a literal from `1` to `255` of a variable are done inline
  with the routines of `divide.asm` (several times faster than the generic
  division, a few bytes larger each).

* **C64 HARDWARE ACCESS (`C64.Hw`):**
  with `-O inline-hw` (`bcamlopt -O time`) the calls of `Hw.Mem.peek_view`,
  `unsafe_poke`, `poke` (see below), `Hw.Vic`, `Hw.Sid`, `Hw.Cia1`,
  `Hw.Cia2` and `Hw.Color` `peek` and `poke`, and of their `peek8`/`poke8`
  variants, whose address (or register offset) is an integer literal become a
  single load or a store, about ten times faster than the call (a few bytes
  larger each). The value written can be any expression; `Mem.poke` (that
  checks the address at run time) is inlined only for the I/O area
  `$D000`-`$DFFF`, use `Mem.unsafe_poke` for other addresses; `peek_ram`,
  `peek_at` and `poke_at` are never inlined. The address must be a literal, or an
  expression on literals that the preprocessor folds (see **CONSTANT FOLDING**
  below), like `0xD020 - 0x10000`.
  With `-O inline-hwvar` (`-O time`) the same is done when the address is
  computed at run time, for `Hw.Mem.peek_view`, `peek8_view`, `unsafe_poke`,
  `unsafe_poke8` and for `peek`, `peek8`, `poke`, `poke8` of `Hw.Vic`,
  `Hw.Sid`, `Hw.Cia1` and `Hw.Cia2`: about 65 cycles saved per call, 6 to 20
  bytes larger each. `Mem.poke` and `Mem.poke8` (they check the address), `Color`
  and the other primitives are not inlined. With `-O inline-sm` (`-O time`)
  `Smallint.to_int`, `of_int` and `to_signed_int` are inline too (4 to 7 bytes
  larger each; `succ`, `pred`, `neg`, `not` and `msb` already are, with
  `fused-instr`).
  The functions of `C64` with `Smallint.t` and `Smallint.Vec.t` for the
  bytes (no conversion from and to `int`): `peek8` and `poke8` of `Hw.Mem`,
  `Hw.Vic`, `Hw.Sid`, `Hw.Cia1`, `Hw.Cia2` and `Hw.Color`, `Hw.Mem.fill8_at`,
  `Hw.Mem8` (`peek`, `fill`, `to_vec`, `of_vec`: a module of its own, so that
  it is linked only if used), `Sprite.define_vec` and
  `Disk.input_smallint`, `input_vec`, `output_smallint` and `output_vec`.

* **CONSTANT FOLDING (`bcamlppx`):**
  `ocamlc` does not compute the operations on constants, and its integer
  literals have 63 bits whereas BreadCaml integers have 15 (`-16384 ..
  16383`): `0xD020` does not fit, so `Hw.Mem.peek (0xD020 - 0x10000)` was
  rejected by the assembler. The preprocessor now computes, with exact
  arithmetic, the expressions whose operands are integer literals, and
  replaces them by the result if it is a valid BreadCaml integer: the operators
  `+ - * / mod land lor lxor lsl lsr asr`, `min`, `max`, and the functions
  `~- ~+ lnot succ pred abs` (also nested: `(1 lsl 3) lor 2`). Not folded:
  an operand or a result out of range (the expression keeps its run-time
  meaning), a division by 0, a shift amount outside 0..14, `lsr` of a negative
  number, literals with a suffix (`5l`, `5L`, `5n`), and everything inside a
  local open (`M.(...)`, `let open M in ...`), where the operators may be
  those of `M`. The operators must be the `Stdlib` ones: a global
  `open M` that redefines `+` on integers is not seen by the preprocessor.
  Since the address becomes a literal, `-O inline-hw` applies to it.

* **SQL SYNTAX (`bcamlppx`, `[%sql "..."]`):**
  the `Sql` module of the DBMS library takes its statements as OCaml data (the
  abstract syntax of SQL). The preprocessor reads, at compile time on the host,
  the text of `[%sql "SELECT title FROM books WHERE year >= :i(y)"]` and
  replaces it with the expression that builds the statement with the functions
  of `Sql` (a value of type `Sql.stmt`): the C64 program contains no lexer and
  no parser. Statements: `CREATE TABLE t (c INT, d CHAR(n), ...)`,
  `CREATE [UNIQUE] INDEX ON t (c, ...)`, `DROP TABLE t`,
  `INSERT INTO t VALUES (v, ...)`, `SELECT` (`*`, columns, `COUNT( * )`,
  `SUM`, `MIN`, `MAX`; `FROM t [JOIN u ON a = b] [WHERE ...]
  [ORDER BY c [ASC|DESC]] [LIMIT n]`), `UPDATE t SET c = e, ... [WHERE ...]`,
  `DELETE FROM t [WHERE ...]`, `BEGIN`, `COMMIT`, `ROLLBACK`. Expressions:
  integers, `'strings'` (a quote is written twice), columns (`c` or `t.c`),
  `+` and `-`; conditions: `= <> < <= > >=`, `LIKE 'pattern'`, `AND`, `OR`,
  `NOT` and parentheses. Keywords are not case sensitive, names are. The
  values computed by the program are written `:i(e)` (`e` is an `int`),
  `:s(e)` (a `string`) or `:v(e)` (a `Table.value`); `:i` also works after
  `LIMIT` and `:s` after `LIKE`. Limits: only the statements above (no
  `GROUP BY`, subqueries, ...), a text that is not a string literal is not
  translated, and a syntax error is reported as a compile-time error on the
  whole literal, with the position of the character in the message. The
  statement must be written in the source: the text cannot be built at run
  time. The generated code refers to the modules `Sql` and `Table` by name
  (`Sql.select`, `Table.I`, ...): do not hide them with a local module of the
  same name.

* **STATIC INITIALIZATION (`-O static-init`):**
  the code of a module builds, when the program starts, a closure for each
  function, pushes the constants and gathers them in a block. With
  `-O static-init` (`bcamlc` and `bcamlopt`, in `-O time` and `-O size`) what
  is known at compile time is stored in the global data instead: closures
  without free variables, integer constants and blocks whose fields are
  constants or such closures (the pass is `staticinit.ml`, it works on the
  code left by `ocamlclean`). The code keeps only what has to be computed.
  The program is smaller (6% for a program of 24 KB, `snake_sm`) and starts
  sooner; the direct calls (`-O direct-call`) are kept. A block is stored only
  if the global that holds it is set once and read only with field accesses
  (`GETGLOBAL g; GETFIELD i`, as a module is): a reference, a mutable record,
  an array, or a module that is passed as a value is built at run time, so that
  the garbage collector, that does not look into the blocks out of the heap,
  never needs to see a modification. Closures with free variables are built at
  run time. A function that reads a global before the code of its module has
  set it (that is not valid OCaml) now finds the value.

* **OPTIMIZATION FLAGS (`-O`):**
  each optimization has its own flag: `-O <flag>` enables it, `-O no-<flag>`
  disables it, and the options are processed in order. `-O time` and
  `-O size` are two sets of flags, and only the flags that exist for the
  compiler are kept. `bcamlopt` (default `-O time`) has `static-init`,
  `fast-path`, `direct-call`, `fused-instr`, `kdiv-smint`, `inline-hw`,
  `inline-hwvar`, `inline-sm`, `fused-for`, `ccall-direct` and `fast-sort` in
  `-O time`;
  `static-init`, `fused-instr`, `small-sort`, `cmn-growstk`, `cmn-stk2blk`
  and `cmn-frame` in `-O size`. `bcamlc` (default `-O size`) has only
  `static-init` and `fast-sort` (`-O time`), and `static-init`, `small-sort`
  and `cmn-stk2blk` (`-O size`).
  `bcamlc -help` and `bcamlopt -help` list the flags of each compiler.

* **VARIANTS:**
  each  variant type  may  have at  most  `246` non-constant  and
  `32768` constant constructors.

* **HASHING:**
  `Hashtbl.hash`  and  its  variants  use  a  hash  function  made
  for  the 6502  (xor, additions  and shifts,  no multiplications)
  and  return a  value in  `[0, 16383]`: they  differ from  those
  of  the native  OCaml  compiler.   As in  OCaml,  only a  bounded
  part of a value is hashed (at  most `meaningful` and `total` nodes,
  both limited to `255`); moreover the blocks still to be visited
  are kept in a queue of `16`,  so a very wide and deep structure is
  hashed only partially.   Hash tables are never randomized.  
  Please consult the `Hashtbl` documentation.

* **POLYMORPHIC  VARIANTS:**
  since  polymorphic variant  tags are  converted into  63-bit or
  31-bit  integers by  the  OCaml compiler's  hash function,  the
  BreadCaml  preprocessor remaps  them to  tags whose  hash is  a
  15-bit  integer.   A global  database  is  used to  ensure  the
  consistency  of  this  transformation  across  all  compilation
  units.  
  Consequently, a maximum of `32768` distinct polymorphic variant
  tags  can be  specified across  all compilation  units.  
  Please consult the compiler's man page for further information.

* **FUNCTIONS:**
  the number of arguments plus the environment size cannot exceed
  `128`, due to the block size limit.

* **RECURSIVE DEFINITIONS:**
  no  more than  `127` values  in a  `let rec  ... and  ...`  are
  admitted, due to the block size limit.

* **EXTERNAL PRIMITIVES:**
  a maximum  of `256` external primitives  is supported (only the
  ones that the program calls: those whose calls `bcamlopt` replaces
  with inline code take no slot);  if your
  program requires  more, you should attempt  refactoring them by
  parameterization.  
  Developers should  be aware of the  BreadCaml C_CALL semantics:
  the environment is not pushed onto the stack; all arguments are
  pushed but  the first; the  result is  assumed to be  stored in
  Accumulator by the primitive.
  The primitive must leave the pushed arguments on the stack: it is
  `C_CALL`  itself  that  pops  them  after  the  primitive  returns
  (so a primitive must never adjust `SP` to drop its own arguments).

* **PROGRAM TERMINATION:**
  `exit n` ends the program and returns to the BASIC prompt, leaving `n` (sign-extended to 16
  bits) in the SYS register storage area, i.e. in `PEEK(780)` (low
  byte) and `PEEK(781)` (high byte); normal termination leaves `0`.  
  Functions registered with `at_exit` are run by `exit` and at normal
  termination (via `Std_exit`), but _not_ when the program ends with
  an uncaught exception: in that case the exception is printed, the
  exit code is `2`, and open disk files (see `C64.Disk`) are not
  closed.  Catch exceptions in your main program, or close files
  explicitly, if this matters.

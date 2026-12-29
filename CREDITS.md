# Credits

The BreadCaml Project is built on the work of many people. Thanks to all of
them.

## OCaml authors and contributors

**OCaml** - (C) 1996 INRIA and the OCaml contributors, <https://ocaml.org>.
Xavier Leroy, Damien Doligez, Alain Frisch, Jacques Garrigue, Sébastien
Hinderer, Gabriel Scherer, and all the other authors and contributors of the
OCaml system.

BreadCaml uses the OCaml 4.14.5 compiler (with a **6502 back end** added by this
project) and a reduced version of its standard library.

## Benoît Vaugon

- **OCamlclean** - (C) Benoît Vaugon, <https://github.com/bvaugon/ocamlclean>.
  Dead-code elimination for OCaml bytecode.
- **OByteLib** - (C) Benoît Vaugon, <https://github.com/bvaugon/obytelib>.
  Library to read, write and manipulate OCaml bytecode files.
- **OcaPIC** - Benoît Vaugon et al., <https://github.com/bvaugon/ocapic>.  OCaml
  for PIC microcontrollers: the project that inspired BreadCaml.

## Marco Baye

**ACME crossassembler** - (C) 1998-2026 Marco Baye,
<https://sourceforge.net/projects/acme-crossass/>.  The 6502 cross-assembler
used to assemble the runtime and the compiled programs.

## George Marsaglia

**Xorshift RNGs** - G. Marsaglia, "Xorshift RNGs", Journal of Statistical
Software 8(14), 2003. The pseudo-random number generator of the `Random` runtime
routines is based on the xorshift algorithm described in that paper and on its
combination with a Weyl sequence; the implementation is original.

## AI activities guided by the Author

**Claude (Anthropic)**, under the direction of the Author: testing, corrections,
search for solutions, measurement, development of portions of the code,
documentation.

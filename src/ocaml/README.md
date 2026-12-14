# OCaml 4.14.5 and its 6502 back end

* `ocaml-4.14.5.tar.gz`: the stock sources (checked with the `.sha256` file).
* `ocaml-4.14.5-6502/`: the files of the 6502 back end of `ocamlopt`, **as they
  are in the tree to be compiled**, with the paths of the tarball:
  - `asmcomp/6502/*` are new files (target description, instruction
    selection, register allocation hooks and `emit.mlp`, the emitter);
  - the other files (`Makefile`, `asmcomp/asmgen.ml`, `asmcomp/asmlink.ml`,
    `asmcomp/cmm_helpers.ml[i]`, `asmcomp/coloring.ml`,
    `middle_end/closure/closure.ml`, `middle_end/convert_primitives.ml`,
    `typing/btype.ml`, `typing/typeopt.ml`, `utils/config.ml[i]`,
    `utils/targetint.ml`) are complete modified versions of the files of the
    tarball with the same path.

`make` (here) unpacks the tarball into `build/ocaml-6502` and copies
`ocaml-4.14.5-6502/` over it before configuring and compiling. To see what
changed in the upstream files: unpack the tarball somewhere and
`diff -ru` it against the directory (only the files of the directory are
different).

`ocaml-4.14.5-6502.patch`, which these files replace, was the same
modification as a patch; it is not needed any more.

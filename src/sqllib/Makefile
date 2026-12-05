#  ——————————————————————————————————————————————————————————————————————
#  The BreadCaml Project / Progetto BreadCaml
#  Copyright (C) 21-Apr-2026 Piero Furiesi
#  
#  This program is  free software; you can redistribute  it and/or modify
#  it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
#  as specified in the LICENSE-en file in the project root folder.
#  
#  Questo  programma  è software  libero;  può  essere ridistribuito  e/o
#  modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
#  2, come specificato nel file  LICENZA-it nella cartella principale del
#  progetto.
#  ——————————————————————————————————————————————————————————————————————
SHELL := /bin/bash
CONF  := ../../etc/Makefile.conf
TOOLS := ../../tools
include $(if $(wildcard $(CONF)),$(CONF),$(error \
	Please run «./configure [options...]» from the main source directory))

# Sql, Pager, Btree, Table: a small relational data base for the Commodore 64
# (NOT part of the OCaml standard library, hence not in src/stdlib). It keeps
# its data on a D64/D81 disk image, through C64.Disk, so it needs c64lib.cma.
# Programs link it explicitly:
#       bcamlopt c64lib.cma sqllib.cma prog.ml       (or bcamlc ...)
# The Assembly primitives are in asm/sqllib_*.asm; src/asm/Makefile merges
# them into stdlib.asm, so that the dependency resolution works across files.

STDLIBDIR := ../stdlib
C64LIBDIR := ../c64lib

# The BreadCaml preprocessor translates char and string literals to PETSCII
# (see src/stdlib/Makefile).
PPXDB := sqllib.db
PPX   := -ppx '$(abspath ../../bin/bcamlppx) $(abspath $(PPXDB))'

OCFLAGS := -absname -nostdlib -I $(STDLIBDIR) -I $(C64LIBDIR)

ASMSRC := $(wildcard asm/sqllib_*.asm)

# Prototypes of non-standard primitives (auto-generated), archived into
# libsqllib.a. sqllib.cma records "-cclib -lsqllib", so linking the library
# pulls them in.
CPROTO := sqllib__nonstd.c
LIBRUN := $(CPROTO:.c=.o)

.PHONY: all
all: lib man doc

# One compilation unit per submodule too (Sql.Q is Sql_q): ocamlclean works on
# whole units, so a program that does not use Sql.Q does not carry it along.
# The types that Sql_q needs are in Sql_ast, re-exported by Sql.
UNITS := pager btree table sql_ast sql_q sql
MLIS  := $(UNITS:=.mli)

.PHONY: lib
lib_tgt := $(UNITS:=.cmi) $(UNITS:=.cmo) sqllib.cma libsqllib.a
lib:
	@$(MAKE) -q $(lib_tgt) 2> /dev/null || \
	  $(call message,COMPILE: ,SQL library)
	$(MAKE) $(lib_tgt)

%.cmi: %.mli
	$(OCAMLC_UNSAFE) $(OCFLAGS) -c $<

%.cmo: %.ml %.cmi
	$(OCAMLC_UNSAFE) $(PPX) $(OCFLAGS) -c $<

# dependencies among the units
btree.cmo btree.cmi: pager.cmi
btree.cmo: pager.cmo
table.cmo table.cmi: pager.cmi btree.cmi
table.cmo: pager.cmo btree.cmo
sql_ast.cmo sql_ast.cmi: table.cmi
sql_ast.cmo: table.cmo
sql_q.cmo sql_q.cmi: sql_ast.cmi table.cmi
sql_q.cmo: sql_ast.cmo table.cmo
sql.cmo sql.cmi: pager.cmi table.cmi sql_ast.cmi sql_q.cmi
sql.cmo: pager.cmo btree.cmo table.cmo sql_ast.cmo sql_q.cmo

sqllib.cma: $(UNITS:=.cmo)
	$(OCAMLC) -nostdlib -I $(STDLIBDIR) -I $(C64LIBDIR) -a -cclib -lsqllib $^ -o $@

libsqllib.a: $(LIBRUN)
	rm -f $@
	ar rsc $@ $^

# C prototypes for non-standard primitives
$(CPROTO): $(ASMSRC)
	{ echo '// AUTO GENERATED FILE - DO NOT EDIT'; \
	  echo '// Generated $(shell date) by $(TOOLS)/mkproto'; \
	  for f in $^; do $(TOOLS)/mkproto -p caml_nonstd_ "$$f"; done; \
	} > $@

.PHONY: man
man: .man_timestamp

.man_timestamp: $(MLIS)
	@$(call message,GENERATE:,SQL library man pages)
	mkdir -p man3
	$(OCAMLDOC) -hide-warnings -nostdlib -I $(STDLIBDIR) -I $(C64LIBDIR) \
	  -d man3 -t "The BreadCaml Project" -man -man-mini \
	  -man-suffix $(MAN3EXT) -man-section $(MAN3EXT) $^
	touch $@

.PHONY: doc
doc: .doc_timestamp

.doc_timestamp: $(MLIS)
	@$(call message,GENERATE:,SQL library HTML documentation)
	mkdir -p html
	$(OCAMLDOC) -hide-warnings -nostdlib -I $(STDLIBDIR) -I $(C64LIBDIR) \
	  -d html -html -charset utf-8 -colorize-code -sort \
	  -t "The BreadCaml Project" $^
	touch $@

.PHONY: clean
clean:
	rm -f *.{cmi,cmo,cma,o,a} $(CPROTO) $(PPXDB) .{man,doc}_timestamp
	rm -rf man3 html

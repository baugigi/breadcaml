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
# OByteLib (B. Vaugon, CeCILL licence, see obytelib/LICENSE-*), built with the
# staged host compiler and installed in its library tree ($(STAGE)...). Its own
# build system needs ocamlbuild, which is not part of OCaml: the few
# modules are compiled here directly.
SHELL := /bin/bash
CONF  := ../../etc/Makefile.conf
include $(if $(wildcard $(CONF)),$(CONF),$(error \
	Please run «./configure [options...]» from the main source directory))

UPSTREAM := $(abspath obytelib)
SRC     := $(BUILD)/obytelib
HOSTBIN := $(STAGE)$(HOST_PREFIX)/bin
DEST    := $(STAGE)$(HOST_PREFIX)/lib/obytelib
FLAGS   := -g -w -a -safe-string -strict-formats -strict-sequence
export OCAMLLIB := $(OCAMLLIB_STAGE)

.PHONY: all
all: $(DEST)/obytelib.cmxa

$(DEST)/obytelib.cmxa: $(wildcard obytelib/* obytelib/src/*) $(BUILD)/host.stamp
	@$(call message,COMPILE: ,OByteLib)
	rm -rf $(SRC); mkdir -p $(SRC) $(DEST)
	cp -a $(UPSTREAM)/. $(SRC)/
	# ./configure generates etc/prim.ml (the primitives of the ocamlrun of
	# the host compiler) and etc/config.ml; it wants an 'ocamlc' in PATH
	mkdir -p $(SRC)/bin && ln -sf $(HOSTBIN)/ocamlc.opt $(SRC)/bin/ocamlc
	cd $(SRC) && PATH=$(SRC)/bin:$$PATH ./configure -prefix $(DEST)/.. \
	  > configure.log 2>&1 || { cat configure.log 1>&2; exit 1; }
	cp $(SRC)/etc/prim.ml $(SRC)/etc/config.ml $(SRC)/src/
	cd $(SRC)/src && set -e; \
	mods="$$(grep -v '^#' oByteLib.mlpack | tr -s ' \n' ' ')"; \
	files=""; for m in $$mods; do files="$$files $$m.ml"; done; \
	sorted="$$($(HOSTBIN)/ocamldep.opt -sort $$files)"; \
	$(HOSTBIN)/ocamlc.opt $(FLAGS) -c oByteLib.mli; \
	cmos=""; cmxs=""; \
	for f in $$sorted; do \
	  $(HOSTBIN)/ocamlc.opt   $(FLAGS) -for-pack OByteLib -c $$f; \
	  $(HOSTBIN)/ocamlopt.opt $(FLAGS) -for-pack OByteLib -c $$f; \
	  cmos="$$cmos $${f%.ml}.cmo"; cmxs="$$cmxs $${f%.ml}.cmx"; \
	done; \
	$(HOSTBIN)/ocamlc.opt   $(FLAGS) -pack -o oByteLib.cmo $$cmos; \
	$(HOSTBIN)/ocamlopt.opt $(FLAGS) -pack -o oByteLib.cmx $$cmxs; \
	$(HOSTBIN)/ocamlc.opt   $(FLAGS) -a -o obytelib.cma  oByteLib.cmo; \
	$(HOSTBIN)/ocamlopt.opt $(FLAGS) -a -o obytelib.cmxa oByteLib.cmx
	cd $(SRC)/src && cp META ../META 2>/dev/null; \
	cd $(SRC) && cp META src/oByteLib.cmi src/oByteLib.cmx src/obytelib.cma \
	  src/obytelib.cmxa src/obytelib.a $(DEST)/

.PHONY: clean
clean:
	rm -rf $(SRC)

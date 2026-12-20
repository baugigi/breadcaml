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
CONF  := etc/Makefile.conf
include $(if $(wildcard $(CONF)),$(CONF),$(error \
	Please run './configure [options...]' from the main source directory))

# Path for uninstaller script
UNINST := etc/uninstall.sh

# Install file $(1) in dir $(2) with permissions $(3) and record it into the
# uninstaller script
define	inst_and_rec
	[ -d "$(2)" ] || mkdir -p "$(2)"; \
	echo "DIR:$(2)" >> "$(UNINST)"; \
	for f in $(1); do \
	  [ -f "$$f" ] && { \
	    cp -f "$$f" "$(2)/"; \
	    chmod $(3) "$(2)/$$(basename "$$f")"; \
	    echo "FILE:$(2)/$$(basename "$$f")" >> "$(UNINST)"; \
	  }; \
	done
endef

.PHONY: all
all:
	$(MAKE) -j 16 -C src/ocaml
	$(MAKE) -C src/obytelib
	$(MAKE) -C src/bcamlc
	$(MAKE) -C src/bcamlppx
	$(MAKE) -C src/bcamlopt
	$(MAKE) -C src/stdlib
	$(MAKE) -C src/c64lib
	$(MAKE) -C src/sqllib
	$(MAKE) -C src/asm
	$(MAKE) -C src/natlib

.PHONY: install
install: all
	@$(call message,GENERATE:,Uninstaller script)
	{ echo '#!/bin/bash'; \
	  echo '# AUTO-GENERATED FILE - DO NOT EDIT'; \
	  echo 'sed -nE "s/^FILE:(.+)$$/\1/p" "$$0"|while read -r f; do'; \
	  echo '  rm -f "$$f"'; \
	  echo 'done'; \
	  echo 'sed -nE "s/^DIR:(.+)$$/\1/p" "$$0"|tac|while read -r d; do'; \
	  echo '  rmdir "$$d" 2>/dev/null'; \
	  echo 'done'; \
	  echo 'rm -f "$$0"'; \
	  echo 'exit 0'; \
	  echo '# --- MANIFEST ---'; \
	} > $(UNINST)
	chmod +x "$(UNINST)"
	@$(call message,INSTALL: ,OCaml $(OCAMLVER) (host and 6502 compilers))
	$(MAKE) -C src/ocaml install
	for d in $(HOST_PREFIX) $(CROSS_DIR); do \
	  find "$$d" -type f -o -type l | sed 's/^/FILE:/' >> "$(UNINST)"; \
	  find "$$d" -type d | sed 's/^/DIR:/' >> "$(UNINST)"; \
	done
	@$(call message,INSTALL: ,Binaries)
	$(call inst_and_rec,bin/bcamlc,$(BINDIR),755)
	$(call inst_and_rec,bin/bcamlppx,$(BINDIR),755)
	$(call inst_and_rec,bin/bcamlopt,$(BINDIR),755)
	#strip bin/bcaml{c,ppx}
	ln -fsT $(BINDIR)/bcamlc $(BINDIR)/bcamlnat
	echo "FILE:$(BINDIR)/bcamlnat" >> "$(UNINST)"
	@$(call message,INSTALL: ,Assembly routines)
	$(call inst_and_rec,src/asm/*.asm,$(LIBDIR),755)
	$(call inst_and_rec,tools/mkdepends,$(LIBDIR),755)
	$(call inst_and_rec,src/c64lib/asm/*.asm,$(LIBDIR),755)
	$(call inst_and_rec,src/sqllib/asm/*.asm,$(LIBDIR),755)
	@$(call message,INSTALL: ,Standard Library)
	$(call inst_and_rec,src/stdlib/stdlib.cma,$(LIBDIR),755)
	$(call inst_and_rec,src/stdlib/libcamlrun.a,$(LIBDIR),755)
	$(call inst_and_rec,src/stdlib/*.ml,$(LIBDIR),755)
	$(call inst_and_rec,src/stdlib/*.mli,$(LIBDIR),755)
	$(call inst_and_rec,src/stdlib/added/*.ml,$(LIBDIR),755)
	$(call inst_and_rec,src/stdlib/added/*.mli,$(LIBDIR),755)
	$(call inst_and_rec,src/stdlib/*.cmo,$(LIBDIR),755)
	$(call inst_and_rec,src/stdlib/*.cmi,$(LIBDIR),755)
	@$(call message,INSTALL: ,C64 Library)
	$(call inst_and_rec,src/c64lib/c64lib.cma,$(LIBDIR),755)
	$(call inst_and_rec,src/c64lib/libc64lib.a,$(LIBDIR),755)
	$(call inst_and_rec,src/c64lib/*.ml,$(LIBDIR),755)
	$(call inst_and_rec,src/c64lib/*.mli,$(LIBDIR),755)
	$(call inst_and_rec,src/c64lib/*.cmo,$(LIBDIR),755)
	$(call inst_and_rec,src/c64lib/*.cmi,$(LIBDIR),755)
	@$(call message,INSTALL: ,SQL Library)
	$(call inst_and_rec,src/sqllib/sqllib.cma,$(LIBDIR),755)
	$(call inst_and_rec,src/sqllib/libsqllib.a,$(LIBDIR),755)
	$(call inst_and_rec,src/sqllib/*.ml,$(LIBDIR),755)
	$(call inst_and_rec,src/sqllib/*.mli,$(LIBDIR),755)
	$(call inst_and_rec,src/sqllib/*.cmo,$(LIBDIR),755)
	$(call inst_and_rec,src/sqllib/*.cmi,$(LIBDIR),755)
	@$(call message,INSTALL: ,Native libraries for bcamlopt)
	$(call inst_and_rec,src/natlib/size/std/*.cmi src/natlib/size/std/*.cmx src/natlib/size/std/*.s src/natlib/size/std/order.txt,$(LIBDIR)/native/size/std,644)
	$(call inst_and_rec,src/natlib/size/c64/*.cmi src/natlib/size/c64/*.cmx src/natlib/size/c64/*.s src/natlib/size/c64/order.txt,$(LIBDIR)/native/size/c64,644)
	$(call inst_and_rec,src/natlib/size/sql/*.cmi src/natlib/size/sql/*.cmx src/natlib/size/sql/*.s src/natlib/size/sql/order.txt,$(LIBDIR)/native/size/sql,644)
	$(call inst_and_rec,src/natlib/time/std/*.cmi src/natlib/time/std/*.cmx src/natlib/time/std/*.s src/natlib/time/std/order.txt,$(LIBDIR)/native/time/std,644)
	$(call inst_and_rec,src/natlib/time/c64/*.cmi src/natlib/time/c64/*.cmx src/natlib/time/c64/*.s src/natlib/time/c64/order.txt,$(LIBDIR)/native/time/c64,644)
	$(call inst_and_rec,src/natlib/time/sql/*.cmi src/natlib/time/sql/*.cmx src/natlib/time/sql/*.s src/natlib/time/sql/order.txt,$(LIBDIR)/native/time/sql,644)
	@$(call message,INSTALL: ,Man pages)
	$(call inst_and_rec,man/*,$(MAN1DIR),644)
	$(call inst_and_rec,src/stdlib/*.$(MAN3EXT),$(MAN3DIR),644)
	$(call inst_and_rec,src/c64lib/man3/*.$(MAN3EXT),$(MAN3DIR),644)
	$(call inst_and_rec,src/sqllib/man3/*.$(MAN3EXT),$(MAN3DIR),644)
	@$(call message,INSTALL: ,HTML documentation)
	$(call inst_and_rec,src/stdlib/*.html,$(DOCDIR),644)
	$(call inst_and_rec,src/stdlib/*.css,$(DOCDIR),644)
	$(call inst_and_rec,src/c64lib/html/*,$(DOCDIR)/c64lib,644)
	$(call inst_and_rec,src/sqllib/html/*,$(DOCDIR)/sqllib,644)

.PHONY: uninstall
uninstall:
	@if [ -f "$(UNINST)" ]; then "$(UNINST)"; else \
	  echo "Cannot uninstall BreadCaml: '$(UNINST)' not found." 1>&2; \
	fi

.PHONY: clean
clean:
	$(MAKE) -C src/ocaml $@
	$(MAKE) -C src/obytelib $@
	$(MAKE) -C src/bcamlc $@
	$(MAKE) -C src/bcamlppx $@
	$(MAKE) -C src/bcamlopt $@
	$(MAKE) -C src/stdlib $@
	$(MAKE) -C src/c64lib $@
	$(MAKE) -C src/sqllib $@
	$(MAKE) -C src/asm $@
	$(MAKE) -C src/natlib $@

.PHONY: fullinstall
fullinstall: install clean

.PHONY: gitclean
gitclean: clean
	rm -f etc/Makefile.conf $(UNINST)

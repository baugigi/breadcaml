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
# OCaml 4.14.5, built twice from the bundled tarball:
#
#  host  - the stock compiler (bytecode and native, ocamldoc), staged in
#          $(STAGE)$(HOST_PREFIX); it builds bcamlc, bcamlppx, the libraries
#          and the documentation, and it is what bcamlc runs at run time.
#          'make install' of BreadCaml copies it into $(HOST_PREFIX).
#  cross - the same sources with the 6502 files (the directory
#          ocaml-$(OCVER)-6502/, copied over the unpacked tarball; see
#          README.md): only the bytecode ocamlopt
#          (run by its own ocamlrun) is built; bcamlopt uses it to generate
#          6502 assembly. It lives in $(CROSS_DIR) after the installation.
SHELL := /bin/bash
CONF  := ../../etc/Makefile.conf
include $(if $(wildcard $(CONF)),$(CONF),$(error \
	Please run «./configure [options...]» from the main source directory))

OCVER   := 4.14.5
TARBALL := ocaml-$(OCVER).tar.gz
OVERLAY := ocaml-$(OCVER)-6502

# Set by ./configure in etc/Makefile.conf: BUILD (work directory), STAGE,
# HOST_PREFIX (final host prefix), CROSS_DIR (final cross directory)
HOSTSRC  := $(BUILD)/ocaml-host
CROSSSRC := $(BUILD)/ocaml-6502
JOBS     := $(patsubst -j%,%,$(filter -j%,$(MAKEFLAGS)))

.PHONY: all
all: $(BUILD)/host.stamp $(BUILD)/cross.stamp

# Unpack the tarball after checking it, and check the version
define unpack # $(1): destination directory
	@$(call message,UNPACK:  ,$(TARBALL) in $(1))
	sha256sum -c --status $(TARBALL).sha256 || \
	  { echo "$(TARBALL): wrong checksum" 1>&2; exit 1; }
	rm -rf $(1); mkdir -p $(1)
	tar -xzf $(TARBALL) -C $(1) --strip-components=1
	[ "$$(head -n1 $(1)/VERSION)" = "$(OCVER)" ] || \
	  { echo "$(TARBALL): not OCaml $(OCVER)" 1>&2; exit 1; }
endef

# the stamps are valid only for the prefixes they were built with
$(BUILD)/host.prefix: FORCE
	@mkdir -p $(BUILD); echo "$(HOST_PREFIX)" | cmp -s - $@ || \
	  echo "$(HOST_PREFIX)" > $@
FORCE:

$(BUILD)/host.stamp: $(TARBALL) $(TARBALL).sha256 $(BUILD)/host.prefix
	$(call unpack,$(HOSTSRC))
	@$(call message,CONFIGURE:,OCaml $(OCVER) (host))
	cd $(HOSTSRC) && ./configure -q --prefix=$(HOST_PREFIX) \
	  --disable-debugger --disable-ocamltest > ../host-configure.log 2>&1 || \
	  { cat ../host-configure.log 1>&2; exit 1; }
	@$(call message,COMPILE: ,OCaml $(OCVER) (host: several minutes)...)
	$(MAKE) -C $(HOSTSRC) world.opt
	$(MAKE) -C $(HOSTSRC) install DESTDIR=$(STAGE)
	touch $@

$(BUILD)/cross.stamp: $(TARBALL) $(TARBALL).sha256 $(shell find $(OVERLAY) -type f)
	$(call unpack,$(CROSSSRC))
	@$(call message,COPY:    ,6502 back end ($(OVERLAY)/) into $(CROSSSRC))
	cp -a $(OVERLAY)/. $(CROSSSRC)/
	@$(call message,CONFIGURE:,OCaml $(OCVER) (6502 cross compiler))
	cd $(CROSSSRC) && ./configure -q --disable-debugger --disable-ocamldoc \
	  --disable-ocamltest --disable-native-compiler \
	  > ../cross-configure.log 2>&1 || \
	  { cat ../cross-configure.log 1>&2; exit 1; }
	sed -i -e 's/^ARCH=.*/ARCH=6502/' -e 's/^ARCH64=.*/ARCH64=false/' \
	  -e 's/^NATIVE_COMPILER=.*/NATIVE_COMPILER=true/' -e 's/^ASM=.*/ASM=true/' \
	  $(CROSSSRC)/Makefile.config
	@$(call message,COMPILE: ,OCaml $(OCVER) (6502 cross compiler)...)
	$(MAKE) -C $(CROSSSRC) coldstart
	$(MAKE) -C $(CROSSSRC) ocamlc ocamlopt
	mkdir -p $(BUILD)/cross
	cp $(CROSSSRC)/boot/ocamlrun $(CROSSSRC)/ocamlopt $(BUILD)/cross/
	touch $@

# Install what bcamlc needs at run time: of the host compiler, ocamlc.opt,
# ocamlrun and the library (without compiler-libs, ocamldoc and the sources);
# of the 6502 one, ocamlrun and ocamlopt
.PHONY: install
install: all
	mkdir -p "$(HOST_PREFIX)/bin" "$(HOST_PREFIX)/lib" "$(CROSS_DIR)"
	cp -p "$(STAGE)$(HOST_PREFIX)/bin/ocamlc.opt" \
	      "$(STAGE)$(HOST_PREFIX)/bin/ocamlrun" "$(HOST_PREFIX)/bin/"
	cp -a "$(STAGE)$(HOST_PREFIX)/lib/ocaml" "$(HOST_PREFIX)/lib/"
	cd "$(HOST_PREFIX)/lib/ocaml" && rm -rf compiler-libs ocamldoc expunge \
	  && find . \( -name '*.cmt' -o -name '*.cmti' -o -name '*.ml' \
	               -o -name '*.mli' -o -name '*.cmx' \) -delete
	cp -p $(BUILD)/cross/ocamlrun $(BUILD)/cross/ocamlopt "$(CROSS_DIR)/"

.PHONY: clean
clean:
	rm -rf $(BUILD)

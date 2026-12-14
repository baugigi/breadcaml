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
SHELL := /bin/bash
CONF  := ../../etc/Makefile.conf
include $(if $(wildcard $(CONF)),$(CONF),$(error \
	Please run «./configure [options...]» from the main source directory))

# Native (6502) libraries for «bcamlopt»: the standard library, the C64
# library and the SQL library compiled to assembly by the 6502 ocamlopt, in
# two variants:
#   size - for «bcamlopt -O size» (OCAML6502_OSIZE=1, -inline 0)
#   time - for the default «bcamlopt» (inlining enabled)
# Each directory holds, for every unit, the .cmi, .cmx and .s files, and the
# file «order.txt» with the link order. They are installed in
# <libdir>/native/{size,time}/{std,c64,sql}.

# the cross compiler: the installed one or the one in the build tree
CROSS := $(if $(wildcard $(CROSS_DIR)/ocamlopt),$(CROSS_DIR),$(abspath ../../build/cross))
PPXBIN := $(abspath ../../bin/bcamlppx)

VARIANTS := size time
LIBS     := std c64 sql
STAMPS   := $(foreach V,$(VARIANTS),$(foreach L,$(LIBS),$(V)/$(L)/order.txt))

.PHONY: all
all: $(STAMPS)

# sources of every library (std: with the modules added in BreadCaml)
SRC_std := ../stdlib ../stdlib/added
SRC_c64 := ../c64lib
SRC_sql := ../sqllib

define rule
$(1)/$(2)/order.txt: $(2).order mknatlib $$(wildcard $$(SRC_$(2))/*.ml) $$(wildcard $$(SRC_$(2))/*.mli) $$(wildcard $$(SRC_$(2))/added/*.ml)
	@$$(call message,COMPILE: ,6502 $(2) library ($(1)))
	CROSS='$$(CROSS)' PPXBIN='$$(PPXBIN)' ./mknatlib $(1) $(2) $$(CURDIR)/$(1)/$(2) $$< $$(SRC_$(2))
endef
$(foreach V,$(VARIANTS),$(foreach L,$(LIBS),$(eval $(call rule,$(V),$(L)))))

# c64 and sql need the .cmi/.cmx of the libraries they use
$(foreach V,$(VARIANTS),$(V)/c64/order.txt): %/c64/order.txt: %/std/order.txt
$(foreach V,$(VARIANTS),$(V)/sql/order.txt): %/sql/order.txt: %/c64/order.txt

.PHONY: clean
clean:
	rm -rf size time

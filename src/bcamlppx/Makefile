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
include $(if $(wildcard $(CONF)),$(CONF),$(error \
	Please run «./configure [options...]» from the main source directory))

BIN    := ../../bin
TARGET := $(BIN)/bcamlppx
SOURCE := petscii petsciiPPX polyvarArray polyvarPPX constFoldPPX condPPX irqPPX overlayPPX cadPPX sqlPPX bcamlppx
FLAGS  := -I +compiler-libs ocamlcommon.cmxa str.cmxa unix.cmxa

$(TARGET): $(SOURCE:=.ml)
	@$(call message,COMPILE: ,BreadCaml preprocessor)
	$(OCAMLOPT) $(FLAGS) -o $@ $^

.PHONY: clean
clean:
	rm -f $(TARGET) *.{cmi,cmx,o}

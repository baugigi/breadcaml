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
TARGET := $(BIN)/bcamlopt
SOURCE := config util xy out shake size peep bcamlopt
FLAGS  := str.cmxa unix.cmxa

$(TARGET): $(SOURCE:=.ml)
	@$(call message,COMPILE: ,bcamlopt (native back end driver and optimizers))
	$(OCAMLOPT) -w +a-4-9-26-27-32..42-44-45-48-70 $(FLAGS) -o $@ $^

config.ml: $(CONF)
	{ echo '(* created by make: do not edit *)'; \
	  echo 'let libdir  = "$(LIBDIR)"'; \
	  echo 'let acme    = "$(ACME)"'; \
	  echo 'let crossdir = "$(CROSS_DIR)"'; \
	} > $@

.PHONY: clean
clean:
	rm -f $(TARGET) *.{cmi,cmx,o} config.ml

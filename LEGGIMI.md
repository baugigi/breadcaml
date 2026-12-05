**[Italiano]** / [English](README.md)

# Progetto BreadCaml [PRE-RILASCIO]
*Piero Furiesi <p.furiesi@tiscali.it>*

## OCaml per il Commodore 64

**BreadCaml consente  di compilare programmi  OCaml su sistemi Linux  e generare
codice nativo per Commodore 64.**

## In breve

Il  Progetto  BreadCaml  fornisce  i  cross-compilatori  `bcamlopt`  e  `bcamlc`
specifici  per sistemi  GNU/Linux.  `bcamlopt`  compila file  sorgenti OCaml  in
codice nativo per  il Commodore 64, mentre `bcamlc` genera  file di bytecode con
l'interprete associato, rendendo così lo sviluppatore libero di scegliere tra un
file eseguibile più veloce o uno di dimensione inferiore.

In entrambi  i casi, i  file `.PRG` generati  contengono un caricatore  in BASIC
all'inizio e  quindi sono semplicemente  caricabili ed avviabili con  i consueti
`LOAD "MIOPROG.PRG",8` e `RUN`.

Oltre ai  compilatori, il Progetto  BreadCaml comprende una  distribuzione della
libreria standard di OCaml appositamente modificata, il preprocessore `bcamlppx`
e delle librerie dedicate alla grafica e al suono, più un piccolo database
relazionale su disco (`sqllib`, con istruzioni SQL tradotte in fase di
compilazione da `bcamlppx`).

## Installazione

Vedere [INSTALL.md](INSTALL.md) (in inglese).

## Documentazione

La procedura  di installazione  genera le  pagine di  manuale per  i compilatori
`bcamlopt`  e `bcamlc`,  i  moduli della  StdLib (`man  3bc  nome-modulo`) e  il
preprocessore `bcamlppx`.

## Ulteriore documentazione

* [`CAVEATS-LIMITATIONS-NOTES.md`](CAVEATS-LIMITATIONS-NOTES.md)
  —  Illustra  le  differenze  architetturali  di  BreadCaml  rispetto  a  OCaml
  standard, inclusi gli  interi a 15 bit, la gestione  delle stringhe PETSCII, i
  limiti di dimensione dei blocchi e le convenzioni di memoria del C64.
* [`PRIMITIVES-GUIDELINES.md`](PRIMITIVES-GUIDELINES.md)
  — Linee  guida per scrivere primitive  in assembly 6502 sicure  per il garbage
  collector,  incluse le  regole di  allocazione sull'heap,  le convenzioni  per
  chiamare la ROM BASIC e i namespace riservati.
* [`RELEASE-NOTES.md`](RELEASE-NOTES.md)
  —  Riassume  le nuove  funzionalità,  le  ottimizzazioni del  compilatore,  le
  aggiunte alla  libreria standard, i moduli  hardware `C64`, la libreria SQL (`sqllib`), i sottomoduli collegati
  solo se usati e le  correzioni di
  bug introdotte in BreadCaml 0.2.18-alpha.

## Ambiente di sviluppo

Va bene  qualunque editor, ma  completamento, informazioni sui tipi  e controllo
degli     errori     durante     la      digitazione     sono     forniti     da
[Merlin](https://ocaml.github.io/merlin/) (o da  `ocaml-lsp-server`, che si basa
su  di  esso),  una  volta  che  sa  dove  si  trova  la  libreria  standard  di
BreadCaml.  Merlin si  può installare  con  `opam` (`opam  install merlin`,  più
`ocaml-lsp-server`  per i  client LSP)  e deve  essere compilato  per la  stessa
versione di OCaml di BreadCaml (4.14.x),  altrimenti non riesce a leggere i file
`.cmi` della libreria.

Mettere un  file `.merlin` nella cartella  del progetto. Si può  generare con un
target phony del `Makefile` del progetto:

```make
.PHONY: .merlin
.merlin:
	printf 'STDLIB %s\nS .\nB .\n' "$$(bcamlc -where)" > $@
	echo FLG -ppx \"$$(where bcamlppx) $(DB)\" >> $@
```

dove `DB` è una variabile del `Makefile` che si espande nel nome del file
database del progetto (quello usato da `bcamlc` e `bcamlopt`: vedere l'opzione
`-db`, oppure il nome del file di output con il suffisso `.db`).

`STDLIB` punta alla  libreria di BreadCaml (quella stampata  da `bcamlc -where`:
ci sono  anche i  sorgenti della  libreria standard,  quindi funziona  "vai alla
definizione"),  `S .`  è  la cartella  dei  sorgenti  e `B  .`  quella dei  file
compilati.  La  riga `FLG -ppx` fa  eseguire a Merlin il  preprocessore `bcamlppx`,
con lo stesso database, come fa il compilatore: le estensioni del ppx (vedere
sotto) sono così gestite correttamente.

Note e suggerimenti per altri strumenti:

* **Emacs**: `tuareg` + `merlin`.
* **VS Code**: l'estensione "OCaml Platform" (usa `ocamllsp`).
* **Vim/Neovim**: il plugin `merlin`, o un client LSP con `ocamllsp`.
* `ocamllsp` legge `.merlin` tramite il pacchetto `dot-merlin-reader`.

* I nodi di estensione `[%petscii ...]` e `[%ascii ...]`, le varianti polimorfe
  rinominate e il calcolo delle costanti intere sono opera di `bcamlppx`. Senza
  la riga `FLG -ppx` nel `.merlin` Merlin non lo esegue: segnala i nodi di
  estensione come "Uninterpreted extension" e non vede le stringhe PETSCII né
  le costanti calcolate; è innocuo.

## Licenza

Vedere [LICENZA-it](LICENZA-it).

**[Italiano]** / [English](README.md)

# Progetto BreadCaml [PRE-RILASCIO]
*Piero Furiesi <p.furiesi@tiscali.it>*

## OCaml per il Commodore 64

**BreadCaml  consente di  compilare  programmi  OCaml su  sistemi
Linux e generare codice nativo per Commodore 64.**

## In breve

Il Progetto  BreadCaml fornisce i cross-compilatori  `bcamlopt` e
`bcamlc`  specifici per  sistemi  GNU/Linux.  `bcamlopt`  compila
file sorgenti OCaml in codice  nativo per il Commodore 64, mentre
`bcamlc`  genera file  di  bytecode  con l'interprete  associato,
rendendo così  lo sviluppatore  libero di  scegliere tra  un file
eseguibile più veloce o uno di dimensione inferiore.

In  entrambi  i  casi,  i  file  `.PRG`  generati  contengono  un
caricatore  in  BASIC  all'inizio  e  quindi  sono  semplicemente
caricabili ed  avviabili con i consueti  `LOAD "MIOPROG.PRG",8` e
`RUN`.

Oltre  ai  compilatori,  il   Progetto  BreadCaml  comprende  una
distribuzione  della  libreria  standard di  OCaml  appositamente
modificata, il preprocessore `bcamlppx` e delle librerie dedicate
alla grafica e al suono.

## Installazione

Vedere [INSTALL.md](INSTALL.md) (in inglese).

## Documentazione

La procedura di  installazione genera le pagine di  manuale per i
compilatori `bcamlopt`  e `bcamlc`,  i moduli della  StdLib (`man
3bc nome-modulo`) e il  preprocessore `bcamlppx`. 

Si consiglia di leggere anche
[CAVEATS-LIMITATIONS-NOTES.md](CAVEATS-LIMITATIONS-NOTES.md)
e [BUGS](BUGS).

## Ambiente di sviluppo

Va bene qualunque editor, ma completamento, informazioni sui tipi e
controllo degli errori durante la digitazione sono forniti da
[Merlin](https://ocaml.github.io/merlin/) (o da `ocaml-lsp-server`,
che si basa su di esso), una volta che sa dove si trova la libreria
standard di BreadCaml. Merlin si può installare con
`opam` (`opam install merlin`, più `ocaml-lsp-server` per i client
LSP) e deve essere compilato per la stessa versione di OCaml di
BreadCaml (4.14.x), altrimenti non riesce a leggere i file `.cmi`
della libreria.

Mettere un file `.merlin` nella cartella del progetto. Si può generare
con un target phony del `Makefile` del progetto (le righe di comando
iniziano con un TAB; si usa `printf` perché `echo -e` non è portabile
tra le shell):

```make
.PHONY: .merlin
.merlin:
	printf 'STDLIB %s\nS .\nB .\n' "$$(bcamlc -where)" > $@
```

`STDLIB` punta alla libreria di BreadCaml (quella stampata da
`bcamlc -where`: ci sono anche i sorgenti della libreria standard,
quindi funziona "vai alla definizione"), `S` è la cartella dei
sorgenti e `B` quella dei file compilati.

Note e suggerimenti per altri strumenti (non provati dall'autore):

* **Emacs**: `tuareg` + `merlin` (o `eglot`/`lsp-mode` con `ocamllsp`).
* **VS Code**: l'estensione "OCaml Platform" (usa `ocamllsp`).
* **Vim/Neovim**: il plugin `merlin`, o un client LSP con `ocamllsp`.
* `ocamllsp` legge `.merlin` tramite il pacchetto `dot-merlin-reader`:
  installare anche quello se l'editor non trova la configurazione.
* `dune` non serve (la compilazione la fanno `bcamlc`/`bcamlopt`): basta
  il file `.merlin`.
* I nodi di estensione `[%petscii ...]` e `[%ascii ...]` sono gestiti da
  `bcamlppx` solo in compilazione, quindi Merlin li segnalerà come
  "Uninterpreted extension": è innocuo e si può ignorare.

## Licenza

Vedere [LICENZA-it](LICENZA-it).

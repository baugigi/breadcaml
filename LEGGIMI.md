**[Italiano]** / [English](README.md)

# Progetto BreadCaml [PRE-RILASCIO]
*Piero Furiesi <p.furiesi@tiscali.it>*

## OCaml per il Commodore 64

**BreadCaml consente  di compilare programmi  OCaml su sistemi Linux  e generare
codice nativo per Commodore 64.**

## In breve

Il Progetto BreadCaml fornisce i cross-compilatori `bcamlc`, `bcamlnat` e
`bcamlopt` specifici per sistemi GNU/Linux. Generano programmi autonomi per il
Commodore 64 e lasciano allo sviluppatore la scelta tra dimensione e velocità:

* `bcamlc` genera file di bytecode con l'interprete associato: i programmi più
  piccoli;
* `bcamlnat` traduce il bytecode OCaml in codice nativo 6502: programmi più
  veloci;
* `bcamlopt` compila OCaml in vero codice 6502 con un porting 6502 di
  `ocamlopt` (OCaml 4.14.5), con una vera allocazione dei registri (vedi
  sotto).

In tutti i casi, i file `.PRG` generati contengono un caricatore in BASIC
all'inizio e quindi sono semplicemente caricabili ed avviabili con i consueti
`LOAD "MIOPROG.PRG",8` e `RUN`.

Oltre ai  compilatori, il Progetto  BreadCaml comprende una  distribuzione della
libreria standard di OCaml appositamente modificata, il preprocessore `bcamlppx`
e delle librerie dedicate alla grafica e al suono, più un piccolo database
relazionale su disco (`sqllib`, con istruzioni SQL tradotte in fase di
compilazione da `bcamlppx`).

## `bcamlopt`: il back end `ocamlopt`

Da non confondere con `bcamlnat` (il generatore di codice nativo originale, che
prima della versione 0.3.0 si chiamava `bcamlopt`), `bcamlopt` si basa su un
porting 6502 di `ocamlopt` (OCaml 4.14.5) e compila OCaml in vero codice 6502,
con una vera allocazione dei registri. È un driver (un programma OCaml,
`src/bcamlopt/`) che compila ogni unità con l'`ocamlopt` 6502, esegue il tree
shaking, l'outlining opzionale per la dimensione e la promozione dei registri, e
assembla con ACME. Le opzioni principali:

* `-O size`: prologhi/epiloghi condivisi, outlining delle sequenze ripetute,
  fusione delle code. La libreria standard va compilata per questa modalita'
  (`OCAML6502_OSIZE=1`). Il codice del programma risulta 3-4 volte più piccolo;
  il `.prg` intero (runtime compreso) è più piccolo del 7-10% circa.
* `-no-exn-msg`: non stampa le eccezioni non gestite (circa 290 byte in meno;
  il codice di uscita resta 2).
* `-no-xy`: disattiva la promozione delle celle di breve durata ai registri X/Y.
* `-stack-end`, `-stack-pages`: layout della memoria (fine stack predefinita
  `$A000`, 8 pagine; lo heap sta tra la fine del codice e lo stack).
* `-kernal-off`, `-stack-hi`: esegue il programma con le ROM Kernal e BASIC
  disattivate (RAM in `$A000-$BFFF` e `$E000-$FFFF`), con lo stack opzionalmente
  nella RAM alta.

Limiti: frame fino a 700 byte, blocchi fino a 255 parole, niente `Nativeint`,
niente `Format`; `Int32` e `Int64` sono disponibili. Vedi
[`GUIDE.md`](GUIDE.md) (sezione [3.8](GUIDE.md#38-limits-of-bcamlopt)).

## Installazione

Vedere [INSTALL.md](INSTALL.md) (in inglese).

## Documentazione

La procedura  di installazione  genera le  pagine di  manuale per  i compilatori
`bcamlnat`  e `bcamlc`,  i  moduli della  StdLib (`man  3bc  nome-modulo`) e  il
preprocessore `bcamlppx`. `bcamlopt` è descritto nella guida qui sotto (e
`bcamlopt -help` ne elenca le opzioni).

## Ulteriore documentazione

La [`GUIDE.md`](GUIDE.md) (in inglese) è la guida di riferimento del progetto:
le differenze rispetto a OCaml standard (interi a 15 bit, PETSCII, limiti di
dimensione), le opzioni e le ottimizzazioni dei compilatori, le librerie, il
preprocessore, le linee guida per scrivere primitive in assembly sicure per il
garbage collector e l'ambiente di sviluppo (compresa la configurazione di
Merlin).

## Licenza

Vedere [LICENZA-it](LICENZA-it).

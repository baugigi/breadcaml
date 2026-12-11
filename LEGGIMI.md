**[Italiano]** / [English](README.md)

# Progetto BreadCaml [PRE-RILASCIO]
*Piero Furiesi <p.furiesi@tiscali.it>*

## OCaml per il Commodore 64

**BreadCaml consente  di compilare programmi  OCaml su sistemi Linux  e generare
codice nativo per Commodore 64.**

## In breve

Il  Progetto  BreadCaml  fornisce  i  cross-compilatori  `bcamlnat`  e  `bcamlc`
specifici  per sistemi  GNU/Linux.  `bcamlnat`  compila file  sorgenti OCaml  in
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

## `bcamlopt`: il back end `ocamlopt` (sperimentale)

Da non confondere con `bcamlnat` (il generatore di codice nativo originale,
vedi sopra), `bcamlopt` si basa su un porting 6502 di `ocamlopt` (OCaml 4.14.5)
e compila OCaml in vero codice 6502, con una vera allocazione dei registri. È
pilotato da `bcamlopt` (un programma OCaml, `src/bcamlopt/`), che esegue il tree shaking, l'outlining opzionale per
la dimensione e la promozione dei registri prima di assemblare con ACME:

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
[`GUIDE.md`](GUIDE.md) (sezione 3.8).

## Installazione

Vedere [INSTALL.md](INSTALL.md) (in inglese).

## Documentazione

La procedura  di installazione  genera le  pagine di  manuale per  i compilatori
`bcamlnat`  e `bcamlc`,  i  moduli della  StdLib (`man  3bc  nome-modulo`) e  il
preprocessore `bcamlppx`.

## Ulteriore documentazione

La [`GUIDE.md`](GUIDE.md) (in inglese) è la guida di riferimento del progetto:
le differenze rispetto a OCaml standard (interi a 15 bit, PETSCII, limiti di
dimensione), le opzioni e le ottimizzazioni dei compilatori, le librerie, il
preprocessore, le linee guida per scrivere primitive in assembly sicure per il
garbage collector e l'ambiente di sviluppo (compresa la configurazione di
Merlin).

## Licenza

Vedere [LICENZA-it](LICENZA-it).

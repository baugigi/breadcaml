# Struttura interna di `ocamlopt` (4.14): rappresentazioni intermedie, frame, GC

Appunti per chi lavora sul back end 6502 (`asmcomp/6502/`). I riferimenti sono ai sorgenti di
OCaml 4.14.5 (`src/ocaml/ocaml-4.14.5.tar.gz`); i passi di "BreadCaml" che si discostano
dall'originale sono nel § 9. Gli esempi vengono dal compilatore 6502 (`-dcmm -dsel -dlinear`).

## 1. La pipeline

```
Parsetree → Typedtree → Lambda → (Closure | Flambda) → Clambda → Cmm → Mach → Linear → asm
   front end            lambda      middle_end           cmmgen   selection ... linearize  emit
```

La parte che interessa un back end è da **Clambda** in poi (`asmcomp/asmgen.ml`,
`compile_fundecl`), che per ogni funzione fa, nell'ordine:

| passo | modulo | in → out | cosa fa |
|---|---|---|---|
| (cmmgen) | `cmmgen.ml`, `cmm_helpers.ml` | Clambda → **Cmm** | rappresentazione dei valori (tag, blocchi, chiusure, float boxed), accesso ai campi, chiamate |
| `cmm_invariants` | | Cmm | controlli (solo con `-dcmm-invariants`) |
| `Selection` | `selectgen.ml` + `6502/selection.ml` | Cmm → **Mach** | scelta delle istruzioni: ogni `Cop` diventa un `Iop`; i valori diventano *pseudo-registri* (`Reg.t`) |
| `Polling` | `polling.ml` | Mach | inserisce `Ipoll` nei cicli e nelle ricorsioni senza allocazioni (segnali) |
| `Comballoc` | `comballoc.ml` | Mach | fonde allocazioni vicine in una sola (spento in `-O size`) |
| `CSE` | `CSEgen.ml` | Mach | eliminazione di sottoespressioni comuni |
| `Liveness`, `Deadcode` | | Mach | insiemi `live` per istruzione; codice morto |
| `Spill` | `spill.ml` | Mach | decide dove spillare e dove ricaricare (pre-spilling in base alla pressione dei registri) |
| `Split` | `split.ml` | Mach | divide i *live range* |
| `Regalloc` | `interf.ml`+`coloring.ml` (o `interval.ml`+`linscan.ml`), `reload*.ml` | Mach | assegna `loc` a ogni `Reg.t` (registro fisico o slot di stack); `Reload` inserisce i caricamenti dove un operando non può stare in memoria |
| `Linearize` | `linearize.ml` | Mach → **Linear** | appiattisce il controllo strutturato in etichette e salti |
| `Scheduling` | `schedgen.ml` | Linear | riordino (se il target lo usa) |
| `Emit` | `6502/emit.mlp` | Linear → testo | codice assembly e **frame table** |

Il livello "indipendente dalla macchina" è **Cmm**; Mach e Linear sono indipendenti solo nella
forma (le operazioni sono generiche) ma dipendono dal target per registri, indirizzamenti
(`Arch.addressing_mode`), operazioni specifiche (`Ispecific`) e convenzioni di chiamata
(`Proc`).

## 2. Tipi macchina e contratto con il GC (`cmm.mli`)

Ogni espressione Cmm ha un `machtype`, un array di componenti:

| componente | significato | per il GC |
|---|---|---|
| `Val` | valore OCaml valido: puntatore **all'inizio** di un blocco dello heap, puntatore infisso con header giusto, oppure intero `2n+1` | **radice**: il blocco puntato resta vivo e la variabile viene aggiornata se il blocco si sposta |
| `Int` | intero qualsiasi (non necessariamente `2n+1`) o puntatore fuori dallo heap | ignorato |
| `Addr` | puntatore *dentro* un blocco (derivato: indicizzazione di array, `Cadda`) | **non deve mai essere vivo attraverso un'allocazione o una chiamata** (non può essere radice: il GC non saprebbe trovare l'header, e il blocco può spostarsi) |
| `Float` | float non boxed | ignorato (va nei registri FP) |

I tipi servono a due cose: scegliere la classe di registri (Float vs. il resto) e dire al
GC quali variabili sono radici. Il passaggio `Val`→`Addr`→`Val` non è automatico: `Caddv`
produce un `Val`, `Cadda` un `Addr`.

## 3. Cmm

`type expression` (`asmcomp/cmm.mli`):

| costrutto | note |
|---|---|
| `Cconst_int n`, `Cconst_natint`, `Cconst_float`, `Cconst_symbol s` | le costanti intere OCaml sono già **taggate** (`2n+1`) |
| `Cvar v`, `Clet (v, e1, e2)` | variabili immutabili (`Backend_var.t`) |
| `Clet_mut (v, ty, e1, e2)`, `Cassign (v, e)` | variabili mutabili (cicli, `ref` non boxed): `Cassign` solo su variabili `Clet_mut` |
| `Ctuple es` | risultato multiplo (`Ctuple []` = unit/void) |
| `Cop (op, args, dbg)` | operazione, vedi sotto |
| `Csequence (a, b)` | `a; b` |
| `Cifthenelse (c, _, t, _, e, _)` | `c` è una espressione intera (non zero = vero) |
| `Cswitch (e, tab, casi, _)` | `tab.(i)` = indice del caso per il valore `i` |
| `Ccatch (rec, [(n, params, corpo, _)], e)` / `Cexit (n, args)` | **salti con nome** (come `goto` con argomenti): `Cexit n` salta al ramo `n` del `Ccatch` più interno che lo definisce; con `Recursive` il ramo può saltare a se stesso (cicli) |
| `Ctrywith (e, exn, handler, _)` | `try e with exn -> handler`; l'eccezione sta in `exn` |
| `Cphantom_let` | solo per le informazioni di debug |

`type operation`:

* **chiamate**: `Capply ty` (OCaml; primo argomento = funzione o simbolo, con `Cconst_symbol` è
  una chiamata diretta), `Cextcall (nome, ty_res, ty_args, alloc)` (primitive C/runtime);
* **memoria**: `Cload (chunk, mut)`, `Cstore (chunk, init|assign)`; `memory_chunk` = `Byte_*`,
  `Sixteen_*`, `Thirtytwo_*`, `Word_int` (intero o puntatore fuori heap), `Word_val`
  (puntatore nello heap o intero taggato: le scritture "assign" su un blocco già
  allocato chiamano `caml_modify`), `Single`, `Double`;
* **allocazione**: `Calloc` con argomenti `[header; campo0; campo1; ...]` (la primitiva
  alloca, scrive l'header e inizializza i campi);
* **interi**: `Caddi Csubi Cmuli Cmulhi Cdivi Cmodi Cand Cor Cxor Clsl Clsr Casr`,
  `Ccmpi cmp`; **puntatori**: `Caddv` (risultato `Val`), `Cadda` (risultato `Addr`), `Ccmpa`;
* **float**: `Cnegf Cabsf Caddf Csubf Cmulf Cdivf Cfloatofint Cintoffloat Ccmpf`;
* **altro**: `Craise kind`, `Ccheckbound` (argomenti: limite, indice), `Copaque`.

Una funzione: `fundecl = { fun_name; fun_args : (var * machtype) list; fun_body; ... }`;
un'unità è una lista di `phrase = Cfunction fundecl | Cdata data_item list`.
I `data_item` descrivono i dati statici: `Cdefine_symbol`, `Cglobal_symbol`, `Cint8/16/32`,
`Cint` (una parola), `Csymbol_address`, `Cstring`, `Cdouble`, `Cskip`, `Calign`.

### Esempio

```ocaml
let rec len acc l = match l with [] -> acc | _ :: t -> len (acc + 1) t
```

```
(function camlEx__len_221 (acc/222: val l/223: val)
 (if (and l/223 1) acc/222                      ; l è un intero taggato (lista vuota = 1)?
   (app "camlEx__len_221" (+ acc/222 2)         ; acc+1 taggato: somma di 2
     (load_mut val (+a l/223 2)) val)))         ; t = campo 1 (offset 2 byte sul 6502)
```

## 4. Rappresentazione dei valori a runtime (`cmm_helpers.ml`)

* **Interi**: `n` è rappresentato come `2n+1` (bit 0 a 1). I puntatori ai blocchi sono
  pari. Il GC distingue per il bit 0.
* **Blocco**: `[header][campo0][campo1]...`; un valore `Val` punta al campo 0, l'header è
  nella parola precedente.
  * 64 bit: header = `wosize << 10 | colore << 8 | tag`.
  * **6502** (`small_word`, `header_size_shift = 8`): header di 2 byte = `size << 8 | tag`
    (nella memoria: tag a offset −2, size a −1; il colore è nella BAM del GC, non
    nell'header).
* **Tag**: 0..245 blocchi normali (campi = valori), `Closure_tag` 247, `Infix_tag` 249,
  `Forward_tag` 250, `No_scan_tag` 251 (da qui i campi non sono valori), `String_tag` 252,
  `Double_tag` 253, `Double_array_tag` 254, `Custom_tag` 255, `Abstract_tag` 251.
* **Float boxed**: blocco `Double_tag` di `size_float / size_addr` parole (6502: 6 byte =
  3 parole, header `1021` = `3<<8 | 253`).
* **Chiusura**: `[codice][info][variabili libere...]`; per una funzione con più parametri
  `info = arity << (8*size_addr − 8) | startenv << 1 | 1` (il bit 1 la fa sembrare un intero
  al GC); per le funzioni mutuamente ricorsive i corpi successivi hanno un header `Infix_tag`
  il cui `size` è l'offset in parole dall'inizio della chiusura.
* **Eccezione**: blocco `[nome (stringa/costante)][id][...]`; un'eccezione senza argomenti è
  il blocco costante del suo nome.
* **Stringhe**: byte + riempimento; l'ultimo byte del blocco contiene `bytes_di_padding − 1`.

## 5. Mach (`mach.mli`, `reg.mli`)

Codice in forma **strutturata** (alberi di istruzioni concatenate da `next`):

```
instruction = { desc; next; arg : Reg.t array; res : Reg.t array; dbg; mutable live : Reg.Set.t }
desc = Iend | Iop op | Ireturn
     | Iifthenelse (test, ramo_vero, ramo_falso)
     | Iswitch (tab, rami) | Icatch (rec, [(n, ramo)], corpo) | Iexit n
     | Itrywith (corpo, handler) | Iraise kind
```

`Iop` copre: `Imove Ispill Ireload` (spostamenti, spill/reload creati da `Spill`/`Reload`),
`Iconst_int/float/symbol`, `Icall_ind/imm`, `Itailcall_ind/imm`, `Iextcall`,
`Istackoffset n` (sposta lo stack pointer per passare argomenti sullo stack),
`Iload/Istore (chunk, addressing_mode)`, `Ialloc {bytes}`, `Iintop`, `Iintop_imm`,
operazioni float, `Ispecific`, `Ipoll`.

`live` è l'insieme dei pseudo-registri vivi *dopo* l'istruzione: è quello che l'emissione usa
per costruire i descrittori di frame.

**Pseudo-registri** (`Reg.t`): `typ` (il machtype_component), `loc : Unknown | Reg n |
Stack s`. Gli slot di stack sono `Local k` (variabile locale o spill nel frame corrente),
`Incoming k` (parametro passato sullo stack: visto dal chiamato, sta **sopra** il suo frame),
`Outgoing k` (argomento in uscita: visto dal chiamante, sta in **fondo** al suo frame),
`Domainstate k` (solo OCaml 5 / parametri in `extra_params`).
Gli slot `Local` hanno una numerazione per *classe* di registri (`fun_num_stack_slots.(classe)`):
uno slot contiene solo valori di una classe, e il coloring non mescola Val e interi non
taggati nello stesso slot.

`Proc` (modulo del target) definisce registri allocabili, classi, **convenzioni di
chiamata** (`loc_arguments`, `loc_results`, `loc_parameters`, `loc_external_arguments`),
quali registri sono distrutti da ogni operazione (`destroyed_at_oper`, `destroyed_at_raise`) e
`frame_required`.

### Esempio (stessa funzione, dopo la selezione)

```
camlEx__len_221(R/0[r$2F] R/1[r$31])
  acc/29 := R/0[r$2F]
  l/30 := R/1[r$31]
  poll call
  if l/30 & 1 == 1 then
    R/0[r$2F] := acc/29 ; return R/0[r$2F]
  else
    V/31 := val mut[l/30 + 2]          ; V = Val, I = Int, F = Float, A = Addr
    I/32 := acc/29 + 2
    R/0[r$2F] := I/32 ; R/1[r$31] := V/31
    tailcall "camlEx__len_221" R/0[r$2F] R/1[r$31]
  endif
```

## 6. Linear (`linear.mli`)

Lo stesso codice come **lista** di istruzioni con etichette:
`Lprologue`, `Lop op`, `Lreloadretaddr`, `Lreturn`, `Llabel l`, `Lbranch l`,
`Lcondbranch (test, l)`, `Lcondbranch3`, `Lswitch labels`,
`Lentertrap`, `Ladjust_trap_depth`, `Lpushtrap {lbl_handler}`, `Lpoptrap`, `Lraise`.
`fundecl` aggiunge `fun_num_stack_slots` (slot `Local` per classe), `fun_contains_calls`
(se la funzione fa chiamate: se no, il return address non deve essere salvato),
`fun_frame_required`, `fun_prologue_required`, `fun_tailrec_entry_point_label`.

Dopo `Linearize` ogni istruzione porta ancora il suo `live`. Il back end legge solo
Linear (`Emit.fundecl`).

## 7. Frame e frame table (modello standard di ocamlopt)

**Layout del frame** (stack che cresce verso il basso; esempio amd64, il 6502 è nel § 9):

```
   indirizzi alti
   [ argomenti Incoming sullo stack ]    ← sopra il frame, nel frame del chiamante
   [ return address ]                    ← frame_size − word
   [ slot Local / spill ]                ← fino a SP
   [ argomenti Outgoing ]                ← in fondo, finché si prepara una chiamata
   indirizzi bassi (SP)
```

`frame_size` è la somma di slot, spill e return address (allineata). Le funzioni foglia
(senza chiamate e senza allocazioni che chiamano il GC) possono non avere frame.

**Frame descriptor.** Per ogni *punto di ritorno* (ogni `call`, ogni `Ialloc`/`Ipoll` che può
chiamare `caml_call_gc`, ogni `raise` con backtrace) `Emit` chiama `record_frame_descr`
(`emitaux.ml`) e poi emette in `caml_frametable` (`stack.h`):

```
struct frame_descr {
  uintnat        retaddr;       /* indirizzo di ritorno (etichetta subito dopo la call) */
  unsigned short frame_size;    /* dimensione del frame; bit 0: c'è debuginfo; bit 1: c'è info di allocazione;
                                   0xFFFF = fondo di uno stack chunk (callback C) */
  unsigned short num_live;      /* quanti slot/registri vivi di tipo Val */
  unsigned short live_ofs[];    /* per ciascuno: offset da SP (pari) oppure (indice registro << 1) | 1 */
  /* se bit 1: num_allocs, alloc_lengths[] ;  se bit 0: debug_info_offset[]  */
};
```

`live_ofs` si calcola da `i.live`: per ogni `Reg` vivo con `typ = Val` e `loc = Stack s` →
`slot_offset s`; con `loc = Reg r` → `(r << 1) | 1`; un `Addr` vivo è un **errore fatale**
("bad GC root"); `Int` e `Float` non compaiono mai.

**Scansione dello stack (`runtime/roots_nat.c`, `caml_do_local_roots_nat`).** Si parte
dall'ultimo return address salvato (`caml_last_return_address`) e da `bottom_of_stack`:

1. si cerca il descrittore con una tabella hash sull'indirizzo di ritorno (`Hash_retaddr`);
2. per ogni `live_ofs`: radice = `*(sp + ofs)` o `gc_regs[ofs >> 1]`;
3. `sp += frame_size & ~3`; il return address successivo è `Saved_return_address(sp)`;
4. `frame_size == 0xFFFF` indica una callback da C: si salta alla catena successiva
   (`caml_context`: `bottom_of_stack`, `last_retaddr`, `gc_regs`).

Quindi **il GC di ocamlopt scandisce soltanto gli slot dichiarati vivi in quel punto**: gli
slot non inizializzati o morti non vengono mai letti, e i dati non-Val (interi grezzi,
float spillati) possono stare nel frame senza nessun tag. Per questo l'originale non ha il
problema degli slot non ancora scritti.

**Allocazione.** `Ialloc {bytes}` sul target standard è un decremento del *young pointer* e un
controllo del limite; in caso di fallimento si salta a un *call-gc stub* (`caml_call_gc`) che
registra un frame descriptor con `Dbg_alloc` e salva tutti i registri su uno spazio a parte
(`gc_regs`). I registri vivi del punto di allocazione stanno nel descrittore come `(r << 1)|1`.

**Eccezioni.** `Lpushtrap` mette sullo stack un *trap frame* `[indirizzo del handler][exception
pointer precedente]` e aggiorna il registro/variabile dell'exception pointer (`Caml_state` o
un registro); `Lpoptrap` lo toglie; `Lraise` ripristina lo stack pointer dal trap, estrae il
handler e salta. Un trap occupa spazio nel frame (`Ladjust_trap_depth` aggiorna i calcoli di
offset).

**Dati statici.** Ogni unità emette: `camlM__data_begin … camlM__data_end` (costanti, closure
statiche, il blocco globale `camlM`), `camlM__code_begin … camlM__code_end`, la tabella
`camlM__frametable` e `camlM__gc_roots` (i blocchi globali da scandire).

## 8. Dove guardare

| cosa | file (`asmcomp/` se non indicato) |
|---|---|
| tipi Cmm | `cmm.mli`, `printcmm.ml` (stampa con `-dcmm`) |
| generazione Cmm | `cmmgen.ml`, `cmm_helpers.ml` (tag, header, chiusure, float, array, `caml_apply`/`caml_curry`) |
| selezione e Mach | `selectgen.ml`, `mach.mli`, `printmach.ml` (`-dsel`, `-dlive`, `-dspill`, `-dsplit`, `-dreload`) |
| registri e allocazione | `reg.mli`, `proc.mli`, `interf.ml`, `coloring.ml`, `spill.ml`, `split.ml`, `reload*.ml`, `liveness.ml` |
| Linear | `linear.mli`, `linearize.ml`, `printlinear.ml` (`-dlinear`) |
| frame table | `emitaux.ml` (`record_frame_descr`, `emit_frames`), `<target>/emit.mlp` (`record_frame_label`, `emit_call_gc`) |
| runtime | `runtime/caml/stack.h` (`frame_descr`), `runtime/roots_nat.c`, `runtime/backtrace_nat.c`, `runtime/amd64.S` |
| doc ufficiale | manuale OCaml, cap. "Interfacing C with OCaml", e i commenti di `cmm.mli`/`mach.mli`; non esiste un documento unico sul back end |

Opzioni utili: `-dcmm -dsel -dlive -dspill -dsplit -dreload -dlinear -S`.

## 9. Come cambia in BreadCaml (back end 6502)

| aspetto | ocamlopt standard | BreadCaml |
|---|---|---|
| frametable | `caml_frametable` per ogni punto di ritorno | **nessuna** (`emit.mlp` emette solo `camlM__frametable: !word 0`); `Emit` non registra `live_ofs` |
| scansione dello stack | solo gli slot vivi dichiarati | `memory_mc.asm`: tutto `[SP, caml_stack_end)` parola per parola, **per parità** (dispari = intero, pari dentro lo heap = puntatore) |
| dati grezzi nello stack | liberi, senza tag | intero grezzo singolo: `[01 lo][01 hi]`; frame con ≥2 grezzi o con float: **marker** (numero di byte grezzi) + dati compatti (vedi `OTTIMIZZAZIONI-bcamlopt.md`) |
| slot non inizializzati | mai letti | letti: il prologo riempie di `$01` il frame (`caml_sp_subz`, `caml_enter`) |
| registri | file di registri della macchina | 25 coppie a 16 bit nella zero page (`Arch.zp_pair`) + 4 float in un'area dedicata; **tutti caller-save**; A, X, Y sono scratch dell'emettitore, invisibili a Mach |
| convenzione di chiamata | registri + stack | primi 4 argomenti interi nei registri 0..3; il resto e **tutti** i float sullo stack; argomenti Incoming/Outgoing sempre in formato Val (2 byte) |
| `Val` / `Int` / `Addr` / `Float` | 8 byte | Val, Int, Addr = 2 byte; Float = 6 byte (formato BASIC a 5 byte + byte di stato) |
| header | 8 byte, `size<<10 \| colore<<8 \| tag` | 2 byte `size<<8 \| tag`; `max_young_wosize = 254` |
| return address | in cima al frame, spinto dalla `call` | `JSR` mette l'indirizzo sullo stack hardware (256 byte): il prologo lo sposta nel frame software se la funzione fa chiamate (`has_ret`) |
| frame | `frame_size` fino a 64 KB | massimo 700 byte; offset di slot > 255 non supportati (`ldy #k`) |
| GC | generazionale, moving minor | mark&compact con bitmap (BAM), unico GC del back end nativo |

Conseguenza per il GC: poiché non ci sono descrittori, il GC deve poter leggere *qualsiasi*
parola dei frame vivi e della parte che li sovrappone. Le regole implicite del back end
sono quindi: (1) ogni parola di un frame vivo è un `Val` valido, un intero dispari, o
(nei frame con marker) è saltata; (2) l'inizializzazione del frame a `$01` assicura la (1)
per gli slot non ancora scritti. Una scansione guidata da descrittori (§ 7) eliminerebbe
sia i tag `$01` sia il marker, al prezzo di tabelle (circa 4–6 byte per punto di
chiamata).

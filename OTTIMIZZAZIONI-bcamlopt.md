# Ottimizzazioni di `bcamlopt`

Riepilogo di tutte le ottimizzazioni del back end nativo `bcamlopt` (ocamlopt 4.14.5
con back end 6502 + driver e ottimizzatori scritti in OCaml in `src/bcamlopt/`). I numeri sono misurati su
`examples/games/snake/snake.ml` (programma di 24 KB di sorgente) con le opzioni indicate;
ogni passo si può spegnere singolarmente per verificarlo o per cercare un difetto.

## 1. Come si attivano

| Opzione | Effetto |
|---|---|
| (nessuna) | modalità "tempo": shake dell'albero, promozione a X/Y; `comballoc` attivo |
| `-O size` | tutti i passi di dimensione descritti qui sotto; libreria standard e c64lib vanno compilate con `OCAML6502_OSIZE=1` |
| `-O lax` | in più, gli opcode illegali stabili del 6510 (`lax`); il programma non gira più su 65C02/65816. Combinabile: `-O size,lax` |

Variabili d'ambiente per la diagnosi (non per l'uso normale):

* `BCAMLSIZE_OFF=copy,chain,alias,bit,peep,ad,gcr,data,seg` spegne i singoli passi di `size.ml`/`peep.ml`;
* `BCAMLPEEP_OFF=A..H` spegne le singole regole del peephole;
* `OCAML6502_COMB=1` riattiva `comballoc` anche con `-O size`;
* `BCAMLOPT_DUMPPRE=<prefisso>` scrive il testo di ogni unità prima dei passi di `-O size`.

## 2. Risultati su snake

Dimensione del `.prg` (byte), con le opzioni di default di ogni compilatore e il GC
`mark_and_compact`:

| Compilatore | `-O time` | `-O size` |
|---|---:|---:|
| `bcamlc` (bytecode) | 12891 | 12891 |
| `bcamlnat` (nativo, back end proprio) | 19807 | 19757 |
| `bcamlopt` (ocamlopt 6502) | 26613 (senza `-O`) | 18275 |
| `bcamlopt` con `-O size,lax` | | 18265 |

Nota su `bcamlc`: `-O time` e `-O size` danno la stessa dimensione perché le sezioni del
`.prg` sono allineate a pagina (256 B). `cmn-stk2blk` accorcia il codice dell'interprete
di circa 93 B (l'etichetta `caml_INVALID` passa da `$1883` a `$1826`), ma la tabella di salto
resta a `$1900` e il guadagno finisce nel riempimento; il `.prg` si accorcia solo quando i
byte liberati attraversano un confine di pagina. `bcamlc` non è toccato da questi lavori
(nessuna differenza in `src/bcamlc` e `src/asm` rispetto a origin/main).

Il punto di partenza di `bcamlopt -O size` in questa serie di lavori era 19103 B:
il guadagno complessivo è circa −830 B (−4,3%). Le misure sono ripetibili a meno di
circa 10 B (l'outliner sceglie tra candidati di pari guadagno con un ordine deterministico, che dipende dai nomi delle etichette).

Test di regressione: 128 test con emulatore C64 (ROM VICE), esiti identici alla
baseline, con due eccezioni documentate: `t10a_int32` (già fallente: stampa
`FAIL ofloat EXN` e poi non produce più output; la fusione `ldy/iny` e la regola
`adc #0` bastano da sole a cambiare la dinamica del fallimento, sospetto un difetto
preesistente sensibile al layout) e `t99m_int_divrem` (da NOVERDICT a OK). Il totale
dei `.prg` della suite passa da 1.473.630 a 1.447.532 B (−1,8%).

## 3. Ottimizzazioni già presenti prima di questa serie

* **Shake dell'albero** (`shake.ml`): elimina funzioni, blocchi di dati e codice di
  ingresso dei moduli non raggiungibili (liveness simbolica di `__entry`, piegatura delle
  scritture di chiusure statiche).
* **Unione di funzioni identiche** (ICF, in `-O size`).
* **Outlining e tail merge** (`out.ml`, `-O size`): sequenze ripetute di istruzioni
  diventano `jsr caml_olN`; prologhi/epiloghi condivisi.
* **Promozione di celle a X/Y** (`xy.ml`).
* **Peephole del back end** (`Peep.run` in `emit.mlp`).

## 4. Passi aggiunti in questa serie

Il risparmio indicato è quello su snake spegnendo il solo passo (`-O size`).

### 4.1 `src/bcamlopt/size.ml` e `peep.ml`, prima dell'outlining

* **Peephole** (`peep`, −66 B, regole A-H):
  * A: `ldy #N` seguito da `iny`/`dey` diventa un solo `ldy`;
  * B: `lda X` morto, seguito da un'altra scrittura di A;
  * C: `sta M … lda M` ripetuto, saltando istruzioni che non toccano A né M;
  * D: `clc / lda X / adc #0 [/ sta X / bcs / dec H]` (diventa al più `dec H`);
  * E: 5-7 `lsr M` consecutivi con `lda S / sta M` davanti (A viene ripristinata se serve);
  * F: 7 o 8 coppie `asl/rol` a 16 bit diventano scorrimenti di byte;
  * G: 4+ coppie `asl/rol` diventano un loop su X, se X è libero;
  * H: `sec / lda X / sbc #0` e l'eventuale `bcs/dec`.

  Le regole che rimuovono `clc/sec` lo fanno solo se il carry è provatamente morto
  (`_c_dead`) e se non c'è `bvc/bvs` subito dopo (il flag V viene azzerato da `adc/sbc #0`).
  Una versione iniziale della regola D toglieva sempre il `clc` e rompeva due test: li ha
  trovati la suite di regressione.
* **Loop di copia** (`copy`, −66 B): copie di celle float da 6 byte, tramite la cella
  temporanea `caml_nfr`, diventano un loop `ldy / lda (P),y / sta (Q),y / dey / bpl`
  senza la cella temporanea.
* **Tabelle di confronto** (`chain`, −60 B): catene `match x with k1 -> c1 | k2 -> c2 …` su
  interi piccoli, compilate come blocchi `lda; cmp; bne`, diventano una ricerca in tabella.

### 4.2 `src/bcamlopt/size.ml`, dopo l'outlining e la promozione a X/Y

* **Trampolini** (`alias`, −24 B): le etichette `caml_olN` il cui corpo è un solo `jmp`
  sono eliminate e i riferimenti vanno direttamente alla destinazione.
* **Stub di prologo `caml_enter_N`** (`bit`, −98 B): le coppie `lda #N / jsr caml_enter`
  (e `leave`/`tleave`) diventano `jsr caml_enter_N`; gli stub sono concatenati con il trucco
  `BIT` (`$2C` che inghiotte il `lda #M` seguente come operando).
* **Stub GC `caml_gcr`** (`gcr`, −134 B): la sequenza
  `bcc .S / jsr caml_gcm / !byte K,m,0,0,0 / jmp .retry` diventa
  `bcc .S / jsr caml_gcr / !byte K,m / !byte *-.retry`; `caml_gcr` (≈55 B, aggiunta al
  programma solo se serve) costruisce il descriptor, chiama `caml_gcm` e riprende da
  `.retry`. Vale per i siti con i byte 3-5 del descriptor a zero.
* **`caml_data_segments`** (`seg`, −62 B): le unità con data section vuota, o con sole
  costanti immutabili `camlX__N` (che non puntano mai nello heap), non sono aree di radici
  per il GC e le loro coppie di indirizzi sono tolte dalla tabella. Restano `caml_startup` e
  le unità con blocco del modulo o altre etichette.
* **Dati identici** (`data`, −24 B): usando i marcatori del back end (§4.3), item
  costanti `camlX__N` identici (header compreso) condividono una sola copia; una tabella
  senza header che è prefisso di un'altra punta dentro quella più lunga. I blocchi con
  header non si condividono per prefisso (l'header dichiara la dimensione).
* **Campi interi statici dei moduli** (`shake.ml`, ≈ −68 B): le costanti intere scritte
  nell'`__entry` di un modulo diventano `!word` nel blocco dati.

### 4.3 Cross-compiler (`src/ocaml/ocaml-4.14.5-6502/`)

* **`comballoc` spento con `-O size`** (≈ −210 B sulla sola unità del programma, di più con
  la libreria ricompilata): la combinazione di allocazioni vicine aumenta i registri vivi nei
  descriptor GC e il codice di ripristino; senza, le singole allocazioni sono più piccole.
  Si riattiva con `OCAML6502_COMB=1`. La libreria standard e c64lib vanno ricompilate con la
  nuova `ocamlopt`.
* **Marcatori dei dati** (`;;D` blocco con header, `;;T` tabella senza header) prima di ogni
  item della data section. Servono perché dal solo testo non si distingue l'ultima parola di
  un item da un header: lo shaker usava la regola "l'header è l'ultima riga prima di
  un'etichetta", sbagliata per le tabelle (ora `make_unit` di `shake.ml` usa i marcatori).

### 4.4 `-O lax`

`lda M / tax` diventa `lax M` (−1 B e −2 cicli ciascuna; zp, assoluto, `zp,y`, `abs,y`,
`(zp),y`; non l'immediato, instabile). L'emissione usa `!cpu 6510` solo attorno alle
unità. Su snake −10/−20 B (dopo l'outlining restano poche coppie). Valutati e scartati:
`lax zp / stx zp` (non libera A: LAX carica anche A; `ldx/stx` legali danno lo stesso
risultato) e `sax` (richiede X=0 noto, quasi mai dimostrabile nel codice generato).

## 5. Valutati e non fatti

* `jsr n / rts` → `jmp n`: già soddisfatto (0 occorrenze).
* Fusione di funzioni quasi identiche (border/background): rendimento troppo basso.
* Dispatch con `jmp` in codice automodificante: peggiora la dimensione.
* Outlining con registri ZP normalizzati (costruzione di una cons come una sola routine):
  il potenziale è alto (1,5-2 volte le uguaglianze esatte, limite superiore) ma richiede
  la rinomina dei registri nel chiamante, con liveness delle coppie ZP, oppure una politica
  di allocazione nel regalloc del back end. Da fare come lavoro a parte.

## 6. Verifica

* Suite di 128 test su emulatore C64 con ROM VICE (VICE non si compila in questo ambiente:
  emulatore dedicato con gli opcode LAX aggiunti per `-O lax`).
* Confronto con la baseline test per test; i fallimenti preesistenti restano uguali.
* Ogni passo è spegnibile per bisezione (§1).

## Round successivo (patch138)

- **peephole I** (shift a destra di 16 bit su coppia zp: >>7, >>8, k=4..6 con ciclo `ldx`) e **K** (bound check con minuendo zero: `lda lo; ora hi; bne ok`).
- **inline_ol**: elimina le routine `caml_olN` mai chiamate e inline quelle chiamate una sola volta (con `jmp`/`jsr`) o con corpo ≤ 2 byte. Disattivabile con `BCAMLSIZE_OFF=inl`.
- **relax_branches**: `bcc .S / jmp .T / .S` → `bcs .T` quando il bersaglio è raggiungibile (modello di offset per zona ACME; si ferma a `!align`). `BCAMLSIZE_OFF=relax`.
- **bit_stubs**: estesa la catena `$2C` ai blocchi `caml_tmK: lda #N / jmp caml_leave` raggiunti solo da salti (nei sorgenti reali i `caml_tm*` sono raggiunti anche per fall-through, quindi la trasformazione non scatta).
- **Punto fisso**: `BCAMLSIZE_ITER=n` ripete peephole→copy→chain fino a testo invariato; la seconda iterazione non cambia nulla (peephole è già interno a punto fisso), quindi default 1. Anche un peephole dopo l'outliner (`BCAMLSIZE_POST=1`) non ha dato guadagno misurabile.
- **shake, potatura dei campi morti del blocco dell'ultimo modulo utente** (attiva di default, `BCAMLSHAKE_NOLASTPRUNE=1` la disattiva). Causa dei fallimenti iniziali (t02, t04, t11a, t11b): il riconoscimento delle letture era per pattern testuale (`lda #<sym; sta z; lda #>sym; sta z+1; ldy #N; lda (z),y` adiacenti), ma il codice generato carica il puntatore al blocco una volta (anche con soli `sta (z),y` di inizializzazione) e poi lo riusa per `ldy #M; lda (z),y` lontani, anche subito dopo la store nell'entry (`t_basic` letto dal campo 34 appena scritto). Il campo risultava morto, la store e la closure venivano eliminate. Ora, per l'ultimo modulo, ogni `ldy #N / lda (z),y` nello stesso testo di una coppia zp caricata con l'indirizzo del blocco conta come lettura di N (`BCAMLSHAKE_NOPTRREADS=1` per escluderla). Estendere la regola anche agli altri moduli faceva crescere i programmi (t99w5 senza stack).

## Terzo giro (patch140)

- **alloc_d** (`ad`, −1455 B su t_sql01, −3,8%; −1128 B su t_sql02; −0,61% sulla suite): il sito di allocazione `jsr caml_olN / bcc .S / jsr caml_gcm / !byte W,m,0,0,0 / jmp .A` (10 B) diventa `jsr caml_ad0 / !byte W,m` (5 B; `caml_ad247` per le chiusure, `lda #T / jsr caml_ad` per gli altri tag, 7 B). La routine `caml_ad` (≈75 B, aggiunta al programma) legge il descrittore dall'indirizzo di ritorno, chiama `caml_alloc_h`, in caso di successo ritorna dopo il descrittore, altrimenti chiama `caml_gcm` con lo stesso descrittore e riprova: spariscono `bcc`, `jsr caml_gcr` e il salto di ritry. Il tag e le parole sono risolti anche attraverso le routine `caml_olN`/`caml_tmN` (appiattimento di `jsr`/`jmp`); le `caml_olN` rimaste senza chiamanti le elimina inline_ol. Costo: circa 40 cicli per allocazione (suite: cicli −7% per via dei test che ora terminano prima, non per questa modifica). Si converte solo se la maschera sta in 8 bit; i siti `caml_alloc_n` restano a `gc_retry`. Cosa clobbera: A, X, flag, BLK, TMP, TMP+1, $BE/$BF (come prima, Y preservato).
- **gc_retry**: `jsr caml_gcr<N>` con N = lunghezza della sequenza di allocazione + 5 (entry point 8, 10, 12 in catena `$2C`); sparisce `!byte * - .A` da ogni sito e dalla routine spariscono `.tg` e `.t` (l'indirizzo di ritorno viene calcolato e spinto prima di `jsr caml_gcm`). Si converte solo se la sequenza contiene solo `jsr` e caricamenti immediati (dimensione esatta); `BCAMLSIZE_OFF=gcr`.
- **inline_ol**: elimina anche le routine all'inizio di un testo/zona (non erano riconosciute come "non raggiunte per fall-through"); `X / lda #N / rts` chiamata sempre prima di `jmp caml_leave` / `jsr caml_tleave` viene espansa nel chiamante e la catena BIT la riduce a `jmp caml_leave_N`.
- **peephole L, M, N, O**: `lda Z/sta Z`; `clc/lda Z/adc #1/sta Z` → `inc Z`; store in registro zp sovrascritto prima di essere letto (visione lineare, qualsiasi branch/call/ret → vivo); `lda X / iny / lda Y` (primo load morto). `_x_dead` considera `jsr caml_leave/tleave/enter` come fine uso di X (sblocca il ciclo `ldx` di adsr).
- **const_tables / const_tables2** (`BCAMLSIZE_OFF=ctab`): una jumptable i cui blocchi di destinazione sono tutti `lda #K / jmp C` (al massimo uno "diverso", codificato con K=0 e `beq`) diventa una tabella di costanti; se i blocchi del primo livello sono `P / lda .TCj,x / beq O / jmp C` si fonde tutto in una tabella k×m con indice `i*m + x`. In put_cell: da 5 jumptable a una tabella da 16 byte.

## Implementazione in OCaml

Il driver `bcamlopt` e tutti i passi (shake, peephole, outliner, promozione X/Y, passi di
`-O size`, `-O lax`) sono scritti in OCaml in `src/bcamlopt/` (`util`, `xy`, `out`, `shake`,
`size`, `peep`, `bcamlopt`), compilati dal Makefile principale in `bin/bcamlopt`; lo script
`tools/mkdepends` resta uno script di shell. Il porting dalla versione Python è stato
verificato stadio per stadio: sui 128 test dell'insieme, `.asm` e `.prg` prodotti sono
identici byte per byte a quelli della versione Python (anche con `-O lax`, `-no-xy`,
`-no-shake`, `-kernal-off`, `-stack-hi`, `-mem`, `-showmem`, `-no-exn-msg` e primitive
`.asm` dell'utente). Per cercare un difetto, `DUMPST=dir bcamlopt ...` scrive il testo di
ogni unità dopo ogni passo (`NN_passo_K.s`, K = numero dell'unità).

## Marker di frame per i dati grezzi (patch144)

Prima, ogni dato grezzo nello stack del codice nativo era intercalato con byte `$01`
(`[01 lo][01 hi]` per un intero, 12 byte per un float), in modo che il GC, che scandisce lo
stack per parità, lo prendesse per un intero. Ora un frame con **due o più slot grezzi, o con
almeno un float**, comincia (all'indirizzo più basso) con una parola **marker** che contiene il
numero di byte grezzi che la seguono (pari, al massimo 2046: il byte alto è < 8, quindi non può
essere un puntatore dello heap né un intero, che è dispari). I dati grezzi sono compatti:
2 byte per un intero o un indirizzo, 6 per un float, senza tag. Il GC (`.rawskip` in
`memory_mc.asm`, solo nella scansione dello stack) salta marker e dati. I frame con un solo slot
grezzo restano nel vecchio formato (il marker non conviene).

* **Prologo**: `ldy #0 / lda #N / sta (SP),y / iny / lda #0 / sta (SP),y`, subito dopo la
  riserva del frame.
* **Nessuna ipotesi sulla parte morta dello stack**: il GC scandisce anche gli slot di un
  frame vivo che la funzione non ha ancora scritto, e un frame nuovo sovrappone dati morti di
  chiamate precedenti (residui di marker, puntatori interni a blocchi, contatori). Perciò il
  prologo di ogni frame che ha slot `Val` (o un solo slot grezzo nel vecchio formato) lo
  **riempie di `$01`** alla creazione (`caml_sp_subz` / `caml_fillz` in `bcamlopt.asm`; per
  frame di 1..255 byte sono `lda #N / jsr caml_sp_subz`); gli slot non scritti sono così
  interi dispari. Epiloghi e `caml_RAISE` non puliscono più nulla. Il GC continua a riempire di
  `$01` la parte morta dello stack alla fine di ogni raccolta (non è richiesto dalla
  correttezza). Un frame con soli dati grezzi compatti non va riempito.
* **Limiti**: al massimo 2046 byte grezzi per frame (altrimenti il compilatore rifiuta la
  funzione, come per i frame > 700 byte).

Misure (6 esempi, `-O size`): i byte di frame con slot grezzi calano del 7,9 % (22 dei 43
frame con slot grezzi ne hanno uno solo e non cambiano). Con il riempimento alla creazione
(niente `.clrmk`, niente pulizia in `caml_RAISE`) la dimensione totale dei sei esempi scende da
106090 a 105736 byte (−0,33 %; snake 17525 → 17451). Sulla suite (128 test) nessuna regressione;
due test che non compilavano in `-O time` ora compilano (`t05b_clo_big`, `t07b_acc_b`: frame più
piccoli) e `t99x3_stack_marker` verifica frame con float e interi grezzi attraverso
allocazioni e GC.

Il riempimento risolve anche un difetto latente: `caml_compare_val` lascia nello stack morto
puntatori interni (`&Field(v,i)`) e un contatore; uno slot non inizializzato di un frame
successivo li sovrapponeva e il GC li prendeva per radici (`t11c_cmp_list_arr` in `-O time`
andava in un ciclo senza fine nella fase UPDATE, a seconda della dimensione dei dati globali).
Non serve alcun trattamento speciale in `compare_val`.

## `-inline 0` con `-O size` (sqllib)

Analisi della dimensione di `sqllib` (test `Sql`, ~50 KB di codice): il codice dei
quattro moduli è per la maggior parte una sequenza di `jsr` a routine condivise
(7200 chiamate, 21 KB); lo scarto dei `sta` morti (analisi di vivacità globale
sulle celle di pagina zero) è trascurabile (8 su 600), la tokenizzazione delle
sequenze di `jsr` non conviene (le sequenze sono corte: 4459 serie, 2855 di una
sola chiamata; stima di risparmio 416 byte contro 510 di tabella), e ripetere
l'outlining (`BCAMLSIZE_ITER=2,3`) non cambia nulla. L'unico guadagno strutturale
trovato è l'inlining di `ocamlopt`: `-inline 0` sulle librerie e sul programma dà
-4,3% (45347 → 43403 byte per `t_sql02`, -0,6% sulla somma di 92 test piccoli).
`bcamlopt -O size` ora aggiunge `-inline 0` alle opzioni di `ocamlopt` (se non c'è
già un `-inline`); le librerie vanno compilate con la stessa opzione. I costi dei
singoli costrutti sono nella GUIDE, §3.11.

### Opzioni di `ocamlopt` (suite, `-O size`, 92 programmi)

`-inline 3`: +1,3% size, -0,4% cicli; `-inline 10` (default di ocamlopt): +4,5% size,
-0,5% cicli; `-unsafe`: -0,6% size (sqllib -1,2%), -2,6% cicli, ma cambia la
semantica (4 test falliscono); `-compact`, `-no-insn-sched`, `-nodynlink`,
`-opaque`, `-inline-toplevel`: assembly identico; `-no-float-const-prop`: +0,1%;
`-linscan`: rompe 14 test. `-inline 0` resta il default di `-O size`.

## Librerie native (`src/natlib`)

Le librerie per `bcamlopt` (stdlib, `C64`, `sqllib`) sono costruite da `make` in
`src/natlib` con lo script `mknatlib`, in un solo passaggio (38 s per le due
varianti), nell'ordine di `std.order`, `c64.order`, `sql.order` (ordine
topologico delle dipendenze; `stdlib` subito dopo `camlinternalFormatBasics`
perché contiene gli alias dei moduli). Variante `size`: `OCAML6502_OSIZE=1` e
`-inline 0`, usata da `-O size`; variante `time`: inlining di default. La
variante `size` è identica, file per file, a quella costruita finora a mano.
Audit dei sorgenti di `c64lib` e `sqllib` rispetto alle regole di GUIDE 3.11:
nessun `Printf`, `assert` o `failwith` con testo; un solo `err` condiviso per
gli errori; i `try` sono pochi (35 in sqllib); i `compare` sono su tipi noti
(specializzati); restano 111 accessi con controllo dei limiti in sqllib
(`-unsafe` sulle sole librerie: -1,2%, ma toglie l'eccezione `Invalid_argument`
e quindi non è stato applicato).

## Quarto giro (patch154-155): runtime e allocazione

- **`alloc_d`** (patch154, vedi sopra): `t_sql01` 37884 → 36429 B (−1455 B, −3,8%),
  `t_sql02` 42591 → 41463 B (−1128 B), suite −0,61%.
- **Zero page salvata a `$02A7`** (`loader.asm`, patch155): l'area in cui il runtime
  salva la pagina zero all'avvio non è più dentro il `.prg` ma in `$02A7-$02FF` (89 B;
  servono 78 B con `bcamlopt`, 35 con `bcamlc`; un `!error` controlla che stiano sotto
  `$0300`). Risparmio: −78 B per programma (`hello` 5367 → 5285 B). L'area diventa
  riservata: i programmi utente non devono usarla. Vale anche per `bcamlc` (il loader è
  condiviso).
- **`caml_syserr` condizionale** (solo `bcamlopt`): il gestore degli errori delle routine
  float della ROM BASIC (174 B) e l'installazione del vettore `IERROR` sono inclusi solo se
  il programma linka una routine che usa `+caml_JSR_BASROM` (float, formattazione, FOUT
  per i float, confronto float), usa una parola `caml_nf_*` o ha assembly dell'utente
  (marcatore di dipendenza `caml_AUX__caml_JSR_BASROM` in `stdlib_aux_tools.asm`; il
  driver scrive `caml_no_syserr = 1` dopo `depends.asm` se il flag non c'è). Verificato che
  nessun'altra chiamata alla ROM può dare un errore da gestire (la stampa degli interi nel
  loader usa `GIVAYF`/`FOUT` su interi a 16 bit; il Kernal non usa `IERROR`). Risparmio
  −182 B nei programmi senza float; con la modifica precedente `hello` 5367 → 5081 B
  (−286 B). Suite: −22.474 B (−1,38%) rispetto a `alloc_d`.
- **Correzione dell'header delle costanti Int32 statiche** (non è un'ottimizzazione):
  `boxedint32_header` aveva dimensione 2 parole ma il blocco ne occupa 3 (puntatore alle
  operazioni + 4 byte); il GC, scandendo i segmenti dati blocco per blocco, si
  sfasava e poteva entrare in un ciclo di centinaia di milioni di cicli a seconda del
  layout del codice (es. `t99m_int_divrem`). Ora 3 parole (`cmm_helpers.ml`).
  Suite: 92 OK prima e dopo; `t99m_int_divrem` passa in tutti i layout provati.

- **`caml_syserr` condizionale anche in `bcamlc`/`bcamlnat`** (patch158): stesso marcatore di
  dipendenza e stessa regola (file `.asm` dell'utente = flag acceso). `hello`: bytecode
  4773 → 4517 B (−256 B: i 182 B reali più l'arrotondamento a pagina), nativo 4285 → 4091 B
  (−194 B); `t04_strings` −256/−194 B. Un programma con float lo linka ancora. Provati
  float, errori ROM (`t_bk04_syserr`), eccezioni e confronti con entrambi i compilatori.

## Riepilogo cumulativo

| Fase | Misura |
|---|---|
| Serie iniziale (snake `-O size`) | 19103 → 18275 B (−4,3%); suite 1.473.630 → 1.447.532 B (−1,8%) |
| Marker di frame (patch144) | 6 esempi 106090 → 105736 B (−0,33%) |
| `-inline 0` con `-O size` | `t_sql02` 45347 → 43403 B (−4,3%); suite −0,6% |
| `alloc_d` | `t_sql01` −3,8%; `t_sql02` −2,6%; suite −0,61% |
| Zero page a `$02A7` + `syserr` condizionale | −78 B per programma; −182 B senza float; suite −1,38% |

Le percentuali hanno basi diverse e non si sommano.

Valutati e scartati con numeri: outlining con immediati parametrici (≤ circa 400 B,
miglior schema circa 150 B); lambda lifting (pareggio); `comballoc` riattivato (+330 B);
`-unsafe` (−526 B su `sqllib`, ma cambia la semantica: escluso); tokenizzazione delle
sequenze di `jsr` (416 B stimati contro 510 B di tabella).

## `-kernal-off` e `-stack-hi` in `bcamlc`/`bcamlnat` (patch156)

Le due opzioni sono accettate anche dai compilatori bytecode e nativo proprio, con
entrambi i GC (con `-stack-hi` lo heap di `stop_and_copy` finisce in `caml_heap_end`,
cioè `$D000`, e non più in `caml_stack_start`). Provato con `t_bk03_stack_io` (24 e 31
pagine di stack), `t13_gc_stress` e `t09a_exn`.

## `Smallint` come int ordinario in `bcamlopt` (patch160)

Con `[@@@if backend = "bcamlopt"]` (patch159) `smallint.ml` definisce gli smallint come
interi 0..255 con operazioni `[@inline]`; le primitive hardware e `Vec.get/set` usano
`[@@prim_in]`/`[@@val_in]`. Programma di prova (1 e 5 passi di 12 operazioni):
7745/8761 B con le primitive, 6491/6993 B ora (−1254/−1768 B), stessi output (1481/1573);
suite bcamlopt 92 OK.

Primo tentativo: 7431/8313 B. I ~940 B in più erano dovuti al tipo astratto: con
`Smallint.t` astratto `Array.make`/`a.(i)` usano il codice generico per array (controllo
float, divisioni per la dimensione, allocazioni). `type elt [@@immediate]` in
`camlinternalVec.mli` lo fa classificare come intero e li elimina. Vale per ogni tipo
astratto usato in array: se è immediato, va dichiarato `[@@immediate]`.

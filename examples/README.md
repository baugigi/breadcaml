# Examples

Programs that show what BreadCaml can do. Each one is a single source file
(`snake` and `snake_bare` have a `Makefile`); the first lines of every file
say how to compile it.

| Folder | Program | What it shows | Compilers |
|--------|---------|---------------|-----------|
| `games/snake` | Snake | text-mode game on the video matrix, records, variants, `Random`, joystick and keyboard | `bcamlnat`, `bcamlopt` |
| `games/snake_bare` | Snake | the same game with its own screen routines written in assembly (`iOtools.asm`), to show how to link user primitives | `bcamlnat` |
| `games/briscola.ml` | Briscola | cards in PETSCII, Monte Carlo and minimax for the computer player | `bcamlopt`, `bcamlnat` |
| `games/spaceinv.ml` | Space Invaders | multicolor bitmap, hardware sprites, SID effects | `bcamlnat` |
| `irq/splitscreen.ml`, `irq/splitscreen.asm` | Split screen | raster interrupt routine in assembly (`C64.Hw.Irq`): hires bitmap on top, text prompt below (adventure game style), switch timed to the cycle | all |
| `overlay/overlays.ml` | Code overlays | two procedures loaded from disk into one shared RAM area (`[%overlay]`, `C64.Overlay`) | bcamlc, bcamlnat |
| `math/derive.ml` | symbolic derivative | parser (recursive descent), simplifier, printer, evaluation with floats | all |
| `math/fmultbug.ml` | the ROM multiply bug | `-fix-fmul` (compile with and without) | all |
| `math/simplex.ml` | simplex method | float tableau with `Array.make_matrix`, a production plan | all |
| `graph/plot.ml` | function plotter | graph of sin and cos on the text screen with `Screen.put` | `bcamlopt`, `bcamlnat` |
| `graph/cadhatch.ml` | HATCH | `[%cad "HATCH :e ring ANGLE 45 SPACING 4"]`, crossed lines, adjacent hatches that fit | all |
| `graph/cadregions.ml` | UNION, INTERSECT, SUBTRACT, BOUNDARY | regions computed by the compiler (a ring has a hole), the area enclosed by an arc and its chord | all |
| `graph/cadcopies.ml` | COPY, ROTATE, SCALE, MIRROR, ARRAY | `[%cad "ARRAY R :e cell 3 3 30,24"]`, `ROTATE`, `MIRROR`, `ARRAY P` of a HIDDEN model | all |
| `graph/cadshapes.ml` | rectangle, polygon, ellipse, HIDDEN | `[%cad "RECTANGLE ..."]`, `POLYGON`, `ELLIPSE`, a construction circle that is never drawn, the segment count printed by the compiler | all |
| `graph/cadspline.ml` | B-splines | `[%cad "SPLINE ..."]`, open and closed, with the control polygons; flattened by the compiler | all |
| `graph/cadarcs.ml` | arcs, circles, CEN/QUA/TAN | `[%cad "ARC ..."]`, `CIRCLE`, tangents from a point, quadrant points; all flattened by the compiler | all |
| `graph/cadfan.ml` | rotating fan | 28 lines written as `[%cad "LINE x1,y1 x2,y2"]` (coordinates computed by the compiler), rotated with `Vec.draw` until a key is pressed | all |
| `sound/gtmusic.ml`, `sound/gtmusic.asm`, `sound/gtmusic.c` | music in the background | a player relocated by GoatTracker's `gt2reloc` called once per frame by `[%irq]` (`C64.Hw.Irq.Cia1_a`) while the OCaml program works; the tune of the example is a stand-in | all |
| `sql/books.ml` | home library | `Sqllib` (tables, indexes, transactions, joins) on a D64 disk image | `bcamlc` (too big for `bcamlnat`) |

Examples with the C64 library need `c64lib.cma` on the command line of
`bcamlc` and `bcamlnat` (`bcamlopt` finds it by itself); the SQL one also
needs `sqllib.cma`. To measure the size of a program compile it twice, with
`-O size` and without it, and compare the `.prg` files. See the Guide,
section 3.10, to write code that does not allocate in vain.

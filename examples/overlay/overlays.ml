(* Code overlays (bcamlc / bcamlnat only).
   Build:   bcamlc -o overlays.prg c64lib.cma overlays.ml
   This writes overlays.prg plus square.ovl and cube.ovl next to it.
   Hardware: a disk drive (real or emulated) holding all three files on the
   same disk, drive 8; start with LOAD"OVERLAYS",8,1 / RUN or autostart the
   d64 image. Each overlay is loaded from disk the first time it is called
   and again whenever the other one has overwritten it. *)

let arg = ref 0
let res = ref 0

let square = [%overlay "square.ovl" (fun () ->
  res := !arg * !arg;
  print_string "square: "; print_int !res; print_string "\r")]

let cube = [%overlay "cube.ovl" (fun () ->
  let a = !arg in
  res := a * a * a;
  let show = fun s -> print_string s; print_int !res; print_string "\r" in
  show "cube: ")]

let () =
  for i = 2 to 4 do
    arg := i;
    C64.Overlay.call square;
    C64.Overlay.call cube;
    C64.Overlay.call square
  done;
  print_string "done\r"

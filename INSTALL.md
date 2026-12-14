# Installing BreadCaml on Linux

## Quick install

**Download and extract** the BreadCaml tarball, navigate into the root
directory of the source tree, and run:

```bash
./quickinstall
```

It runs the configuration script using default options and automatically
accepts  every  installation  proposed by  it  (ACME,  if missing).  OCaml
4.14.5  and OByteLib  are  not  taken from  the  system:  they are  built
from the sources bundled with BreadCaml (see below). In the event of  a
failure, or if a configuration other than the default is required, please
refer to the [Manual install](#manual-install) section below.

---

## Manual install

### Prerequisites
1. [System Requirements](#1-system-requirements)
2. [OCaml 4.14.5 and OByteLib (bundled)](#2-ocaml-4145-and-obytelib-bundled)
3. [ACME crossassembler (release 0.97 "Zem", 16 Nov 2025 or newer)](#4-acme-crossassembler-release-097-zem-16-nov-2025-or-newer)

> [!TIP]
> _OCaml and OByteLib need not be installed: see below. ACME, if missing, is
> installed by the_ `./configure` _script._

**Installing/Configuring prerequisites:**

#### **1) System Requirements**

A Bash  shell, the GNU coreutils  and standard commands as  `date` and
`which` are assumed to be installed on your system.

The configuration script  also requires and checks  for `ar`, `bzip2`,
`gcc`, `make`, `sed`, and `tar`.

#### **2) OCaml 4.14.5 and OByteLib (bundled)**

BreadCaml  does  not use  the  OCaml  installed on  your  system  (or  by
`opam`): the sources of **OCaml 4.14.5** (`src/ocaml/ocaml-4.14.5.tar.gz`,
checked against its SHA-256 sum) and of **OByteLib** (`src/obytelib`) are
bundled and compiled by `make`. Two compilers are built from the same
tarball:

* the **host compiler**, stock OCaml 4.14.5, which builds `bcamlc`,
  `bcamlppx`, the libraries and the documentation, and is run by
  `bcamlc`; it is installed in `<libdir>/host`;
* the **6502 native code compiler** (the tarball plus the files in
  `src/ocaml/ocaml-4.14.5-6502/`) used by `bcamlopt`, installed in
  `<libdir>/ocamlopt6502`.
* the **native libraries** for `bcamlopt` (standard library, `C64` and `sqllib`
  compiled to 6502 assembly by that compiler, in `src/natlib`), in two variants
  (`size` for `-O size` and `time`), installed in `<libdir>/native`.

This fixes the compiler and standard library version, and later
installations of `opam` packages are not involved: your `opam` switches
are neither used nor modified. The first build takes a few minutes
(about 2 for the host compiler with `make -j8`, 1 for the 6502 one);
run the main build **without** `-j` (it is safe for `src/ocaml`, which
you can build before with `make -j8 -C src/ocaml`).

#### **3) ACME crossassembler (release 0.97 "Zem", 16 Nov 2025 or newer)**

* Verify your current installation and version by running:

  ```bash
  acme --version
  ```

* If ACME  is missing or obsolete, the  BreadCaml configuration script
  will  offer  to  automatically  compile  and  install  a  compatible
  release.  
  Alternatively, you can download and install it manually from the
  [ACME Crossassembler SourceForge Project](https://sourceforge.net/projects/acme-crossass/).

> [!TIP] 
> _Upgrading will not cause compatibility issues. Recent ACME releases
> include  options  to  preserve  backwards  compatibility  for  older
> codebases (see the ACME  documentation).  Furthermore, the BreadCaml
> script will keep your existing release intact._

---

### BreadCaml installation

* **Download and  extract** the BreadCaml tarball,  then navigate into
  the root directory of the source tree.

#### 1. Configure the system

```bash
./configure [OPTIONS]
```

| Option | Argument | Description |
| :----- | :------: | :---------- |
| `-b`, `--bindir` | `<dir>` | Target directory for Breadcaml binaries |
| `-l`, `--libdir` | `<dir>` | Target directory for the BreadCaml Stdlib files |
| `-m`, `--mandir` | `<dir>` | Target directory for manual pages |
| `-d`, `--docdir` | `<dir>` | Target directory for HTML documentation |
| `-p`, `--prefix` | `<dir>` | Shortcut for `-b <dir>/bin -l <dir>/lib/breadcaml -m <dir>/man -d <dir>/doc/bcaml` |
| `-y`, `--yes`    |         | Automatically accept the installation proposals (ACME) |
| `-s`, `--silent` |         | Like `-y`, also do not display messages (except errors) |
| `-h`, `--help`   |         | Display the help message and default installation paths |

> [!IMPORTANT]
> _Omitting target directory options installs BreadCaml into your home
> directory:_ `~/bin`, `~/lib/bcaml`, `~/man`, `~/doc/bcaml`. _If you
> need  to customize the target directories, ensure you have the
> necessary write permissions.  Additionally, make sure that end users
> have the required permissions to access and execute all installed
> files._

> [!NOTE]
> _If an obsolete  ACME version is detected,  the configuration script
> prompts for an upgrade.  Upon  confirmation (or if the_ `-y` _option
> was passed),_ `./configure` _will keep  the old release intact if it
> resides outside  the BreadCaml  binary directory, otherwise  it will
> rename it._

#### 2. Build the system

Run the following command from the root directory of the source tree:

```bash
make
```

#### 3. Install the system

This  copies the  `bcamlc`  and `bcamlnat`  compilers, the  `bcamlppx`
preprocessor, the BreadCaml library files, the man pages, and the HTML
documentation into your selected target directories:

```bash
make install
```

#### 4. Clean up

Remove temporary build files to complete the installation:

```bash
make clean
```

**Have fun with BreadCaml! :-)**

---

## Uninstallation

To remove BreadCaml **:'(** run the following command from the root directory
of the source tree:

```bash
make uninstall
```

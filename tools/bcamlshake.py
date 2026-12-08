"""bcamlshake: dead-code elimination on the assembler files of ocamlopt (6502).

The units of the native stdlib are big and a program uses a small part of it.
A unit is split into nodes: functions (the code between two global labels),
and data blocks (header word + label + fields).  Starting from the startup
file and the `entry` function of every unit, only the reachable nodes are kept.

The module block of a unit (`camlM`) is filled by the entry code, one store
per top-level closure.  Those stores are not references: a field of the module
block is live only if some reachable code reads it (`lda #<camlM ... ldy #off
... lda (zp),y`) or takes the address of the whole block in another way.
"""
import collections, os, re

SYM = re.compile(r'\bcaml[A-Za-z0-9_]*')
LABEL = re.compile(r'^(caml[A-Za-z0-9_]*)\s*$')

# one store of a static closure into the module block, as emitted by the
# 6502 back end: load the address in two zero page cells, then `ldy #off` and
# the two stores through the pointer to the module block
STORE = re.compile(
    r'\tlda #<(caml\w+)\n\tsta (\$\w+)\n\tlda #>\1\n\tsta (\$\w+)\n'
    r'(?P<modload>\tlda #<(caml\w+)\n\tsta (\$\w+)\n\tlda #>\5\n\tsta (\$\w+)\n)?'
    r'\tldy #(\d+)\n\tlda \2\n\tsta \((\$\w+)\),y\n\tiny\n\tlda \3\n\tsta \(\9\),y\n')
# `let x = prim ()` in the entry code of a module, prim without side effects
# (the program arguments, the name of the program): the call goes away with
# the store when nothing reads the field
PURE_PRIMS = r'caml_nonstd_(?:sys_argv|get_exec_name)'
PRIMSTORE = re.compile(
    r'\tlda #1\n\tsta (\$\w+)\n\tlda #0\n\tsta (\$\w+)\n\tlda \1\n\tsta ACCU\n'
    r'\tlda \2\n\tsta ACCU\+1\n\tldy #0\n\tjsr (?P<prim>' + PURE_PRIMS + r')\n'
    r'\tlda ACCU\n\tsta \1\n\tlda ACCU\+1\n\tsta \2\n'
    r'\tlda #<(?P<mod>caml\w+)\n\tsta (?P<ptr>\$\w+)\n\tlda #>(?P=mod)\n\tsta (\$\w+)\n'
    r'\tldy #(?P<off>\d+)\n\tlda \1\n\tsta \((?P=ptr)\),y\n\tiny\n\tlda \2\n\tsta \((?P=ptr)\),y\n')

# the further stores of a group of mutually recursive closures (one static
# block, the other closures are infix pointers derived from the address
# held in the two cells A, B)
GROUP_MID = re.compile(
    r'\tclc\n\tlda (\$\w+)\n\tadc #(\d+)\n\tsta (\$\w+)\n\tlda (\$\w+)\n\tadc #0\n\tsta (\$\w+)\n'
    r'\tldy #(\d+)\n\tlda \3\n\tsta \((\$\w+)\),y\n\tiny\n\tlda \5\n\tsta \(\7\),y\n')
GROUP_LAST = re.compile(
    r'\tclc\n\tlda (\$\w+)\n\tadc #(\d+)\n\tsta \1\n\tbcc (\.\w+)\n\tinc (\$\w+)\n\3\n'
    r'\tiny\n\tlda \1\n\tsta \((\$\w+)\),y\n\tiny\n\tlda \4\n\tsta \(\5\),y\n')
READ = re.compile(
    r'\tlda #<(caml\w+)\n\tsta (\$\w+)\n\tlda #>\1\n\tsta (\$\w+)\n'
    r'\tldy #(\d+)\n\tlda \(\2\),y\n')


class Unit:
    def __init__(self, name, text):
        self.name = name
        self.lines = text.split('\n')
        self.prefix = None
        for l in self.lines:
            m = re.match(r'^(caml\w+)__code_begin\s*$', l)
            if m:
                self.prefix = m.group(1); break
        self.split()

    def split(self):
        """nodes: list of (kind, sym, lines) in order; kind 'x' = other text"""
        L = self.lines
        p = self.prefix
        self.nodes = []
        if p is None:
            self.nodes.append(['x', None, L]); return
        cb = next(i for i, l in enumerate(L) if l == p + '__code_begin')
        ce = next(i for i, l in enumerate(L) if l == p + '__code_end')
        db = next(i for i, l in enumerate(L) if l == p + '__data_begin')
        de = next(i for i, l in enumerate(L) if l == p + '__data_end')
        self.nodes.append(['x', None, L[:cb + 1]])
        cur = None
        for l in L[cb + 1:ce]:
            m = LABEL.match(l)
            if m and not l.startswith('.'):
                cur = ['f', m.group(1), [l]]; self.nodes.append(cur)
            elif cur is None:
                self.nodes[-1][2].append(l)
            else:
                cur[2].append(l)
        self.nodes.append(['x', None, L[ce:db + 1]])
        # data: header = last line before a label
        seg = L[db + 1:de]
        idx = [i for i, l in enumerate(seg) if LABEL.match(l)]
        if idx:
            blocks = []
            for k, i in enumerate(idx):
                end = idx[k + 1] if k + 1 < len(idx) else len(seg)
                body = seg[i:end]
                blocks.append([LABEL.match(seg[i]).group(1), body])
            hdr = seg[:idx[0]]
            self.nodes.append(['x', None, hdr[:-1]] if hdr[:-1] else ['x', None, []])
            pending = hdr[-1:]
            for k, (sym, body) in enumerate(blocks):
                if k + 1 < len(blocks):
                    mine, nxt = body[:-1], body[-1:]
                else:
                    mine, nxt = body, []
                self.nodes.append(['d', sym, pending + mine])
                pending = nxt
        else:
            self.nodes.append(['x', None, seg])
        self.nodes.append(['x', None, L[de:]])


LOCAL = re.compile(r'(?<![\w$#<>])\.[A-Za-z]\w*')


def canon_body(sym, lines):
    """the text of a function with its own name and its local labels renamed
    in order of appearance: equal keys = identical code"""
    names = {}
    out = []
    for l in lines[1:]:
        l = l.split(';')[0].rstrip()
        if not l:
            continue
        l = re.sub(r'\b' + re.escape(sym) + r'\b', '@SELF', l)
        l = LOCAL.sub(lambda m: names.setdefault(m.group(0), '.#%d' % len(names)), l)
        out.append(l)
    return '\n'.join(out)


def holds_module(txt, m, prefix):
    """the base register of the store holds the address of the module block:
    its last assignment is a load of that address, with no label or call
    between it and the store"""
    base = m.group(9)
    if m.group('modload') and m.group(5) == prefix and m.group(7) and m.group(6) == base:
        return True
    head = txt[:m.start()]
    i = head.rfind('\tsta %s\n' % base)
    if i < 0: return False
    pre = head[:i]
    if not pre.rstrip('\n').endswith('\tlda #<%s' % prefix): return False
    between = head[i:].split('\n')
    # join points (labels other than those of the arithmetic and of the
    # allocation: retry .A, continuation .S) or a write of the high byte
    # of the pointer invalidate the base register
    cb = _cell(base)
    hi = ('$%02X' % (cb + 1)) if cb is not None else None
    prev = ''
    for l in between[1:]:
        pl, prev = prev, l.strip()
        if l.startswith('.'):
            if not re.match(r'^\.[PAS]\d+\s*$', l): return False
            continue
        t = l.split(';')[0].strip()
        if t.startswith('jmp ') and not re.match(r'^jmp \.A\d+$', t): return False
        if t.startswith(('sta ', 'stx ', 'sty ')) and t.split(' ', 1)[1].strip() in (base, hi):
            if not (t == 'sta ' + str(hi) and pl == 'lda #>%s' % prefix): return False
        if t.startswith('jsr ') and t[4:].strip() not in ('caml_gcm',) and not t[4:].strip().startswith('caml_alloc'):
            return False
    return True


# ---------------------------------------------------------------------------
# Dead code in the entry code of a module: the statements that only compute
# fields of the module block that nobody reads (aliases of the fields of other
# modules, copies of own fields, constants).  The straight-line code at the
# start of the entry is interpreted symbolically (which module block each
# zero page pointer holds, the value of Y) and a backward liveness analysis
# removes the instructions whose results are not used.

_NAMES = {'ACCU': 0xFB, 'ACC2': 0xBE, 'SP': 0xFD, 'TMP': 0x4D, 'HEAP': 0x49, 'BLK': 0x4B}
_REGS = ('A', 'X', 'Y')


def _cell(a):
    m = re.match(r'^\$([0-9A-Fa-f]{2})(?:\+(\d+))?$', a)
    if m: return int(m.group(1), 16) + int(m.group(2) or 0)
    m = re.match(r'^([A-Z0-9]+)(?:\+(\d+))?$', a)
    if m and m.group(1) in _NAMES: return _NAMES[m.group(1)] + int(m.group(2) or 0)
    return None


def _imm(a):
    m = re.match(r'^#<(caml\w+)$', a)
    if m: return ('lo', m.group(1))
    m = re.match(r'^#>(caml\w+)$', a)
    if m: return ('hi', m.group(1))
    m = re.match(r'^#(\d+)$', a)
    if m: return ('n', int(m.group(1)))
    return ('?',)


def dce_entry(lines, prefix, field_live, modsyms, intfold=None):
    """lines of the entry function; field_live(off) says if the field of the
    own module block at byte offset off // 2 * 2 is live"""
    # leading labels / comments are copied
    n = len(lines)
    ins = []     # (line index, op, arg)
    i = 0
    while i < n and not lines[i].startswith('\t'): i += 1
    start = i
    end = n
    j = start
    while j < n:
        l = lines[j]
        if not l.startswith('\t'):
            if re.match(r'^\.A\d+\s*$', l.strip()):      # retry label of an allocation
                j += 1; continue
            if re.match(r'^\.L\d+\s*$', l.strip()) and ins and ins[-1][1] == 'call' and ins[-1][2] == 'caml_enter':
                j += 1; continue                               # entry point after the prologue
            end = j; break
        t = l.split(';')[0].strip()
        op, _, arg = t.partition(' ')
        arg = arg.strip()
        if op == 'jsr':
            # allocation with its collection stub: one opaque instruction
            if arg in ('caml_alloc_n', 'caml_alloc_h') and j + 3 < n:
                m1 = re.match(r'^\tbcc (\.\w+)', lines[j + 1])
                if m1:
                    T = m1.group(1)
                    if (j + 5 < n and lines[j + 2].strip() == 'jsr caml_gcm' and lines[j + 3].startswith('\t!byte')
                            and re.match(r'^\tjmp \.A\d+', lines[j + 4]) and lines[j + 5].strip() == T):
                        ins.append((j, 'alloc', arg)); j += 6; continue
                    if lines[j + 2].startswith('\tjmp .G') and lines[j + 3].strip() == T:
                        ins.append((j, 'alloc', arg)); j += 4; continue
            ins.append((j, 'call', arg)); j += 1; continue
        if op in ('bcc', 'bcs') and j + 2 < n and re.match(r'^\.P\d+$', arg):
            m2 = re.match(r'^\t(inc|dec) (\$\w+)\s*$', lines[j + 1].split(';')[0].rstrip() if lines[j + 1].startswith('\t') else '')
            if m2 and lines[j + 2].strip() == arg and _cell(m2.group(2)) is not None:
                ins.append((j, 'condinc', m2.group(2))); j += 3; continue
        ok = op in ('lda', 'ldx', 'ldy', 'sta', 'stx', 'sty', 'tax', 'tay', 'txa', 'tya',
                    'iny', 'dey', 'inx', 'dex', 'clc', 'sec', 'adc', 'sbc', 'inc', 'dec')
        if op in ('adc', 'sbc'):
            ok = arg.startswith('#') or _cell(arg) is not None
        if op in ('inc', 'dec'):
            ok = _cell(arg) is not None
        if op in ('lda', 'ldx', 'ldy'):
            ok = arg.startswith('#') or _cell(arg) is not None or re.match(r'^\(\$\w+\),y$', arg)
        if op in ('sta', 'stx', 'sty'):
            ok = _cell(arg) is not None or re.match(r'^\(\$\w+\),y$', arg)
        if not ok:
            end = j; break
        ins.append((j, op, arg)); j += 1
    else:
        end = n
    if end < n:
        t = lines[end].split(';')[0].strip()
        if t.split(' ')[0] in ('bne', 'beq', 'bcc', 'bcs', 'bpl', 'bmi', 'bvc', 'bvs'):
            # a branch reads the flags: leave the last instructions alone
            keep_tail = 6
            ins = ins[:max(0, len(ins) - keep_tail)]
    if not ins: return lines
    # forward: symbolic values
    cellv = {}; reg = {'A': ('?',), 'X': ('?',), 'Y': ('?',)}
    info = []    # per instruction: (R, W, effectful)
    def ptr(a):
        m = re.match(r'^\((\$\w+)\),y$', a)
        c = _cell(m.group(1))
        return c
    def loc(a):
        """(module, byte offset) for an indirect operand, or None"""
        c = ptr(a)
        lo, hi = cellv.get(c, ('?',)), cellv.get(c + 1, ('?',))
        y = reg['Y']
        if lo[0] == 'lo' and hi[0] == 'hi' and lo[1] == hi[1] and y[0] == 'n':
            return (lo[1], y[1])
        return None
    mwrites = {}
    for (j, op, arg) in ins:
        R = set(); W = set(); eff = False
        if op in ('lda', 'ldx', 'ldy'):
            d = {'lda': 'A', 'ldx': 'X', 'ldy': 'Y'}[op]
            W.add(d)
            if arg.startswith('#'): reg[d] = _imm(arg)
            elif arg.endswith(',y'):
                c = ptr(arg); R |= {('c', c), ('c', c + 1), 'Y'}
                L = loc(arg)
                if L is None: R.add('ALLMEM')
                elif L[0] == prefix: R.add(('m', L[1]))
                reg[d] = ('?',)
            else:
                c = _cell(arg); R.add(('c', c)); reg[d] = cellv.get(c, ('?',))
        elif op in ('sta', 'stx', 'sty'):
            s = {'sta': 'A', 'stx': 'X', 'sty': 'Y'}[op]
            R.add(s)
            if arg.endswith(',y'):
                c = ptr(arg); R |= {('c', c), ('c', c + 1), 'Y'}
                L = loc(arg)
                if L is not None and L[0] == prefix:
                    W.add(('m', L[1]))
                    mwrites.setdefault(L[1], []).append((len(info), reg[s]))
                else:
                    eff = True
            else:
                c = _cell(arg); W.add(('c', c)); cellv[c] = reg[s]
        elif op in ('tax', 'tay', 'txa', 'tya'):
            a, b = {'tax': ('A', 'X'), 'tay': ('A', 'Y'), 'txa': ('X', 'A'), 'tya': ('Y', 'A')}[op]
            R.add(a); W.add(b); reg[b] = reg[a]
        elif op in ('iny', 'dey', 'inx', 'dex'):
            d = 'Y' if op[2] == 'y' else 'X'
            R.add(d); W.add(d)
            v = reg[d]
            reg[d] = ('n', (v[1] + (1 if op[0] == 'i' else -1)) & 255) if v[0] == 'n' else ('?',)
        elif op in ('clc', 'sec'):
            W.add('C')
        elif op in ('adc', 'sbc'):
            R |= {'A', 'C'}; W |= {'A', 'C'}
            if not arg.startswith('#'): R.add(('c', _cell(arg)))
            reg['A'] = ('?',)
        elif op in ('inc', 'dec'):
            c = _cell(arg); R.add(('c', c)); W.add(('c', c)); cellv[c] = ('?',)
        elif op == 'condinc':
            c = _cell(arg); R |= {'C', ('c', c)}; W.add(('c', c)); cellv[c] = ('?',)
        elif op == 'alloc':
            # the block is allocated (effect): BLK, A and C are written; the
            # header is written through BLK by caml_alloc_h
            R.add('X')
            if arg == 'caml_alloc_h': R.add('A')
            W |= {'A', 'C', ('c', 0x4B), ('c', 0x4C)}
            eff = True
            reg['A'] = ('?',); cellv.pop(0x4B, None); cellv.pop(0x4C, None)
        elif op == 'call':
            # unknown routine: reads and writes anything
            R |= {'A', 'X', 'Y', 'C', 'ALLCELLS'}
            W |= {'A', 'X', 'Y', 'C'}
            eff = True
            reg = {'A': ('?',), 'X': ('?',), 'Y': ('?',)}
            cellv.clear()
        info.append((R, W, eff))
    # static integers: a word of the own module block written once with a
    # constant, never read before in the straight code, becomes the initial
    # value of the field in the data and the stores go away
    forced_dead = set()
    if intfold is not None and not any('ALLMEM' in R for R, W, e in info):
        for off in sorted(mwrites):
            if off % 2: continue
            lo, hi = mwrites.get(off, []), mwrites.get(off + 1, [])
            if len(lo) != 1 or len(hi) != 1: continue
            if lo[0][1][0] != 'n' or hi[0][1][0] != 'n': continue
            if any(('m', off) in R or ('m', off + 1) in R for R, W, e in info): continue
            intfold[(prefix, off)] = lo[0][1][1] | (hi[0][1][1] << 8)
            forced_dead.add(lo[0][0]); forced_dead.add(hi[0][0])
    # backward liveness
    live = {'A', 'X', 'Y', 'C'} | {('c', c) for c in range(256)}
    if end < n and lines[end].split(';')[0].strip() == 'rts':
        # the entry returns to the startup code, which reads nothing but
        # (by convention) Y; only the result in ACCU is kept
        live = {'Y', ('c', 0x2F), ('c', 0x30)}
    # fields of the own module live at the end: decided by field_live
    allmem = False
    keep = [False] * len(ins)
    # memory bytes: live if field_live(off) ; other bytes handled lazily
    def mem_live(off):
        return allmem or ('m', off) in live or field_live(off)
    for k in range(len(ins) - 1, -1, -1):
        R, W, eff = info[k]
        if k in forced_dead: continue
        need = eff
        for w in W:
            if isinstance(w, tuple) and w[0] == 'm':
                if mem_live(w[1]): need = True
            elif w in live: need = True
        if not need: continue
        keep[k] = True
        for w in W:
            if isinstance(w, tuple) and w[0] == 'm': live.discard(w)
            else: live.discard(w)
        for r in R:
            if r == 'ALLMEM': allmem = True
            elif r == 'ALLCELLS': live |= {('c', c) for c in range(256)}
            else: live.add(r)
    drop = {ins[k][0] for k in range(len(ins)) if not keep[k]}
    return [l for j, l in enumerate(lines) if j not in drop]


def shake(texts, names, verbose=False, prunable=None, icf=False):
    global_verbose = verbose
    """texts[0] is the startup file (kept entirely); the others are units"""
    startup = texts[0]
    units = [Unit(n, t) for n, t in zip(names[1:], texts[1:])]
    su = Unit('startup', startup)
    startup_nodes = su.nodes if su.prefix else None
    node = {}          # symbol -> (unit, node)
    for u in units + ([su] if startup_nodes else []):
        for n in u.nodes:
            if n[0] in 'fd': node[n[1]] = (u, n)
    modsym = {u.prefix: u for u in units if u.prefix}
    # entry code: statements that store closures into the module block
    stores = {}        # (prefix, off) -> symbol
    entry_text = {}
    raw_entry = {}
    for u in units:
        e = node.get(u.prefix + '__entry') if u.prefix else None
        if not e: continue
        txt = '\n'.join(e[1][2]) + '\n'
        out = []
        pos = 0
        modreg_ok = True
        for m in STORE.finditer(txt):
            sym = m.group(1)
            if m.group(5) is not None and m.group(5) != u.prefix:
                continue
            # candidates only: closure/constant blocks of the same unit
            if not (((sym.startswith(u.prefix + '__') or (sym in modsym and sym != u.prefix))
                    and sym in node and node[sym][1][0] == 'd')
                    or sym.startswith('caml_exn_')):
                continue
            if not holds_module(txt, m, u.prefix):
                continue
            offs = [int(m.group(8))]; end = m.end()
            if cells_read_after(txt, m.end(), {m.group(2), m.group(3)}):
                # infix pointers derived from it (`adc #8`): a group of
                # mutually recursive closures, stored all together or not at all
                A, B, mp = m.group(2), m.group(3), m.group(9)
                while True:
                    g = GROUP_MID.match(txt, end)
                    if g and g.group(1) == A and g.group(4) == B and g.group(7) == mp:
                        offs.append(int(g.group(6))); end = g.end(); continue
                    g = GROUP_LAST.match(txt, end)
                    if g and g.group(1) == A and g.group(4) == B and g.group(5) == mp:
                        offs.append(offs[-1] + 2); end = g.end()
                    break
                if len(offs) < 2 or cells_read_after(txt, end, {A, B}):
                    continue
            span = (m.start(), end)
            for o in offs:
                stores[(u.prefix, o)] = (sym, span, m.group('modload') or '')
        for m in PRIMSTORE.finditer(txt):
            if m.group('mod') != u.prefix: continue
            stores[(u.prefix, int(m.group('off')))] = (None, m.span(), '')
        entry_text[u.prefix] = txt
        raw_entry[u.prefix] = txt
    # reads / live fields
    live = set(); work = []
    keep_all_fields = set()
    live_fields = set()

    def mark(sym):
        if sym in node and sym not in live:
            live.add(sym); work.append(sym)

    def mark_store(sym):
        """a store that is live: a module alias (`module A = B`) makes all
        the fields of B live"""
        if sym in modsym:
            if sym not in keep_all_fields:
                keep_all_fields.add(sym)
                for (p, off), (sym2, _, _) in list(stores.items()):
                    if p == sym: mark_store(sym2)
        mark(sym)

    def scan(text, uprefix, verbose=verbose):
        """references in a piece of text"""
        # field reads of module blocks
        t = text
        covered = []
        for m in READ.finditer(t):
            if m.group(1) in modsym:
                fld = (m.group(1), int(m.group(4)))
                covered.append(m.span(0))
                if fld not in live_fields:
                    live_fields.add(fld)
                    s = stores.get(fld)
                    if s: mark_store(s[0])
        cov = set()
        for a, b in covered: cov.update(range(a, b))
        for m in SYM.finditer(t):
            s = m.group(0)
            if m.start() in cov: continue
            if s == uprefix and s in modsym:
                continue        # the unit fills its own module block
            if s in modsym and s not in keep_all_fields:
                # any other use of the module block: all its fields are live
                keep_all_fields.add(s)
                if verbose: print('keep all fields of', s, 'because of', repr(t[max(0,m.start()-80):m.end()+60]))
                for (p, off), (sym, _, _) in list(stores.items()):
                    if p == s: mark_store(sym)
                continue
            mark(s)

    if startup_nodes:
        for n in su.nodes:
            if n[0] == 'd' or n[1] == 'caml_program': mark(n[1])
        for n in su.nodes:
            if n[0] == 'x': scan('\n'.join(n[2]), None)
    else:
        scan(startup, None)
    for u in units:
        if u.prefix:
            mark(u.prefix + '__entry'); mark(u.prefix)
            if prunable is not None and u.name not in prunable:
                # the program's own module: all its fields are results
                keep_all_fields.add(u.prefix)
                for (p, off), (sym, _, _) in list(stores.items()):
                    if p == u.prefix: mark_store(sym)
    # the entry code is scanned without the field stores of closures
    def entry_text(s, u, n):
        txt = '\n'.join(n[2]) + '\n'
        p = s[:-7]
        if p in stores_prefixes(stores):
            # stores of closures are handled through field liveness
            txt = strip_stores(txt, p, stores)
        if not os.environ.get('BCAMLSHAKE_NODCE') and p in modsym:
            # reads that only feed dead stores do not count: the entry code
            # is scanned as it will be emitted
            try:
                lines = n[2]
                if p in stores_prefixes(stores):
                    lines = rewrite_entry(lines, p, stores, live_fields, keep_all_fields)
                fl = lambda off, p=p: p in keep_all_fields or (p, off & ~1) in live_fields
                txt = '\n'.join(dce_entry(lines, p, fl, modsym)) + '\n'
            except Exception:
                if os.environ.get('BCAMLSHAKE_DBG'): raise
        return txt
    while True:
        while work:
            s = work.pop()
            u, n = node[s]
            if s.endswith('__entry'):
                txt = entry_text(s, u, n)
            else:
                txt = '\n'.join(n[2]) + '\n'
            scan(txt, u.prefix)
        before = (len(live), len(live_fields), len(keep_all_fields))
        for s in sorted(x for x in live if x.endswith('__entry') and x in node):
            u, n = node[s]
            scan(entry_text(s, u, n), u.prefix)
        if (len(live), len(live_fields), len(keep_all_fields)) == before and not work:
            break
    if os.environ.get('BCAMLSHAKE_DUMP'):
        open(os.environ['BCAMLSHAKE_DUMP'], 'w').write('\n'.join(sorted(live)) + '\n')
    # static initialisation: a live store of the address of a static block into
    # a field of the own module block, executed unconditionally at the top
    # level of the entry code, becomes the initial value of the field in the
    # data (no code at all)
    if os.environ.get('BCAMLSHAKE_FIELDS'):
        for p, u in sorted(modsym.items()):
            d = node.get(p)
            if not d or d[1][0] != 'd': continue
            L = d[1][2]
            try: li = L.index(p)
            except ValueError: continue
            nf = sum(1 for l in L[li + 1:] if l.startswith('\t!word'))
            nl = sum(1 for (q, o) in live_fields if q == p)
            print('fields %-34s total %3d live-read %3d keep_all %s %s' % (p, nf, nl, p in keep_all_fields, sorted(o for (q, o) in live_fields if q == p)[:12]))
    fold = {}          # (prefix, byte offset) -> symbol
    if not os.environ.get('BCAMLSHAKE_NOFOLD'):
        dbg = os.environ.get('BCAMLSHAKE_FOLDDBG')
        for (p, off), (sym, span, modload) in stores.items():
            if dbg and p == dbg: print('store', off, sym, 'live' if (p in keep_all_fields or (p, off) in live_fields) else 'dead', 'top' if top_level(raw_entry[p], span[0], span[1]) else 'NOTTOP')
            if sym is None or p not in raw_entry or (p + '__entry') not in live: continue
            if not (p in keep_all_fields or (p, off) in live_fields): continue
            if sum(1 for k, v in stores.items() if k[0] == p and v[1] == span) != 1: continue
            if not top_level(raw_entry[p], span[0], span[1]): continue
            d = node.get(p)
            if not d or d[1][0] != 'd': continue
            L = d[1][2]
            try: li = L.index(p)
            except ValueError: continue
            idx = li + 1 + off // 2
            if off % 2 or idx >= len(L) or L[idx].strip() != '!word 1': continue
            if any(not l.startswith('\t!word') for l in L[li + 1:li + 1 + (off // 2) + 1]): continue
            fold[(p, off)] = sym
        # entry code: final text of each live entry
    final_entry = {}
    intfold = {}
    for u in units:
        if not u.prefix: continue
        sym = u.prefix + '__entry'
        if sym not in live: continue
        p = u.prefix
        lines = node[sym][1][2]
        if p in stores_prefixes(stores):
            lines = rewrite_entry(lines, p, stores, live_fields, keep_all_fields, fold)
        if not os.environ.get('BCAMLSHAKE_NODCE'):
            fl = lambda off, p=p: p in keep_all_fields or (p, off & ~1) in live_fields
            try:
                lines = dce_entry(lines, p, fl, modsym, intfold)
            except Exception:
                if os.environ.get('BCAMLSHAKE_DBG'): raise
        final_entry[p] = lines
    # trailing fields of a module block that nobody reads or writes: cut them
    # (the offsets of the others do not change); the header size is updated
    trunc = {}
    if not os.environ.get('BCAMLSHAKE_NOTRUNC'):
        for p in modsym:
            d = node.get(p)
            if not d or d[1][0] != 'd' or p not in live or p in keep_all_fields: continue
            L = d[1][2]
            try: li = L.index(p)
            except ValueError: continue
            nf = len(L) - li - 1
            if li < 1 or nf < 1 or any(not l.startswith('\t!word') for l in L[li + 1:]): continue
            mh = re.match(r'^\t!word (\d+)$', L[li - 1])
            if not mh or (int(mh.group(1)) >> 8) != nf: continue
            offs = [o for (q, o) in live_fields if q == p] + [o for (q, o) in fold if q == p] + [o for (q, o) in intfold if q == p]
            if (p + '__entry') in live and p in final_entry:
                mo = _entry_max_off(final_entry[p])
                if mo is None: continue
                offs.append(mo)
            elif (p + '__entry') in live:
                continue
            need = (max(offs) // 2 + 1) if offs else 0
            if need < nf and (not os.environ.get('BCAMLSHAKE_TRUNCONLY') or p == os.environ['BCAMLSHAKE_TRUNCONLY']):
                trunc[p] = (li, need, int(mh.group(1)))
                if os.environ.get('BCAMLSHAKE_FIELDS'): print('trunc', p, nf, '->', need, 'offs', sorted(set(offs))[-6:])
    # modules with nothing left to initialise and whose block nobody uses
    dead_mods = set()
    if not os.environ.get('BCAMLSHAKE_NOMODDEL'):
        def trivial(lines):
            for l in lines:
                if not l.startswith('\t'): continue
                t = l.split(';')[0].strip()
                op = t.split(' ')[0]
                if op in ('jsr', 'jmp', 'bne', 'beq', 'bcc', 'bcs', 'bpl', 'bmi', 'bvc', 'bvs') or t.startswith('!'):
                    return False
                if op in ('sta', 'stx', 'sty') and t.endswith(',y'): return False
            return True
        cands = {p for p, l in final_entry.items()
                 if trivial(l) and p not in keep_all_fields
                 and not any(f[0] == p for f in live_fields)}
        # nothing else may mention the module block
        mentions = collections.Counter()
        for u in ([su] if startup_nodes else []) + units:
            for n in u.nodes:
                if n[0] == 'x' or n[1] in live:
                    if n[1] and n[1].endswith('__entry') and n[1][:-7] in final_entry:
                        body = final_entry[n[1][:-7]]
                    else:
                        body = n[2]
                    for l in body:
                        for m in SYM.finditer(l):
                            if m.group(0) in cands and not (n[1] == m.group(0)):
                                if not (n[1] and n[1] == m.group(0) + '__entry'):
                                    mentions[m.group(0)] += 1
        dead_mods = {p for p in cands if mentions[p] == 0}
    # rebuild
    outs = []
    saved = 0
    seen_bodies = {}
    merged = 0
    dead_calls = {'\tjsr %s__entry' % p for p in dead_mods}
    for u in ([su] if startup_nodes else []) + units:
        o = []
        for n in u.nodes:
            if u is su and dead_calls and (n[0] == 'x' or n[1] in live):
                n = [n[0], n[1], [l for l in n[2] if l not in dead_calls]]
            if n[0] == 'x':
                o.extend(n[2])
            elif n[1] in live:
                if n[1] in dead_mods or (n[1].endswith('__entry') and n[1][:-7] in dead_mods):
                    saved += len(n[2]); continue
                if n[1].endswith('__entry') and n[1][:-7] in final_entry:
                    o.extend(final_entry[n[1][:-7]])
                elif icf and n[0] == 'f' and not n[1].endswith('__entry'):
                    key = canon_body(n[1], n[2])
                    if key in seen_bodies:
                        o.append('%s = %s' % (n[1], seen_bodies[key]))
                        merged += 1
                        saved += len(n[2])
                    else:
                        seen_bodies[key] = n[1]
                        o.extend(n[2])
                elif n[0] == 'd' and n[1] in trunc:
                    li, need, hv = trunc[n[1]]
                    L = list(n[2])
                    for (p, off), sym in fold.items():
                        if p == n[1] and off // 2 < need: L[li + 1 + off // 2] = '\t!word %s' % sym
                    for (p, off), v in intfold.items():
                        if p == n[1] and off // 2 < need: L[li + 1 + off // 2] = '\t!word %d' % v
                    L[li - 1] = '\t!word %d' % ((need << 8) | (hv & 255))
                    o.extend(L[:li + 1 + need])
                elif n[0] == 'd' and (any(k[0] == n[1] for k in fold) or any(k[0] == n[1] for k in intfold)):
                    L = list(n[2]); li = L.index(n[1])
                    for (p, off), sym in fold.items():
                        if p == n[1]: L[li + 1 + off // 2] = '\t!word %s' % sym
                    for (p, off), v in intfold.items():
                        if p == n[1]: L[li + 1 + off // 2] = '\t!word %d' % v
                    o.extend(L)
                else:
                    o.extend(n[2])
            else:
                saved += len(n[2])
        outs.append('\n'.join(o))
    if not startup_nodes: outs.insert(0, startup)
    if verbose:
        print('shake: dropped %d lines, %d identical functions merged' % (saved, merged))
    return outs


BRANCH = ('bne', 'beq', 'bcc', 'bcs', 'bpl', 'bmi', 'bvc', 'bvs', 'jmp')


def top_level(txt, a, b):
    """the code at txt[a:b] is executed exactly once, unconditionally, when the
    entry code runs: no forward branch is open at a, no backward branch (loop)
    goes over it, no exception handler is active (the retry label of the
    allocations, `.A`, does not count)"""
    pending = set(); defined = set()
    for l in txt[:a].split('\n'):
        if not l.strip(): continue
        if not l.startswith('\t'):
            lab = l.split(';')[0].strip()
            pending.discard(lab); defined.add(lab); continue
        op, _, arg = l.split(';')[0].strip().partition(' ')
        arg = arg.strip()
        if 'TRAPSP' in arg or 'trap' in arg: return False
        if op in BRANCH and arg.startswith('.') and not arg.startswith('.A') and arg not in defined:
            pending.add(arg)
        if op == 'rts' and not pending: pass
    if pending: return False
    for l in txt[b:].split('\n'):
        if not l.startswith('\t'): continue
        op, _, arg = l.split(';')[0].strip().partition(' ')
        arg = arg.strip()
        if op in BRANCH and arg in defined and not arg.startswith('.A'): return False
    return True


def _entry_max_off(lines):
    """highest Y value reached by an indirect access `(zp),y` in the straight
    code of the entry (ldy #k, iny, dey followed); None if an access happens
    with Y unknown (the module block could be addressed anywhere)"""
    y = None; mx = 0
    for l in lines:
        if not l.startswith('\t'):
            y = None; continue
        t = l.split(';')[0].strip()
        op, _, arg = t.partition(' ')
        arg = arg.strip()
        if op == 'ldy':
            m = re.match(r'^#(\d+)$', arg)
            y = int(m.group(1)) if m else None
        elif op == 'iny':
            y = y + 1 if y is not None else None
        elif op == 'dey':
            y = y - 1 if y is not None else None
        elif op in ('jsr', 'tay', 'jmp', 'bne', 'beq', 'bcc', 'bcs', 'bpl', 'bmi', 'bvc', 'bvs'):
            y = None
        if re.match(r'^\(\$\w+\),y$', arg):
            if y is None: return None
            if y < 250: mx = max(mx, y)
    return mx


def cells_read_after(txt, pos, cells):
    """the cells still hold the closure address after the store: is one
    of them read before being overwritten?"""
    cells = set(cells)
    for l in txt[pos:].split('\n'):
        if not l.strip():
            continue
        if not l.startswith('\t'):
            return False                     # label: end of the straight code
        op, _, arg = l.strip().partition(' ')
        if op in ('sta', 'stx', 'sty') and arg in cells:
            cells.discard(arg)
            if not cells: return False
            continue
        if any(re.search(re.escape(c) + r'(?![0-9A-Za-z])', arg) for c in cells):
            return True
        if op in ('rts', 'jmp', 'jsr'):
            return False
    return False


def stores_prefixes(stores):
    return {p for (p, _) in stores}


def _is_pruned(p, off, live_fields, keep_all):
    return (p, off) not in live_fields and p not in keep_all


def strip_stores(txt, prefix, stores):
    """the entry text without the statements of the module stores"""
    spans = sorted(set((v[1], (prefix, 0)) for k, v in stores.items() if k[0] == prefix))
    out = []; pos = 0
    for (a, b), k in spans:
        out.append(txt[pos:a]); pos = b
    out.append(txt[pos:])
    return ''.join(out)


def rewrite_entry(lines, prefix, stores, live_fields, keep_all, fold=()):
    txt = '\n'.join(lines) + '\n'
    out = []; pos = 0
    groups = {}
    for k, v in stores.items():
        if k[0] == prefix: groups.setdefault(v[1], []).append((k, v))
    for (a, b), members in sorted(groups.items()):
        modload = members[0][1][2]
        if all(_is_pruned(prefix, k[1], live_fields, keep_all) or k in fold for k, _ in members):
            out.append(txt[pos:a]); out.append(modload); pos = b
    out.append(txt[pos:])
    return ''.join(out).rstrip('\n').split('\n')

"""bcamlxy: promotion of short-lived zero page cells to the X and Y registers.

A byte cell Z of the register file that is written by `sta Z`, read only by
`lda Z` and dead afterwards, can live in X (or Y) instead:
    sta Z -> tax        lda Z -> txa
(1 byte and 1 cycle less for each of them).  The conditions, checked on the
control flow graph of the function (liveness of every cell, of X and of Y):
  - Z is a register cell (not a runtime cell like ACCU, which the routines
    called by `jsr` read), only `lda Z` reads the value, Z is dead afterwards;
  - X (Y) is dead after the `sta` and nothing touches it up to the last read
    (a `jsr` touches everything);
  - the flags N/Z, which `tax` sets and `sta` does not, are not needed.
Intervals using the same register must not overlap (greedy by end).
"""
import re, collections

ZP = [0x2F, 0x31, 0x33, 0x35, 0x37, 0x39, 0x3B, 0x3D, 0x3F, 0x41, 0x43,
      0x45, 0x03, 0x05, 0x08, 0x0A, 0x0E, 0x10, 0x13, 0x15, 0x17, 0x19,
      0x1B, 0x1D, 0x1F]
REGCELLS = set()
for z in [0x2F, 0x31, 0x33, 0x35, 0x37, 0x39, 0x3B, 0x3D, 0x3F, 0x41, 0x43,
          0x45, 0x03, 0x05, 0x08, 0x0A, 0x0E, 0x10, 0x13, 0x15, 0x17, 0x19,
          0x1B, 0x1D, 0x1F]:
    REGCELLS |= {z, z + 1}
NAMES = {'ACCU': 0xFB, 'SP': 0xFD, 'ENV': 0x2B, 'TRAPSP': 0x2D, 'HEAP': 0x49,
         'BLK': 0x4B, 'TMP': 0x4D}
ARGS = set(range(0x2F, 0x37))
READ_OPS = {'adc', 'sbc', 'and', 'ora', 'eor', 'cmp', 'cpx', 'cpy', 'bit', 'lda', 'ldx', 'ldy'}
RMW = {'inc', 'dec', 'asl', 'lsr', 'rol', 'ror'}
WRITE = {'sta', 'stx', 'sty'}
NZW = {'lda', 'ldx', 'ldy', 'and', 'ora', 'eor', 'adc', 'sbc', 'cmp', 'cpx', 'cpy', 'inc',
       'dec', 'asl', 'lsr', 'rol', 'ror', 'tax', 'tay', 'txa', 'tya', 'inx', 'iny', 'dex',
       'dey', 'bit', 'pla'}
NZR = {'beq', 'bne', 'bmi', 'bpl', 'php'}
BR = {'beq', 'bne', 'bcc', 'bcs', 'bpl', 'bmi', 'bvc', 'bvs'}
KNOWN = READ_OPS | RMW | WRITE | BR | {'tax', 'tay', 'txa', 'tya', 'inx', 'iny', 'dex', 'dey',
        'clc', 'sec', 'jsr', 'jmp', 'rts', 'pha', 'pla', 'php', 'plp', 'cld', 'sei', 'cli', 'nop'}


OUTLINED = re.compile(r'^caml_(ol|tm)\d+$')


def cell(a):
    a = a.strip()
    m = re.match(r'^\$([0-9A-Fa-f]{1,2})(?:\s*\+\s*(\d+))?$', a)
    if m:
        return int(m.group(1), 16) + int(m.group(2) or 0)
    m = re.match(r'^([A-Z]+)(?:\s*\+\s*(\d+))?$', a)
    if m and m.group(1) in NAMES:
        return NAMES[m.group(1)] + int(m.group(2) or 0)
    return None


def rw(op, arg):
    """(reads, writes) over cells and the pseudo cells 'X', 'Y'"""
    R = set(); W = set()
    if op in ('jsr', 'jmp') and OUTLINED.match(arg):
        return REGCELLS | {'X', 'Y'}, set()      # code of bcamlout: reads anything
    if op == 'jsr':
        return ARGS | {'X', 'Y'}, {0x2F, 0x30, 'X', 'Y'}
    if op in ('tax',): W.add('X')
    elif op == 'tay': W.add('Y')
    elif op == 'txa': R.add('X')
    elif op == 'tya': R.add('Y')
    elif op in ('inx', 'dex'): R.add('X'); W.add('X')
    elif op in ('iny', 'dey'): R.add('Y'); W.add('Y')
    elif op == 'ldx': W.add('X')
    elif op == 'ldy': W.add('Y')
    elif op == 'stx': R.add('X')
    elif op == 'sty': R.add('Y')
    elif op == 'cpx': R.add('X')
    elif op == 'cpy': R.add('Y')
    m = re.match(r'^\((.*)\)\s*,\s*y$', arg)
    if m:
        R.add('Y')
        c = cell(m.group(1))
        if c is not None:
            R |= {c, c + 1}
        return R, W
    if re.search(r',\s*x$', arg): R.add('X')
    if re.search(r',\s*y$', arg): R.add('Y')
    if arg.startswith('#') or arg == '':
        return R, W
    c = cell(re.sub(r',\s*[xy]$', '', arg))
    if c is None:
        return R, W
    if op in READ_OPS: R.add(c)
    elif op in RMW: R.add(c); W.add(c)
    elif op in WRITE: W.add(c)
    return R, W


def split_functions(lines):
    """[(start, end)] of the functions (global label .. next global label)"""
    res = []; cur = None
    for i, l in enumerate(lines):
        if re.match(r'^caml\w*\s*(;.*)?$', l):
            if cur is not None: res.append((cur, i))
            cur = i
    if cur is not None: res.append((cur, len(lines)))
    return res


def analyze(lines, a, b):
    """candidates of the function lines[a:b]: (block, i, last, [read lines], sta line, savings, X-free, Y-free)"""
    items = []     # (kind, value, line)
    gcm = {}       # line of a `jsr caml_gcm` -> mask of the Val cells it reads
    cases = set()
    for n in range(a + 1, b):
        l = lines[n].split(';')[0].rstrip()
        if not l: continue
        if not l.startswith('\t'):
            items.append(('L', l.strip(), n)); continue
        t = l.strip()
        if t.startswith('!'):
            for m in re.finditer(r'<\((\.\w+)-1\)', t): cases.add(m.group(1))
            if not t.startswith('!byte'): return None   # unknown data: leave alone
            m = re.match(r'^!byte\s+(\d+),(\d+),(\d+),(\d+),(\d+)$', t)
            if m and items and items[-1][0] == 'I' and items[-1][1] == ('jsr', 'caml_gcm'):
                mask = sum(int(m.group(k + 2)) << (8 * k) for k in range(4))
                gcm[items[-1][2]] = mask
            continue
        p = t.split(None, 1)
        op = p[0]; arg = p[1] if len(p) > 1 else ''
        if op not in KNOWN or t.startswith('+'): return None
        items.append(('I', (op, arg), n))
    blocks = []; cur = []
    for it in items:
        if it[0] == 'L':
            if cur: blocks.append(cur)
            cur = [it]
        else:
            cur.append(it)
            op = it[1][0]
            if op in BR or op in ('jmp', 'rts'):
                blocks.append(cur); cur = []
    if cur: blocks.append(cur)
    label_of = {}
    for bi, bl in enumerate(blocks):
        for it in bl:
            if it[0] == 'L': label_of[it[1].rstrip(':')] = bi
    case_blocks = [label_of[c] for c in cases if c in label_of]
    succ = []
    for bi, bl in enumerate(blocks):
        s = []; ft = True
        last = bl[-1]
        if last[0] == 'I':
            op, arg = last[1]
            if op in BR:
                if arg in label_of: s.append(label_of[arg])
            elif op == 'jmp':
                ft = False
                if arg in label_of: s.append(label_of[arg])
            elif op == 'rts':
                ft = False
                s.extend(case_blocks)        # switch: jump through the tables
        if ft and bi + 1 < len(blocks): s.append(bi + 1)
        succ.append(s)

    routine = bool(OUTLINED.match(lines[a].split(';')[0].strip())) and lines[a].strip().startswith('caml_ol')

    def exit_reads(bi):
        bl = blocks[bi]
        last = bl[-1]
        if last[0] == 'I':
            op, arg = last[1]
            if op == 'rts':
                return (REGCELLS | {'X', 'Y'}) if routine else ARGS
            if op == 'jmp' and arg not in label_of:
                return (REGCELLS | {'X', 'Y'}) if OUTLINED.match(arg) else ARGS
            if op in BR or op == 'jmp':
                return None
        # the block falls out of the region (into a merged tail)
        if bi + 1 >= len(blocks):
            return REGCELLS | {'X', 'Y'}
        return None
    def rwi(it):
        R, W = rw(*it[1])
        if it[2] in gcm:
            R = set(R)
            for z in range(25):
                if gcm[it[2]] >> z & 1:
                    c = ZP[z]; R |= {c, c + 1}
        return R, W
    info = [[rwi(it) for it in bl if it[0] == 'I'] for bl in blocks]
    use = []; kill = []
    for bi in range(len(blocks)):
        u = set(); k = set()
        for R, W in info[bi]:
            u |= (R - k); k |= W
        use.append(u); kill.append(k)
    livein = [set() for _ in blocks]; liveout = [set() for _ in blocks]
    ch = True
    while ch:
        ch = False
        for bi in range(len(blocks) - 1, -1, -1):
            o = set()
            for s in succ[bi]: o |= livein[s]
            er = exit_reads(bi)
            if er: o |= er
            ni = use[bi] | (o - kill[bi])
            if o != liveout[bi] or ni != livein[bi]:
                liveout[bi] = o; livein[bi] = ni; ch = True
    res = []
    for bi, bl in enumerate(blocks):
        insn = [it for it in bl if it[0] == 'I']
        n = len(insn); inf = info[bi]
        la = [None] * n; cl = set(liveout[bi])
        for i in range(n - 1, -1, -1):
            la[i] = set(cl); R, W = inf[i]; cl = (cl - W) | R
        for i in range(n):
            op, arg = insn[i][1]
            if op != 'sta': continue
            Z = cell(arg)
            if Z is None or Z not in REGCELLS or '(' in arg or ',' in arg: continue
            reads = []; ok = True; wrote = False
            for j in range(i + 1, n):
                R, W = inf[j]; o, a2 = insn[j][1]
                if Z in R:
                    if o == 'lda' and ',' not in a2 and cell(a2) == Z: reads.append(j)
                    else: ok = False; break
                if Z in W: wrote = True; break
            if not ok or not reads: continue
            last = reads[-1]
            # Z dead after the last read
            dead = True
            for x in range(last + 1, n):
                R, W = inf[x]
                if Z in R: dead = False; break
                if Z in W: break
            else:
                if Z in liveout[bi]: dead = False
            if not dead: continue
            fl = True
            for x in range(i + 1, last + 1):
                o = insn[x][1][0]
                if o in NZR: fl = False; break
                if o in NZW: break
            else:
                pass
            if not fl: continue
            def free(r):
                if r in la[i]: return False
                for x in range(i + 1, last + 1):
                    R, W = inf[x]
                    if r in R or r in W: return False
                return True
            res.append((bi, i, last, [insn[j][2] for j in reads], insn[i][2], 1 + len(reads),
                        free('X'), free('Y')))
    return res


def promote(texts, verbose=False):
    out = []; saved = 0; nint = 0
    for t in texts:
        lines = t.split('\n')
        for a, b in split_functions(lines):
            c = analyze(lines, a, b)
            if not c: continue
            byb = collections.defaultdict(list)
            for x in c: byb[x[0]].append(x)
            for bi, L in byb.items():
                L.sort(key=lambda x: x[2])
                busy = {'X': -1, 'Y': -1}
                for _, i, last, rl, sl, s, fx, fy in L:
                    for r, f, t1, t2 in (('X', fx, 'tax', 'txa'), ('Y', fy, 'tay', 'tya')):
                        if f and busy[r] < i:
                            busy[r] = last
                            lines[sl] = '\t' + t1
                            for rr in rl: lines[rr] = '\t' + t2
                            saved += s; nint += 1
                            break
        out.append('\n'.join(lines))
    if verbose:
        import sys
        sys.stderr.write('xy: %d intervals in X/Y, %d bytes\n' % (nint, saved))
    return out

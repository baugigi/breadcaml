"""bcamlout: outlining of repeated instruction sequences (bcamlopt -O size).

After the dead code elimination the whole program is text.  Straight-line
sequences of instructions (no labels, branches, local-label operands or stack
tricks) that occur at least twice are moved into a subroutine, and every
occurrence becomes a `jsr`.  A sequence of L bytes occurring k times saves
k*(L-3) - (L+1) bytes.  The choice is greedy, the best candidate first
(lazily re-evaluated: the occurrences of the already outlined code are gone).
"""
import re, heapq, collections

INSN = re.compile(r'^\t([a-z]{3})(?: (.*?))?\s*(?:;.*)?$')
PLAIN = {'lda', 'ldx', 'ldy', 'sta', 'stx', 'sty', 'adc', 'sbc', 'and', 'ora',
         'eor', 'cmp', 'cpx', 'cpy', 'inc', 'dec', 'asl', 'lsr', 'rol', 'ror',
         'tax', 'tay', 'txa', 'tya', 'inx', 'iny', 'dex', 'dey', 'clc', 'sec',
         'bit'}
CALL_OK = re.compile(r'^(caml_(sp_sub|sp_add|alloc_n|alloc_h|native_mul|'
                     r'native_div|native_mod|nf_\w+|modify|initialize|'
                     r'load_newblk)|caml_ol\d+|caml_tm\d+)$')
# Calls to OCaml functions inside an outlined routine are allowed only if the
# callee can never install an exception handler.  caml_RAISE resets the
# hardware stack to its base (all the return addresses of OCaml code live in
# the software stack), so a handler that catches an exception inside the
# callee would also discard the return address of the outlined routine.
# `trap_free` is the set of such callees (None: no restriction, used by the
# tail merging, which has no extra return address).
OCAML_CALL = re.compile(r'^caml[A-Z]\w*$')
trap_free = None


def compute_trap_free(texts):
    """OCaml functions that, directly or through calls, never push a trap
    frame (nor call an unknown closure or an unknown label)."""
    LAB = re.compile(r'^(caml[A-Z]\w*):')
    LAB2 = re.compile(r'^(caml[A-Z]\w*)\s*(?:;.*)?$')
    CALL = re.compile(r'^\t(?:jsr|jmp) (\S+)')
    funcs = {}
    cur = None
    for t in texts:
        for l in t.split('\n'):
            if l and not l[0].isspace() and not l.startswith(';'):
                m = LAB.match(l) or LAB2.match(l)
                if m:
                    cur = m.group(1)
                    funcs.setdefault(cur, [False, set()])
                else:
                    cur = None if not l.startswith('.') else cur
                continue
            if cur is None:
                continue
            if re.match(r'^\t(sta|stx|sty|inc|dec) TRAPSP\b', l):
                funcs[cur][0] = True
            m = CALL.match(l)
            if m:
                tgt = m.group(1)
                if OCAML_CALL.match(tgt):
                    funcs[cur][1].add(tgt)
                elif tgt in ('caml_icall', 'caml_PHTRP') or tgt.startswith('caml_icall'):
                    funcs[cur][0] = True
    bad = {f for f, (b, _) in funcs.items() if b}
    changed = True
    while changed:
        changed = False
        for f, (_, cs) in funcs.items():
            if f not in bad and any(c in bad or c not in funcs for c in cs):
                bad.add(f); changed = True
    return {f for f in funcs if f not in bad}
LOCAL = re.compile(r'(?<![\w$#])\.[A-Za-z]')


def size(op, arg):
    if op in ('tax', 'tay', 'txa', 'tya', 'inx', 'iny', 'dex', 'dey', 'clc', 'sec') \
            or (op in ('asl', 'lsr', 'rol', 'ror') and not arg):
        return 1
    if op == 'jsr':
        return 3
    if arg.startswith('#') or arg.startswith('('):
        return 2
    m = re.match(r'\$([0-9A-Fa-f]+)\s*(\+\s*\d+)?(,[xy])?$', arg)
    if m and len(m.group(1)) <= 2 and not m.group(2) and not m.group(3):
        return 2
    if re.match(r'(ACCU|SP|ENV|TRAPSP|HEAP|BLK|TMP)(\s*\+\s*\d+)?$', arg) or re.match(r'\$[0-9A-Fa-f]{2}(\+\d+)?$', arg):
        return 2
    return 3


def eligible(line):
    m = INSN.match(line)
    if not m:
        return None
    op, arg = m.group(1), (m.group(2) or '')
    if LOCAL.search(arg):
        return None
    if op in PLAIN:
        return (op, arg)
    if op == 'jsr' and CALL_OK.match(arg):
        return (op, arg)
    if op == 'jsr' and OCAML_CALL.match(arg) and (trap_free is None or arg in trap_free):
        return (op, arg)
    return None


def outline_pass(texts, first_id, verbose=False, min_net=2):
    lines = [t.split('\n') for t in texts]
    blocks = []          # [(unit, [line indexes]), [normalized lines]]
    for ti, L in enumerate(lines):
        cur = []
        for i, l in enumerate(L):
            e = eligible(l)
            if e:
                cur.append((i, e))
                continue
            s = l.split(';')[0].strip()
            if not s:
                continue         # blank / comment: does not break the block
            if cur:
                blocks.append((ti, cur)); cur = []
        if cur:
            blocks.append((ti, cur))
    keys = [[e[0] + ' ' + e[1] for _, e in b] for _, b in blocks]
    sz = [[size(*e) for _, e in b] for _, b in blocks]
    cand = collections.defaultdict(list)
    MAXN = 40
    for bi, k in enumerate(keys):
        n = len(k)
        for N in range(2, min(MAXN, n) + 1):
            for i in range(n - N + 1):
                cand[tuple(k[i:i + N])].append((bi, i))
    used = [[False] * len(k) for k in keys]

    def evaluate(g, pos):
        N = len(g)
        sel = []; last = {}
        for bi, i in pos:
            if last.get(bi, -99) + N <= i and not any(used[bi][i:i + N]):
                sel.append((bi, i)); last[bi] = i
        if len(sel) < 2:
            return 0, sel, 0
        bi, i = sel[0]
        L = sum(sz[bi][i:i + N])
        return len(sel) * (L - 3) - (L + 1), sel, L

    heap = []
    for g, pos in cand.items():
        if len(pos) < 2:
            continue
        net, sel, L = evaluate(g, pos)
        if net >= min_net:
            heapq.heappush(heap, (-net, g))
    routines = []
    total = 0
    sites = {}           # (unit, line index) -> routine name or None (deleted)
    while heap:
        negnet, g = heapq.heappop(heap)
        net, sel, L = evaluate(g, cand[g])
        if net < min_net:
            continue
        if heap and net < -heap[0][0]:
            heapq.heappush(heap, (-net, g))
            continue
        name = 'caml_ol%d' % (first_id + len(routines))
        routines.append((name, g))
        total += net
        N = len(g)
        for bi, i in sel:
            for j in range(i, i + N):
                used[bi][j] = True
            ti, b = blocks[bi]
            sites[(ti, b[i][0])] = name
            for j in range(i + 1, i + N):
                sites[(ti, b[j][0])] = None
    # rewrite
    for (ti, li), name in sites.items():
        lines[ti][li] = None if name is None else '\tjsr ' + name
    out = []
    for ti, L in enumerate(lines):
        res = []
        for i, l in enumerate(L):
            if l is None:
                continue
            if l == '\trts' and res and res[-1].startswith('\tjsr caml_ol'):
                res[-1] = res[-1].replace('jsr', 'jmp'); continue
            res.append(l)
        out.append('\n'.join(res))
    rt = [';; ---- outlined code (bcamlout)']
    for name, g in routines:
        body = ['\t' + x for x in g]
        if body[-1].startswith('\tjsr '):
            body[-1] = body[-1].replace('jsr', 'jmp'); tail = []
        else:
            tail = ['\trts']
        rt.append(name); rt.extend(body); rt.extend(tail)
    if verbose:
        import sys
        sys.stderr.write('outline pass: %d routines, estimated saving %d bytes\n' % (len(routines), total))
    return out + ['\n'.join(rt)], len(routines), total


def outline(texts, verbose=False):
    """repeated passes: the routines themselves are searched again"""
    global trap_free
    n = 0
    trap_free = compute_trap_free(texts)
    for p in range(6):
        texts, k, total = outline_pass(texts, n, verbose)
        n += k
        if total < 8:
            break
    trap_free = None
    return tail_merge(texts, verbose)


TERM = re.compile(r'^\t(rts|jmp .*?)\s*(?:;.*)?$')


def tail_merge(texts, verbose=False):
    """cross jumping: when several blocks end with the same instructions and
    the same terminator (rts / jmp), only one copy is kept and the others
    jump to it"""
    lines = [t.split('\n') for t in texts]
    blocks = []          # (unit, [(line index, key, size)], has_local)
    for ti, L in enumerate(lines):
        cur = []
        for i, l in enumerate(L):
            e = eligible(l)
            if e:
                cur.append((i, e)); continue
            m = TERM.match(l)
            if m and cur is not None:
                op = m.group(1)
                arg = op[4:] if op.startswith('jmp ') else ''
                cur.append((i, ('jmp' if arg else 'rts', arg)))
                blocks.append((ti, cur)); cur = []
                continue
            s = l.split(';')[0].strip()
            if not s:
                continue
            cur = []
    items = []
    for ti, b in blocks:
        if len(b) < 2:
            continue
        local = any(LOCAL.search(e[1]) for _, e in b)
        items.append((ti, b, local))
    def key(bi, d):
        ti, b, local = items[bi]
        seq = tuple(e[0] + ' ' + e[1] for _, e in b[len(b) - d:])
        return (ti if local else -1, seq)
    cand = collections.defaultdict(list)
    for bi, (ti, b, local) in enumerate(items):
        for d in range(2, min(len(b), 40) + 1):
            cand[key(bi, d)].append(bi)
    removed = [False] * len(items)
    def esize(e):
        return 1 if (e[0] == 'rts') else size(*e)
    best_total = 0
    labels = {}          # (unit, line index) -> label
    repl = {}            # (unit, line index) -> text or None
    heap = []
    def net_of(k, pos):
        d = len(k[1])
        bi = pos[0]
        ti, b, local = items[bi]
        L = sum(esize(e) for _, e in b[len(b) - d:])
        n = sum(1 for x in pos if not removed[x])
        return (n - 1) * (L - 3), n
    for k, pos in cand.items():
        if len(pos) >= 2:
            net, n = net_of(k, pos)
            if net > 0:
                heapq.heappush(heap, (-net, len(k[1]), k))
    cnt = 0
    while heap:
        negnet, d, k = heapq.heappop(heap)
        pos = cand[k]
        net, n = net_of(k, pos)
        if net <= 0:
            continue
        if heap and net < -heap[0][0]:
            heapq.heappush(heap, (-net, d, k)); continue
        live = [x for x in pos if not removed[x]]
        keep = live[0]
        d = len(k[1])
        ti, b, local = items[keep]
        name = 'caml_tm%d' % cnt; cnt += 1
        labels[(ti, b[len(b) - d][0])] = name
        for x in live[1:]:
            tj, bj, _ = items[x]
            first = bj[len(bj) - d][0]
            repl[(tj, first)] = '\tjmp ' + name
            for j in range(len(bj) - d + 1, len(bj)):
                repl[(tj, bj[j][0])] = None
            removed[x] = True
        removed[keep] = True
        best_total += net
    for (ti, i), name in labels.items():
        if (ti, i) in repl and repl[(ti, i)] is not None:
            pass
        lines[ti][i] = name + '\n' + lines[ti][i]
    for (ti, i), t in repl.items():
        lines[ti][i] = t
    if verbose:
        import sys
        sys.stderr.write('tail merge: %d tails, estimated saving %d bytes\n' % (cnt, best_total))
    return ['\n'.join(l for l in L if l is not None) for L in lines]

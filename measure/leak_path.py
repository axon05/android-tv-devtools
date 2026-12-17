"""leak_path.py <heap.hprof> <class>: the shortest strong reference paths from GC roots to every instance of
a class in an Android heap dump, as written by `am dumpheap` (not converted with hprof-conv). Weak and soft
references are not followed, so an instance only they reach shows as "weak only". For an Activity it also
prints mDestroyed and mFinished: a destroyed Activity that is still reachable is a leak.

  adb shell am dumpheap <package> /data/local/tmp/heap.hprof && adb pull /data/local/tmp/heap.hprof
  python3 leak_path.py heap.hprof app.example.MainActivity
"""
import struct, sys
from collections import deque

if len(sys.argv) < 3:
    sys.exit(__doc__)
path, target = sys.argv[1], sys.argv[2]
data = open(path, 'rb').read()
if not data.startswith(b'JAVA PROFILE'):
    sys.exit(f'{path} is not a heap dump (empty or cut short?); am dumpheap needs a debuggable app')
p = data.index(b'\0') + 1
idsize = struct.unpack('>I', data[p:p+4])[0]; p += 12
if idsize != 4:
    sys.exit('only 4-byte ids (Android heap dumps) are supported')
U4 = struct.Struct('>I'); U2 = struct.Struct('>H')
def u4(o): return U4.unpack_from(data, o)[0]
TS = {2: 4, 4: 1, 5: 2, 6: 4, 7: 8, 8: 1, 9: 2, 10: 4, 11: 8}

strings = {}; classname = {}
classes = {}  # id -> (super, [(name, type)])
inst = {}     # id -> (class, offset, length)
arrays = {}   # id -> (offset, count)
roots = {}    # id -> kind
ROOTLEN = {0xff: 0, 0x01: 4, 0x02: 8, 0x03: 8, 0x04: 4, 0x05: 0, 0x06: 4, 0x07: 0, 0x08: 8,
           0x89: 0, 0x8a: 0, 0x8b: 0, 0x8d: 0, 0x8e: 0, 0x8c: 0}

def heap(p, end):
    while p < end:
        t = data[p]; p += 1
        if t in ROOTLEN:
            roots.setdefault(u4(p), hex(t)); p += 4 + ROOTLEN[t]
        elif t == 0xfe: p += 8
        elif t == 0x20:
            cid = u4(p); sup = u4(p + 8); p += 4 + 4 + 4*6 + 4
            n = U2.unpack_from(data, p)[0]; p += 2
            for _ in range(n):
                p += 2; ty = data[p]; p += 1; p += TS[ty]
            n = U2.unpack_from(data, p)[0]; p += 2
            for _ in range(n):
                nm = u4(p); ty = data[p+4]; p += 5; p += TS[ty]
            n = U2.unpack_from(data, p)[0]; p += 2
            fields = []
            for _ in range(n):
                fields.append((u4(p), data[p+4])); p += 5
            classes[cid] = (sup, fields)
        elif t == 0x21:
            oid = u4(p); cid = u4(p + 8); ln = u4(p + 12); inst[oid] = (cid, p + 16, ln); p += 16 + ln
        elif t == 0x22:
            oid = u4(p); n = u4(p + 8); arrays[oid] = (p + 16, n); p += 16 + 4*n
        elif t == 0x23:
            n = u4(p + 8); ty = data[p + 12]; p += 13 + n*TS[ty]
        elif t == 0xc3:
            p += 13
        else:
            raise SystemExit(f'unknown subtag {t:#x} at {p}')

while p < len(data):
    tag = data[p]; ln = u4(p + 5); body = p + 9
    if tag == 0x01: strings[u4(body)] = data[body+4:body+ln].decode('utf-8', 'replace')
    elif tag == 0x02: classname[u4(body+4)] = u4(body+12)
    elif tag in (0x0c, 0x1c): heap(body, body + ln)
    p = body + ln

name = lambda cid: strings.get(classname.get(cid), f'?{cid:x}')
def allfields(cid):
    out = []
    while cid:
        sup, f = classes.get(cid, (0, []))
        out += [(strings.get(n, '?'), t) for n, t in f]; cid = sup
    return out
ref_classes = set()
for cid in classes:
    c = cid
    while c:
        if name(c) == 'java.lang.ref.Reference': ref_classes.add(cid); break
        c = classes.get(c, (0,))[0]
cache = {}
def refs(oid):
    if oid in inst:
        cid, off, _ = inst[oid]
        fl = cache.get(cid) or cache.setdefault(cid, allfields(cid))
        weak = cid in ref_classes
        for fn, ty in fl:
            if ty == 2:
                v = u4(off)
                if v and not (weak and fn == 'referent'): yield fn, v
            off += TS[ty]
    elif oid in arrays:
        off, n = arrays[oid]
        for i in range(n):
            v = u4(off + 4*i)
            if v: yield f'[{i}]', v

targets = {o for o, (cid, _, _) in inst.items() if name(cid) == target}
print(len(targets), 'instances of', target)
parent = {r: None for r in roots}
q = deque(roots); found = {}
while q and len(found) < len(targets):
    o = q.popleft()
    if o in targets: found[o] = True
    for fn, v in refs(o):
        if v not in parent:
            parent[v] = (o, fn); q.append(v)
def label(o):
    if o in inst: return name(inst[o][0])
    if o in arrays: return 'Object[]'
    return 'class ' + name(o) if o in classes else f'?{o:x}'
for t in targets:
    if t not in parent: print('\n', hex(t), 'unreachable (weak only)'); continue
    chain = []; o = t
    while parent[o] is not None:
        po, fn = parent[o]; chain.append(f'{label(po)}.{fn}'); o = po
    print(f'\n{t:#x} root {roots.get(o)} {label(o)}')
    for c in reversed(chain): print('  ->', c)

def field(oid, want):
    cid, off, _ = inst[oid]
    for fn, ty in allfields(cid):
        if fn == want: return data[off] if ty == 4 else u4(off)
        off += TS[ty]
if any(f == 'mDestroyed' for c in {inst[t][0] for t in targets} for f, _ in allfields(c)):
    for t in targets: print(hex(t), 'mDestroyed', field(t, 'mDestroyed'), 'mFinished', field(t, 'mFinished'))

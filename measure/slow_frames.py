"""slow_frames.py <trace> <package> [n]: the n slowest frames on the app's main thread (default 6) and what ran
in them: every trace section, own time including children, averaged per frame. With composition tracing on
(docs/compose-tracing.md) the sections include the recomposed composables.

Needs: pip install perfetto pandas
"""
import os
import sys
from perfetto.trace_processor import TraceProcessor

if len(sys.argv) < 3:
    sys.exit(__doc__)
if not os.path.isfile(sys.argv[1]):
    sys.exit(f'no such trace: {sys.argv[1]}')
tp = TraceProcessor(trace=sys.argv[1])
q = lambda s: tp.query(s).as_pandas_dataframe()
n = int(sys.argv[3]) if len(sys.argv) > 3 else 6
proc = q(f"select upid, pid from process where name = '{sys.argv[2]}'")
if proc.empty:
    sys.exit(f"{sys.argv[2]} isn't in the trace")
p = proc.iloc[0]
main = (f"select s.* from slice s join thread_track tt on s.track_id = tt.id join thread t using(utid) "
        f"where t.upid = {p.upid} and t.tid = {p.pid}")
f = q(f"select ts, dur from ({main}) where name like 'Choreographer#doFrame%' and depth = 0 order by dur desc limit {n}")
print('slowest frames (ms):', ', '.join(f'{d / 1e6:.1f}' for d in f.sort_values('ts').dur))
total = {}
for _, r in f.iterrows():
    d = q(f"select name, dur, depth from ({main}) where ts >= {r.ts} and ts < {r.ts + r.dur} and depth >= 1")
    # A section nested in itself counts once, at its outermost level.
    for name, g in d.groupby('name'):
        total[name] = total.get(name, 0) + g[g.depth == g.depth.min()].dur.sum() / 1e6
for name, ms in sorted(total.items(), key=lambda x: -x[1])[:40]:
    print(f'{ms / len(f):7.2f} ms  {name[:110]}')

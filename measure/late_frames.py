"""late_frames.py <trace> <package>: every frame of the app that missed its deadline ("App Deadline Missed"),
with the time from the input event, the main thread's phases and the RenderThread's work.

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
proc = q(f"select upid, pid from process where name = '{sys.argv[2]}'")
if proc.empty:
    sys.exit(f"{sys.argv[2]} isn't in the trace")
p = proc.iloc[0]
thread = lambda cond: (f"select s.* from slice s join thread_track tt on s.track_id = tt.id join thread t using(utid) "
                       f"where t.upid = {p.upid} and {cond}")
main = thread(f"t.tid = {p.pid}")
rt = thread("t.name = 'RenderThread'")
late = q(f"""select a.name tok, a.ts, a.dur, e.ts ets, e.dur edur from actual_frame_timeline_slice a
  join expected_frame_timeline_slice e on e.upid = a.upid and e.name = a.name
  where a.upid = {p.upid} and a.jank_type like '%App Deadline Missed%' order by a.ts""")
phases = ['deliverInputEvent', 'animation', 'Recomposer:recompose', 'Compose:recompose', 'Compose:applyChanges',
          'traversal', 'AndroidOwner:measureAndLayout', 'Record View#draw()', 'AndroidOwner:draw']
print(f"{len(late)} late frames")
for _, r in late.iterrows():
    f = q(f"select ts, dur from ({main}) where name = 'Choreographer#doFrame {r.tok}'")
    if f.empty:
        print(f"frame {r.tok}: no doFrame on the main thread")
        continue
    fts, fd = f.ts[0], f.dur[0]
    inp = q(f"select ts from ({main}) where name like 'deliverInputEvent%' and ts < {fts} and ts > {fts - 100_000_000} "
            f"order by ts desc limit 1")
    d = q(f"select name, sum(dur) / 1e6 ms from ({main}) where ts >= {fts} and ts < {fts + fd} and depth >= 1 group by name")
    part = {k: round(d[d.name == k].ms.sum(), 1) for k in phases if k in set(d.name)}
    dr = q(f"select ts, dur from ({rt}) where name like 'DrawFrame%' and ts > {fts} order by ts limit 1")
    print(f"frame {r.tok}: deadline {(r.ets + r.edur - fts) / 1e6:.1f} ms after doFrame started, "
          f"presented {(r.ts + r.dur - r.ets - r.edur) / 1e6:+.1f} ms late")
    if not inp.empty:
        print(f"  input to doFrame {(fts - inp.ts[0]) / 1e6:.1f} ms")
    print(f"  main thread {fd / 1e6:.1f} ms {part}")
    if not dr.empty:
        rts, rtd = dr.ts[0], dr.dur[0]
        sub = q(f"select name, sum(dur) / 1e6 ms from ({rt}) where ts >= {rts} and ts < {rts + rtd} and depth >= 1 "
                f"group by name order by ms desc limit 5")
        print(f"  RenderThread from +{(rts - fts) / 1e6:.1f} ms for {rtd / 1e6:.1f} ms: "
              + ', '.join(f'{a.strip()[:50]} {b:.1f}' for a, b in zip(sub.name, sub.ms)))

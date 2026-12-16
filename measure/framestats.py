"""framestats.py [file]: summary of `dumpsys gfxinfo <package> framestats` (from a file or stdin): frame count,
slowest composition (animation to traversal), median and slowest frame, frames over 16.7 ms.

  adb shell dumpsys gfxinfo <package> framestats | python3 framestats.py
"""
import sys

text = open(sys.argv[1]).read() if len(sys.argv) > 1 else sys.stdin.read()
rows, col = [], None
for sec in text.split('---PROFILEDATA---')[1::2]:
    lines = sec.strip().splitlines()
    col = {x: i for i, x in enumerate(lines[0].rstrip(',').split(','))}
    rows += [list(map(int, l.rstrip(',').split(','))) for l in lines[1:] if l and l[0].isdigit()]
rows = [r for r in rows if r[col['Flags']] == 0] if col else []
if not rows:
    sys.exit('no frames')
ms = lambda a, b: [(r[col[b]] - r[col[a]]) / 1e6 for r in rows]
comp, tot = ms('AnimationStart', 'PerformTraversalsStart'), ms('IntendedVsync', 'FrameCompleted')
s = sorted(tot)
print(f"{len(rows)} frames | composition max {max(comp):.1f} ms | frame median {s[len(s) // 2]:.1f} ms, "
      f"max {max(tot):.1f} ms | over 16.7 ms: {sum(t > 16.7 for t in tot)}")

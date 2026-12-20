import re
import sys

text = open(sys.argv[1], errors="replace").read()
blocks = re.split(r"\n(?=EVENT type )", text)
touches, cur = [], {}
for b in blocks:
    m = re.match(r"EVENT type \d+ \((\w+)\)", b)
    if not m or m.group(1) not in ("TouchBegin", "TouchUpdate", "TouchEnd"):
        continue
    det = re.search(r"detail: (\d+)", b).group(1)
    root = re.search(r"root: ([\d.\-]+)/([\d.\-]+)", b)
    p = (float(root.group(1)), float(root.group(2))) if root else None
    if m.group(1) == "TouchBegin":
        cur[det] = [p]
    elif det in cur:
        cur[det].append(p)
        if m.group(1) == "TouchEnd":
            touches.append(cur.pop(det))

long_ones = [(i, t) for i, t in enumerate(touches) if len(t) >= 20]
print("touches: %d, long (>=20 samples): %d" % (len(touches), len(long_ones)))
for i, t in long_ones[:8]:
    t = [p for p in t if p]
    step = max(1, len(t) // 14)
    print("\n#%d  %d samples" % (i, len(t)))
    print("  path: " + "  ".join("(%d,%d)" % (x, y) for x, y in t[::step]) + "  (%d,%d)" % t[-1])
    # distance from the start, at 10 % steps through the touch
    sx, sy = t[0]
    d = [((x - sx) ** 2 + (y - sy) ** 2) ** 0.5 for x, y in t]
    marks = [int(len(d) * f / 10) for f in range(0, 10)] + [len(d) - 1]
    print("  dist from start at 0..100 %%: " + " ".join("%d" % d[k] for k in marks))
    # how much of the final distance was covered in the last 20 % of the samples
    last = d[int(len(d) * 0.8):]
    print("  moved in last 20%% of samples: %d of total %d px" % (d[-1] - d[int(len(d) * 0.8)], d[-1]))

# jitter of the short taps: how far do the 2-3 sample touches wander?
short = [t for t in touches if len(t) <= 3]
print("\nshort taps (<=3 samples): %d, all zero-move: %d" % (len(short), sum(1 for t in short if len({p for p in t if p}) == 1)))

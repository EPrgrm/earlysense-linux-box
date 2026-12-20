import re
import sys

text = open(sys.argv[1], errors="replace").read()
blocks = re.split(r"\n(?=EVENT type )", text)
touches, cur = [], {}
for b in blocks:
    m = re.match(r"EVENT type \d+ \((\w+)\)", b)
    if not m:
        continue
    name = m.group(1)
    if name not in ("TouchBegin", "TouchUpdate", "TouchEnd"):
        continue
    det = re.search(r"detail: (\d+)", b).group(1)
    root = re.search(r"root: ([\d.\-]+)/([\d.\-]+)", b)
    x, y = (float(root.group(1)), float(root.group(2))) if root else (None, None)
    if name == "TouchBegin":
        cur[det] = {"id": det, "begin": (x, y), "pts": [(x, y)], "n": 1}
    elif det in cur:
        cur[det]["pts"].append((x, y))
        cur[det]["n"] += 1
        if name == "TouchEnd":
            touches.append(cur.pop(det))

print("touches:", len(touches))
print("idx  updates  start(x,y)        end(x,y)          max_move_px")
for i, t in enumerate(touches):
    pts = [p for p in t["pts"] if p[0] is not None]
    if not pts:
        continue
    sx, sy = pts[0]
    ex, ey = pts[-1]
    mv = max(((px - sx) ** 2 + (py - sy) ** 2) ** 0.5 for px, py in pts)
    print("%3d  %5d    (%6.1f,%6.1f)   (%6.1f,%6.1f)   %6.1f" % (i, t["n"], sx, sy, ex, ey, mv))

import re
import sys

text = open(sys.argv[1], errors="replace").read()
blocks = re.split(r"\n(?=\w+Event|ButtonPress|ButtonRelease|MotionNotify|EnterNotify|LeaveNotify)", text)
rows = []
for b in blocks:
    m = re.match(r"(ButtonPress|ButtonRelease|MotionNotify)\s+event", b)
    if not m:
        continue
    kind = m.group(1)
    t = int(re.search(r"time (\d+)", b).group(1))
    pos = re.search(r"\(([-\d]+),([-\d]+)\), root:\(([-\d]+),([-\d]+)\)", b)
    st = re.search(r"state (0x[0-9a-f]+)", b)
    btn = re.search(r"button (\d+)", b)
    rows.append((t, kind, int(btn.group(1)) if btn else None, (int(pos.group(1)), int(pos.group(2))) if pos else None,
                 st.group(1) if st else "?"))

print("events:", len(rows))
t0 = rows[0][0] if rows else 0
presses = [r for r in rows if r[1] == "ButtonPress"]
from collections import Counter
print("button numbers pressed:", dict(Counter(r[2] for r in presses)))
print()
print("  t(ms)  event          btn  window-xy      state")
last_t = None
for t, kind, btn, pos, st in rows:
    if kind == "MotionNotify":
        continue
    gap = "" if last_t is None else "  (+%d ms)" % (t - last_t)
    print("%7d  %-13s %4s  %-13s %s%s" % (t - t0, kind, btn if btn else "-", pos, st, gap))
    last_t = t
# press->release durations and motion between them
print()
seq, cur = [], None
for t, kind, btn, pos, st in rows:
    if kind == "ButtonPress":
        cur = {"t": t, "btn": btn, "pos": pos, "moves": 0}
    elif kind == "MotionNotify" and cur:
        cur["moves"] += 1
    elif kind == "ButtonRelease" and cur:
        seq.append((cur["btn"], t - cur["t"], cur["moves"], cur["pos"], pos))
        cur = None
print("clicks (button, press->release ms, motion events in between, press xy, release xy):")
for s in seq:
    print("  ", s)

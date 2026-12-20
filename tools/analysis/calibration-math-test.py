"""Offline test of the calibration math: simulate taps through a known evdev calibration and recover it."""
import importlib.machinery
import importlib.util
import random
import sys

loader = importlib.machinery.SourceFileLoader("tc", sys.argv[1])
spec = importlib.util.spec_from_loader("tc", loader)
tc = importlib.util.module_from_spec(spec)
loader.exec_module(tc)

W, H, INSET = 800, 600, 50
random.seed(7)


def make_samples(true_cal, noise):
    minx, maxx, miny, maxy = true_cal
    targets = [(INSET, INSET), (W - INSET, INSET), (W - INSET, H - INSET), (INSET, H - INSET)]
    out = []
    for tx, ty in targets:
        for _ in range(2):
            # the finger is really at the raw point that the TRUE calibration maps onto the target (+ jitter)
            rx = minx + (tx / float(W)) * (maxx - minx) + random.gauss(0, noise)
            ry = miny + (ty / float(H)) * (maxy - miny) + random.gauss(0, noise)
            # measured under the identity mapping 0..1023 -> screen
            out.append((tx, ty, rx * W / 1023.0, ry * H / 1023.0))
    return out


ok = True
for true_cal in ([973, 44, 968, 64], [976, 40, 981, 51], [30, 990, 20, 1000], [60, 970, 1000, 40]):
    for noise in (0.0, 3.0):
        got = tc.solve(make_samples(true_cal, noise), W, H)
        err = max(abs(a - b) for a, b in zip(got, true_cal))
        flag = "OK " if err <= (1 if noise == 0 else 12) else "BAD"
        ok = ok and flag == "OK "
        print("%s true=%s noise=%.1f recovered=%s max diff=%d raw units (= %.1f px)" % (
            flag, true_cal, noise, got, err, err * W / 1023.0))

# the Cancel button must be reachable in the temporary identity mode (the bug found on the real unit)
OLD = [973, 44, 968, 64]
for label, (px, py), expect in (("bottom-centre (the button)", (400, 562), True), ("bottom-centre, 20 px off", (430, 575), True),
                                ("cross 1 (top-left)", (50, 50), False), ("screen centre", (400, 300), False),
                                ("top-centre", (400, 40), False)):
    rx = OLD[0] + (px / float(W)) * (OLD[1] - OLD[0])        # raw point of a finger at this physical spot
    ry = OLD[2] + (py / float(H)) * (OLD[3] - OLD[2])
    mx, my = rx * W / 1023.0, ry * H / 1023.0                  # what the identity mapping reports
    sx, sy = tc.old_to_screen(OLD, W, H, mx, my)
    got = tc.in_cancel(W, H, sx, sy, False)
    flag = "OK " if got == expect else "BAD"
    ok = ok and flag == "OK "
    print("%s cancel test: %-28s identity reports (%3d,%3d) -> back to screen (%3d,%3d) -> cancel=%s" % (
        flag, label, mx, my, sx, sy, got))

# nonsense input must be rejected, not saved
try:
    tc.solve([(50, 50, 400, 300)] * 8, W, H)
    print("BAD  identical taps were accepted")
    ok = False
except ValueError as e:
    print("OK  rejected nonsense:", e)

print("ALL OK" if ok else "FAILED")

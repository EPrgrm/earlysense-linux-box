"""Scan the golden image for leftovers: vendor system strings, my SSH key, Wi-Fi name; also measure how much is zeros."""
import sys
import time

PATH = sys.argv[1]
PATTERNS = {
    "vendor app EoGui": b"EoGui",
    "vendor app EoCu": b"EoCu",
    "vendor encfs": b"encfs6",
    "vendor encfs file name": b"ZRJZbn9YPmUGzB2DXaRu6DY",
    "vendor version dir": b"BS_04.02.17",
    "vendor home path": b"/home/earlysense",
    "vendor script crashCount": b"crashCount",
    "vendor JRE": b"jre1.8.0_121",
    # --- put YOUR data here (these are placeholders): public key blob / comment, Wi-Fi name, its hex form, addresses
    "an SSH public key blob (yours)": b"AAAAC3NzaC1lZDI1NTE5AAAA-REPLACE-WITH-YOUR-KEY",
    "an SSH key comment (yours)": b"user@host-REPLACE",
    "wifi name (yours)": b"MY-WIFI-NAME",
    "wifi name, hex form (connman stores it this way)": b"REPLACE-WITH-HEX-OF-YOUR-SSID",
    "unit IP address (yours)": b"192.168.1.x",
    "PC IP address (yours)": b"192.168.1.y",
    "sshd host key header": b"BEGIN OPENSSH PRIVATE KEY",
    "RSA private key": b"BEGIN RSA PRIVATE KEY",
}
OVERLAP = 64
CHUNK = 64 * 1024 * 1024
hits = {k: [] for k in PATTERNS}
zero_mb = 0
total_mb = 0
t0 = time.time()
with open(PATH, "rb") as f:
    pos = 0
    tail = b""
    while True:
        data = f.read(CHUNK)
        if not data:
            break
        buf = tail + data
        base = pos - len(tail)
        for name, pat in PATTERNS.items():
            start = 0
            while True:
                i = buf.find(pat, start)
                if i < 0:
                    break
                off = base + i
                if not hits[name] or off - hits[name][-1][0] > OVERLAP:
                    ctx = buf[max(0, i - 40):i + len(pat) + 60]
                    hits[name].append((off, ctx))
                start = i + 1
        # zero statistics by MiB
        mv = memoryview(data)
        for j in range(0, len(data), 1024 * 1024):
            blk = mv[j:j + 1024 * 1024]
            total_mb += 1
            if not any(blk):
                zero_mb += 1
        tail = buf[-OVERLAP:]
        pos += len(data)
        print("\r%5.1f %%  %ds" % (pos * 100.0 / 16106127360, time.time() - t0), end="", file=sys.stderr, flush=True)

print()
print("scanned %d MiB, all-zero MiB blocks: %d (%.1f %%)" % (total_mb, zero_mb, 100.0 * zero_mb / total_mb))
for name, h in hits.items():
    print("%-26s %s" % (name, "none" if not h else "%d hit(s)" % len(h)))
    for off, ctx in h[:4]:
        print("     at byte %d: %r" % (off, ctx))

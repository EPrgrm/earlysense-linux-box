#!/usr/bin/env python3
"""
zerofree-image.py IMAGE

Offline "zerofree" for a disk image whose first partition is ext4: reads the block bitmaps and overwrites
every FREE block with zeros (blocks that belong to files, directories, the journal or metadata are never
touched). Use it on a copy of an image to destroy remnants of deleted files (keys, passwords, old data).
Refuses to run if the filesystem needs journal recovery, uses bigalloc, or has uninitialised bitmaps it
cannot trust (those groups are skipped and reported).
"""
import struct
import sys
import time


def main(path):
    t0 = time.time()
    with open(path, "r+b") as f:
        mbr = f.read(512)
        if mbr[510:512] != b"\x55\xaa":
            sys.exit("no MBR signature")
        ptype = mbr[450]
        start_lba = struct.unpack_from("<I", mbr, 454)[0]
        if ptype != 0x83:
            sys.exit("partition 1 is not type 0x83")
        part = start_lba * 512

        f.seek(part + 1024)
        sb = f.read(1024)
        if struct.unpack_from("<H", sb, 0x38)[0] != 0xEF53:
            sys.exit("no ext2/3/4 magic")
        blocks_lo = struct.unpack_from("<I", sb, 4)[0]
        first_data = struct.unpack_from("<I", sb, 20)[0]
        bs = 1024 << struct.unpack_from("<I", sb, 24)[0]
        bpg = struct.unpack_from("<I", sb, 32)[0]
        incompat = struct.unpack_from("<I", sb, 0x60)[0]
        ro_compat = struct.unpack_from("<I", sb, 0x64)[0]
        state = struct.unpack_from("<H", sb, 0x3A)[0]
        is64 = bool(incompat & 0x80)
        blocks = blocks_lo | (struct.unpack_from("<I", sb, 0x150)[0] << 32 if is64 else 0)
        desc_size = struct.unpack_from("<H", sb, 0xFE)[0] if is64 else 32
        print("block size %d, %d blocks, %d blocks/group, 64bit=%s, desc_size=%d, state=%d" % (
            bs, blocks, bpg, is64, desc_size, state))
        if incompat & 0x4:
            sys.exit("filesystem needs journal recovery (not cleanly unmounted): bitmaps may be stale - abort")
        if ro_compat & 0x200:
            sys.exit("bigalloc is not supported - abort")
        if not (state & 1):
            sys.exit("filesystem not marked clean - abort")

        groups = (blocks - first_data + bpg - 1) // bpg
        gdt = (first_data + 1) * bs
        zeroed_free = 0
        dirty_free = 0          # free bytes that were NOT zero before
        skipped_uninit = 0
        used_blocks = 0
        zero_chunk = bytes(1 << 20)
        for g in range(groups):
            f.seek(part + gdt + g * desc_size)
            d = f.read(desc_size)
            bm_blk = struct.unpack_from("<I", d, 0)[0] | (struct.unpack_from("<I", d, 0x20)[0] << 32 if is64 and desc_size >= 64 else 0)
            flags = struct.unpack_from("<H", d, 0x12)[0]
            start = first_data + g * bpg
            n = min(bpg, blocks - start)
            if flags & 0x2:                      # BLOCK_UNINIT: bitmap not valid on disk
                skipped_uninit += 1
                continue
            f.seek(part + bm_blk * bs)
            bitmap = f.read(bs)
            f.seek(part + start * bs)
            data = bytearray(f.read(n * bs))
            changed = False
            i = 0
            while i < n:
                if bitmap[i >> 3] & (1 << (i & 7)):
                    used_blocks += 1
                    i += 1
                    continue
                j = i                              # a run of free blocks [i, j)
                while j < n and not (bitmap[j >> 3] & (1 << (j & 7))):
                    j += 1
                a, b = i * bs, j * bs
                nz = (b - a) - data.count(0, a, b)
                if nz:
                    dirty_free += nz
                    pos = a
                    while pos < b:
                        k = min(len(zero_chunk), b - pos)
                        data[pos:pos + k] = zero_chunk[:k]
                        pos += k
                    changed = True
                zeroed_free += b - a
                i = j
            if changed:
                f.seek(part + start * bs)
                f.write(data)
            if g % 10 == 0:
                print("\rgroup %d / %d  (%ds)" % (g, groups, time.time() - t0), end="", flush=True)
        f.flush()
    print()
    print("free space checked: %.2f GiB; of it NOT zero before and cleared now: %.2f MiB" % (
        zeroed_free / 2.0 ** 30, dirty_free / 2.0 ** 20))
    print("used blocks (left untouched): %d = %.2f GiB; groups skipped (uninitialised bitmap): %d" % (
        used_blocks, used_blocks * bs / 2.0 ** 30, skipped_uninit))
    print("done in %d s" % (time.time() - t0))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])

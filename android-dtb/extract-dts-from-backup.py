#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
从 BH1002 备份镜像中提取 DTB / DTBO：
  - boot.img   -> kernel dtb（header v2: dtb_size@0x670, dtb_addr@0x674，实际在 0x30ce000）
  - uboot.img  -> FIT 内 fdt
  - dtbo.img   -> Android dt_table (magic 0xd7b7ab1e)，逐个 overlay
用法:
  python3 extract-dts-from-backup.py [BH1002-img 目录] [输出目录]
默认: ../../BH1002-img -> ./extracted
"""
import os, struct, sys, subprocess

def decompile(dtb_path, dts_path):
    try:
        subprocess.run(["dtc", "-I", "dtb", "-O", "dts", "-o", dts_path, dtb_path],
                       check=True, stderr=subprocess.DEVNULL)
        print("  dts ->", dts_path)
    except Exception as e:
        print("  ! dtc failed:", e)

def main():
    src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "..", "BH1002-img")
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "extracted")
    os.makedirs(out, exist_ok=True)

    # ---- boot.img kernel dtb ----
    boot = os.path.join(src, "boot.img")
    if os.path.isfile(boot):
        f = open(boot, "rb").read()
        ds, da = struct.unpack_from("<II", f, 0x670)
        # 找 header 声明区域的 FDT magic（0x30ce000 那个，不是 RSCE 里的）
        hits = []
        off = 0
        while True:
            i = f.find(b"\xd0\x0d\xfe\xed", off)
            if i < 0:
                break
            hits.append(i)
            off = i + 1
        # 选择靠近 dtb_size 长度匹配且位于后半段的
        target = None
        for i in hits:
            if i > 0x1000000:
                target = i
        if target is None and hits:
            target = hits[-1]
        if target is not None:
            p = os.path.join(out, "kernel-dtb.dtb")
            open(p, "wb").write(f[target:target + ds])
            print("boot.img kernel dtb @ 0x%x size %d" % (target, ds))
            decompile(p, os.path.join(out, "kernel-dtb.dts"))

    # ---- uboot.img FIT fdt ----
    ub = os.path.join(src, "uboot.img")
    if os.path.isfile(ub):
        d = open(ub, "rb").read()
        i = d.find(b"\xd0\x0d\xfe\xed", 1)
        if i > 0:
            l = struct.unpack_from(">I", d, i + 4)[0]
            p = os.path.join(out, "uboot-fit-fdt.dtb")
            open(p, "wb").write(d[i:i + l])
            print("uboot.img fit fdt @ 0x%x size %d" % (i, l))
            decompile(p, os.path.join(out, "uboot-fit-fdt.dts"))

    # ---- dtbo.img overlays ----
    dtbo = os.path.join(src, "dtbo.img")
    if os.path.isfile(dtbo):
        d = open(dtbo, "rb").read()
        magic, total, hdr_size, entry_size, count, entries_off, page, ver = struct.unpack_from(">8I", d, 0)
        if magic == 0xd7b7ab1e:
            print("dtbo: count=%d entry_size=%d page=%d" % (count, entry_size, page))
            for n in range(count):
                base = entries_off + n * entry_size
                sz, off, did, rev, cust = struct.unpack_from(">5I", d, base)
                blob = d[off:off + sz]
                p = os.path.join(out, "dtbo-overlay%d.dtb" % n)
                open(p, "wb").write(blob)
                print("  overlay%d size=%d off=0x%x id=%d" % (n, sz, off, did))
                if blob[:4] == b"\xd0\x0d\xfe\xed":
                    decompile(p, p[:-4] + ".dts")
    print("done ->", out)

if __name__ == "__main__":
    main()

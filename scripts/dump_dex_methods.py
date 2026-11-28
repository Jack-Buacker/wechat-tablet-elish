#!/usr/bin/env python3
"""从微信 APK 中导出指定类的方法字节码（依赖 androguard）。"""
import zipfile
import sys
from loguru import logger
logger.remove()
from androguard.core.dex import DEX

APK = sys.argv[1] if len(sys.argv) > 1 else "base.apk"
OUT = sys.argv[2] if len(sys.argv) > 2 else "dump.txt"

TARGETS = {
    "Lcom/tencent/mm/ui/zh;": ["A", "B", "W", "Q", "R", "Z", "e0", "d0"],
    "Li84/d;": ["g"],
}

z = zipfile.ZipFile(APK)
names = sorted(n for n in z.namelist() if n.endswith(".dex"))
found = {k: set() for k in TARGETS}
f = open(OUT, "w", encoding="utf-8")

for dexname in names:
    need = [c for c in TARGETS if len(found[c]) < len(TARGETS[c])]
    if not need:
        break
    try:
        d = DEX(z.read(dexname))
    except Exception:
        continue
    for c in d.get_classes():
        cn = c.get_name()
        if cn not in need:
            continue
        for m in c.get_methods():
            mn = m.get_name()
            if mn not in TARGETS[cn] or mn in found[cn]:
                continue
            found[cn].add(mn)
            f.write("\n#### FILE %s class %s method %s%s\n" % (dexname, cn, mn, m.get_descriptor()))
            code = m.get_code()
            if not code:
                f.write("no code\n")
                continue
            for ins in code.get_bc().get_instructions():
                f.write("%-10s %s\n" % (ins.get_name(), ins.get_output()))
f.close()
print({k: sorted(v) for k, v in found.items()})

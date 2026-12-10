#!/usr/bin/env python3
# ci/sp-align.py <dir>… — fail on any arm64 instruction that moves sp by an
# amount that is not a multiple of 16 (sub/add sp, sp, #n; [sp, #n]!; [sp], #n).
# AArch64 requires sp % 16 == 0 whenever sp is used to access memory: macOS
# enforces it (EXC_ARM_SP_ALIGN, a bus error), Linux does not — so only a Mac
# would show it, and this catches it on Linux from the objects alone.
import glob, os, re, shutil, subprocess, sys
od = shutil.which("llvm-objdump") or next(iter(sorted(glob.glob("/usr/bin/llvm-objdump-*"))), None)
if not od:
    sys.exit("sp-align: no llvm-objdump")
pat = re.compile(r"\b(?:sub|add)\s+sp,\s*sp,\s*#(0x[0-9a-f]+|\d+)|\[sp,\s*#(-?(?:0x[0-9a-f]+|\d+))\]!|\[sp\],\s*#(-?(?:0x[0-9a-f]+|\d+))")
objs = [o for d in sys.argv[1:] for o in glob.glob(os.path.join(d, "**", "*.o"), recursive=True) if "arm64" in o]
bad = 0
for o in sorted(objs):
    out = subprocess.run([od, "-d", "--no-show-raw-insn", o], capture_output=True, text=True).stdout
    fn = "?"
    for line in out.splitlines():
        m = re.match(r"^[0-9a-f]+ <(.*)>:$", line)
        if m:
            fn = m.group(1); continue
        m = pat.search(line)
        if m:
            v = next(g for g in m.groups() if g is not None)
            if int(v, 0) % 16:
                bad += 1
                print(f"sp-align: {o}: {fn}: {line.strip()}")
print(f"sp-align: {len(objs)} arm64 objects, {bad} misaligned sp adjustment(s)")
sys.exit(1 if bad else 0)

#!/usr/bin/env python3
# ci/crash-reports.py — on a macOS failure: what crashed, where, and why.
# Summarises ~/Library/Logs/DiagnosticReports/*.ips for our binaries (ingot-*):
# exception type and subtype (KERN_PROTECTION_FAILURE at an address, an
# alignment fault, …), the faulting thread's registers that matter, and its
# frames as symbol+offset. Prints at most MAX reports, one per distinct place.
import glob, json, os, sys
MAX = int(os.environ.get("MAX_REPORTS", "6"))
seen, shown = set(), 0
files = sorted(glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/*.ips")), key=os.path.getmtime)
for f in files:
    try:
        head, body = open(f).read().split("\n", 1)
        h, r = json.loads(head), json.loads(body)
    except Exception as e:
        continue
    if not str(h.get("app_name", r.get("procName", ""))).startswith("ingot"):
        continue
    images = r.get("usedImages", [])
    th = r["threads"][r.get("faultingThread", 0)]
    frames = []
    for fr in th.get("frames", [])[:14]:
        img = images[fr["imageIndex"]].get("name", "?") if fr.get("imageIndex", -1) < len(images) else "?"
        sym = fr.get("symbol")
        frames.append(f"{img}: {sym}+{fr.get('symbolLocation', 0)}" if sym else f"{img}: +0x{fr.get('imageOffset', 0):x}")
    key = tuple(frames[:3])
    if key in seen:
        continue
    seen.add(key); shown += 1
    ex = r.get("exception", {})
    print(f"== {os.path.basename(f)}")
    print(f"   exception: {ex.get('type')} {ex.get('signal')} — {ex.get('subtype', '')}")
    if r.get("vmRegionInfo"):
        print("   vm region:", r["vmRegionInfo"].replace("\n", "\n              "))
    st = th.get("threadState", {})
    regs = {k: st[k]["value"] for k in ("pc", "lr", "sp", "fp", "far") if k in st and "value" in st[k]}
    print("   regs:", " ".join(f"{k}=0x{v:x}" for k, v in regs.items()))
    for line in frames:
        print("     ", line)
    if shown >= MAX:
        break
if not shown:
    print("no crash reports from ingot-* binaries")

"""Extract class -> { superclass, events, methods, props } from the patched roblox.d.luau for the test harness."""
import json, re, sys
out = {}; cur = None
for line in open(sys.argv[1]):
    m = re.match(r'declare extern type (\w+)(?: extends (\w+))? with', line)
    if m:
        cur = {"s": m.group(2), "e": [], "m": [], "p": []}; out[m.group(1)] = cur; continue
    if line.startswith("end"): cur = None
    if cur is None: continue
    m = re.match(r'\tfunction (\w+)\(self', line)
    if m: cur["m"].append(m.group(1)); continue
    m = re.match(r'\t(\w+): (.*)', line)
    if m: cur["e" if "RBXScriptSignal" in m.group(2) else "p"].append(m.group(1))
inst = {}
def is_inst(n):
    while n in out:
        if n == "Instance": return True
        n = out[n]["s"]
    return n == "Instance"
for n, c in out.items():
    if n in ("Object", "Instance") or is_inst(n): inst[n] = c
json.dump(inst, open(sys.argv[2], "w"), separators=(",", ":"))
print(len(inst), "classes")

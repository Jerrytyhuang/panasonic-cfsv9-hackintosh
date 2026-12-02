"""Structural check of config.plist against OpenCore's Sample.plist (key names + value types)."""
import plistlib, sys
import os
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # repo root

sample = plistlib.load(open(os.path.join(REPO, r"work\OpenCore-1.0.8-RELEASE\Docs\Sample.plist"), "rb"))
cfg = plistlib.load(open(os.path.join(REPO, r"USB\P1_OPENCORE\EFI\OC\config.plist"), "rb"))
FREEFORM = ("DeviceProperties.Add", "DeviceProperties.Delete", "NVRAM.Add", "NVRAM.Delete", "NVRAM.LegacySchema")
issues = []

def tname(v):
    return "int" if isinstance(v, int) and not isinstance(v, bool) else type(v).__name__

def cmp(s, c, path):
    if any(path.startswith(f) for f in FREEFORM):
        return
    if isinstance(s, dict):
        if not isinstance(c, dict):
            issues.append(f"{path}: expected dict"); return
        for k in c:
            if k.startswith("#"): continue
            if k not in s: issues.append(f"{path}.{k}: unknown key")
            else: cmp(s[k], c[k], f"{path}.{k}")
        for k in s:
            if not k.startswith("#") and k not in c: issues.append(f"{path}.{k}: missing key")
    elif isinstance(s, list):
        if not isinstance(c, list):
            issues.append(f"{path}: expected list"); return
        if s and isinstance(s[0], dict):
            for i, item in enumerate(c):
                cmp(s[0], item, f"{path}[{i}]")
    else:
        if tname(s) != tname(c):
            issues.append(f"{path}: type {tname(c)} != sample {tname(s)}")

for top in sample:
    if top.startswith("#"): continue
    cmp(sample[top], cfg.get(top), top)
print("\n".join(issues) if issues else "config.plist matches Sample.plist schema")

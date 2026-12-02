"""Verify the installer USB against the local build: every file hashed (SHA-256), plus key checks.
usage: python verify_usb.py <OPENCORE drive> <MACOS15 drive>   e.g. D: F:"""
import hashlib, os, plistlib, sys
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # repo root

H = REPO
d1, d2 = sys.argv[1].rstrip("\\") + "\\", sys.argv[2].rstrip("\\") + "\\"
bad = []

def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(8 << 20), b""):
            h.update(b)
    return h.hexdigest()

def compare_tree(src, dst, label):
    n = 0
    for root, _, files in os.walk(src):
        for fn in files:
            s = os.path.join(root, fn)
            t = os.path.join(dst, os.path.relpath(s, src))
            n += 1
            if not os.path.exists(t):
                bad.append(f"{label}: missing {os.path.relpath(s, src)}")
            elif sha(s) != sha(t):
                bad.append(f"{label}: hash mismatch {os.path.relpath(s, src)}")
    print(f"{label}: {n} files checked")

compare_tree(os.path.join(H, "USB", "P1_OPENCORE", "EFI"), d1 + "EFI", "OPENCORE/EFI")
compare_tree(os.path.join(H, "work", "recovery"), d1 + "com.apple.recovery.boot", "OPENCORE/recovery")
compare_tree(os.path.join(H, "USB", "P2_MACOS15"), d2, "MACOS15")
compare_tree(os.path.join(H, "USB", "P1_OPENCORE", "EFI"), d2 + r"EFI-backup\EFI", "MACOS15/EFI-backup")
pkg = [f for f in os.listdir(os.path.join(H, "macos")) if f.endswith(".pkg")][0]
print("hashing pkg (15.7 GB)...", flush=True)
if sha(os.path.join(H, "macos", pkg)) != sha(d2 + pkg):
    bad.append("MACOS15: pkg hash mismatch")
else:
    print("MACOS15: pkg OK")

c = plistlib.load(open(d1 + r"EFI\OC\config.plist", "rb"))
g = c["PlatformInfo"]["Generic"]
air = [e for e in c["Kernel"]["Add"] if e["BundlePath"] == "AirportItlwm.kext"][0]
print("SMBIOS:", g["SystemProductName"], g["SystemSerialNumber"], "| AirportItlwm enabled:", air["Enabled"],
      air["MinKernel"], "-", air["MaxKernel"], "| SecureBootModel:", c["Misc"]["Security"]["SecureBootModel"])
if g["SystemSerialNumber"] == "W00000000001":
    bad.append("placeholder serial on USB")
for f in (r"EFI\BOOT\BOOTx64.efi", r"EFI\OC\OpenCore.efi", r"com.apple.recovery.boot\.contentDetails"):
    if not os.path.exists(d1 + f):
        bad.append("missing " + f)
sh = open(d2 + "offline-install.sh", "rb").read()
if b"\r\n" in sh:
    bad.append("offline-install.sh has CRLF line endings")
print("\nUSB VERIFIED" if not bad else "\nPROBLEMS:\n  " + "\n  ".join(bad))
sys.exit(1 if bad else 0)

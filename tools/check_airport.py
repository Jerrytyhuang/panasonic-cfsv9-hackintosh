import re, plistlib, os
b = open(r"C:\Users\pikachu\Hackintosh\work\AirportItlwm-2.4.0-x360\AirportItlwm.kext\Contents\MacOS\AirportItlwm", "rb").read()
fws = sorted(set(m.decode() for m in re.findall(rb"iwlwifi-[A-Za-z0-9\-]+\.ucode", b)))
print("firmware blobs:", len(fws))
for f in fws:
    if any(s in f for s in ("Qu", "cc-a0", "so-")):
        print("  ", f)
print("PCI 0x02F0 (AX201 Comet Lake CNVi) id in binary:", b"\xf0\x02" in b)
c = plistlib.load(open(r"C:\Users\pikachu\Hackintosh\work\x360repo\EFI\OC\config.plist", "rb"))
for e in c["Kernel"]["Add"]:
    if "Airport" in e["BundlePath"]:
        print({k: e[k] for k in ("BundlePath", "Enabled", "MinKernel", "MaxKernel", "ExecutablePath", "Arch")})
order = [e["BundlePath"] for e in c["Kernel"]["Add"] if e["Enabled"]]
print("enabled order:", order)

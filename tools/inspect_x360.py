import plistlib, os
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # repo root
o = os.path.join(REPO, r"work\x360repo")
for k in ("AirportItlwm", "itlwm"):
    p = plistlib.load(open(os.path.join(o, "EFI", "OC", "Kexts", k + ".kext", "Contents", "Info.plist"), "rb"))
    print("==", k, {x: p.get(x) for x in ("CFBundleShortVersionString", "CFBundleVersion", "CFBundleExecutable",
                                          "CFBundleGetInfoString", "DTSDKName", "DTPlatformBuild", "BuildMachineOSBuild")})
    print("   libs:", p.get("OSBundleLibraries", {}))
    print("   git/other keys:", {x: p[x] for x in p if any(s in x for s in ("Git", "Commit", "Build", "Date"))})
c = plistlib.load(open(os.path.join(o, "EFI", "OC", "config.plist"), "rb"))
for e in c["Kernel"]["Add"]:
    if any(s in e["BundlePath"] for s in ("itlwm", "Bluetooth", "BTPatcher", "BlueTool")):
        print({x: e[x] for x in ("BundlePath", "Enabled", "MinKernel", "MaxKernel", "ExecutablePath")})
print("SecureBootModel:", c["Misc"]["Security"]["SecureBootModel"])
print("Kernel Block:", [(b.get("Identifier"), b.get("Enabled"), b.get("Comment")) for b in c["Kernel"]["Block"]])
print("Kernel Force:", [(b.get("Identifier"), b.get("Enabled")) for b in c["Kernel"]["Force"]])
print("Kernel Patch:", [(b.get("Comment"), b.get("Enabled")) for b in c["Kernel"]["Patch"]])
print("boot-args:", c["NVRAM"]["Add"]["7C436110-AB2A-4BBB-A880-FE41995C9F82"].get("boot-args"))
print("csr:", c["NVRAM"]["Add"]["7C436110-AB2A-4BBB-A880-FE41995C9F82"].get("csr-active-config"))

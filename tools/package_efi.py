"""Zip the OpenCore EFI for a GitHub release, with this machine's identity removed.

PlatformInfo -> Generic: SystemSerialNumber, MLB and SystemUUID are emptied and ROM is zeroed, so the
download carries no serial numbers or MAC address. Fill them in with gen_smbios.ps1 (Windows) or
GenSMBIOS / macserial before using the EFI.

LICENSE, THIRD_PARTY_NOTICES.md and licenses/ are added next to EFI/ in the zip.

Usage:  python3 -I tools/package_efi.py [output-dir]      (default: dist/)
"""
import os, plistlib, shutil, sys, tempfile, zipfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EFI = os.path.join(REPO, "USB", "P1_OPENCORE", "EFI")


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(REPO, "dist")
    os.makedirs(out_dir, exist_ok=True)
    with open(os.path.join(EFI, "OC", "config.plist"), "rb") as f:
        cfg = plistlib.load(f)
    version = "1.0.8"
    g = cfg["PlatformInfo"]["Generic"]
    for k in ("SystemSerialNumber", "MLB", "SystemUUID"):
        g[k] = ""
    g["ROM"] = bytes(6)

    name = f"CF-SV9-OpenCore-{version}-EFI"
    out = os.path.join(out_dir, name + ".zip")
    with tempfile.TemporaryDirectory() as tmp:
        dst = os.path.join(tmp, "EFI")
        shutil.copytree(EFI, dst, ignore=shutil.ignore_patterns(".DS_Store", "._*"))
        with open(os.path.join(dst, "OC", "config.plist"), "wb") as f:
            plistlib.dump(cfg, f, sort_keys=False)
        if os.path.exists(out):
            os.remove(out)
        # licenses travel with the binaries (GPL-2.0 / GPL-3.0 / APSL kexts are redistributed in EFI/OC/Kexts)
        for f in ("LICENSE", "THIRD_PARTY_NOTICES.md"):
            shutil.copy2(os.path.join(REPO, f), tmp)
        shutil.copytree(os.path.join(REPO, "licenses"), os.path.join(tmp, "licenses"))
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
            for root, _, files in os.walk(tmp):
                for fn in sorted(files):
                    p = os.path.join(root, fn)
                    z.write(p, os.path.relpath(p, tmp))
    print(out, os.path.getsize(out), "bytes")


if __name__ == "__main__":
    main()

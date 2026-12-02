"""Download latest OpenCore + kext releases for Panasonic CF-SV9 (Comet Lake) Hackintosh."""
import json, os, re, sys, urllib.request, zipfile, shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DL = os.path.join(ROOT, "downloads")
os.makedirs(DL, exist_ok=True)

# (repo, regex for asset name)
REPOS = [
    ("acidanthera/OpenCorePkg", r"OpenCore-.*-RELEASE\.zip$"),
    ("acidanthera/Lilu", r"Lilu-.*-RELEASE\.zip$"),
    ("acidanthera/WhateverGreen", r"WhateverGreen-.*-RELEASE\.zip$"),
    ("acidanthera/AppleALC", r"AppleALC-.*-RELEASE\.zip$"),
    ("acidanthera/VirtualSMC", r"VirtualSMC-.*-RELEASE\.zip$"),
    ("acidanthera/NVMeFix", r"NVMeFix-.*-RELEASE\.zip$"),
    ("acidanthera/VoodooPS2", r"VoodooPS2Controller-.*-RELEASE\.zip$"),
    ("acidanthera/IntelMausi", r"IntelMausi-.*-RELEASE\.zip$"),
    ("acidanthera/BrcmPatchRAM", r"BrcmPatchRAM-.*-RELEASE\.zip$"),
    ("acidanthera/BrightnessKeys", r"BrightnessKeys-.*-RELEASE\.zip$"),
    ("acidanthera/RestrictEvents", r"RestrictEvents-.*-RELEASE\.zip$"),
    ("acidanthera/CryptexFixup", r"CryptexFixup-.*-RELEASE\.zip$"),
    ("1Revenger1/ECEnabler", r"ECEnabler-.*-RELEASE\.zip$"),
    ("VoodooI2C/VoodooI2C", r"VoodooI2C-.*\.zip$"),
    ("VoodooSMBus/VoodooRMI", r"VoodooRMI-.*-RELEASE\.zip$"),
    ("OpenIntelWireless/itlwm", r"AirportItlwm.*Sequoia.*\.zip$"),
    ("OpenIntelWireless/IntelBluetoothFirmware", r"IntelBluetoothFirmware-.*\.zip$"),
    ("USBToolBox/kext", r"USBToolBox-.*-RELEASE\.zip$"),
    ("USBToolBox/tool", r"Windows\.exe$"),
    ("corpnewt/SSDTTime", None),  # source zipball
    ("corpnewt/ProperTree", None),
    ("corpnewt/GenSMBIOS", None),
]

HDR = {"User-Agent": "hackintosh-fetch", "Accept": "application/vnd.github+json"}


def get(url):
    req = urllib.request.Request(url, headers=HDR)
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def download(url, dest):
    if os.path.exists(dest) and os.path.getsize(dest) > 0:
        print("  exists", os.path.basename(dest))
        return
    req = urllib.request.Request(url, headers={"User-Agent": "hackintosh-fetch"})
    with urllib.request.urlopen(req, timeout=300) as r, open(dest + ".part", "wb") as f:
        shutil.copyfileobj(r, f)
    os.replace(dest + ".part", dest)
    print("  got", os.path.basename(dest))


def main():
    manifest = {}
    for repo, pat in REPOS:
        name = repo.split("/")[1]
        try:
            if pat is None:
                # default branch zip (these tools are script repos)
                url = f"https://github.com/{repo}/archive/refs/heads/master.zip"
                try:
                    download(url, os.path.join(DL, f"{name}-master.zip"))
                except Exception:
                    url = f"https://github.com/{repo}/archive/refs/heads/main.zip"
                    download(url, os.path.join(DL, f"{name}-master.zip"))
                manifest[repo] = "master"
                continue
            rel = json.loads(get(f"https://api.github.com/repos/{repo}/releases/latest"))
            assets = [a for a in rel["assets"] if re.search(pat, a["name"])]
            if not assets:
                # itlwm may tag Sequoia builds on a pre-release; scan recent releases
                rels = json.loads(get(f"https://api.github.com/repos/{repo}/releases?per_page=10"))
                for r2 in rels:
                    assets = [a for a in r2["assets"] if re.search(pat, a["name"])]
                    if assets:
                        rel = r2
                        break
            if not assets:
                print(f"!! {repo}: no asset matching {pat}")
                continue
            a = assets[0]
            print(f"{repo} {rel['tag_name']} -> {a['name']}")
            download(a["browser_download_url"], os.path.join(DL, a["name"]))
            manifest[repo] = {"tag": rel["tag_name"], "asset": a["name"]}
        except Exception as e:
            print(f"!! {repo}: {e}")
    with open(os.path.join(DL, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=2)


if __name__ == "__main__":
    main()

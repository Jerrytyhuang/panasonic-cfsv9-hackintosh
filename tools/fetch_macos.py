"""Find and download the latest macOS 15 (Sequoia) full installer (InstallAssistant.pkg)
from Apple's public software update catalog. Resumable.

usage: python fetch_macos.py [list|download] [major=15]
"""
import gzip, os, plistlib, re, sys, urllib.request, hashlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "macos")
os.makedirs(OUT, exist_ok=True)

CATALOG = ("https://swscan.apple.com/content/catalogs/others/"
           "index-26-15-14-13-12-10.16-10.15-10.14-10.13-10.12-10.11-10.10-10.9"
           "-mountainlion-lion-snowleopard-leopard.merged-1.sucatalog.gz")
UA = {"User-Agent": "Software%20Update"}


def fetch(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def find_installers(major):
    raw = fetch(CATALOG)
    try:
        raw = gzip.decompress(raw)
    except OSError:
        pass
    cat = plistlib.loads(raw)
    found = []
    for pid, p in cat.get("Products", {}).items():
        pkgs = p.get("Packages", [])
        ia = [x for x in pkgs if x.get("URL", "").endswith("InstallAssistant.pkg")]
        if not ia:
            continue
        info_url = p.get("ExtendedMetaInfo", {}).get("InstallAssistantPackageIdentifiers")
        dist = p.get("Distributions", {}).get("English")
        ver = build = title = None
        if dist:
            try:
                d = fetch(dist).decode("utf-8", "ignore")
                m = re.search(r"<key>VERSION</key>\s*<string>([^<]+)</string>", d)
                b = re.search(r"<key>BUILD</key>\s*<string>([^<]+)</string>", d)
                t = re.search(r"suDisabledGroupID=\"([^\"]+)\"", d) or re.search(r"<title>([^<]+)</title>", d)
                ver = m and m.group(1); build = b and b.group(1); title = t and t.group(1)
            except Exception:
                pass
        if ver and ver.split(".")[0] == str(major):
            found.append({"pid": pid, "version": ver, "build": build, "title": title,
                          "url": ia[0]["URL"], "size": ia[0].get("Size", 0),
                          "date": p.get("PostDate")})
    def key(x):
        return [int(n) if n.isdigit() else 0 for n in x["version"].split(".")]
    found.sort(key=key, reverse=True)
    return found


def download(url, dest, size):
    have = os.path.getsize(dest) if os.path.exists(dest) else 0
    if size and have == size:
        print("already complete:", dest); return
    hdr = dict(UA)
    if have:
        hdr["Range"] = f"bytes={have}-"
    req = urllib.request.Request(url, headers=hdr)
    with urllib.request.urlopen(req, timeout=300) as r, open(dest, "ab" if have else "wb") as f:
        done = have; last = -1
        while True:
            chunk = r.read(8 * 1024 * 1024)
            if not chunk:
                break
            f.write(chunk); done += len(chunk)
            pct = int(done * 100 / size) if size else 0
            if pct != last:
                print(f"{pct}% {done/1e9:.2f}/{size/1e9:.2f} GB", flush=True); last = pct
    if size and os.path.getsize(dest) != size:
        raise SystemExit("size mismatch, rerun to resume")
    print("done:", dest)


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "list"
    major = sys.argv[2] if len(sys.argv) > 2 else "15"
    inst = find_installers(major)
    for i in inst:
        print(f"{i['version']} ({i['build']}) {i['size']/1e9:.2f}GB {i['date']} {i['url']}")
    if mode == "download":
        if not inst:
            raise SystemExit("no installer found")
        top = inst[0]
        dest = os.path.join(OUT, f"InstallAssistant-{top['version']}-{top['build']}.pkg")
        print("downloading", top["version"], top["build"])
        download(top["url"], dest, top["size"])

"""Own implementation of Apple's macOS Recovery download protocol (osrecovery.apple.com).
Downloads BaseSystem.dmg + BaseSystem.chunklist and verifies the dmg against the chunklist.

usage: python fetch_recovery.py <outdir> [board-id] [os=default|latest]
Sequoia (15): board Mac-937A206F2EE63C01 (MacBookPro15,1 tops out at macOS 15).
"""
import hashlib, os, random, struct, sys, urllib.request

OUT = sys.argv[1]
BOARD = sys.argv[2] if len(sys.argv) > 2 else "Mac-937A206F2EE63C01"
OSTYPE = sys.argv[3] if len(sys.argv) > 3 else "default"
MLB = "00000000000000000"
HOST = "osrecovery.apple.com"
UA = "InternetRecovery/1.0"

def rhex(n):
    return "".join(random.choice("0123456789ABCDEF") for _ in range(n))

def session():
    req = urllib.request.Request(f"http://{HOST}/", headers={"Host": HOST, "Connection": "close", "User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as r:
        for h in r.headers.get_all("Set-Cookie") or []:
            for part in h.split(";"):
                if part.strip().startswith("session="):
                    return part.strip()
    raise SystemExit("no session cookie")

def image_info(sess):
    body = "\n".join([f"cid={rhex(16)}", f"sn={MLB}", f"bid={BOARD}", f"k={rhex(64)}", f"fg={rhex(64)}", f"os={OSTYPE}"])
    req = urllib.request.Request(f"http://{HOST}/InstallationPayload/RecoveryImage", data=body.encode(),
                                 headers={"Host": HOST, "Connection": "close", "User-Agent": UA,
                                          "Cookie": sess, "Content-Type": "text/plain"}, method="POST")
    with urllib.request.urlopen(req, timeout=60) as r:
        text = r.read().decode()
    info = {}
    for line in text.splitlines():
        if ": " in line:
            k, v = line.split(": ", 1); info[k] = v
    return info

def download(url, token, dest):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Cookie": f"AssetToken={token}"})
    with urllib.request.urlopen(req, timeout=300) as r, open(dest, "wb") as f:
        total = int(r.headers.get("Content-Length", 0)); done = 0; last = -1
        while True:
            b = r.read(4 << 20)
            if not b: break
            f.write(b); done += len(b)
            pct = done * 100 // total if total else 0
            if pct // 10 != last:
                last = pct // 10; print(f"  {os.path.basename(dest)} {pct}%", flush=True)

def verify(dmg, cl):
    data = open(cl, "rb").read()
    magic, hsize, ver, cm, sm, _p, count, coff, soff = struct.unpack_from("<4sIBBBBQQQ", data, 0)
    assert magic == b"CNKL"
    chunks = [struct.unpack_from("<I32s", data, coff + i * 36) for i in range(count)]
    if sum(c[0] for c in chunks) != os.path.getsize(dmg):
        return False
    with open(dmg, "rb") as f:
        return all(hashlib.sha256(f.read(s)).digest() == h for s, h in chunks)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    import time, urllib.error
    sess = session()
    for attempt in range(8):
        try:
            info = image_info(sess)
            break
        except urllib.error.HTTPError as e:
            print(f"attempt {attempt + 1}: HTTP {e.code}, retrying", flush=True)
            time.sleep(2)
            if attempt % 2:
                sess = session()
    else:
        raise SystemExit("recovery server kept refusing")
    for k in ("AP", "AU", "CU"):
        print(k, info.get(k))
    dmg = os.path.join(OUT, "BaseSystem.dmg"); cl = os.path.join(OUT, "BaseSystem.chunklist")
    download(info["CU"], info["CT"], cl)
    download(info["AU"], info["AT"], dmg)
    ok = verify(dmg, cl)
    print("VERIFIED" if ok else "MISMATCH")
    sys.exit(0 if ok else 1)

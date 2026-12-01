"""Extract x86_64 BaseSystem.dmg + chunklist from the macOS update zip and verify
the chunklist hashes match the dmg (OpenCore verifies these when DmgLoading=Signed)."""
import hashlib, os, struct, sys, zipfile

zpath, outdir = sys.argv[1], sys.argv[2]
os.makedirs(outdir, exist_ok=True)
z = zipfile.ZipFile(zpath)

def extract(member, dest):
    with z.open(member) as src, open(dest, "wb") as dst:
        while True:
            b = src.read(16 << 20)
            if not b:
                break
            dst.write(b)

dmg = os.path.join(outdir, "BaseSystem.dmg")
cl = os.path.join(outdir, "BaseSystem.chunklist")
extract("AssetData/Restore/BaseSystem.chunklist", cl)
extract("AssetData/payloadv2/basesystem_patches/x86_64BaseSystem.dmg", dmg)

data = open(cl, "rb").read()
magic, hsize, ver, cmeth, smeth, _pad, count, coff, soff = struct.unpack_from("<4sIBBBBQQQ", data, 0)
assert magic == b"CNKL", magic
chunks = [struct.unpack_from("<I32s", data, coff + i * 36) for i in range(count)]
total = sum(c[0] for c in chunks)
print(f"chunklist: {count} chunks, covers {total} bytes; dmg size {os.path.getsize(dmg)}")
ok = total == os.path.getsize(dmg)
if ok:
    with open(dmg, "rb") as f:
        for i, (size, h) in enumerate(chunks):
            if hashlib.sha256(f.read(size)).digest() != h:
                ok = False
                print("hash mismatch at chunk", i)
                break
print("VERIFIED" if ok else "MISMATCH")
sys.exit(0 if ok else 1)

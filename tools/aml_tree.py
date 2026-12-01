"""Minimal read-only AML walker: prints Scope/Device/Method/Name hierarchy and
decodes simple Name(_UPC/_ADR, ...) packages. Not a full decompiler."""
import sys, struct

def pkglen(d, i):
    b0 = d[i]; n = b0 >> 6
    if n == 0:
        return b0 & 0x3F, i + 1
    v = b0 & 0x0F
    for k in range(n):
        v |= d[i + 1 + k] << (4 + 8 * k)
    return v, i + 1 + n

def namestring(d, i):
    s = ""
    while d[i] in (0x5C, 0x5E):
        s += chr(d[i]); i += 1
    if d[i] == 0x00:
        return s, i + 1
    if d[i] == 0x2E:
        cnt = 2; i += 1
    elif d[i] == 0x2F:
        cnt = d[i + 1]; i += 2
    else:
        cnt = 1
    segs = []
    for _ in range(cnt):
        segs.append(d[i:i + 4].decode("latin1")); i += 4
    return s + ".".join(segs), i

def dataobj(d, i):
    op = d[i]
    if op == 0x00: return 0, i + 1
    if op == 0x01: return 1, i + 1
    if op == 0xFF: return 0xFF, i + 1  # OnesOp
    if op == 0x0A: return d[i + 1], i + 2
    if op == 0x0B: return struct.unpack_from("<H", d, i + 1)[0], i + 3
    if op == 0x0C: return struct.unpack_from("<I", d, i + 1)[0], i + 5
    if op == 0x0E: return struct.unpack_from("<Q", d, i + 1)[0], i + 9
    if op == 0x0D:
        j = d.index(0, i + 1); return d[i + 1:j].decode("latin1"), j + 1
    if op == 0x12:  # Package
        L, j = pkglen(d, i + 1); end = i + 1 + L
        n = d[j]; j += 1; items = []
        while j < end:
            try:
                v, j = dataobj(d, j)
            except Exception:
                v, j = "?", end
            items.append(v)
        return items, end
    if op == 0x11:  # Buffer
        L, j = pkglen(d, i + 1); return f"Buffer[{L}]", i + 1 + L
    # name reference
    if chr(op).isalpha() or op in (0x5C, 0x5E, 0x5F, 0x2E, 0x2F):
        s, j = namestring(d, i); return f"<{s}>", j
    raise ValueError(hex(op))

def walk(d, i, end, depth, out):
    while i < end:
        op = d[i]
        try:
            if op == 0x10 or (op == 0x5B and d[i + 1] == 0x82):  # Scope / Device
                k = i + (1 if op == 0x10 else 2)
                L, j = pkglen(d, k); blk_end = k + L
                name, j = namestring(d, j)
                out.append(("  " * depth) + ("Scope " if op == 0x10 else "Device ") + name)
                walk(d, j, blk_end, depth + 1, out); i = blk_end; continue
            if op == 0x14:  # Method
                L, j = pkglen(d, i + 1); blk_end = i + 1 + L
                name, j = namestring(d, j)
                body = d[j + 1:blk_end]
                refs = sorted(set(x for x in ["_UPC", "_PLD", "GUPC", "TUPC", "UPCP", "PLDP"] if x.encode() in body))
                out.append(("  " * depth) + f"Method {name} {refs if refs else ''} raw={body[:40].hex()}")
                i = blk_end; continue
            if op == 0x08:  # Name
                name, j = namestring(d, i + 1)
                v, j2 = dataobj(d, j)
                out.append(("  " * depth) + f"Name {name} = {v}")
                i = j2; continue
            if op == 0xA0 or op == 0xA1:  # If / Else
                L, j = pkglen(d, i + 1); blk_end = i + 1 + L
                walk(d, j, blk_end, depth, out); i = blk_end; continue
            if op == 0x15:  # External
                name, j = namestring(d, i + 1); i = j + 2; continue
        except Exception:
            pass
        i += 1

if __name__ == "__main__":
    d = open(sys.argv[1], "rb").read()
    out = []
    walk(d, 36, len(d), 0, out)
    print("\n".join(out))

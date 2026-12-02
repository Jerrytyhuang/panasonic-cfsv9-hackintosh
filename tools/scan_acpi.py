"""Read-only scan of dumped ACPI tables for device names relevant to Hackintosh SSDTs."""
import glob, os, re, sys
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # repo root

ACPI = os.path.join(REPO, r"work\acpi")
tables = {os.path.basename(p): open(p, "rb").read() for p in sorted(glob.glob(os.path.join(ACPI, "*.aml")))}
dsdt = next(v for k, v in tables.items() if k.startswith("DSDT"))

def count(seg, data):
    return data.count(seg.encode())

print("== NameSeg presence (DSDT count / any SSDT)")
for seg in ["LPCB", "LPC0", "LPCE", "EC0_", "EC__", "H_EC", "ECDV", "PGEC", "GFX0", "IGPU", "AWAC", "STAS",
            "RTC_", "HPET", "I2C0", "I2C1", "I2C2", "TPD0", "TPL1", "TPAD", "TCPD", "GPI0", "GPIO", "SBRG",
            "GPEN", "GPHD", "PS2K", "PS2M", "KBD_", "HDEF", "HDAS", "XHC_", "XHCI", "PR00", "CPU0", "PNLF",
            "SBUS", "SMBU", "MCHC", "PMCR", "DMAC", "MEM2", "PPMC", "XOSI", "OSYS", "ALSD", "ALS0", "ARTC",
            "PWRB", "SLPB", "LID0", "LID_", "ADP1", "AC__", "ACAD", "BAT0", "BAT1", "BATC", "RP05", "RP09",
            "PXSX", "PEG0", "GLAN", "IMEI", "HECI", "CNVW", "_STA"]:
    d = count(seg, dsdt); s = sum(count(seg, v) for k, v in tables.items() if not k.startswith("DSDT"))
    if d or s:
        print(f"  {seg}: DSDT={d} SSDT={s}")

print("== _OSI strings")
for m in sorted(set(re.findall(rb"(Windows 20\d\d(?:\.\d)?|Linux|Darwin|FreeBSD)", dsdt))):
    print("  ", m.decode())

print("== PNP / HID strings")
eisa = set(re.findall(rb"(PNP0[A-F0-9]{3}|ACPI[A-F0-9]{4}|INT[0-9A-F]{4}|MAT[0-9A-F]{4}|SYNA[0-9A-F]{4}|MSFT[0-9A-F]{4})", b"".join(tables.values())))
print("  ", " ".join(sorted(x.decode() for x in eisa)))

def ctx(seg, data, n=3, w=48):
    out = []
    for m in re.finditer(re.escape(seg.encode()), data):
        s = max(0, m.start() - w); e = m.end() + w
        out.append(re.sub(rb"[^\x20-\x7e]", b".", data[s:e]).decode())
        if len(out) >= n: break
    return out

for seg in ["PNP0C09", "PNP0303", "SYNA0102", "MAT0024", "ACPI000E", "PNP0B00", "STAS", "PNP0C0D"]:
    for name, data in tables.items():
        for c in ctx(seg, data, 2):
            print(f"-- {seg} in {name}: {c}")

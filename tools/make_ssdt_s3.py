"""Generate SSDT-S3.aml for the Panasonic CF-SV9 (no iasl needed).

Why: the CF-SV9 BIOS is Modern Standby only. Its DSDT defines _S0_, _S4_, _S5_ but no _S3_, and the FACP
has LOW_POWER_S0_IDLE_CAPABLE set. macOS cannot use S0ix, so with no S3 it never sleeps: closing the lid or
pressing the power button does nothing (Notify(LID0,0x80) in _Q85 and Notify(PWRB,0x80) both reach macOS).

This table only declares the S3 sleep state, equivalent to:

    DefinitionBlock ("", "SSDT", 2, "ACDT", "SsdtS3", 0x00000000)
    {
        Name (\_S3, Package (0x04) { 0x05, 0x05, Zero, Zero })   // SLP_TYP 5 = S3 on Intel PCH
    }

Usage:  python3 -I tools/make_ssdt_s3.py [output.aml]
"""
import struct, sys, os

def build():
    # Name(\_S3_, Package(4){ 0x05, 0x05, Zero, Zero })
    elements = bytes([0x04,              # NumElements
                      0x0A, 0x05,        # BytePrefix 0x05  (SLP_TYPa)
                      0x0A, 0x05,        # BytePrefix 0x05  (SLP_TYPb)
                      0x00, 0x00])       # Zero, Zero (reserved)
    pkg = bytes([0x12, len(elements) + 1]) + elements          # PackageOp, PkgLength (1 byte, includes itself)
    body = bytes([0x08]) + b"\\_S3_" + pkg                       # NameOp, RootChar + NameSeg
    length = 36 + len(body)
    hdr = bytearray(struct.pack("<4sIBB6s8sI4sI", b"SSDT", length, 2, 0, b"ACDT  ", b"SsdtS3\0\0", 0,
                                b"INTL", 0x20200925))
    table = bytearray(hdr + body)
    table[9] = (-sum(table)) & 0xFF                              # checksum: whole table sums to 0 mod 256
    assert sum(table) % 256 == 0 and len(table) == length
    return bytes(table)

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "USB", "P1_OPENCORE", "EFI", "OC", "ACPI",
        "SSDT-S3.aml")
    data = build()
    with open(out, "wb") as f:
        f.write(data)
    print(out, len(data), "bytes:", data.hex())

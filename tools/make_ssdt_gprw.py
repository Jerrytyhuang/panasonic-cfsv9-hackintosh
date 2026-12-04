"""Generate SSDT-GPRW.aml for the Panasonic CF-SV9 (no iasl needed): fix instant wake after sleep.

With SSDT-S3 the machine enters S3 ('Clamshell Sleep') but wakes again ~5 s later ("DarkWake from
Invalid ... due to /HID Activity"). The DSDT method \GPRW (root scope, 2 args) builds every device's _PRW;
GPE 0x6D (USB xHCI / HDA / LAN / CNVi PME) is the classic instant-wake source on 300/400-series PCH.

Pair with the ACPI patch (DSDT only, Count 1):  Find 47505257 02 ("GPRW" + Method flags 2)
                                                 Replace 58505257 02 ("XPRW")
so the original method becomes \XPRW and this one takes its place:

    DefinitionBlock ("", "SSDT", 2, "ACDT", "SsdtGprw", 0x00000000)
    {
        Method (GPRW, 2, NotSerialized)
        {
            If ((0x6D == Arg0))
            {
                Return (Package (0x02) { 0x6D, Zero })   // GPE 0x6D may not wake the system
            }
            Return (XPRW (Arg0, Arg1))                    // everything else unchanged
        }
    }

No _OSI("Darwin") guard: this config renames _OSI to XOSI in the tables. Boot Windows from the firmware
boot menu, not through OpenCore, or Windows gets these ACPI changes too (see README, Windows section).

Usage:  python3 -I tools/make_ssdt_gprw.py [output.aml]
"""
import struct, sys, os

def pkg(op, body):
    """op + 1-byte PkgLength (includes itself) + body"""
    n = len(body) + 1
    assert n < 0x40, "body too long for 1-byte PkgLength"
    return bytes(op) + bytes([n]) + body

def build():
    package = pkg([0x12], bytes([0x02, 0x0A, 0x6D, 0x00]))                 # Package(2){0x6D, Zero}
    if_body = bytes([0x93, 0x0A, 0x6D, 0x68]) + bytes([0xA4]) + package     # LEqual(0x6D, Arg0)  Return(pkg)
    term_if = pkg([0xA0], if_body)                                          # If (...) { ... }
    ret_x = bytes([0xA4]) + b"XPRW" + bytes([0x68, 0x69])                   # Return(XPRW(Arg0, Arg1))
    method = pkg([0x14], b"GPRW" + bytes([0x02]) + term_if + ret_x)         # Method(GPRW, 2, NotSerialized)
    length = 36 + len(method)
    hdr = struct.pack("<4sIBB6s8sI4sI", b"SSDT", length, 2, 0, b"ACDT  ", b"SsdtGprw", 0, b"INTL", 0x20200925)
    table = bytearray(hdr + method)
    table[9] = (-sum(table)) & 0xFF
    assert sum(table) % 256 == 0 and len(table) == length
    return bytes(table)

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "USB", "P1_OPENCORE", "EFI", "OC", "ACPI",
        "SSDT-GPRW.aml")
    data = build()
    with open(out, "wb") as f:
        f.write(data)
    print(out, len(data), "bytes:", data.hex())

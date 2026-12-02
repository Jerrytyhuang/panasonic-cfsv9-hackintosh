"""Generate SSDT-ECSLEEP.aml for the Panasonic CF-SV9 (no iasl needed): tell the EC about S3 like Windows does.

On Windows (Modern Standby) the Panasonic EC learns about standby through the PEPD (PNP0D80) _DSM, which
calls \\_SB.PCI0.LPCB.EC0.EC54(x) = write EC register 0x0A:

    _DSM fn 3  display off   -> EC54(0x80)
    _DSM fn 5  sleep entry   -> EC54(0x83)
    _DSM fn 6  sleep exit    -> EC54(0x80)
    _DSM fn 4  display on    -> EC54(0x00)

macOS uses S3 (see SSDT-S3) and never calls that _DSM, so the EC never sees "standby": no Panasonic
standby/resume beep (and probably no standby LED). This table replays the same sequence around S3.

Pair with two ACPI patches (DSDT only, Count 1):
    Find 5F505453 01 ("_PTS" + flags 1)  Replace 5A505453 01 ("ZPTS")
    Find 5F57414B 01 ("_WAK" + flags 1)  Replace 5A57414B 01 ("ZWAK")

    DefinitionBlock ("", "SSDT", 2, "ACDT", "EcSleep", 0x00000000)
    {
        Method (_PTS, 1, NotSerialized)
        {
            If ((Arg0 == 0x03))
            {
                \\_SB.PCI0.LPCB.EC0.EC54 (0x80)    // display off
                \\_SB.PCI0.LPCB.EC0.EC54 (0x83)    // sleep entry
            }
            ZPTS (Arg0)
        }
        Method (_WAK, 1, NotSerialized)
        {
            Local0 = ZWAK (Arg0)
            If ((Arg0 == 0x03))
            {
                \\_SB.PCI0.LPCB.EC0.EC54 (0x80)    // sleep exit
                \\_SB.PCI0.LPCB.EC0.EC54 (Zero)    // display on
            }
            Return (Local0)
        }
    }

Usage:  python3 -I tools/make_ssdt_ecsleep.py [output.aml]
"""
import struct, sys, os

def pkglen(n_body):
    """Encode PkgLength for a body of n_body bytes (PkgLength counts its own bytes too)."""
    if n_body + 1 < 0x40:
        return bytes([n_body + 1])
    total = n_body + 2
    assert total < 0x1000
    return bytes([0x40 | (total & 0x0F), total >> 4])

def pkg(op, body):
    return bytes(op) + pkglen(len(body)) + body

EC54 = bytes([0x5C, 0x2F, 0x05]) + b"_SB_PCI0LPCBEC0_EC54"      # \_SB.PCI0.LPCB.EC0.EC54

def ec54(value):
    arg = bytes([0x00]) if value == 0 else bytes([0x0A, value])  # Zero / BytePrefix value
    return EC54 + arg

ARG0_IS_3 = bytes([0x93, 0x68, 0x0A, 0x03])                      # LEqual(Arg0, 0x03)

def build():
    pts = pkg([0x14], b"_PTS" + bytes([0x01])
              + pkg([0xA0], ARG0_IS_3 + ec54(0x80) + ec54(0x83))
              + b"ZPTS" + bytes([0x68]))                           # ZPTS(Arg0)
    wak = pkg([0x14], b"_WAK" + bytes([0x01])
              + bytes([0x70]) + b"ZWAK" + bytes([0x68, 0x60])      # Store(ZWAK(Arg0), Local0)
              + pkg([0xA0], ARG0_IS_3 + ec54(0x80) + ec54(0x00))
              + bytes([0xA4, 0x60]))                               # Return(Local0)
    body = pts + wak
    length = 36 + len(body)
    hdr = struct.pack("<4sIBB6s8sI4sI", b"SSDT", length, 2, 0, b"ACDT  ", b"EcSleep\0", 0, b"INTL", 0x20200925)
    table = bytearray(hdr + body)
    table[9] = (-sum(table)) & 0xFF
    assert sum(table) % 256 == 0 and len(table) == length
    return bytes(table)

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "USB", "P1_OPENCORE", "EFI", "OC", "ACPI",
        "SSDT-ECSLEEP.aml")
    data = build()
    with open(out, "wb") as f:
        f.write(data)
    print(out, len(data), "bytes:", data.hex())

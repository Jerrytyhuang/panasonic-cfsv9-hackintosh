"""Assemble OpenCore EFI for Panasonic Let's note CF-SV9 (i5-10210U Comet Lake-U) -> macOS 15 Sequoia.

Output: C:\\Users\\pikachu\\Hackintosh\\USB\\P1_OPENCORE  (copy to FAT32 partition)
        C:\\Users\\pikachu\\Hackintosh\\USB\\P2_MACOS15    (copy to exFAT partition)
"""
import os, plistlib, shutil, uuid, glob

H = r"C:\Users\pikachu\Hackintosh"
W = os.path.join(H, "work")
OC = os.path.join(W, "OpenCore-1.0.8-RELEASE")
OUT1 = os.path.join(H, "USB", "P1_OPENCORE")
EFI = os.path.join(OUT1, "EFI")
OCD = os.path.join(EFI, "OC")

ROM_MAC = "4C364E4292C8"  # I219-V MAC, used as PlatformInfo ROM
SMBIOS = "MacBookPro16,2"

# ---------------------------------------------------------------- layout
if os.path.exists(OUT1):
    shutil.rmtree(OUT1)
shutil.copytree(os.path.join(OC, "X64", "EFI", "BOOT"), os.path.join(EFI, "BOOT"))
os.makedirs(OCD)
shutil.copy2(os.path.join(OC, "X64", "EFI", "OC", "OpenCore.efi"), OCD)
for d in ("ACPI", "Drivers", "Kexts", "Tools", "Resources"):
    os.makedirs(os.path.join(OCD, d), exist_ok=True)

# Drivers
drv_src = os.path.join(OC, "X64", "EFI", "OC", "Drivers")
for f in ("OpenRuntime.efi", "OpenCanopy.efi", "ResetNvramEntry.efi"):
    shutil.copy2(os.path.join(drv_src, f), os.path.join(OCD, "Drivers"))
ocbin = os.path.join(W, "OcBinaryData-master", "OcBinaryData-master")
shutil.copy2(os.path.join(ocbin, "Drivers", "HfsPlus.efi"), os.path.join(OCD, "Drivers"))
# Resources for OpenCanopy GUI picker
shutil.rmtree(os.path.join(OCD, "Resources"))
shutil.copytree(os.path.join(ocbin, "Resources"), os.path.join(OCD, "Resources"))
# Tools
shutil.copy2(os.path.join(OC, "X64", "EFI", "OC", "Tools", "OpenShell.efi"), os.path.join(OCD, "Tools"))

# ---------------------------------------------------------------- ACPI
bins = os.path.join(OC, "Docs", "AcpiSamples", "Binaries")
SSDTS = [
    (os.path.join(bins, "SSDT-PLUG.aml"), "CPU power management (X86PlatformPlugin)"),
    (os.path.join(W, "SSDT-EC-USBX-LAPTOP.aml"), "Fake EC + USBX power (laptop: keeps real EC0)"),
    (os.path.join(bins, "SSDT-AWAC-DISABLE.aml"), "STAS=1: use legacy RTC instead of AWAC"),
    (os.path.join(bins, "SSDT-PMC.aml"), "PMCR for native NVRAM (300/400-series PCH)"),
    (os.path.join(bins, "SSDT-PNLF.aml"), "Backlight control (GFX0, 9B41 in CFL list)"),
    (os.path.join(bins, "SSDT-SBUS-MCHC.aml"), "SMBus + MCHC"),
    (os.path.join(W, "SSDT-XOSI.aml"), "XOSI: report Windows 2015+ so I2C touchpad (TPD0/TPL1) is enabled"),
]
for p, _ in SSDTS:
    d = open(p, "rb").read()
    assert d[:4] == b"SSDT" and sum(d) % 256 == 0, f"bad checksum {p}"
    shutil.copy2(p, os.path.join(OCD, "ACPI"))

# ---------------------------------------------------------------- Kexts
K = os.path.join(OCD, "Kexts")
def kdir(*parts):
    return os.path.join(W, *parts)

COPY = [
    kdir("Lilu-1.7.2-RELEASE", "Lilu.kext"),
    kdir("VirtualSMC-1.3.8-RELEASE", "Kexts", "VirtualSMC.kext"),
    kdir("VirtualSMC-1.3.8-RELEASE", "Kexts", "SMCProcessor.kext"),
    kdir("VirtualSMC-1.3.8-RELEASE", "Kexts", "SMCBatteryManager.kext"),
    kdir("WhateverGreen-1.7.1-RELEASE", "WhateverGreen.kext"),
    kdir("AppleALC-1.9.8-RELEASE", "AppleALC.kext"),
    kdir("ECEnabler-1.0.6-RELEASE", "ECEnabler.kext"),
    kdir("NVMeFix-1.1.3-RELEASE", "NVMeFix.kext"),
    kdir("IntelMausi-1.0.8-RELEASE", "IntelMausi.kext"),
    # Wi-Fi: AirportItlwm 2.4.0 built for macOS 15 (from Jerrytyhuang/hp-x360-830g6-hackintosh, private,
    # verified working on 15.8.3 with Intel AX200; binary contains AX201 QuZ firmware + PCI 8086:02F0)
    kdir("AirportItlwm-2.4.0-x360", "AirportItlwm.kext"),
    kdir("itlwm_v2.3.0_stable.kext", "itlwm.kext"),  # fallback, disabled (use with HeliPort)
    kdir("BrcmPatchRAM-2.7.2-RELEASE", "BlueToolFixup.kext"),
    kdir("IntelBluetooth-v2.4.0", "IntelBTPatcher.kext"),
    kdir("IntelBluetooth-v2.4.0", "IntelBluetoothFirmware.kext"),
    kdir("VoodooPS2Controller-2.3.7-RELEASE", "VoodooPS2Controller.kext"),
    kdir("VoodooI2C-2.9.1-RELEASE", "VoodooI2C.kext"),
    kdir("VoodooI2C-2.9.1-RELEASE", "VoodooI2CHID.kext"),
    kdir("BrightnessKeys-1.0.3-RELEASE", "BrightnessKeys.kext"),
]
def find_kext(p):
    if os.path.isdir(p):
        return p
    hits = glob.glob(os.path.join(os.path.dirname(p), "**", os.path.basename(p)), recursive=True)
    hits = [h for h in hits if "dSYM" not in h]
    assert hits, p
    return hits[0]

for p in COPY:
    src = find_kext(p)
    shutil.copytree(src, os.path.join(K, os.path.basename(src)))

# Custom USB map (codeless kext) built from Panasonic SSD4 _UPC + live device locations
# port numbers: HSxx = xx ; SSxx = SSPA(0x0D) + xx - 1
USB_PORTS = {
    "HS01": (1, 3, "USB-A #1 (USB2 lane)"),
    "HS02": (2, 8, "USB-C/Thunderbolt (USB2 lane; firmware _UPC type 8)"),
    "HS03": (3, 3, "USB-A #2 (USB2 lane)"),
    "HS04": (4, 3, "USB-A #3 (USB2 lane)"),
    "HS06": (6, 255, "Internal: HD webcam + IR camera"),
    "HS10": (10, 255, "Internal: Intel AX201 Bluetooth"),
    "SS01": (13, 3, "USB-A #1 (USB3 lane)"),
    "SS03": (15, 3, "USB-A #2 (USB3 lane)"),
    "SS04": (16, 3, "USB-A #3 (USB3 lane)"),
    # excluded: HS05 (internal, empty), HS08 (Synaptics fingerprint - unsupported), HS07/HS09/SS02/SS05/SS06 (not connectable)
}
ports = {}
for name, (num, conn, comment) in USB_PORTS.items():
    ports[name] = {"port": num.to_bytes(4, "little"), "UsbConnector": conn, "Comment": comment}
usbmap = {
    "CFBundleDevelopmentRegion": "English",
    "CFBundleGetInfoString": "USBMap for Panasonic CF-SV9",
    "CFBundleIdentifier": "com.local.USBMap.CFSV9",
    "CFBundleInfoDictionaryVersion": "6.0",
    "CFBundleName": "USBMap",
    "CFBundlePackageType": "KEXT",
    "CFBundleShortVersionString": "1.0",
    "CFBundleSignature": "????",
    "CFBundleVersion": "1.0",
    "OSBundleRequired": "Root",
    "IOKitPersonalities": {
        "XHC - CF-SV9": {
            "CFBundleIdentifier": "com.apple.driver.AppleUSBHostMergeProperties",
            "IOClass": "AppleUSBHostMergeProperties",
            "IONameMatch": "XHC",
            "IOProviderClass": "AppleUSBXHCIPCI",
            "IOProviderMergeProperties": {
                "kUSBMuxEnabled": False,
                "port-count": max(v[0] for v in USB_PORTS.values()).to_bytes(4, "little"),
                "ports": ports,
            },
            "model": SMBIOS,
        }
    },
}
os.makedirs(os.path.join(K, "USBMap.kext", "Contents"))
with open(os.path.join(K, "USBMap.kext", "Contents", "Info.plist"), "wb") as f:
    plistlib.dump(usbmap, f)

def kext_entry(bundle, comment, enabled=True, mink="", maxk=""):
    path = os.path.join(K, bundle)
    info = plistlib.load(open(os.path.join(path, "Contents", "Info.plist"), "rb"))
    exe = info.get("CFBundleExecutable", "")
    exe_path = f"Contents/MacOS/{exe}" if exe and os.path.exists(os.path.join(path, "Contents", "MacOS", exe)) else ""
    return {"Arch": "x86_64", "BundlePath": bundle.replace("\\", "/"), "Comment": comment, "Enabled": enabled,
            "ExecutablePath": exe_path, "MaxKernel": maxk, "MinKernel": mink, "PlistPath": "Contents/Info.plist"}

KEXT_ORDER = [
    ("Lilu.kext", "Patch engine"),
    ("VirtualSMC.kext", "SMC emulator"),
    ("SMCProcessor.kext", "CPU temp"),
    ("SMCBatteryManager.kext", "Battery"),
    ("WhateverGreen.kext", "iGPU / framebuffer / HDMI"),
    ("AppleALC.kext", "ALC295 audio"),
    ("ECEnabler.kext", "Read multi-byte EC fields (battery BAT1)"),
    ("NVMeFix.kext", "NVMe power management"),
    ("IntelMausi.kext", "I219-V Ethernet"),
    ("AirportItlwm.kext", "AX201 Wi-Fi, native Wi-Fi menu (Sequoia build 2.4.0)", True, "24.0.0", "24.99.99"),
    ("itlwm.kext", "FALLBACK: enable this + disable AirportItlwm, then use HeliPort", False),
    ("BlueToolFixup.kext", "Bluetooth stack fix (12+)"),
    ("IntelBTPatcher.kext", "Intel BT patcher"),
    ("IntelBluetoothFirmware.kext", "AX201 Bluetooth firmware"),
    ("VoodooPS2Controller.kext", "PS/2 keyboard (JIS)"),
    ("VoodooPS2Controller.kext/Contents/PlugIns/VoodooPS2Keyboard.kext", "PS/2 keyboard"),
    ("VoodooI2C.kext/Contents/PlugIns/VoodooGPIO.kext", "GPIO interrupts (INT34BB)"),
    ("VoodooI2C.kext/Contents/PlugIns/VoodooI2CServices.kext", "I2C services"),
    ("VoodooI2C.kext/Contents/PlugIns/VoodooInput.kext", "Multitouch -> macOS trackpad"),
    ("VoodooI2C.kext", "I2C controller"),
    ("VoodooI2CHID.kext", "Synaptics SYNA0102 HID touchpad"),
    ("BrightnessKeys.kext", "Fn brightness keys"),
    ("USBMap.kext", "USB port map CF-SV9"),
]
# VoodooPS2's own VoodooInput / Mouse / Trackpad plugins intentionally NOT loaded (conflict with VoodooI2C)

# ---------------------------------------------------------------- config.plist
cfg = plistlib.load(open(os.path.join(OC, "Docs", "Sample.plist"), "rb"))

def d(hexstr):
    return bytes.fromhex(hexstr)

# ACPI
cfg["ACPI"]["Add"] = [{"Comment": c, "Enabled": True, "Path": os.path.basename(p)} for p, c in SSDTS]
cfg["ACPI"]["Delete"] = []
osi_patch = dict(cfg["ACPI"]["Patch"][0]) if cfg["ACPI"]["Patch"] else {}
osi_patch.update({"Base": "", "BaseSkip": 0, "Comment": "_OSI to XOSI (pairs with SSDT-XOSI)", "Count": 0,
                  "Enabled": True, "Find": d("5F4F5349"), "Limit": 0, "Mask": b"", "OemTableId": d("00000000"),
                  "Replace": d("584F5349"), "ReplaceMask": b"", "Skip": 0, "TableLength": 0,
                  "TableSignature": d("00000000")})
cfg["ACPI"]["Patch"] = [osi_patch]
q = cfg["ACPI"]["Quirks"]
for k in q:
    q[k] = False if isinstance(q[k], bool) else q[k]

# Booter (Comet Lake laptop)
bq = cfg["Booter"]["Quirks"]
bq.update({"AvoidRuntimeDefrag": True, "DevirtualiseMmio": True, "EnableSafeModeSlide": True,
           "EnableWriteUnprotector": False, "ProtectUefiServices": True, "ProvideCustomSlide": True,
           "RebuildAppleMemoryMap": True, "SetupVirtualMap": True, "SyncRuntimePermissions": True,
           "ResizeAppleGpuBars": -1, "DisableVariableWrite": False, "DiscardHibernateMap": False,
           "ForceExitBootServices": False, "ProtectMemoryRegions": False, "ProtectSecureBoot": False,
           "AllowRelocationBlock": False, "ClearTaskSwitchBit": False, "FixupAppleEfiImages": True})
cfg["Booter"]["MmioWhitelist"] = []
cfg["Booter"]["Patch"] = []

# DeviceProperties
cfg["DeviceProperties"]["Add"] = {
    "PciRoot(0x0)/Pci(0x2,0x0)": {
        "AAPL,ig-platform-id": d("0900A53E"),
        "device-id": d("9B3E0000"),
        "framebuffer-patch-enable": d("01000000"),
        "framebuffer-stolenmem": d("00003001"),
        "framebuffer-fbmem": d("00009000"),
        # HDMI: set the two external connectors to HDMI type. Verify index with Hackintool after first boot.
        "framebuffer-con1-enable": d("01000000"),
        "framebuffer-con1-type": d("00080000"),
        "framebuffer-con2-enable": d("01000000"),
        "framebuffer-con2-type": d("00080000"),
        "enable-backlight-registers-fix": d("01000000"),
        "enable-backlight-smoother": d("01000000"),
    },
    "PciRoot(0x0)/Pci(0x1f,0x3)": {
        "layout-id": d("03000000"),
    },
}
cfg["DeviceProperties"]["Delete"] = {}

# Kernel
cfg["Kernel"]["Add"] = [kext_entry(*k) for k in KEXT_ORDER]
cfg["Kernel"]["Block"] = []
cfg["Kernel"]["Force"] = []
cfg["Kernel"]["Patch"] = []
kq = cfg["Kernel"]["Quirks"]
for k in kq:
    if isinstance(kq[k], bool):
        kq[k] = False
kq.update({"AppleXcpmCfgLock": True, "DisableIoMapper": True, "DisableLinkeditJettison": True,
           "PanicNoKextDump": True, "PowerTimeoutKernelPanic": True, "XhciPortLimit": False,
           "SetApfsTrimTimeout": -1})
cfg["Kernel"]["Emulate"]["Cpuid1Data"] = b""
cfg["Kernel"]["Emulate"]["Cpuid1Mask"] = b""
cfg["Kernel"]["Scheme"]["KernelArch"] = "x86_64"

# Misc
mb = cfg["Misc"]["Boot"]
mb.update({"HideAuxiliary": False,  # USB: show Recovery entry directly (set True on internal disk later) "PickerMode": "External", "PickerAttributes": 17, "PickerVariant": "Auto",
           "PollAppleHotKeys": True, "ShowPicker": True, "Timeout": 5, "LauncherOption": "Disabled"})
md = cfg["Misc"]["Debug"]
md.update({"AppleDebug": True, "ApplePanic": True, "DisableWatchDog": True, "Target": 3})
ms = cfg["Misc"]["Security"]
ms.update({"AllowSetDefault": True, "BlacklistAppleUpdate": True, "ExposeSensitiveData": 6, "ScanPolicy": 0,
           # Disabled: matches the proven AirportItlwm setup on the HP x360 830 G6 (15.8.3)
           "SecureBootModel": "Disabled", "Vault": "Optional", "DmgLoading": "Signed"})
cfg["Misc"]["Tools"] = [{"Arguments": "", "Auxiliary": True, "Comment": "OpenShell", "Enabled": True,
                         "Flavour": "OpenShell:UEFIShell:Shell", "FullNvramAccess": False, "Name": "UEFI Shell",
                         "Path": "OpenShell.efi", "RealPath": False, "TextMode": False}]
cfg["Misc"]["Entries"] = []
cfg["Misc"]["BlessOverride"] = []

# NVRAM
nv = cfg["NVRAM"]["Add"]
g = nv["7C436110-AB2A-4BBB-A880-FE41995C9F82"]
g["boot-args"] = "-v keepsyms=1 debug=0x100 -btlfxallowanyaddr"  # -btlfx...: BlueToolFixup, Intel BT on 15.x
g["csr-active-config"] = d("00000000")
g["prev-lang:kbd"] = "zh-Hant:16384"
cfg["NVRAM"]["WriteFlash"] = True

# PlatformInfo
gen = cfg["PlatformInfo"]["Generic"]
gen.update({"SystemProductName": SMBIOS, "SystemSerialNumber": "W00000000001", "MLB": "M0000000000000001",
            "SystemUUID": str(uuid.uuid4()).upper(), "ROM": d(ROM_MAC), "SpoofVendor": True,
            "AdviseFeatures": False, "MaxBIOSVersion": False, "ProcessorType": 0})
cfg["PlatformInfo"]["UpdateSMBIOSMode"] = "Create"
cfg["PlatformInfo"]["Automatic"] = True

# UEFI
cfg["UEFI"]["Drivers"] = [
    {"Arguments": "", "Comment": "HFS+ (recovery dmg)", "Enabled": True, "LoadEarly": False, "Path": "HfsPlus.efi"},
    {"Arguments": "", "Comment": "", "Enabled": True, "LoadEarly": False, "Path": "OpenRuntime.efi"},
    {"Arguments": "", "Comment": "GUI picker", "Enabled": True, "LoadEarly": False, "Path": "OpenCanopy.efi"},
    {"Arguments": "", "Comment": "Reset NVRAM entry", "Enabled": True, "LoadEarly": False, "Path": "ResetNvramEntry.efi"},
]
for _drv in cfg["UEFI"]["Drivers"]:
    _drv["HideVerbose"] = False
cfg["UEFI"]["ConnectDrivers"] = True
cfg["UEFI"]["Output"]["ProvideConsoleGop"] = True
uq = cfg["UEFI"]["Quirks"]
uq.update({"ReleaseUsbOwnership": True, "RequestBootVarRouting": True, "UnblockFsConnect": False,
           "IgnoreInvalidFlexRatio": False})

with open(os.path.join(OCD, "config.plist"), "wb") as f:
    plistlib.dump(cfg, f, sort_keys=True)

# ---------------------------------------------------------------- sanity checks
cfg2 = plistlib.load(open(os.path.join(OCD, "config.plist"), "rb"))
problems = []
for e in cfg2["Kernel"]["Add"]:
    p = os.path.join(K, e["BundlePath"])
    if not os.path.isdir(p): problems.append("missing kext " + e["BundlePath"])
    if e["ExecutablePath"] and not os.path.isfile(os.path.join(p, e["ExecutablePath"])):
        problems.append("missing exe " + e["BundlePath"])
for e in cfg2["ACPI"]["Add"]:
    if not os.path.isfile(os.path.join(OCD, "ACPI", e["Path"])): problems.append("missing ssdt " + e["Path"])
for e in cfg2["UEFI"]["Drivers"]:
    if not os.path.isfile(os.path.join(OCD, "Drivers", e["Path"])): problems.append("missing driver " + e["Path"])
for e in cfg2["Misc"]["Tools"]:
    if not os.path.isfile(os.path.join(OCD, "Tools", e["Path"])): problems.append("missing tool " + e["Path"])
# no stray files in ACPI/Drivers/Kexts that aren't referenced
listed_k = {e["BundlePath"].split("/")[0] for e in cfg2["Kernel"]["Add"]}
for f in os.listdir(K):
    if f not in listed_k: problems.append("unreferenced kext " + f)
print("PROBLEMS:" if problems else "EFI OK", *problems, sep="\n  ")
print("kexts:", len(cfg2["Kernel"]["Add"]), "ssdts:", len(cfg2["ACPI"]["Add"]))

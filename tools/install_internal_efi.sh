#!/bin/sh
# Install this repo's OpenCore EFI onto the internal disk's EFI partition (CF-SV9, run on macOS).
#
#   sudo sh tools/install_internal_efi.sh          (from a clone of this repo)
#   sudo sh /Volumes/MACOS15/install_internal_efi.sh (right after installing, from the USB made by make_usb.ps1)
#
# - source EFI: $EFI_SRC if set; else the repo's USB/P1_OPENCORE/EFI; else the USB's /Volumes/OPENCORE/EFI
# - finds the EFI partition on the same physical disk as the running system (never touches USB)
# - backs up the whole existing EFI partition to ~/EFI-backup-<timestamp>/ first
# - copies EFI/OC; copies EFI/BOOT only when there is no Windows (EFI/Microsoft) on the disk
# - keeps this machine's SMBIOS identity: the public repo ships config.plist with empty
#   SystemSerialNumber / MLB / SystemUUID / ROM, so those four are carried over from the internal
#   config.plist that is being replaced (when the repo copy has them empty). On a first install the
#   internal EFI holds only Windows Boot Manager, so the serial comes from the source config.plist
#   (the USB's, filled in by gen_smbios.ps1). If neither has a serial, the script stops.
# - sets Misc -> Boot -> LauncherOption = Full on the INTERNAL copy (OpenCore registers itself in the
#   firmware boot menu, so the disk keeps booting after the USB is removed)
set -e

if [ "$(id -u)" != "0" ]; then
    echo "請用 sudo 執行：sudo sh $0"
    exit 1
fi

REPO="$(cd "$(dirname "$0")/.." && pwd)"
if [ -n "$EFI_SRC" ]; then
    SRC="$EFI_SRC"
elif [ -f "$REPO/USB/P1_OPENCORE/EFI/OC/OpenCore.efi" ]; then
    SRC="$REPO/USB/P1_OPENCORE/EFI"
else
    SRC="/Volumes/OPENCORE/EFI"
fi
[ -f "$SRC/OC/OpenCore.efi" ] && [ -f "$SRC/OC/config.plist" ] || { echo "找不到 $SRC/OC（請插上安裝 USB，或在 repo 裡執行）"; exit 1; }
echo "來源 EFI：$SRC"
plutil -lint "$SRC/OC/config.plist" >/dev/null

# --- locate internal EFI partition: APFS physical store of "/" -> its whole disk -> EFI partition
STORE="$(diskutil info / | awk -F': *' '/APFS Physical Store/ {print $2}')"
[ -n "$STORE" ] || { echo "無法判斷系統所在的實體磁碟"; exit 1; }
WHOLE="$(diskutil info "$STORE" | awk -F': *' '/Part of Whole/ {print $2}')"
EFIDEV=""
for p in $(diskutil list "$WHOLE" | awk '/EFI/ {print $NF}'); do
    if diskutil info "$p" | grep -q "Partition Type: *EFI"; then EFIDEV="$p"; break; fi
done
[ -n "$EFIDEV" ] || { echo "在 $WHOLE 上找不到 EFI 分割區"; exit 1; }
diskutil info "$WHOLE" | grep -q "Device Location: *Internal" || { echo "$WHOLE 不是內建磁碟，停止"; exit 1; }
echo "系統磁碟：$WHOLE（APFS 實體儲存 $STORE），EFI 分割區：$EFIDEV"

# --- mount
MP="$(diskutil info "$EFIDEV" | awk -F': *' '/Mount Point/ {print $2}')"
if [ -z "$MP" ]; then
    diskutil mount "$EFIDEV" >/dev/null
    MP="$(diskutil info "$EFIDEV" | awk -F': *' '/Mount Point/ {print $2}')"
fi
[ -d "$MP" ] || { echo "掛載 $EFIDEV 失敗"; exit 1; }
echo "已掛載於 $MP"

# --- backup whole partition contents
# owner of the backup: the sudo caller, else the logged-in console user (osascript "with administrator
# privileges" runs without SUDO_USER)
OWNER="${SUDO_USER:-$(stat -f%Su /dev/console)}"
[ "$OWNER" = "root" ] && OWNER=""
USER_HOME="$(eval echo ~"${OWNER:-root}")"
BK="$USER_HOME/EFI-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BK"
cp -R "$MP"/. "$BK"/ 2>/dev/null || true
[ -n "$OWNER" ] && chown -R "$OWNER" "$BK"
echo "原 EFI 分割區內容已備份到 $BK"
ls -la "$BK" "$BK/EFI" 2>/dev/null || true

# --- keep this machine's identity (SMBIOS serial / MLB / UUID / ROM) from the current internal EFI
OLDCFG="$MP/EFI/OC/config.plist"
get() { plutil -extract "PlatformInfo.Generic.$1" raw -o - "$2" 2>/dev/null || true; }
KEEP=0
if [ -z "$(get SystemSerialNumber "$SRC/OC/config.plist")" ] && [ -f "$OLDCFG" ] && [ -n "$(get SystemSerialNumber "$OLDCFG")" ]; then
    KEEP=1
    K_SERIAL="$(get SystemSerialNumber "$OLDCFG")"; K_MLB="$(get MLB "$OLDCFG")"
    K_UUID="$(get SystemUUID "$OLDCFG")"; K_ROM="$(get ROM "$OLDCFG")"
    echo "沿用內建 EFI 原有的序號（$K_SERIAL）、MLB、UUID、ROM"
elif [ -z "$(get SystemSerialNumber "$SRC/OC/config.plist")" ]; then
    echo "停止：來源 config.plist 沒有序號，內建 EFI 也沒有可沿用的序號（第一次安裝時內建 EFI 只有 Windows）。"
    echo "      請先產生 SMBIOS（gen_smbios.ps1，或 GenSMBIOS / macserial 的 MacBookPro16,2）填入 PlatformInfo → Generic。"
    echo "      內建 EFI 尚未修改；備份在 $BK"
    diskutil unmount "$EFIDEV" >/dev/null 2>&1 || true
    exit 1
else
    echo "使用來源 config.plist 的序號（$(get SystemSerialNumber "$SRC/OC/config.plist")）"
fi

# --- install
mkdir -p "$MP/EFI"
rm -rf "$MP/EFI/OC"
cp -R "$SRC/OC" "$MP/EFI/OC"
if [ -d "$MP/EFI/Microsoft" ]; then
    echo "偵測到 EFI/Microsoft（Windows），保留現有 EFI/BOOT 不覆蓋"
else
    rm -rf "$MP/EFI/BOOT"
    cp -R "$SRC/BOOT" "$MP/EFI/BOOT"
fi

# internal-disk adjustments (USB copy stays untouched)
/usr/libexec/PlistBuddy -c "Set :Misc:Boot:LauncherOption Full" "$MP/EFI/OC/config.plist"
if [ "$KEEP" = 1 ]; then
    NEWCFG="$MP/EFI/OC/config.plist"
    plutil -replace PlatformInfo.Generic.SystemSerialNumber -string "$K_SERIAL" "$NEWCFG"
    plutil -replace PlatformInfo.Generic.MLB -string "$K_MLB" "$NEWCFG"
    plutil -replace PlatformInfo.Generic.SystemUUID -string "$K_UUID" "$NEWCFG"
    [ -n "$K_ROM" ] && plutil -replace PlatformInfo.Generic.ROM -data "$K_ROM" "$NEWCFG"
fi
plutil -lint "$MP/EFI/OC/config.plist"

# --- verify
FAIL=0
for f in OpenCore.efi Drivers ACPI Tools Resources; do
    diff -rq "$SRC/OC/$f" "$MP/EFI/OC/$f" >/dev/null || { echo "驗證失敗：$f"; FAIL=1; }
done
diff -rq "$SRC/OC/Kexts" "$MP/EFI/OC/Kexts" >/dev/null || { echo "驗證失敗：Kexts"; FAIL=1; }
[ -f "$MP/EFI/BOOT/BOOTx64.efi" ] || { echo "警告：EFI/BOOT/BOOTx64.efi 不存在"; FAIL=1; }
sync
if [ "$FAIL" = 0 ]; then
    echo
    echo "完成：內建 EFI 已更新（LauncherOption=Full）。拔掉 USB 後重新開機即可從內建硬碟啟動。"
    echo "若無法開機：插回 USB 開機，執行  sudo diskutil mount $EFIDEV  後把 $BK 的內容複製回去。"
    diskutil unmount "$EFIDEV" >/dev/null 2>&1 || true
else
    echo "有檔案驗證失敗，請先不要拔 USB，EFI 仍掛載於 $MP"
    exit 1
fi

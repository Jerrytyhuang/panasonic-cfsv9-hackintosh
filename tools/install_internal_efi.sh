#!/bin/sh
# Install this repo's OpenCore EFI onto the internal disk's EFI partition (CF-SV9, run on macOS).
#
#   sudo sh tools/install_internal_efi.sh
#
# - finds the EFI partition on the same physical disk as the running system (never touches USB)
# - backs up the whole existing EFI partition to ~/EFI-backup-<timestamp>/ first
# - copies EFI/OC; copies EFI/BOOT only when there is no Windows (EFI/Microsoft) on the disk
# - sets Misc -> Boot -> LauncherOption = Full on the INTERNAL copy (OpenCore registers itself in the
#   firmware boot menu, so the disk keeps booting after the USB is removed)
set -e

if [ "$(id -u)" != "0" ]; then
    echo "請用 sudo 執行：sudo sh $0"
    exit 1
fi

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$REPO/USB/P1_OPENCORE/EFI"
[ -f "$SRC/OC/OpenCore.efi" ] && [ -f "$SRC/OC/config.plist" ] || { echo "找不到 $SRC/OC"; exit 1; }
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

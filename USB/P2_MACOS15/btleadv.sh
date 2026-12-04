#!/bin/sh
# Turn the AirDrop boot-arg -btleadv off/on in the INTERNAL disk's OpenCore config.plist (CF-SV9, macOS).
# ForbiddenItlwm/BTLEAdvFixup ask for one boot without -btleadv before a macOS update.
#
#   sudo sh tools/btleadv.sh status
#   sudo sh tools/btleadv.sh off     # before updating macOS, then reboot once and update
#   sudo sh tools/btleadv.sh on      # after the update, once Wi-Fi and Bluetooth work
#
# Only boot-args is changed; the old config.plist is kept next to it as config.plist.bak.
set -e

ACTION="$1"
case "$ACTION" in status|off|on) ;; *) echo "用法：sudo sh $0 status|off|on"; exit 1 ;; esac
[ "$(id -u)" = "0" ] || { echo "請用 sudo 執行：sudo sh $0 $ACTION"; exit 1; }

STORE="$(diskutil info / | awk -F': *' '/APFS Physical Store/ {print $2}')"
WHOLE="$(diskutil info "$STORE" | awk -F': *' '/Part of Whole/ {print $2}')"
diskutil info "$WHOLE" | grep -q "Device Location: *Internal" || { echo "$WHOLE 不是內建磁碟，停止"; exit 1; }
EFIDEV=""
for p in $(diskutil list "$WHOLE" | awk '/EFI/ {print $NF}'); do
    if diskutil info "$p" | grep -q "Partition Type: *EFI"; then EFIDEV="$p"; break; fi
done
[ -n "$EFIDEV" ] || { echo "在 $WHOLE 上找不到 EFI 分割區"; exit 1; }

MP="$(diskutil info "$EFIDEV" | awk -F': *' '/Mount Point/ {print $2}')"
MOUNTED_HERE=0
if [ -z "$MP" ]; then
    diskutil mount "$EFIDEV" >/dev/null
    MOUNTED_HERE=1
    MP="$(diskutil info "$EFIDEV" | awk -F': *' '/Mount Point/ {print $2}')"
fi
CFG="$MP/EFI/OC/config.plist"
[ -f "$CFG" ] || { echo "找不到 $CFG"; exit 1; }

KEY=":NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args"
OLD="$(/usr/libexec/PlistBuddy -c "Print $KEY" "$CFG")"
# remove every -btleadv word, then add one back for "on"
BASE="$(printf '%s\n' "$OLD" | tr ' ' '\n' | grep -vx -- '-btleadv' | grep -v '^$' | tr '\n' ' ' | sed 's/ $//')"
case "$ACTION" in
    status) NEW="$OLD" ;;
    off) NEW="$BASE" ;;
    on) NEW="$BASE -btleadv" ;;
esac

if [ "$NEW" != "$OLD" ]; then
    cp "$CFG" "$CFG.bak"
    /usr/libexec/PlistBuddy -c "Set $KEY $NEW" "$CFG"
    plutil -lint "$CFG" >/dev/null
    sync
    echo "boot-args：$OLD"
    echo "      →    $NEW"
    echo "重新開機後生效。"
else
    echo "boot-args：$OLD"
    case "$OLD" in *-btleadv*) echo "（-btleadv 開啟：AirDrop 可用）" ;; *) echo "（-btleadv 關閉：可以更新 macOS）" ;; esac
fi
[ "$MOUNTED_HERE" = 1 ] && diskutil unmount "$EFIDEV" >/dev/null 2>&1 || true

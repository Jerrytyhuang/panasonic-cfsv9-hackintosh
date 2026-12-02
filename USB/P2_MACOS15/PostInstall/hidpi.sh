#!/bin/sh
# Enable HiDPI (Retina-style scaled) modes for the CF-SV9 internal panel.
# Panel: AUO, DisplayVendorID 0x06AF / DisplayProductID 0x1068, 1920x1200 12.1".
#
#   sudo sh hidpi.sh            install, then reboot and pick a size in System Settings -> Displays
#   sudo sh hidpi.sh uninstall  remove the override
set -e
VID=6af
PID=1068
DIR="/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-$VID"
FILE="$DIR/DisplayProductID-$PID"

if [ "$(id -u)" != "0" ]; then
    echo "請用 sudo 執行：sudo sh $0 $*"
    exit 1
fi

clear_cache() {  # cached mode lists; WindowServer rebuilds them from the override at next login
    rm -f /Library/Preferences/com.apple.windowserver.displays.plist
    for u in /Users/*/Library/Preferences/ByHost; do
        rm -f "$u"/com.apple.windowserver.displays.*.plist
    done
}

if [ "$1" = "uninstall" ]; then
    rm -f "$FILE"
    defaults delete /Library/Preferences/com.apple.windowserver.plist DisplayResolutionEnabled 2>/dev/null || true
    clear_cache
    echo "已移除 HiDPI 設定，重新開機後生效。"
    exit 0
fi

# Each HiDPI mode = "looks like" W x H, rendered at 2W x 2H, then scaled to the 1920x1200 panel.
# 1280x800 is the closest to the default text size of a 12-13" MacBook.
MODES="1680x1050 1600x1000 1440x900 1280x800 1152x720 1024x640 960x600"

# Same layout as one-key-hidpi: per mode two entries (big-endian uint32):
#   2W, 2H, 0x00000001                 and   2W, 2H, 0x00000001, 0x00200000
entries() {
    for m in $MODES; do
        w=${m%x*}; h=${m#*x}
        printf '\t\t<data>%s</data>\n' "$(printf '%08x%08x00000001' $((w * 2)) $((h * 2)) | xxd -r -p | base64)"
        printf '\t\t<data>%s</data>\n' "$(printf '%08x%08x0000000100200000' $((w * 2)) $((h * 2)) | xxd -r -p | base64)"
    done
}

# The panel's own EDID: macOS 14/15 often ignore scale-resolutions on a built-in panel
# unless the override also carries IODisplayEDID.
EDID_HEX="$(ioreg -l -w0 -r -c AppleBacklightDisplay | sed -n 's/.*"IODisplayEDID" = <\([0-9a-f]*\)>.*/\1/p' | head -1)"
EDID_KEY=""
if [ -n "$EDID_HEX" ]; then
    EDID_KEY="$(printf '\t<key>IODisplayEDID</key>\n\t<data>%s</data>' "$(printf '%s' "$EDID_HEX" | xxd -r -p | base64)")"
fi

mkdir -p "$DIR"
cat > "$FILE" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>DisplayProductName</key>
	<string>CF-SV9 Internal (HiDPI)</string>
	<key>DisplayProductID</key>
	<integer>$((0x$PID))</integer>
	<key>DisplayVendorID</key>
	<integer>$((0x$VID))</integer>
$EDID_KEY
	<key>scale-resolutions</key>
	<array>
$(entries)
	</array>
</dict>
</plist>
PLIST

plutil -lint "$FILE"
chown root:wheel "$FILE"
chmod 644 "$FILE"
defaults write /Library/Preferences/com.apple.windowserver.plist DisplayResolutionEnabled -bool true
clear_cache

echo
echo "HiDPI 已啟用。請重新開機，然後到「系統設定 → 顯示器」選擇解析度"
echo "（建議 1280x800 或 1440x900；看不到選項時按「進階…」打開「以列表顯示解析度」）。"

#!/bin/sh
# Build CircleScroll.app, install to ~/Applications, enable launch at login, and start it.
#   sh build.sh                    build + install for this user
#   sh build.sh --app-only <dir>   build + sign only, copy CircleScroll.app into <dir> (used by package.sh)
set -e
VERSION=1.5.1
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/CircleScroll.m"

if ! xcode-select -p >/dev/null 2>&1; then
    echo "需要 Command Line Tools，請先執行：xcode-select --install"
    exit 1
fi

TMP="$(mktemp -d)"
APP="$TMP/CircleScroll.app"
mkdir -p "$APP/Contents/MacOS"

clang -fobjc-arc -O2 -Wall -mmacosx-version-min=12.0 \
    -framework Cocoa -framework ApplicationServices -framework IOKit \
    -o "$APP/Contents/MacOS/CircleScroll" "$SRC"

# app icon: drawn by make_icon.m (colour-striped "P"), no binary image in the repo
mkdir -p "$APP/Contents/Resources"
clang -fobjc-arc -O2 -Wall -mmacosx-version-min=12.0 -framework Cocoa -framework CoreText \
    -o "$TMP/make_icon" "$HERE/make_icon.m"
"$TMP/make_icon" "$TMP/AppIcon.iconset"
iconutil -c icns "$TMP/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>CircleScroll</string>
	<key>CFBundleIdentifier</key><string>local.circlescroll</string>
	<key>CFBundleName</key><string>CircleScroll</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$VERSION</string>
	<key>CFBundleVersion</key><string>$VERSION</string>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleLocalizations</key><array><string>en</string><string>ja</string><string>zh-Hant</string></array>
	<key>NSBluetoothAlwaysUsageDescription</key><string>CircleScroll turns Bluetooth off during sleep and back on after wake.</string>
	<key>NSHumanReadableCopyright</key><string>Panasonic CF-SV9 hackintosh project</string>
	<key>LSMinimumSystemVersion</key><string>12.0</string>
	<key>LSUIElement</key><true/>
</dict>
</plist>
EOF

# Sign with a stable self-signed identity so the Accessibility permission survives rebuilds
# (ad-hoc signatures change on every build and macOS then treats it as a different app).
# The identity lives in its own keychain with a random password: the login keychain is not touched.
ID_NAME="CircleScroll Local Signing"
KC="$HOME/Library/Keychains/circlescroll-signing.keychain-db"
KCPW_FILE="$HOME/Library/Application Support/CircleScroll/keychain-password"
if [ ! -f "$KC" ] || [ ! -f "$KCPW_FILE" ]; then
    rm -f "$KC"
    mkdir -p "$(dirname "$KCPW_FILE")"
    ( umask 077; openssl rand -hex 24 > "$KCPW_FILE" )
    KCPW="$(cat "$KCPW_FILE")"
    W="$(mktemp -d)"
    cat > "$W/cert.cnf" <<EOF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $ID_NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF
    openssl req -new -x509 -nodes -newkey rsa:2048 -days 7300 -config "$W/cert.cnf" \
        -keyout "$W/key.pem" -out "$W/cert.pem" 2>/dev/null
    openssl pkcs12 -export -inkey "$W/key.pem" -in "$W/cert.pem" -name "$ID_NAME" \
        -passout pass:circlescroll -out "$W/id.p12" 2>/dev/null
    security create-keychain -p "$KCPW" "$KC"
    security set-keychain-settings "$KC"   # no auto-lock
    security unlock-keychain -p "$KCPW" "$KC"
    security import "$W/id.p12" -k "$KC" -P circlescroll -T /usr/bin/codesign >/dev/null
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KCPW" "$KC" >/dev/null
    rm -rf "$W"
fi
security unlock-keychain -p "$(cat "$KCPW_FILE")" "$KC"
# codesign only finds identities in the user keychain search list: add ours (keep the existing ones)
if ! security list-keychains -d user | grep -q "circlescroll-signing"; then
    security list-keychains -d user -s $(security list-keychains -d user | tr -d '"') "$KC"
fi
# self-signed => "not trusted", so select it by SHA-1 instead of by name
ID_HASH="$(security find-identity "$KC" | awk -v n="\"$ID_NAME\"" 'index($0, n) {print $2; exit}')"
[ -n "$ID_HASH" ] || { echo "找不到簽署憑證，刪除 $KC 後重跑"; exit 1; }
codesign --force --sign "$ID_HASH" "$APP"

if [ "$1" = "--app-only" ]; then
    mkdir -p "$2"
    rm -rf "$2/CircleScroll.app"
    cp -R "$APP" "$2/"
    rm -rf "$TMP"
    echo "$2/CircleScroll.app"
    exit 0
fi

pkill -x CircleScroll 2>/dev/null || true
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/CircleScroll.app"
cp -R "$APP" "$HOME/Applications/"
rm -rf "$TMP"

AGENT="$HOME/Library/LaunchAgents/local.circlescroll.plist"
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$AGENT" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key><string>local.circlescroll</string>
	<key>ProgramArguments</key><array><string>$HOME/Applications/CircleScroll.app/Contents/MacOS/CircleScroll</string></array>
	<key>RunAtLoad</key><true/>
	<key>LimitLoadToSessionType</key><string>Aqua</string>
</dict>
</plist>
EOF

open "$HOME/Applications/CircleScroll.app"
echo "已安裝到 ~/Applications/CircleScroll.app，登入時自動啟動。"
echo "第一次執行請到「系統設定 → 隱私權與安全性 → 輔助使用」打開 CircleScroll。"
echo "（每次重新編譯後簽章會改變，需要把舊的項目移除再重新打開）"

#!/bin/sh
# Build the CircleScroll installer package: CircleScroll-<version>.pkg
#   sh package.sh [output-dir]      (default: <repo>/dist)
# The installer puts CircleScroll.app in /Applications, sets it to launch at login for the
# user who installs it, and starts it. Installer text: English, 日本語, 繁體中文.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../../../.." && pwd)"
OUT="${1:-$REPO/dist}"
VERSION="$(sed -n 's/^VERSION=//p' "$HERE/build.sh")"
W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT

# 1. app (compiled + signed with the stable local identity)
mkdir -p "$W/root/Applications"
sh "$HERE/build.sh" --app-only "$W/root/Applications" >/dev/null

# 2. install scripts
mkdir -p "$W/scripts"
cat > "$W/scripts/preinstall" <<'EOF'
#!/bin/sh
pkill -x CircleScroll 2>/dev/null || true
exit 0
EOF
cat > "$W/scripts/postinstall" <<'EOF'
#!/bin/sh
# Runs as root. Set up launch at login for the logged-in user and start the app.
U="$(stat -f %Su /dev/console)"
[ -n "$U" ] && [ "$U" != "root" ] || exit 0
H="$(dscl . -read "/Users/$U" NFSHomeDirectory | awk '{print $2}')"
UID_="$(id -u "$U")"
EXE=/Applications/CircleScroll.app/Contents/MacOS/CircleScroll
# an older copy built with build.sh lives in ~/Applications: remove it so only one runs
rm -rf "$H/Applications/CircleScroll.app"
AGENT="$H/Library/LaunchAgents/local.circlescroll.plist"
mkdir -p "$H/Library/LaunchAgents"
cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key><string>local.circlescroll</string>
	<key>ProgramArguments</key><array><string>$EXE</string></array>
	<key>RunAtLoad</key><true/>
	<key>LimitLoadToSessionType</key><string>Aqua</string>
</dict>
</plist>
PLIST
chown "$U":staff "$AGENT" "$H/Library/LaunchAgents"
launchctl asuser "$UID_" sudo -u "$U" open /Applications/CircleScroll.app || true
exit 0
EOF
chmod 755 "$W/scripts/preinstall" "$W/scripts/postinstall"

# 3. component package. Not relocatable: otherwise Installer "updates" an existing copy wherever it
#    is (e.g. ~/Applications from build.sh) instead of installing into /Applications.
pkgbuild --analyze --root "$W/root" "$W/component.plist" >/dev/null
plutil -replace 0.BundleIsRelocatable -bool NO "$W/component.plist"
pkgbuild --root "$W/root" --scripts "$W/scripts" --identifier local.circlescroll.pkg \
    --component-plist "$W/component.plist" \
    --version "$VERSION" --install-location / "$W/CircleScroll-component.pkg" >/dev/null

# 4. localized installer pages
mkdir -p "$W/res/en.lproj" "$W/res/ja.lproj" "$W/res/zh_TW.lproj"
cat > "$W/res/en.lproj/welcome.html" <<EOF
<html><body style="font-family:-apple-system;font-size:13px">
<h2>CircleScroll $VERSION</h2>
<p>Circle scrolling for the round touchpad of the Panasonic Let's note CF-SV9 (macOS hackintosh).</p>
<ul>
<li>Start a circle on the <b>outer ring</b> of the touchpad: clockwise scrolls down, counter-clockwise scrolls up. The cursor stays still while scrolling.</li>
<li>The <b>power slide switch</b> puts the Mac to sleep.</li>
<li>Menu bar fan icon: sensitivity, ring width, reverse direction, launch at login.</li>
<li><b>Fan</b> menu (needs PanaFanControl.kext from this project's EFI): automatic or a fixed fan level, quiet fan curve, CPU power limit.</li>
</ul>
<p><b>Requires</b> the VoodooRMI (RMII2C) touchpad driver from this project's OpenCore EFI.</p>
</body></html>
EOF
cat > "$W/res/ja.lproj/welcome.html" <<EOF
<html><body style="font-family:-apple-system;font-size:13px">
<h2>CircleScroll $VERSION</h2>
<p>Panasonic Let's note CF-SV9（macOS ハッキントッシュ）の円形タッチパッド用サークルスクロールです。</p>
<ul>
<li>タッチパッドの<b>外周リング</b>から円を描くとスクロールします。時計回りで下へ、反時計回りで上へ。スクロール中はカーソルが動きません。</li>
<li><b>電源スライドスイッチ</b>で Mac をスリープします。</li>
<li>メニューバーのファンのアイコンから感度・リングの幅・逆方向・ログイン時に起動を設定できます。</li>
<li><b>ファン</b>メニュー（このプロジェクトの EFI の PanaFanControl.kext が必要）：自動または固定の回転数、静音ファンカーブ、CPU 電力制限。</li>
</ul>
<p>このプロジェクトの OpenCore EFI に含まれるタッチパッドドライバ VoodooRMI（RMII2C）が<b>必要</b>です。</p>
</body></html>
EOF
cat > "$W/res/zh_TW.lproj/welcome.html" <<EOF
<html><body style="font-family:-apple-system;font-size:13px">
<h2>CircleScroll $VERSION</h2>
<p>Panasonic Let's note CF-SV9（macOS 黑蘋果）圓形觸控板的轉圈捲動工具。</p>
<ul>
<li>從觸控板<b>外圈</b>開始畫圈即可捲動：順時針往下、逆時針往上，捲動時游標不會移動。</li>
<li>撥動<b>電源滑動開關</b>即可讓 Mac 進入睡眠。</li>
<li>選單列的風扇圖示：可調靈敏度、外圈寬度、反向、登入時自動啟動。</li>
<li><b>風扇</b>選單（需要本專案 EFI 中的 PanaFanControl.kext）：自動或固定轉速、安靜風扇曲線、CPU 功耗上限。</li>
</ul>
<p><b>需要</b>本專案 OpenCore EFI 中的觸控板驅動 VoodooRMI（RMII2C）。</p>
</body></html>
EOF
cat > "$W/res/en.lproj/conclusion.html" <<'EOF'
<html><body style="font-family:-apple-system;font-size:13px">
<h2>One more step</h2>
<p>Open <b>System Settings → Privacy &amp; Security → Accessibility</b> and turn on <b>CircleScroll</b>.
Until then the menu bar fan icon shows <b>!</b> next to it.</p>
<p>If the icon shows <b>?</b>, the multitouch touchpad driver (VoodooRMI) is not loaded.</p>
</body></html>
EOF
cat > "$W/res/ja.lproj/conclusion.html" <<'EOF'
<html><body style="font-family:-apple-system;font-size:13px">
<h2>最後にもうひとつ</h2>
<p><b>システム設定 → プライバシーとセキュリティ → アクセシビリティ</b> を開き、<b>CircleScroll</b> をオンにしてください。
許可するまでメニューバーのファンのアイコンの横に <b>!</b> が表示されます。</p>
<p>アイコンの横に <b>?</b> が出る場合は、マルチタッチ用タッチパッドドライバ（VoodooRMI）が読み込まれていません。</p>
</body></html>
EOF
cat > "$W/res/zh_TW.lproj/conclusion.html" <<'EOF'
<html><body style="font-family:-apple-system;font-size:13px">
<h2>還差一步</h2>
<p>請到<b>「系統設定 → 隱私權與安全性 → 輔助使用」</b>打開 <b>CircleScroll</b>。
在那之前，選單列的風扇圖示旁會顯示 <b>!</b>。</p>
<p>如果圖示旁顯示 <b>?</b>，代表多點觸控的觸控板驅動（VoodooRMI）沒有載入。</p>
</body></html>
EOF

cat > "$W/distribution.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
    <title>CircleScroll $VERSION</title>
    <welcome file="welcome.html" mime-type="text/html"/>
    <conclusion file="conclusion.html" mime-type="text/html"/>
    <options customize="never" require-scripts="false" hostArchitectures="x86_64,arm64"/>
    <domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>
    <volume-check><allowed-os-versions><os-version min="12.0"/></allowed-os-versions></volume-check>
    <choices-outline><line choice="default"><line choice="local.circlescroll.pkg"/></line></choices-outline>
    <choice id="default"/>
    <choice id="local.circlescroll.pkg" visible="false"><pkg-ref id="local.circlescroll.pkg"/></choice>
    <pkg-ref id="local.circlescroll.pkg" version="$VERSION" onConclusion="none">CircleScroll-component.pkg</pkg-ref>
</installer-gui-script>
EOF

mkdir -p "$OUT"
productbuild --distribution "$W/distribution.xml" --resources "$W/res" --package-path "$W" \
    "$OUT/CircleScroll-$VERSION.pkg" >/dev/null
echo "$OUT/CircleScroll-$VERSION.pkg"

# Panasonic Let's note CF-SV9 → macOS 15 Sequoia オフラインインストールガイド

| 項目 | 内容 |
|---|---|
| 機種 | CF-SV9-1L / i5-10210U（Comet Lake-U）/ UHD (9B41) / 16GB / Crucial P3 NVMe |
| ブートローダー | OpenCore 1.0.8、SMBIOS `MacBookPro16,2` |
| インストーラ | macOS 15.8.3 (24H241) フルインストーラ。**インストール中ネットワーク不要** |
| リカバリ | macOS 15.6.1。インストーラの起動にだけ使い、実際にインストールされるのは 15.8.3 |

---

## 0. 作業前の準備（Windows で行う）
1. **BitLocker**：管理者として `manage-bde -status` を実行します。C: が暗号化されている場合：
   - まず**回復キーをバックアップ**：`manage-bde -protectors -get C:` で 48 桁の回復パスワードを控え、このパソコン以外の場所に保存します（Microsoft アカウントなら <https://aka.ms/myrecoverykey> でも確認できます）。
   - 次に保護を一時停止：`manage-bde -protectors -disable C: -RebootCount 0`（手動で再開するまで）。次の手順で Secure Boot を無効にすると TPM の測定値が変わるため、停止しておかないと次の Windows 起動時に回復キーを求められます。
   - インストールが終わり、Windows を BIOS から起動する運用に決めたら（3-1 の 4 を参照）、Windows で `manage-bde -protectors -enable C:` を実行して再開します。
   - **会社が管理するパソコン**：回復キーは IT 部門が持っており、Secure Boot の無効化が社内規定に反することもあります。回復キーを入手できない場合は作業しないでください。
2. **デュアルブート**：「ディスクの管理」で C: の「ボリュームの縮小」を行い、macOS 用に **120 GB 以上**の空き領域を作ります（未割り当てのままで OK）。
   **SSD 全体を消去する場合**：先に Windows のデータをバックアップしてください。
3. `gen_smbios.ps1` を実行してこのマシン専用のシリアル番号（iMessage／FaceTime 用）を生成し、**管理者として** `make_usb.ps1` を実行して USB（32 GB 以上）を作成します。
   - Release の EFI zip を使う場合、シリアル番号・MLB・SystemUUID・ROM は空になっています。GenSMBIOS などで `MacBookPro16,2` のシリアルを生成し、`PlatformInfo → Generic` に入力してください。

## 1. BIOS 設定（Panasonic ロゴ表示中に F2）
- **Secure Boot：Disabled**（必須）
- 起動モード：UEFI
- 項目があれば：**Fast Boot をオフ**、**Thunderbolt Security Level → No Security / User Authorization**、**VT-d はどちらでも可**（config で DisableIoMapper 設定済み）
- Panasonic の BIOS では CFG Lock の解除や DVMT の変更ができませんが、config の `AppleXcpmCfgLock` と framebuffer stolenmem で対処済みなので作業は不要です。

## 2. 起動してインストール
1. USB を挿し、F2 で BIOS に入り Exit → Boot Override で USB を選びます（または USB を起動順の先頭に）。
2. OpenCore のメニューで **macOS Sequoia Recovery** を選びます（初回は大量の文字が流れますが、`-v` モードなので正常です）。
3. リカバリで **ディスクユーティリティ** を開き、左上の「表示」→「すべてのデバイスを表示」：
   - **デュアルブート**：Crucial の SSD を選択 → パーティション → 「+」でパーティションを追加。フォーマット **APFS**、名前 `Macintosh HD`、先ほど空けた領域を使います。**Windows と EFI のパーティションには触れないでください。**
   - **全体を消去**：Crucial の SSD（最上位）を選択 → 消去 → 名前 `Macintosh HD`、フォーマット APFS、方式 GUID。
   **Wi-Fi**：リカバリとインストーラ内でも Wi-Fi が使えます（Wi-Fi ドライバを OpenCore から注入しています。リカバリ 15.6.1 もインストーラも Darwin 24 なので読み込み範囲内です。現在の ForbiddenItlwm のリカバリでの動作は未検証です。Wi-Fi が出ない場合は 3-2 の「バックアップ」に従って AirportItlwm に戻してください）。右上のメニューバーに Wi-Fi アイコンが出るので、そのまま接続できます。インストール自体はオフラインですが、完了後の「設定アシスタント」でネットワークを求められたらここで Wi-Fi を選ぶか、「コンピュータをインターネットに接続しない」を選んでスキップできます。
4. ディスクユーティリティを閉じ、メニューバーの「ユーティリティ → ターミナル」で次を入力します：
   ```
   sh /Volumes/MACOS15/offline-install.sh
   ```
   スクリプトが一時ボリューム `InstallerTemp` を作成し、USB から 15 GB のインストーラを展開してから（5〜15 分ほど）インストーラを起動します。**1（GUI）**を選び、インストール先に `Macintosh HD` を選びます。
5. インストール中に何度か再起動します。OpenCore のメニューでは毎回 **macOS Installer** を選び、最後だけ **Macintosh HD** を選びます。設定アシスタントを完了します（**Apple ID はいったんスキップ**し、SMBIOS を確認してからサインインするのがおすすめです）。

## 3. インストール後
### 3-1 内蔵 SSD から起動する（USB 不要にする）
**簡単な方法**：macOS のインストールが終わってデスクトップが表示されたら、**USB は挿したまま**ターミナルで次を実行します。
```
sudo sh /Volumes/MACOS15/install_internal_efi.sh
```
（スクリプトは USB の `MACOS15` パーティションにあります。のちにこのリポジトリを clone した場合は、リポジトリ内で `sudo sh tools/install_internal_efi.sh` を実行することもできます。）
システムがある SSD の EFI パーティションを自動で探し、まず `~/EFI-backup-<日時>/` に丸ごとバックアップしてから `EFI/OC` を書き込みます（Windows がない場合は `EFI/BOOT` も）。内蔵側の `LauncherOption` は `Full` に設定されます。
- 書き込む EFI：リポジトリ内で実行すると `USB/P1_OPENCORE/EFI`、USB から実行すると USB の `/Volumes/OPENCORE/EFI` を使います（`EFI_SRC=パス` で指定も可）。
- **シリアル番号**：初回インストールでは内蔵 EFI に Windows Boot Manager しかなく、引き継ぐシリアルがないため、USB の config.plist のシリアル（手順 0 で `gen_smbios.ps1` が入力したもの）をそのまま使います。リポジトリの公開版（シリアルは空）で更新するときだけ、内蔵 EFI のシリアル・MLB・UUID・ROM を引き継ぎます。どちらにもシリアルがない場合は、何も書き込まずに停止します。

手動で行う場合：
1. **MountEFI** を使うか、ターミナルで `sudo diskutil mount disk0s1`（内蔵 SSD の EFI パーティション。番号は `diskutil list` で確認）。
2. USB の `OPENCORE` にある `EFI/OC` を内蔵 EFI の `EFI/OC` にまるごとコピーします（デュアルブートでは **`EFI/Microsoft` を残し**、`EFI/BOOT` が Windows のものなら上書きしないでください）。
3. 内蔵 EFI の `config.plist` を ProperTree で編集します：
   - `Misc → Boot → LauncherOption` を `Full` に（OpenCore が自分を BIOS の起動項目に登録し、Windows Update に上書きされるのを防ぎます）
   - `NVRAM → Add → 7C436110… → boot-args` から `-v` を削除（文字の流れる起動が不要な場合）
   - `Misc → Debug → AppleDebug / ApplePanic` は `false` にしてもかまいません
   - `Misc → Boot → HideAuxiliary` を `true` に（リカバリなどを隠し、必要なときはスペースキーで表示）
4. **Windows は BIOS から起動してください**：電源投入時に F2 → Exit → Boot Override → **Windows Boot Manager**。OpenCore のメニューにも Windows は表示されますが、OpenCore は Mac の SMBIOS とこの機種の ACPI パッチ（S3、EC、GPRW）を Windows にも適用し、BitLocker の TPM 測定値も BIOS から起動したときと変わってしまいます。

### 3-2 Wi-Fi と AirDrop
- **AirDrop が使えます（beta）**：EFI は既定で **[ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 0.7.0-beta.2（Sequoia 版）**を使います。AirportItlwm のフォークで、AirDrop に必要な AWDL を追加したものです。あわせて **BTLEAdvFixup 0.9.11** で Intel Bluetooth から AirDrop の LE アドバタイズを出せるようにしています。
  - 本機で確認済み（AX201、15.8.3 24H241）：iPhone → Mac、Mac → iPhone とも成功、AirDrop チャンネル 149、スリープ復帰後も Wi-Fi・Bluetooth・AirDrop は正常。プロジェクトの説明では Handoff とユニバーサルクリップボードも動作し、Wi-Fi 経由の Sidecar／ユニバーサルコントロールは非対応です。
  - 設定：`IntelBTPatcher.kext` は必ず無効にします（BTLEAdvFixup と同じ関数をフックするため、両方読み込むとパニックします）。boot-args に `-btleadv`（ほかに `-btlfxa2dpcheck`、`unfairgva=4`。下の Apple Music を参照）、読み込み順は IntelBluetoothFirmware → BlueToolFixup → BTLEAdvFixup。
  - AirDrop には Mac が Wi-Fi に接続している必要があります。AirDrop の待ち受け中は通常の Wi-Fi が少し遅くなります。
  - ⚠️ **macOS をアップデートする前に**：boot-args から `-btleadv` を外して一度起動してからアップデートしてください（`sudo sh /Volumes/MACOS15/btleadv.sh off`）。そのままだと差分アップデートが失敗することがあります。アップデート後、新しいビルドが ForbiddenItlwm の対応リストにあることを確認してから戻します（`btleadv.sh on`）。詳しい手順は 3-7 を参照してください。
  - beta のカーネルドライバで、作者はコードの大部分を AI の支援で書いたと明記しています。ドライバは GPL-2.0、BTLEAdvFixup は GPL-3.0 で、ソースは上記リンクの `v0.7.0-beta.2` タグにあります。
- **AirDrop なしの予備ドライバ**：EFI には（無効の状態で）**AirportItlwm 2.4.0（Sequoia 版）**も残しています。[laobamac/itlwm](https://github.com/laobamac/itlwm)（commit `7204c69`、OpenIntelWireless/itlwm のフォーク）からビルドした Sequoia 版で、EFI に同梱済みです。単体のダウンロードは [Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases) の `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip`（HP x360 830 G6 + AX200 と本機 AX201 で 15.8.3 の動作を確認済み）。ライセンスは GPL-2.0、ソースコード：<https://github.com/laobamac/itlwm/tree/7204c69d1bfa7f5cc0f7864e08fb03e55d0ec29e>（Releases にもソースのアーカイブを添付）。
- macOS **標準の Wi-Fi メニュー**からそのまま接続できます。**HeliPort は不要**で、SIP を無効にする必要も OCLP の root patch も不要です。
- 設定は上記リポジトリと同じです：`SecureBootModel = Disabled`、AirportItlwm は Darwin 24 限定（MinKernel 24.0.0 / MaxKernel 24.99.99）、Bluetooth 用に boot-args に `-btlfxallowanyaddr`。
- この AX201 のファームウェア `iwlwifi-QuZ-a0-hr-b0-68` と PCI ID `8086:02F0` はこの kext に含まれているので、インストール段階から Wi-Fi が使えます。
- **バックアップ 1（AirportItlwm に戻す。AirDrop なし）**：config.plist で `ForbiddenItlwm.kext`・`BTLEAdvFixup.kext` を無効、`AirportItlwm.kext`・`IntelBTPatcher.kext` を有効にし、boot-args から `-btleadv` を外します。
- **バックアップ 2**：AirportItlwm も動かない場合は、`itlwm.kext` を `true`（他の Wi-Fi kext は無効）にし、`PostInstall/HeliPort.dmg` をインストールして HeliPort のメニューから接続します。
- **macOS 26 にアップグレードする前に**：ForbiddenItlwm と BTLEAdvFixup は Sequoia 版で、15.x でしか読み込まれません（MaxKernel 24.99.99）。アップグレードすると Wi-Fi が使えなくなるので、先に ForbiddenItlwm の Tahoe 版に替えるか itlwm を使ってください。
- 有線 LAN（I219-V）は挿すだけで使えます。

### 3-3 HDMI
HDMI は使えます（1920×1080 のモニターで確認済み）。この機種の HDMI 端子は **connector 2・BusID 0x02** で、LSPCON チップ（DP→HDMI 変換）を経由しています。config は設定済みです：
- `framebuffer-con2-busid = 02000000`（ネイティブの 0x04 ではホットプラグを検出しません）
- `enable-lspcon-support = 01000000`、`framebuffer-con2-has-lspcon = 01000000`
- `framebuffer-con2-preferred-lspcon-mode = 00000000`（LS モード、HDMI 1.4）

LSPCON を有効にしないと、モニターは認識されても画面が真っ暗のままです。PCON モード（`01000000`、HDMI 2.0）では挿し直してから映るまで約 1 分かかりましたが、LS モードにすると挿してすぐ映ります。PCON モードが必要なのは 4K60 モニターだけです。

**注意：蓋を閉じたまま起動しないでください。** 蓋を閉じて起動すると BIOS は起動画面を HDMI にだけ出力し、内蔵パネルは初期化されません。macOS のグラフィックスドライバーは BIOS が点灯させた内蔵パネルしか引き継がないため、あとで蓋を開けても内蔵画面は真っ暗のままで、スリープ復帰でも戻らず、再起動するしかありません。蓋を開けて起動し、デスクトップが出てから閉じれば（クラムシェルモード）問題ありません。起動画面が外部モニターにしか出ない場合は、HDMI を抜いて起動し、デスクトップが出てから挿してください。（同じ症状：acidanthera/bugtracker#1927、未修正。起動時だけ蓋が開いていると見せかける SSDT も試しましたが効果はありませんでした。）
4. USB-C からの映像出力も使えます（DP Alt Mode、connector 1 経由）。Dell DA310 ドックで確認：1080p モニター、USB 3 ハブ、RTL8153 有線 LAN すべて追加設定なしで動作します。

### 3-4 サウンド
- 実測（15.8.3）：HDA コントローラは macOS で正常に使え、AppleHDA が ALC295（codec `10EC:0295`、サブシステム `10F7:8369`）を駆動できます。**SST の問題ではありません。**
- **layout 3 では音が出ません**：スピーカーを node 0x17 に設定していますが、この機種のスピーカーは node 0x14（ALC295 搭載ノートでよくある接続）です。config は `layout-id = 13` に変更済みです。
- 13 でも音が出ない場合は、`DeviceProperties → PciRoot(0x0)/Pci(0x1f,0x3) → layout-id` を順に変えてみてください。**スピーカーが 0x14 の layout を先に**試します：
  `13 → 21 → 15 → 77 → 33 → 75 → 22 → 28 → 69 → 23 → 24`、最後にスピーカーが 0x17 の `1 → 14`
  （書き方：13 = `0D000000`、21 = `15000000`、15 = `0F000000`、77 = `4D000000`、33 = `21000000`、75 = `4B000000`）
- 手早く試す方法：config を変えずに、boot-args に一時的に `alcid=21` のような引数を追加します（AppleALC が layout-id を上書きします）。
- 見分け方：イヤホンでは音が出てスピーカーから出ない → スピーカーの node が違うので layout を変える。イヤホンも出ない → 「システム設定 → サウンド → 出力」で内蔵スピーカーが選ばれているか確認。

### 3-5 サークルスクロール（CircleScroll）
**いちばん簡単：インストーラを使う。** [Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases) から `CircleScroll-1.5.1.pkg` をダウンロードします。Apple の開発者署名がなく、macOS 15 では「右クリック →開く」で Gatekeeper を回避できなくなったため、次の手順で開きます：
1. pkg をダブルクリックし、「開けません」という警告が出たら「完了」を押します。
2. 「システム設定 → プライバシーとセキュリティ」のいちばん下の「セキュリティ」で、pkg の横の「**このまま開く**」を押してパスワードを入力します（ブロックされてから約 1 時間だけ表示されます）。
3. 確認ダイアログでもう一度「このまま開く」を押し、インストーラの指示に従います。
（先にターミナルで `xattr -d com.apple.quarantine ~/Downloads/CircleScroll-1.5.1.pkg` を実行すれば、ダブルクリックでそのままインストールできます。）

`/Applications/CircleScroll.app` にインストールされ、ログイン時の自動起動が設定されて、そのまま起動します。続けて下の手順 3 を行ってください。インストーラは `sh PostInstall/CircleScroll/package.sh` で自分で作成することもできます。

**自分でビルドする場合：**
1. ビルドツールをインストール：ターミナルで `xcode-select --install`（ネットワークが必要、約 1 GB）。
2. ```
   cd /Volumes/MACOS15/PostInstall/CircleScroll
   sh build.sh
   ```
   `~/Applications/CircleScroll.app` にインストールされ、ログイン時の自動起動が設定されます。
3. 「システム設定 → プライバシーとセキュリティ → アクセシビリティ」で **CircleScroll** をオンにします。
4. メニューバーにファンのアイコンが出ます。1 本指で**タッチパッドの外周リング**から円に沿って回すと、時計回りで下へ、反時計回りで上へスクロールします（メニューの「逆方向」で反転可）。約 10° 以上回すとスクロールが始まり、スクロール中はカーソルが固定されます。中央部分は通常どおりカーソル移動、2 本指スクロールもそのまま使えます。
5. メニューで感度（低／中／高／最高）、外周リングの幅（狭い／標準／広い）、ログイン時に起動を設定できます。メニューの言語はシステムの言語設定（日本語・中国語・英語）に従います。
6. アイコンの横に `?` が出る場合はマルチタッチデバイスが見つかっていません。タッチパッドは **VoodooRMI（RMII2C）** で動いている必要があります。`ioreg -rc VoodooI2CDeviceNub` で TPD0 の下が `RMII2C` か確認してください。`VoodooI2CHIDDevice` の場合はマウスモードなので、サークルスクロールは使えません。`◎!` はアクセシビリティの許可がまだという意味です。
7. CircleScroll は**電源スライドスイッチでのスリープ**も担当します（下の「スリープ」参照）。メニューの「電源スライドスイッチでスリープ」でオフにできます。

### 3-5a ファン（CircleScroll の「ファン」メニュー）
ファンは EC のファームウェアが制御しており、Macs Fan Control のようなソフト（SMC を読み書きするもの）からは操作できません。EFI の **PanaFanControl.kext**（このプロジェクト独自、ソースは `src/PanaFanControl`）が、BIOS の Intel DPTF テーブルが OS 向けに用意しているメソッドを呼び出します（EC へは直接書き込みません）：
- **自動（標準）**：EC が回転数を決めます。起動時はこの状態です。
- **固定 30／50／70／100%**（`EC0.TFN1._FSL`）：20% 未満は 20% に引き上げます。スリープとシャットダウンの前に自動へ戻し、復帰後に CircleScroll が設定を再適用します。
- **静音ファンカーブ**（`EC0.SEFM(1)`）。
- **CPU 電力制限の解除**（`EC0.SEPL(0)`）：CPU が高い性能を保てますが、温度とファンの音が上がります。

CircleScroll は設定を保存します。既定値のままなら何も送信せず、CircleScroll を終了するとファンは自動に戻ります。EC 自身の過熱保護は常に有効です。ファームウェアが実際の回転数を提供しないため、Stats などでは RPM を表示できません。ターミナルでは `fanctl`（`sh src/PanaFanControl/build.sh` で作成、Xcode が必要）も使えます：`fanctl`、`fanctl 70`、`fanctl auto`、`fanctl curve 1`、`fanctl limit 0`。メニューに「PanaFanControl.kext が読み込まれていません」と出る場合は、config.plist の `Kernel → Add` に `PanaFanControl.kext` があり `Enabled=true` になっているか確認してください。

### 3-5b HiDPI（文字が小さい）
パネルは 12.1" 1920×1200 で、標準では 1:1 表示のため文字がとても小さくなります。
1. ターミナルで実行：
   ```
   sudo sh /Volumes/MACOS15/PostInstall/hidpi.sh
   ```
   `/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-6af/DisplayProductID-1068` を作成し、HiDPI モード 1680×1050、1600×1000、1440×900、1280×800、1152×720、1024×640、960×600 を追加します（各モード 2 エントリ、パネル自身の `IODisplayEDID` 付き、WindowServer の表示モードキャッシュも削除）。元に戻す：`sudo sh /Volumes/MACOS15/PostInstall/hidpi.sh uninstall` を実行して再起動。
2. **現状：ネイティブの HiDPI は使えません。** framebuffer には 2560×1600 などの 2x モードがありますが、macOS 15 の WindowServer はこの内蔵パネルの density 2.0 モードをすべて使用不可とし、強制的に切り替えると CGError 1007（`Mode … not available`）が返ります。代わりに 1x のスケーリングモードを使います：
   ```
   cd tools && clang -fobjc-arc -framework Foundation -framework ApplicationServices -sectcreate __TEXT __info_plist tool-Info.plist -o cgsmodes cgsmodes.m
   ./cgsmodes            # WindowServer 内部の全モードを一覧表示
   ./cgsmodes 40 save    # 1440×900（#40）。46 = 1600×1000、34 = 1280×800、18 = ネイティブ 1920×1200
   ```
   番号は実際の一覧で確認してください。1440×900 は「システム設定 → ディスプレイ」には表示されないので、切り替えはこのコマンドで行います。くっきりした HiDPI が必要な場合は、仮想ディスプレイ＋ミラーリング（BetterDisplay など）を使うしかありません。
3. config からは `framebuffer-fbmem` を削除済みです（`0x3EA50009` のネイティブ値は動的）。`framebuffer-stolenmem = 19MB` のみ残しています。
4. OpenCore の起動メニューは `UIScale = 2`（`NVRAM → 4D1EDE05… → UIScale`）に設定済みで、起動メニューと起動時の文字も大きく表示されます。

### 3-6 その他
- キーボード：日本語 JIS 配列が既定（`prev-lang:kbd = zh-Hant:16384`）。「システム設定 → キーボード」で変更できます。
- バッテリー、輝度、輝度キー：ECEnabler + SMCBatteryManager + SSDT-PNLF + BrightnessKeys。Panasonic の Fn 輝度キーが効かない場合は、「キーボードショートカット」で F14/F15 に割り当ててください。
- スリープ：**この機種の BIOS は Windows のモダンスタンバイ（S0ix）しか対応していません**。DSDT には `_S0_ _S4_ _S5_` しかなく `_S3_` がなく、FACP に `LOW_POWER_S0_IDLE_CAPABLE` が設定されています。macOS は S0ix に対応していないため、そのままでは蓋を閉じても電源キーでもスリープしません（蓋の `Notify(LID0,0x80)` と電源キーの `Notify(PWRB,0x80)` 自体は macOS に届いています）。
  - config に `SSDT-S3.aml`（`tools/make_ssdt_s3.py` で生成。`Name(\_S3, Package(){5,5,0,0})` だけを宣告）を追加して S3 を補っています。
  - 正常に復帰できるかは BIOS が S3 の復帰処理を残しているかによります。復帰時に再起動してしまう場合は、config で `SSDT-S3.aml` を `Enabled=false` にすれば元に戻ります。
  - 併せて設定（ターミナル）：`sudo pmset -a hibernatemode 0 standby 0 autopoweroff 0 powernap 0 tcpkeepalive 0 proximitywake 0`。「システム設定 → バッテリー → オプション」で「ネットワークアクセスによるスリープ解除」をオフにします。
  - 実測：SSDT-S3 を入れると蓋を閉じてスリープ（`Clamshell Sleep`）し、正常に復帰します（BIOS は S3 resume を保持）。ただし約 5 秒後に勝手に復帰していました（`DarkWake from Invalid … due to /HID Activity`）。
  - `SSDT-GPRW.aml`（`tools/make_ssdt_gprw.py` で生成）＋ ACPI パッチ `GPRW→XPRW`（DSDT のメソッド定義だけを変更、Count 1）を追加：GPE 0x6D（USB／サウンド／LAN の PME）ではスリープ解除されなくなります。ほかの復帰要因は変わりません。副作用：スリープ中に USB キーボード／マウスを操作しても復帰しないので、蓋を開けるか電源スイッチを使ってください。
  - 電源スライドスイッチ：イベントは macOS に届きます（EC `_QF0` → `Notify(PWRB,0x80)` → AppleACPIButton、HID consumer page）が、macOS はそれではスリープしません。CircleScroll が引き受け、電源キーを受け取ると `IOPMSleepSystem` を呼びます（メニューの「電源スライドスイッチでスリープ」でオフ可。復帰直後 5 秒間は無視）。
  - Panasonic のスリープ／復帰音：Windows のモダンスタンバイでは `PEPD._DSM` が `EC0.EC54(x)` を呼び、EC レジスタ 0x0A に書き込みます（画面オフ 0x80 → スタンバイ開始 0x83 → スタンバイ終了 0x80 → 画面オン 0x00）。macOS は S3 を使うためこれが呼ばれず、音が鳴りません。`SSDT-ECSLEEP.aml`（`tools/make_ssdt_ecsleep.py`）＋ `_PTS→ZPTS`、`_WAK→ZWAK` パッチを追加し、S3 のスリープ／復帰時に同じ順番で書き込むようにしました。復帰がおかしくなる場合は、この 3 項目を `Enabled=false` にしてください。
  - **Bluetooth がまったく使えない（起動直後から）**：ログに `OI_HciIfc_Init_USB -- Initialization failed` が出て、bluetoothd が約 17 秒ごとに落ちます（システムが定期的に引っかかる原因にもなります）。NVRAM `7C436110…` の `bluetoothExternalDongleFailed = 00` と `bluetoothInternalControllerInfo = 00×14` が不足していたためです（macOS 12 以降の Intel Bluetooth に必要。Dortania の Bluetooth ガイド参照）。config の Add と Delete に追加済みです。
  - 復帰後に Bluetooth が使えない：AX201 の Bluetooth は S3 中に電源が切れ、復帰のたびに USB 上で再接続されます（`HS10 … hardware connection lost`）。macOS 15 ではこのとき bluetoothd が落ち続け、再起動するまで直りません。CircleScroll 1.2 はスリープ直前に Bluetooth をオフにし、通常の復帰から 3 秒後にオンに戻します（メニュー「スリープ中は Bluetooth をオフ」、既定でオン。初回は Bluetooth の許可を求められることがあります）。
  - 復帰後にキーボードが使えない：VoodooPS2Controller の `WakeDelay` を 10 ms から 500 ms に変更し、Panasonic の EC の PS/2 キーボードが戻ってからコントローラを再初期化するようにしました。
- 非対応：指紋認証（Synaptics。USB マップから除外済み）、Thunderbolt のホットプラグ、Wi-Fi 経由の Sidecar／ユニバーサルコントロール（AirDrop は 3-2 を参照）。
- Windows の時刻がずれる場合：Windows で管理者として実行
  `reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f`


### 3-7 macOS のアップデート
Wi-Fi／Bluetooth ドライバ（ForbiddenItlwm、BTLEAdvFixup、AirportItlwm）は macOS 15（Darwin 24）専用です。手順を誤ると Wi-Fi と Bluetooth が両方使えなくなることがあり、オフラインでインストールして有線 LAN もない場合は復旧が難しくなります。
1. **自動アップデートをオフに**：「システム設定 → 一般 → ソフトウェアアップデート」→「自動アップデート」の ⓘ で、「アップデートが利用可能な場合はダウンロード」と「macOS アップデートをインストール」をオフにします。「セキュリティ対応とシステムファイルをインストール」はオンのままでかまいません。「macOS Tahoe にアップグレード」は押さないでください。
2. **15.x のマイナーアップデートの前に**：[ForbiddenItlwm の Releases](https://github.com/retropineaple/ForbiddenItlwm/releases) で新しい macOS に対応しているか確認し（新しい Sequoia 版があれば先に入れ替え）、`sudo sh /Volumes/MACOS15/btleadv.sh off`（またはリポジトリの `tools/btleadv.sh`）で `-btleadv` を外して一度再起動します。
3. レスキュー USB（起動できる EFI）と有線 LAN（I219-V か USB-C の LAN アダプタ）を用意してから、「ソフトウェアアップデート」でインストールします。
4. アップデート後、Wi-Fi と Bluetooth が動くことを確認し（`kmutil showloaded --list-only | grep -iE 'itlwm|btleadv'` で ForbiddenItlwm と BTLEAdvFixup が表示されます）、`btleadv.sh on` を実行して再起動すると AirDrop が戻ります。
5. **macOS 26**：上記ドライバは MaxKernel 24.99.99 までなので、アップグレード後は Wi-Fi が確実に使えなくなり、Bluetooth も使えなくなる可能性があります（有線 LAN はたいてい使えます）。先に Tahoe 版ドライバに入れ替えて MaxKernel を調整する必要があり、このプロジェクトでは未検証です。

---

## トラブルシューティング
| 症状 | 対処 |
|---|---|
| OpenCore のメニューにリカバリが出ない | スペースキーで隠し項目を表示。USB に `OPENCORE/com.apple.recovery.boot/BaseSystem.dmg` があるか確認 |
| `[EB|#LOG:EXITBS:START]` で止まる | config で `Booter → Quirks → SetupVirtualMap = false` にして再試行。だめなら `DevirtualiseMmio = false` |
| `IOConsoleUsers: gIOScreenLock…` で止まる／画面が真っ暗 | 内蔵 GPU の問題：boot-args に一時的に `-igfxvesa` を追加して起動し、framebuffer を確認 |
| タッチパッドが動かない | まず外付けマウスでインストールを終える。SSDT-XOSI と `_OSI→XOSI` パッチが両方有効か確認。`ioreg -rc VoodooI2CDeviceNub` で `TPD0` の下が `RMII2C`（正常）か `VoodooI2CHIDDevice`（バックアップ）か確認 |
| カーソルは動くが 2 本指スクロール／ジェスチャーが使えない | RMII2C が接続されず、VoodooI2CHID のマウスモードになっています。config で `VoodooRMI.kext`、`VoodooRMI…/VoodooInput.kext`、`RMII2C.kext` がすべて `Enabled=true`、`VoodooI2C…/VoodooInput.kext` が `false` か確認（VoodooInput は同時に 1 つしか読み込めません） |
| インストール途中で "An error occurred..." | ディスクユーティリティでインストール先が APFS か確認。スクリプトのオプション 2（startosinstall）を使う |
| Apple Music のストリーミングが 0:00 で止まる／再生すると AirPods が切断される | boot-args に `unfairgva=4`（FairPlay が Intel ME を使わない）と `-btlfxa2dpcheck`（BlueToolFixup 2.7.3 以降が必要）があるか `nvram boot-args` で確認 |
| きれいな状態に戻したい | OpenCore のメニューでスペースキー → Reset NVRAM |

## EFI の内容
- **ACPI**：SSDT-PLUG、SSDT-EC-USBX-LAPTOP（本物の EC0 を残す）、SSDT-AWAC-DISABLE、SSDT-PMC、SSDT-PNLF、SSDT-SBUS-MCHC、SSDT-XOSI ＋ `_OSI→XOSI` パッチ、SSDT-S3、SSDT-GPRW ＋ `GPRW→XPRW`、SSDT-ECSLEEP ＋ `_PTS→ZPTS`／`_WAK→ZWAK`
- **Kexts**：Lilu、VirtualSMC（+Processor/Battery）、WhateverGreen、AppleALC、ECEnabler、NVMeFix、IntelMausi、ForbiddenItlwm 0.7.0-beta.2（AirportItlwm 2.4.0・itlwm は無効化してバックアップ）、IntelBluetoothFirmware、BlueToolFixup 2.7.3、BTLEAdvFixup 0.9.11（IntelBTPatcher は無効）、VoodooPS2（キーボードのみ）、VoodooI2C（+GPIO/Services）、VoodooRMI 1.4.3（+VoodooInput/RMII2C、タッチパッドのマルチタッチ）、VoodooI2CHID（バックアップ、マウスモード）、BrightnessKeys、USBMap、PanaFanControl（ファン、このプロジェクト独自）
- **USBMap**（Panasonic の ACPI `_UPC` と実機のデバイス位置から作成、計 9 ポート）：HS01/SS01、HS03/SS03、HS04/SS04（USB-A × 3）、HS02（USB-C の USB2）、HS06（カメラ）、HS10（Bluetooth）
- **iGPU**：platform-id `0900A53E`、device-id `9B3E0000`、stolenmem 19MB、con2 = HDMI（BusID 0x02 + LSPCON）、バックライトレジスタの修正

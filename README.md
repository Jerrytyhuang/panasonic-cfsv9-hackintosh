# Panasonic Let's note CF-SV9 — macOS 15 Sequoia (OpenCore)

**[繁體中文](#繁體中文) ｜ [日本語](#日本語) ｜ [English](#english)**

OpenCore 1.0.8 · macOS 15.8.3 · SMBIOS `MacBookPro16,2` · [Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases)

| | |
|---|---|
| Model | Panasonic Let's note CF-SV9-1L |
| CPU | Intel Core i5-10210U (Comet Lake-U) |
| GPU | Intel UHD (9B41 → spoofed 9B3E, platform-id `0900A53E`) |
| RAM / SSD | 16 GB / Crucial P3 1TB NVMe |
| Wi-Fi / BT | Intel AX201 (CNVi, 8086:02F0 / 8087:0026) |
| LAN | Intel I219-V |
| Audio | Realtek ALC295 (10EC:0295, subsystem 10F7:8369) |
| Touchpad | Synaptics SYNA0102 (06CB:CDEA), round, I2C / RMI4 |
| Display | 12.1" 1920×1200 (AUO 06AF:1068) |

---

## 繁體中文

用 OpenCore 讓 Panasonic Let's note CF-SV9 執行 macOS 15 Sequoia。安裝 USB 可以在 Windows 上製作，**全程離線安裝**，安裝中途不需要網路。

> **公開版說明**：`config.plist` 的序號、MLB、UUID、ROM 都是空的。使用前請執行 `gen_smbios.ps1`（Windows，會順便把 I219-V 的 MAC 填入 ROM），或用 GenSMBIOS 產生 `MacBookPro16,2` 的序號。產生序號後的 config.plist 請勿提交到公開 repo。

### 下載（[Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases)）
| 檔案 | 內容 |
|---|---|
| `CF-SV9-OpenCore-1.0.8-EFI.zip` | 完整 EFI（序號與 MAC 已移除） |
| `CircleScroll-1.2.pkg` | 圓形觸控板轉圈捲動、電源開關睡眠、睡眠時的藍牙處理 |
| `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip` | Wi-Fi 驅動（AirportItlwm 2.4.0 Sequoia 版＋itlwm 2.3.0 備援） |

### 狀態
| 功能 | 狀態 | 說明 |
|---|---|---|
| 內顯加速 | ✅ | Metal 3 |
| Wi-Fi | ✅ | [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 0.7.0-beta.2（AirportItlwm 分支），用原生 Wi-Fi 選單連線；AirportItlwm 2.4.0 保留作備援 |
| AirDrop | ✅ beta | ForbiddenItlwm＋BTLEAdvFixup，雙向實測成功、睡眠喚醒後正常。更新 macOS 前先拿掉 `-btleadv` |
| 共用剪貼板 | ✅ | iPhone ↔ Mac 雙向複製貼上實測可用 |
| AirPods 自動切換裝置 | ✅ | AirPods Pro 設定、iPhone ↔ Mac 自動切換、來電時切到 iPhone、通話結束後回到 Mac 繼續播放，都實測可用 |
| 藍牙 | ✅ | IntelBluetoothFirmware 2.4.0＋BlueToolFixup＋BTLEAdvFixup（取代 IntelBTPatcher），以及 NVRAM `bluetoothExternalDongleFailed` / `bluetoothInternalControllerInfo` |
| 有線網路、電池、背光、USB（9 port）、CPU 電源管理 | ✅ | |
| 音效 | ✅ | AppleALC `layout-id = 13`（喇叭在 node 0x14；layout 3 沒聲音） |
| 觸控板 | ✅ | VoodooRMI 1.4.3（RMII2C）：多點觸控、輕點點按、雙指捲動 |
| 轉圈捲動 | ✅ | CircleScroll：從外圈畫圈捲動，捲動時游標不動 |
| 睡眠／喚醒 | ✅ | 合蓋、撥電源開關都會睡，能正常喚醒（SSDT-S3、SSDT-GPRW、CircleScroll） |
| 喚醒後的鍵盤和藍牙 | 🔧 | 已加入修正（VoodooPS2 `WakeDelay` 500 ms、CircleScroll 睡前關藍牙），待長時間睡眠驗證 |
| Panasonic 入睡／喚醒提示音 | 🔧 | SSDT-ECSLEEP，待確認 |
| HiDPI | ⚠️ | macOS 15 拒絕這片面板的所有 HiDPI 模式，改用 1x 縮放 1440×900（`tools/cgsmodes.m`） |
| HDMI | ✅ | connector 2 / BusID 0x02 + LSPCON（LS 模式），插上即亮 |
| USB-C 擴充座（影像、USB、網路） | ✅ | 實測 Dell DA310：1080p 外接螢幕（connector 1）、USB 3 Hub、Realtek RTL8153 有線網路都正常 |
| 指紋、Thunderbolt 熱插拔、Wi-Fi 隨航／通用控制 | ❌ | 不支援 |

### 安裝
完整步驟見 **[README-安裝指南.md](README-安裝指南.md)**。大致流程：
1. 在 Windows 執行 `gen_smbios.ps1` 產生序號，再以系統管理員身分執行 `make_usb.ps1` 製作 USB。
2. BIOS（F2）關閉 Secure Boot。
3. 從 USB 開機，進入 Recovery，用磁碟工具程式建立 APFS 分割區，再執行 `sh /Volumes/MACOS15/offline-install.sh`。
4. 安裝完成後執行 `sudo sh tools/install_internal_efi.sh`，把 EFI 寫進內建硬碟。這個腳本會先備份原本的 EFI，並沿用內建 EFI 原有的序號。

### CircleScroll（轉圈捲動）
選單列小工具，圖示為 `◎`：
- 一根手指從觸控板**外圈**開始畫圈就能捲動：順時針往下、逆時針往上，捲動時游標不動。
- **撥電源滑動開關**就進入睡眠（macOS 本身會忽略這個開關）。
- 睡眠前關閉藍牙、喚醒後再打開。
- 選單可調靈敏度、外圈寬度、反向，並設定登入時自動啟動。選單語言跟隨系統（繁中、日文、英文）。

安裝方式：下載 `CircleScroll-1.2.pkg`，在檔案上按右鍵 →「打開」，再到「系統設定 → 隱私權與安全性 → 輔助使用」打開 CircleScroll。原始碼在 `USB/P2_MACOS15/PostInstall/CircleScroll/`，執行 `build.sh` 可自行編譯，執行 `package.sh` 可產生安裝包。

### 重要修正紀錄
- **睡眠**：BIOS 只支援 Modern Standby（S0ix），沒有 `_S3_`。SSDT-S3 補上 S3；SSDT-GPRW 搭配 `GPRW→XPRW` 補丁，防止 GPE 0x6D 讓電腦立刻醒來；SSDT-ECSLEEP 搭配 `_PTS/_WAK` 改名，比照 Windows 寫入 EC54。
- **藍牙**：缺少上述兩個 NVRAM 值時，bluetoothd 會以 `OI_HciIfc_Init_USB -- Initialization failed` 失敗，並每 17 秒崩潰一次。
- **觸控板**：SYNA0102 沒有 Precision Touchpad 介面，VoodooI2CHID 只能把它當單點滑鼠，必須用 VoodooRMI。
- **HiDPI**：framebuffer 已有 2x 模式，但 WindowServer 把這片內建面板的 density 2.0 模式全部標成不可用（CGError 1007）。

### 目錄
| 路徑 | 內容 |
|---|---|
| `USB/P1_OPENCORE/EFI` | OpenCore EFI |
| `USB/P2_MACOS15` | 離線安裝腳本、PostInstall（CircleScroll、hidpi.sh、HeliPort）、指南 |
| `tools/` | 建置與下載腳本、SSDT 產生器、`install_internal_efi.sh`、`package_efi.py`、`cgsmodes.m` |
| `gen_smbios.ps1` / `make_usb.ps1` | Windows：產生序號／製作 USB |

---

## 日本語

OpenCore で Panasonic Let's note CF-SV9 に macOS 15 Sequoia をインストールします。インストール USB は Windows で作成でき、**インストールはオフラインで完結**します（途中でネットワークは不要です）。

> **公開版について**：`config.plist` のシリアル番号・MLB・UUID・ROM は空になっています。使う前に `gen_smbios.ps1`（Windows。I219-V の MAC を ROM として入力）か GenSMBIOS で `MacBookPro16,2` のシリアルを生成してください。シリアル入りの config.plist は公開リポジトリにコミットしないでください。

### ダウンロード（[Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases)）
| ファイル | 内容 |
|---|---|
| `CF-SV9-OpenCore-1.0.8-EFI.zip` | EFI 一式（シリアル・MAC は削除済み） |
| `CircleScroll-1.2.pkg` | 円形タッチパッドのサークルスクロール、電源スイッチでスリープ、スリープ時の Bluetooth 処理 |
| `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip` | Wi-Fi ドライバ（AirportItlwm 2.4.0 Sequoia 版＋バックアップ用 itlwm 2.3.0） |

### 動作状況
| 機能 | 状況 | 説明 |
|---|---|---|
| 内蔵 GPU のアクセラレーション | ✅ | Metal 3 |
| Wi-Fi | ✅ | [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 0.7.0-beta.2（AirportItlwm のフォーク）。標準の Wi-Fi メニューで接続。AirportItlwm 2.4.0 は予備として同梱 |
| AirDrop | ✅ beta | ForbiddenItlwm＋BTLEAdvFixup。双方向で動作確認、スリープ復帰後も正常。macOS アップデート前に `-btleadv` を外すこと |
| ユニバーサルクリップボード | ✅ | iPhone ↔ Mac の双方向コピー＆ペーストを確認済み |
| AirPods の自動切り替え | ✅ | AirPods Pro の設定、iPhone ↔ Mac の自動切り替え、着信時の iPhone への切り替え、通話後の Mac での再生再開を確認済み |
| Bluetooth | ✅ | IntelBluetoothFirmware 2.4.0＋BlueToolFixup＋BTLEAdvFixup（IntelBTPatcher の代わり）、NVRAM `bluetoothExternalDongleFailed` / `bluetoothInternalControllerInfo` |
| 有線 LAN、バッテリー、バックライト、USB（9 ポート）、CPU 電源管理 | ✅ | |
| サウンド | ✅ | AppleALC `layout-id = 13`（スピーカーは node 0x14。layout 3 では音が出ません） |
| タッチパッド | ✅ | VoodooRMI 1.4.3（RMII2C）：マルチタッチ、タップでクリック、2 本指スクロール |
| サークルスクロール | ✅ | CircleScroll：外周リングから円を描くとスクロール。スクロール中はカーソルが動きません |
| スリープ／復帰 | ✅ | 蓋を閉じる、または電源スイッチでスリープし、正常に復帰します（SSDT-S3、SSDT-GPRW、CircleScroll） |
| 復帰後のキーボードと Bluetooth | 🔧 | 修正済み（VoodooPS2 `WakeDelay` 500 ms、CircleScroll がスリープ前に Bluetooth をオフ）。長時間スリープでの確認待ち |
| Panasonic のスリープ／復帰音 | 🔧 | SSDT-ECSLEEP。確認待ち |
| HiDPI | ⚠️ | macOS 15 がこのパネルの HiDPI モードをすべて拒否するため、1x スケーリングの 1440×900 を使用（`tools/cgsmodes.m`） |
| HDMI | ✅ | connector 2 / BusID 0x02 + LSPCON（LS モード）。挿すとすぐ映ります |
| USB-C ドック（映像・USB・有線 LAN） | ✅ | Dell DA310 で確認：1080p 外部モニター（connector 1）、USB 3 ハブ、Realtek RTL8153 有線 LAN すべて動作 |
| 指紋認証、Thunderbolt ホットプラグ、Wi-Fi 経由の Sidecar／ユニバーサルコントロール | ❌ | 非対応 |

### インストール
詳しい手順は **[README-インストールガイド.md](README-インストールガイド.md)** を参照してください。大まかな流れ：
1. Windows で `gen_smbios.ps1` を実行してシリアルを生成し、管理者として `make_usb.ps1` を実行して USB を作成します。
2. BIOS（F2）で Secure Boot を無効にします。
3. USB から起動してリカバリに入り、ディスクユーティリティで APFS パーティションを作成してから `sh /Volumes/MACOS15/offline-install.sh` を実行します。
4. インストール後、`sudo sh tools/install_internal_efi.sh` で EFI を内蔵 SSD に書き込みます。このスクリプトは元の EFI を先にバックアップし、内蔵 EFI にあるシリアル番号を引き継ぎます。

### CircleScroll（サークルスクロール）
メニューバーに `◎` が表示される常駐アプリです：
- タッチパッドの**外周リング**から 1 本指で円を描くとスクロールします。時計回りで下へ、反時計回りで上へ。スクロール中はカーソルが動きません。
- **電源スライドスイッチ**でスリープします（macOS 自体はこのスイッチを無視します）。
- スリープ前に Bluetooth をオフにし、復帰後にオンに戻します。
- メニューで感度・リングの幅・逆方向・ログイン時に起動を設定できます。メニューの言語はシステムに従います（日本語・中国語・英語）。

インストール方法：`CircleScroll-1.2.pkg` をダウンロードし、ファイルを右クリック →「開く」を選びます。そのあと「システム設定 → プライバシーとセキュリティ → アクセシビリティ」で CircleScroll をオンにしてください。ソースコードは `USB/P2_MACOS15/PostInstall/CircleScroll/` にあり、`build.sh` で自分でビルド、`package.sh` でインストーラを作成できます。

### 主な修正内容
- **スリープ**：BIOS は Modern Standby（S0ix）のみで、`_S3_` がありません。SSDT-S3 で S3 を追加しました。SSDT-GPRW と `GPRW→XPRW` パッチで、GPE 0x6D によってすぐ復帰してしまうのを防ぎます。SSDT-ECSLEEP と `_PTS/_WAK` のリネームで、Windows と同じように EC54 に書き込みます。
- **Bluetooth**：上記の NVRAM の値が 2 つとも無いと、bluetoothd が `OI_HciIfc_Init_USB -- Initialization failed` で失敗し、約 17 秒ごとに落ち続けます。
- **タッチパッド**：SYNA0102 には Precision Touchpad インターフェースがなく、VoodooI2CHID ではシングルタッチのマウスとしてしか扱えないため、VoodooRMI が必要です。
- **HiDPI**：framebuffer には 2x モードがありますが、WindowServer がこの内蔵パネルの density 2.0 モードをすべて使用不可としています（CGError 1007）。

### ディレクトリ
| パス | 内容 |
|---|---|
| `USB/P1_OPENCORE/EFI` | OpenCore EFI |
| `USB/P2_MACOS15` | オフラインインストールスクリプト、PostInstall（CircleScroll、hidpi.sh、HeliPort）、ガイド |
| `tools/` | ビルド・ダウンロード用スクリプト、SSDT ジェネレータ、`install_internal_efi.sh`、`package_efi.py`、`cgsmodes.m` |
| `gen_smbios.ps1` / `make_usb.ps1` | Windows：シリアル生成／USB 作成 |

---

## English

macOS 15 Sequoia on the Panasonic Let's note CF-SV9 with OpenCore. The installer USB can be made on Windows, and **the whole installation runs offline**; no network connection is needed during the install.

> **Public repo note**: `SystemSerialNumber`, `MLB`, `SystemUUID` and `ROM` in `config.plist` are empty. Before use, run `gen_smbios.ps1` (Windows; it also writes the I219-V MAC address as ROM), or generate a `MacBookPro16,2` serial with GenSMBIOS. Do not commit a config.plist that contains your serial to a public repo.

### Downloads ([Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases))
| File | Contents |
|---|---|
| `CF-SV9-OpenCore-1.0.8-EFI.zip` | Complete EFI (serial numbers and MAC address removed) |
| `CircleScroll-1.2.pkg` | Circle scrolling for the round touchpad, power-switch sleep, Bluetooth handling during sleep |
| `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip` | Wi-Fi driver (AirportItlwm 2.4.0 Sequoia build + itlwm 2.3.0 fallback) |

### Status
| Feature | Status | Notes |
|---|---|---|
| iGPU acceleration | ✅ | Metal 3 |
| Wi-Fi | ✅ | [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 0.7.0-beta.2 (AirportItlwm fork); native Wi-Fi menu; AirportItlwm 2.4.0 kept as a fallback |
| AirDrop | ✅ beta | ForbiddenItlwm + BTLEAdvFixup; tested both ways, fine after sleep. Remove `-btleadv` before a macOS update |
| Universal Clipboard | ✅ | Copy and paste between iPhone and Mac, both ways, tested |
| AirPods automatic switching | ✅ | AirPods Pro settings, iPhone ↔ Mac automatic switching, switching to the iPhone for a call and resuming playback on the Mac afterwards: all tested |
| Bluetooth | ✅ | IntelBluetoothFirmware 2.4.0 + BlueToolFixup + BTLEAdvFixup (replaces IntelBTPatcher), NVRAM `bluetoothExternalDongleFailed` / `bluetoothInternalControllerInfo` |
| Ethernet, battery, backlight, USB (9 ports), CPU power management | ✅ | |
| Audio | ✅ | AppleALC `layout-id = 13` (speaker on node 0x14; layout 3 is silent) |
| Touchpad | ✅ | VoodooRMI 1.4.3 (RMII2C): multitouch, tap to click, two-finger scrolling |
| Circle scrolling | ✅ | CircleScroll: draw a circle starting on the outer ring to scroll; the cursor stays still while scrolling |
| Sleep / wake | ✅ | Closing the lid or the power slide switch puts the Mac to sleep; it wakes normally (SSDT-S3, SSDT-GPRW, CircleScroll) |
| Keyboard and Bluetooth after wake | 🔧 | Fixes applied (VoodooPS2 `WakeDelay` 500 ms, CircleScroll turns Bluetooth off before sleep); waiting to be verified after a long sleep |
| Panasonic sleep / wake beep | 🔧 | SSDT-ECSLEEP; not yet confirmed |
| HiDPI | ⚠️ | macOS 15 rejects every HiDPI mode for this panel; a scaled 1x 1440×900 mode is used instead (`tools/cgsmodes.m`) |
| HDMI | ✅ | Connector 2 / BusID 0x02 + LSPCON (LS mode); picture appears instantly |
| USB-C dock (video, USB, Ethernet) | ✅ | Tested with a Dell DA310: 1080p external monitor (connector 1), USB 3 hub and Realtek RTL8153 Ethernet all work |
| Fingerprint, Thunderbolt hot-plug, Sidecar / Universal Control over Wi-Fi | ❌ | Not supported |

### Installation
The full guide is in Traditional Chinese ([README-安裝指南.md](README-安裝指南.md)) and Japanese ([README-インストールガイド.md](README-インストールガイド.md)). In short:
1. On Windows, run `gen_smbios.ps1` to generate a serial, then run `make_usb.ps1` as Administrator to make the USB.
2. In the BIOS (F2), disable Secure Boot.
3. Boot from the USB into Recovery, create an APFS partition in Disk Utility, then run `sh /Volumes/MACOS15/offline-install.sh`.
4. After installation, run `sudo sh tools/install_internal_efi.sh` to install the EFI on the internal SSD. The script backs up the existing EFI first and keeps the serial number from the internal EFI.

### CircleScroll (circle scrolling)
A menu bar app with the icon `◎`:
- Put one finger on the **outer ring** of the touchpad and move it around the circle to scroll: clockwise scrolls down, counter-clockwise scrolls up. The cursor stays still while scrolling.
- The **power slide switch** puts the Mac to sleep (macOS itself ignores this switch).
- Bluetooth is turned off before sleep and back on after wake.
- The menu sets sensitivity, ring width, reverse direction and launch at login. Its language follows the system (English, Japanese, Traditional Chinese).

To install: download `CircleScroll-1.2.pkg`, right-click the file and choose **Open**, then turn on CircleScroll in **System Settings → Privacy & Security → Accessibility**. The source is in `USB/P2_MACOS15/PostInstall/CircleScroll/`; `build.sh` builds it and `package.sh` makes the installer.

### Key fixes
- **Sleep**: the BIOS supports only Modern Standby (S0ix) and has no `_S3_`. SSDT-S3 adds S3. SSDT-GPRW with a `GPRW→XPRW` patch stops GPE 0x6D from waking the Mac right after it sleeps. SSDT-ECSLEEP with `_PTS`/`_WAK` renames writes EC54 the same way Windows does.
- **Bluetooth**: without the two NVRAM keys above, bluetoothd fails with `OI_HciIfc_Init_USB -- Initialization failed` and crash-loops every ~17 s.
- **Touchpad**: the SYNA0102 has no Precision Touchpad interface, so VoodooI2CHID can only drive it as a single-touch mouse; VoodooRMI is required.
- **HiDPI**: the framebuffer provides the 2x modes, but WindowServer marks every density 2.0 mode for this built-in panel as unusable (CGError 1007).

### Repository layout
| Path | Contents |
|---|---|
| `USB/P1_OPENCORE/EFI` | OpenCore EFI |
| `USB/P2_MACOS15` | Offline install script, PostInstall (CircleScroll, hidpi.sh, HeliPort), guides |
| `tools/` | Build and download scripts, SSDT generators, `install_internal_efi.sh`, `package_efi.py`, `cgsmodes.m` |
| `gen_smbios.ps1` / `make_usb.ps1` | Windows: generate the serial / make the USB |

### Rebuilding the EFI (Windows)
```powershell
python -I tools\fetch_releases.py            # OpenCore + kexts -> downloads\ (extract to work\ with 7-Zip)
python -I tools\fetch_macos.py download 15   # macOS 15 full installer -> macos\
python -I tools\fetch_recovery.py work\recovery Mac-937A206F2EE63C01 latest
python -I tools\build_efi.py                 # EFI + config.plist + USBMap
python -I tools\check_config.py              # structure check against OpenCore Sample.plist
```
Extract `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip` from Releases to `work\AirportItlwm-2.4.0-x360\`. For AirDrop, extract `ForbiddenItlwm-0.7.0-beta.2-Sequoia.zip` and `BTLEAdvFixup-0.9.11-Sequoia.zip` from [ForbiddenItlwm v0.7.0-beta.2](https://github.com/retropineaple/ForbiddenItlwm/releases/tag/v0.7.0-beta.2) to `work\ForbiddenItlwm-0.7.0-beta.2-Sequoia\` and `work\BTLEAdvFixup-0.9.11-Sequoia\`.

### Credits
[OpenCore](https://github.com/acidanthera/OpenCorePkg), [Acidanthera](https://github.com/acidanthera) kexts (Lilu, VirtualSMC, WhateverGreen, AppleALC, VoodooPS2, BrcmPatchRAM/BlueToolFixup, …), [OpenIntelWireless](https://github.com/OpenIntelWireless) (itlwm, IntelBluetoothFirmware), [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) (AirDrop; GPL-2.0 / BTLEAdvFixup GPL-3.0), [VoodooI2C](https://github.com/VoodooI2C/VoodooI2C), [VoodooRMI](https://github.com/VoodooSMBus/VoodooRMI), [Dortania guides](https://dortania.github.io/).

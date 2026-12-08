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
| `CF-SV9-OpenCore-1.0.8-EFI.zip` | 完整 EFI（序號與 MAC 已移除），附授權檔案。**Wi-Fi 驅動已內建**：預設啟用 ForbiddenItlwm 0.7.0-beta.2＋BTLEAdvFixup 0.9.11（有 AirDrop）；AirportItlwm 2.4.0 和 itlwm 2.3.0 也在裡面，預設停用，當作備援 |
| `CircleScroll-1.5.1.pkg` | 圓形觸控板轉圈捲動、電源開關睡眠、睡眠時的藍牙處理、風扇控制選單 |
| `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip` | 單獨的 AirportItlwm 2.4.0＋itlwm 2.3.0。EFI zip 裡已經有了，**一般安裝不用下載**；只有重建 EFI 或用在別台電腦時才需要 |
| `ForbiddenItlwm-v0.7.0-beta.2-source.zip`、`laobamac-itlwm-7204c69-source.zip` | 上面 GPL Wi-Fi 驅動的原始碼 |

**切換 Wi-Fi 驅動**（例如 AirDrop 出問題，想改回 AirportItlwm）：在 `EFI/OC/config.plist` 的 `Kernel → Add` 停用 `ForbiddenItlwm.kext`、`BTLEAdvFixup.kext`，啟用 `AirportItlwm.kext`、`IntelBTPatcher.kext`，並從 boot-args 拿掉 `-btleadv`。詳見[安裝指南](README-安裝指南.md) 3-2。

### 狀態
| 功能 | 狀態 | 說明 |
|---|---|---|
| 內顯加速 | ✅ | Metal 3 |
| Wi-Fi | ✅ | [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 0.7.0-beta.2（AirportItlwm 分支），用原生 Wi-Fi 選單連線；AirportItlwm 2.4.0 保留作備援 |
| AirDrop | ✅ beta | ForbiddenItlwm＋BTLEAdvFixup，雙向實測成功、睡眠喚醒後正常。更新 macOS 前先拿掉 `-btleadv`（見[更新 macOS](#更新-macos)） |
| 共用剪貼板 | ✅ | iPhone ↔ Mac 雙向複製貼上實測可用 |
| AirPods 自動切換裝置 | ✅ | AirPods Pro 設定、iPhone ↔ Mac 自動切換、來電時切到 iPhone、通話結束後回到 Mac 繼續播放，都實測可用 |
| 藍牙 | ✅ | IntelBluetoothFirmware 2.4.0＋BlueToolFixup 2.7.3（`-btlfxa2dpcheck`）＋BTLEAdvFixup（取代 IntelBTPatcher），以及 NVRAM `bluetoothExternalDongleFailed` / `bluetoothInternalControllerInfo` |
| Apple Music（串流、藍牙耳機） | ✅ | `unfairgva=4` 讓 FairPlay 不走 Intel ME 硬體金鑰交換；`-btlfxa2dpcheck` 修正 AirPods 一播 Apple Music 就斷線。Cisco 耳機實測可播 |
| 有線網路、電池、背光、USB（9 port）、CPU 電源管理 | ✅ | |
| 音效 | ✅ | AppleALC `layout-id = 13`（喇叭在 node 0x14；layout 3 沒聲音） |
| 觸控板 | ✅ | VoodooRMI 1.4.3（RMII2C）：多點觸控、輕點點按、雙指捲動 |
| 轉圈捲動 | ✅ | CircleScroll：從外圈畫圈捲動，捲動時游標不動 |
| 風扇控制 | ✅ | 本專案的 PanaFanControl.kext 呼叫韌體自己的 ACPI 方法（不直接寫 EC）：自動或固定轉速、安靜風扇曲線、解除 CPU 功耗上限，由 CircleScroll 的「風扇」選單操作。韌體不提供實際轉速，所以 Stats 等軟體看不到 RPM |
| 睡眠／喚醒 | ✅ | 合蓋、撥電源開關都會睡，能正常喚醒（SSDT-S3、SSDT-GPRW、CircleScroll） |
| 喚醒後的鍵盤和藍牙 | ✅ | VoodooPS2 `WakeDelay` 500 ms、CircleScroll 睡前關藍牙。整夜睡眠（約 7 小時，電池只掉 5%）喚醒後，鍵盤、藍牙、Wi-Fi、AirDrop 都正常 |
| Panasonic 入睡／喚醒提示音 | ✅ | SSDT-ECSLEEP，比照 Windows 寫入 EC，實測會發出提示音 |
| HiDPI | ⚠️ | macOS 15 拒絕這片面板的所有 HiDPI 模式，改用 1x 縮放 1440×900（`tools/cgsmodes.m`） |
| HDMI | ✅ | connector 2 / BusID 0x02 + LSPCON（LS 模式），插上即亮。請打開上蓋開機：蓋著開機時 BIOS 只點亮 HDMI，之後打開上蓋內建螢幕仍是黑的，要重開機 |
| USB-C 擴充座（影像、USB、網路） | ✅ | 實測 Dell DA310：1080p 外接螢幕（connector 1）、USB 3 Hub、Realtek RTL8153 有線網路都正常 |
| 指紋、Thunderbolt 熱插拔、Wi-Fi 隨航／通用控制 | ❌ | 不支援 |

### 安裝
完整步驟見 **[README-安裝指南.md](README-安裝指南.md)**。大致流程：
1. 在 Windows 執行 `gen_smbios.ps1` 產生序號，再以系統管理員身分執行 `make_usb.ps1` 製作 USB。
2. BIOS（F2）關閉 Secure Boot。
3. 從 USB 開機，進入 Recovery，用磁碟工具程式建立 APFS 分割區，再執行 `sh /Volumes/MACOS15/offline-install.sh`。
4. 安裝完成、進到桌面後，**USB 先不要拔**，打開終端機執行：
   ```
   sudo sh /Volumes/MACOS15/install_internal_efi.sh
   ```
   這會把 USB 上的 EFI（`OPENCORE` 分割區）寫進內建硬碟，之後不插 USB 也能開機。腳本會先把整個內建 EFI 分割區備份到 `~/EFI-backup-<時間>/`，有 Windows 時保留 `EFI/Microsoft`。
   - **序號**：第一次安裝時，內建 EFI 裡只有 Windows Boot Manager，沒有序號可以沿用，所以會直接用 USB config.plist 裡的序號（步驟 1 由 `gen_smbios.ps1` 填入）。之後用本 repo 的公開版 EFI 更新（`sudo sh tools/install_internal_efi.sh`，序號是空的）時，才會沿用內建 EFI 原有的序號、MLB、UUID、ROM。兩邊都沒有序號時，腳本會停止，不會寫入。

### CircleScroll（轉圈捲動）
選單列小工具，圖示是風扇（設成固定轉速時，旁邊會顯示百分比）：
- 一根手指從觸控板**外圈**開始畫圈就能捲動：順時針往下、逆時針往上，捲動時游標不動。只作用在內建觸控板，外接的 Apple 觸控板不受影響。
- **撥電源滑動開關**就進入睡眠（macOS 本身會忽略這個開關）。
- 睡眠前關閉藍牙、喚醒後再打開。
- 選單可調靈敏度、外圈寬度、反向，並設定登入時自動啟動。選單語言跟隨系統（繁中、日文、英文）。
- **風扇**子選單（需要 EFI 裡的 PanaFanControl.kext）：自動（原廠）或固定 30／50／70／100%、安靜風扇曲線、解除 CPU 功耗上限。設定會記住，喚醒後自動套用；維持預設值時什麼都不送。結束 CircleScroll 時風扇會恢復自動。終端機也可以用 `fanctl`（`src/PanaFanControl`）。

安裝方式（安裝包沒有 Apple 開發者簽章；macOS 15 已經不能用「右鍵 → 打開」略過 Gatekeeper）：
1. 下載 `CircleScroll-1.5.1.pkg`，點兩下。出現「無法打開」的警告時按「完成」。
2. 打開「系統設定 → 隱私權與安全性」，捲到最下面的「安全性」，按「CircleScroll-1.5.1.pkg 已被阻擋…」旁邊的「**強制打開**」，輸入密碼。這個按鈕只在被擋下後約一小時內出現。
3. 確認視窗再按一次「強制打開」，照安裝程式完成安裝。
4. 到「系統設定 → 隱私權與安全性 → 輔助使用」打開 CircleScroll。

也可以在終端機先執行 `xattr -d com.apple.quarantine ~/Downloads/CircleScroll-1.5.1.pkg`，之後點兩下就能直接安裝。原始碼在 `USB/P2_MACOS15/PostInstall/CircleScroll/`，執行 `build.sh` 可自行編譯，執行 `package.sh` 可產生安裝包。

### 更新 macOS
這套 Wi-Fi／藍牙驅動只支援 macOS 15（Darwin 24）。更新沒處理好，Wi-Fi 和藍牙可能一起失效；如果你當初是離線安裝、手邊沒有有線網路，會很難救回來。

**先關掉自動更新**：「系統設定 → 一般 → 軟體更新」，按「自動更新」旁的 ⓘ，關閉「有可用更新時下載新的更新項目」和「安裝 macOS 更新項目」。「安裝安全性回應和系統檔案」可以保持開啟。軟體更新出現「升級到 macOS Tahoe」時**不要按**。

**15.x 小版本更新**：
1. 到 [ForbiddenItlwm Releases](https://github.com/retropineaple/ForbiddenItlwm/releases) 確認新的 macOS 版本已被支援；有新的 Sequoia 版就先換上。
2. 拿掉 `-btleadv`，重新開機一次：
   ```
   sudo sh tools/btleadv.sh off          # 或 USB 上的 /Volumes/MACOS15/btleadv.sh
   ```
3. 準備好退路：救援 USB（裝著能開機的 EFI），以及有線網路（內建 I219-V 或 USB-C 網卡）。然後從「軟體更新」安裝。
4. 更新完確認 Wi-Fi、藍牙都正常，`kmutil showloaded --list-only | grep -iE 'itlwm|btleadv'` 應該列出 ForbiddenItlwm 和 BTLEAdvFixup。再執行 `sudo sh tools/btleadv.sh on`，重新開機後恢復 AirDrop。

**升級到 macOS 26 Tahoe**：目前的 ForbiddenItlwm、BTLEAdvFixup、AirportItlwm 都限定 Darwin 24（MaxKernel 24.99.99），升級後不會載入，**一定沒有 Wi-Fi，藍牙也可能失效**；有線網路通常還能用。要升級得先換成這些驅動的 Tahoe 版並調整 MaxKernel，本專案還沒測試過。

### 和 Windows 雙系統
- **可以雙開機**。分割方式見[安裝指南](README-安裝指南.md)第 0、2 步；`install_internal_efi.sh` 會保留 `EFI/Microsoft`，也不會覆蓋 Windows 的 `EFI/BOOT`。
- **從 BIOS 開 Windows，不要從 OpenCore 選單開**。OpenCore 會把 Mac 的 SMBIOS（`MacBookPro16,2`）和這台的 ACPI 補丁（S3 睡眠、EC、GPRW）套用到它啟動的每個系統，從 OpenCore 開的 Windows 也會受影響，睡眠、裝置和授權認證都可能出問題。要進 Windows：開機時按 F2 → Exit → Boot Override → **Windows Boot Manager**。
- **BitLocker**：很多 Let's note 是公司機或二手法人機，預設開著 BitLocker。關閉 Secure Boot（安裝必做）、改開機順序、從 OpenCore 開 Windows，都會改變 TPM 的量測值，下次進 Windows 時跳出修復金鑰畫面。動手前在 Windows 用系統管理員：
  1. `manage-bde -status`：確認 C: 有沒有加密。
  2. `manage-bde -protectors -get C:`：記下 48 位數的修復密碼，存到這台電腦以外的地方（用 Microsoft 帳戶的話也可以在 <https://aka.ms/myrecoverykey> 查）。
  3. `manage-bde -protectors -disable C: -RebootCount 0`：暫停保護到手動恢復為止。全部裝好、之後固定從 BIOS 開 Windows，再進 Windows 執行 `manage-bde -protectors -enable C:` 恢復。
  4. **公司管理的電腦**：修復金鑰在公司 IT（Active Directory／Entra ID／Intune）手上，關閉 Secure Boot 也可能違反公司規定。拿不到金鑰就不要動。
- Windows 大型更新後如果直接進 Windows、不再出現 OpenCore：按 F2 把 OpenCore 調回開機順序第一。
- 兩邊時間差 8 小時：見安裝指南 3-6。

### 重要修正紀錄
- **睡眠**：BIOS 只支援 Modern Standby（S0ix），沒有 `_S3_`。SSDT-S3 補上 S3；SSDT-GPRW 搭配 `GPRW→XPRW` 補丁，防止 GPE 0x6D 讓電腦立刻醒來；SSDT-ECSLEEP 搭配 `_PTS/_WAK` 改名，比照 Windows 寫入 EC54。
- **藍牙**：缺少上述兩個 NVRAM 值時，bluetoothd 會以 `OI_HciIfc_Init_USB -- Initialization failed` 失敗，並每 17 秒崩潰一次。
- **觸控板**：SYNA0102 沒有 Precision Touchpad 介面，VoodooI2CHID 只能把它當單點滑鼠，必須用 VoodooRMI。
- **Apple Music**：串流歌曲停在 0:00，是 FairPlay 在本機產生金鑰請求時失敗（`ckb_createRequestData … err -15842`）。Intel 內顯的 VA 模組（`AppleIntelCFLGraphicsVAME`）會透過 Intel ME 做硬體金鑰交換，Comet Lake 的 ME 無法完成，也不會改用軟體。WhateverGreen 的 `unfairgva=4` 讓播放改走不需要 ME 的路徑。另外，Intel 藍牙在建立 A2DP 時讀不到藍牙時鐘，AirPods 會斷線再重連，用 BlueToolFixup 2.7.3 的 `-btlfxa2dpcheck` 修正。
- **HiDPI**：framebuffer 已有 2x 模式，但 WindowServer 把這片內建面板的 density 2.0 模式全部標成不可用（CGError 1007）。
- **風扇**：風扇由 EC 韌體控制，macOS 的風扇軟體（讀寫 SMC）碰不到。BIOS 的 Intel DPTF 表（SSDT `DptfTabl`）在 `EC0` 底下提供了給作業系統用的方法：`TFN1._FSL`（轉速 0–100%，每階 2%）、`SEFM`（風扇曲線）、`SEPL`（CPU 功耗上限）。PanaFanControl.kext 只呼叫這些方法，開機時不改任何設定，手動轉速最低 20%，睡眠和關機前恢復自動；EC 自己的過熱保護一直有效。同系列機型的 EC 數值不同（CF-SV9 的曲線代碼和 Linux 補丁裡的 CF-SR4 相反），所以不直接寫 EC。

### 目錄
| 路徑 | 內容 |
|---|---|
| `USB/P1_OPENCORE/EFI` | OpenCore EFI |
| `src/PanaFanControl` | 風扇控制 kext 的原始碼、`build.sh`（需要 Xcode）、指令列工具 `fanctl` |
| `USB/P2_MACOS15` | 離線安裝腳本、`install_internal_efi.sh`、`btleadv.sh`、PostInstall（CircleScroll、hidpi.sh、HeliPort）、指南 |
| `tools/` | 建置與下載腳本、SSDT 產生器、`install_internal_efi.sh`、`btleadv.sh`、`package_efi.py`、`cgsmodes.m` |
| `gen_smbios.ps1` / `make_usb.ps1` | Windows：產生序號／製作 USB |

### 授權
本專案自己寫的部分（腳本、SSDT 產生器、USBMap、CircleScroll、PanaFanControl）以 [BSD-3-Clause](LICENSE) 授權。EFI 裡的第三方 kext 維持各自的授權（BSD-3-Clause、GPL-2.0、GPL-3.0、APSL-2.0 等）；元件清單、原始碼連結和授權全文見 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 與 [`licenses/`](licenses/)。Releases 的 zip 也附上這些檔案，GPL Wi-Fi 驅動的原始碼封存檔也附在 Releases。

---

## 日本語

OpenCore で Panasonic Let's note CF-SV9 に macOS 15 Sequoia をインストールします。インストール USB は Windows で作成でき、**インストールはオフラインで完結**します（途中でネットワークは不要です）。

> **公開版について**：`config.plist` のシリアル番号・MLB・UUID・ROM は空になっています。使う前に `gen_smbios.ps1`（Windows。I219-V の MAC を ROM として入力）か GenSMBIOS で `MacBookPro16,2` のシリアルを生成してください。シリアル入りの config.plist は公開リポジトリにコミットしないでください。

### ダウンロード（[Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases)）
| ファイル | 内容 |
|---|---|
| `CF-SV9-OpenCore-1.0.8-EFI.zip` | EFI 一式（シリアル・MAC は削除済み）、ライセンスファイル付き。**Wi-Fi ドライバ同梱**：既定で ForbiddenItlwm 0.7.0-beta.2＋BTLEAdvFixup 0.9.11（AirDrop 対応）が有効。AirportItlwm 2.4.0 と itlwm 2.3.0 も予備として入っています（既定は無効） |
| `CircleScroll-1.5.1.pkg` | 円形タッチパッドのサークルスクロール、電源スイッチでスリープ、スリープ時の Bluetooth 処理、ファン制御メニュー |
| `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip` | AirportItlwm 2.4.0＋itlwm 2.3.0 の単体版。EFI の zip に同梱済みなので、**通常のインストールでは不要**です。EFI を作り直すときや他の機種で使うときだけ必要です |
| `ForbiddenItlwm-v0.7.0-beta.2-source.zip`、`laobamac-itlwm-7204c69-source.zip` | 上記 GPL Wi-Fi ドライバのソースコード |

**Wi-Fi ドライバの切り替え**（AirDrop に問題があり AirportItlwm に戻したい場合など）：`EFI/OC/config.plist` の `Kernel → Add` で `ForbiddenItlwm.kext`・`BTLEAdvFixup.kext` を無効、`AirportItlwm.kext`・`IntelBTPatcher.kext` を有効にし、boot-args から `-btleadv` を外します。詳しくは[インストールガイド](README-インストールガイド.md)の 3-2 を参照してください。

### 動作状況
| 機能 | 状況 | 説明 |
|---|---|---|
| 内蔵 GPU のアクセラレーション | ✅ | Metal 3 |
| Wi-Fi | ✅ | [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 0.7.0-beta.2（AirportItlwm のフォーク）。標準の Wi-Fi メニューで接続。AirportItlwm 2.4.0 は予備として同梱 |
| AirDrop | ✅ beta | ForbiddenItlwm＋BTLEAdvFixup。双方向で動作確認、スリープ復帰後も正常。macOS アップデート前に `-btleadv` を外すこと（[macOS のアップデート](#macos-のアップデート)を参照） |
| ユニバーサルクリップボード | ✅ | iPhone ↔ Mac の双方向コピー＆ペーストを確認済み |
| AirPods の自動切り替え | ✅ | AirPods Pro の設定、iPhone ↔ Mac の自動切り替え、着信時の iPhone への切り替え、通話後の Mac での再生再開を確認済み |
| Bluetooth | ✅ | IntelBluetoothFirmware 2.4.0＋BlueToolFixup 2.7.3（`-btlfxa2dpcheck`）＋BTLEAdvFixup（IntelBTPatcher の代わり）、NVRAM `bluetoothExternalDongleFailed` / `bluetoothInternalControllerInfo` |
| Apple Music（ストリーミング、Bluetooth ヘッドホン） | ✅ | `unfairgva=4` で FairPlay が Intel ME のハードウェア鍵交換を使わないようにします。`-btlfxa2dpcheck` で Apple Music 再生時に AirPods が切断される問題を修正。Cisco ヘッドセットで再生を確認済み |
| 有線 LAN、バッテリー、バックライト、USB（9 ポート）、CPU 電源管理 | ✅ | |
| サウンド | ✅ | AppleALC `layout-id = 13`（スピーカーは node 0x14。layout 3 では音が出ません） |
| タッチパッド | ✅ | VoodooRMI 1.4.3（RMII2C）：マルチタッチ、タップでクリック、2 本指スクロール |
| サークルスクロール | ✅ | CircleScroll：外周リングから円を描くとスクロール。スクロール中はカーソルが動きません |
| ファン制御 | ✅ | このプロジェクトの PanaFanControl.kext がファームウェア自身の ACPI メソッドを呼び出します（EC へ直接書き込みません）：自動または固定の回転数、静音ファンカーブ、CPU 電力制限の解除。CircleScroll の「ファン」メニューで操作します。ファームウェアが実際の回転数を提供しないため、Stats などでは RPM を表示できません |
| スリープ／復帰 | ✅ | 蓋を閉じる、または電源スイッチでスリープし、正常に復帰します（SSDT-S3、SSDT-GPRW、CircleScroll） |
| 復帰後のキーボードと Bluetooth | ✅ | VoodooPS2 `WakeDelay` 500 ms、CircleScroll がスリープ前に Bluetooth をオフ。一晩のスリープ（約 7 時間、バッテリー消費 5%）から復帰後もキーボード・Bluetooth・Wi-Fi・AirDrop は正常 |
| Panasonic のスリープ／復帰音 | ✅ | SSDT-ECSLEEP で Windows と同じように EC に書き込み。ビープ音が鳴ることを確認済み |
| HiDPI | ⚠️ | macOS 15 がこのパネルの HiDPI モードをすべて拒否するため、1x スケーリングの 1440×900 を使用（`tools/cgsmodes.m`） |
| HDMI | ✅ | connector 2 / BusID 0x02 + LSPCON（LS モード）。挿すとすぐ映ります。蓋を開けて起動してください：閉じたまま起動すると BIOS が HDMI だけを点灯させ、あとで蓋を開けても内蔵画面は黒いまま（再起動が必要） |
| USB-C ドック（映像・USB・有線 LAN） | ✅ | Dell DA310 で確認：1080p 外部モニター（connector 1）、USB 3 ハブ、Realtek RTL8153 有線 LAN すべて動作 |
| 指紋認証、Thunderbolt ホットプラグ、Wi-Fi 経由の Sidecar／ユニバーサルコントロール | ❌ | 非対応 |

### インストール
詳しい手順は **[README-インストールガイド.md](README-インストールガイド.md)** を参照してください。大まかな流れ：
1. Windows で `gen_smbios.ps1` を実行してシリアルを生成し、管理者として `make_usb.ps1` を実行して USB を作成します。
2. BIOS（F2）で Secure Boot を無効にします。
3. USB から起動してリカバリに入り、ディスクユーティリティで APFS パーティションを作成してから `sh /Volumes/MACOS15/offline-install.sh` を実行します。
4. インストールが終わってデスクトップが表示されたら、**USB は挿したまま**ターミナルで次を実行します：
   ```
   sudo sh /Volumes/MACOS15/install_internal_efi.sh
   ```
   USB の EFI（`OPENCORE` パーティション）を内蔵 SSD に書き込み、USB なしで起動できるようにします。スクリプトはまず内蔵 EFI パーティション全体を `~/EFI-backup-<日時>/` にバックアップし、Windows がある場合は `EFI/Microsoft` を残します。
   - **シリアル番号**：初回インストールでは内蔵 EFI に Windows Boot Manager しかなく、引き継ぐシリアルがないため、USB の config.plist にあるシリアル（手順 1 で `gen_smbios.ps1` が入力したもの）をそのまま使います。のちにこのリポジトリの公開版 EFI（シリアルは空）で更新するとき（`sudo sh tools/install_internal_efi.sh`）だけ、内蔵 EFI のシリアル・MLB・UUID・ROM を引き継ぎます。どちらにもシリアルがない場合、スクリプトは何も書き込まずに停止します。

### CircleScroll（サークルスクロール）
メニューバーにファンのアイコンが表示される常駐アプリです（ファンを固定回転数にしているときは横に % を表示）：
- タッチパッドの**外周リング**から 1 本指で円を描くとスクロールします。時計回りで下へ、反時計回りで上へ。スクロール中はカーソルが動きません。内蔵タッチパッドだけが対象で、外付けの Apple トラックパッドには影響しません。
- **電源スライドスイッチ**でスリープします（macOS 自体はこのスイッチを無視します）。
- スリープ前に Bluetooth をオフにし、復帰後にオンに戻します。
- メニューで感度・リングの幅・逆方向・ログイン時に起動を設定できます。メニューの言語はシステムに従います（日本語・中国語・英語）。
- **ファン**サブメニュー（EFI の PanaFanControl.kext が必要）：自動（標準）または固定 30／50／70／100%、静音ファンカーブ、CPU 電力制限の解除。設定は保存され、復帰後に自動で再適用されます。既定値のままなら何も送信しません。CircleScroll を終了するとファンは自動に戻ります。ターミナルからは `fanctl`（`src/PanaFanControl`）でも操作できます。

インストール方法（インストーラには Apple の開発者署名がありません。macOS 15 では「右クリック →開く」で Gatekeeper を回避できなくなりました）：
1. `CircleScroll-1.5.1.pkg` をダウンロードしてダブルクリックします。「開けません」という警告が出たら「完了」を押します。
2. 「システム設定 → プライバシーとセキュリティ」を開き、いちばん下の「セキュリティ」で「“CircleScroll-1.5.1.pkg”は…ブロックされました」の横の「**このまま開く**」を押し、パスワードを入力します。このボタンはブロックされてから約 1 時間だけ表示されます。
3. 確認ダイアログでもう一度「このまま開く」を押し、インストーラの指示に従います。
4. 「システム設定 → プライバシーとセキュリティ → アクセシビリティ」で CircleScroll をオンにします。

ターミナルで先に `xattr -d com.apple.quarantine ~/Downloads/CircleScroll-1.5.1.pkg` を実行しておけば、ダブルクリックでそのままインストールできます。ソースコードは `USB/P2_MACOS15/PostInstall/CircleScroll/` にあり、`build.sh` で自分でビルド、`package.sh` でインストーラを作成できます。

### macOS のアップデート
この Wi-Fi／Bluetooth ドライバは macOS 15（Darwin 24）専用です。アップデートの手順を誤ると Wi-Fi と Bluetooth が両方使えなくなることがあり、オフラインでインストールして有線 LAN もない場合は復旧が難しくなります。

**まず自動アップデートをオフに**：「システム設定 → 一般 → ソフトウェアアップデート」で「自動アップデート」の ⓘ を押し、「アップデートが利用可能な場合はダウンロード」と「macOS アップデートをインストール」をオフにします。「セキュリティ対応とシステムファイルをインストール」はオンのままでかまいません。「macOS Tahoe にアップグレード」が表示されても**押さないでください**。

**15.x のマイナーアップデート**：
1. [ForbiddenItlwm の Releases](https://github.com/retropineaple/ForbiddenItlwm/releases) で新しい macOS バージョンに対応しているか確認します。新しい Sequoia 版があれば先に入れ替えます。
2. `-btleadv` を外して一度再起動します：
   ```
   sudo sh tools/btleadv.sh off          # または USB の /Volumes/MACOS15/btleadv.sh
   ```
3. 万一に備えて、起動できる EFI の入ったレスキュー USB と有線 LAN（内蔵 I219-V か USB-C の LAN アダプタ）を用意してから、「ソフトウェアアップデート」でインストールします。
4. アップデート後、Wi-Fi と Bluetooth が動くことを確認します。`kmutil showloaded --list-only | grep -iE 'itlwm|btleadv'` で ForbiddenItlwm と BTLEAdvFixup が表示されるはずです。確認できたら `sudo sh tools/btleadv.sh on` を実行し、再起動すると AirDrop が戻ります。

**macOS 26 Tahoe へのアップグレード**：現在の ForbiddenItlwm・BTLEAdvFixup・AirportItlwm はどれも Darwin 24 限定（MaxKernel 24.99.99）で、アップグレード後は読み込まれません。**Wi-Fi は確実に使えなくなり、Bluetooth も使えなくなる可能性があります**（有線 LAN はたいてい使えます）。アップグレードするには先にこれらのドライバの Tahoe 版に入れ替えて MaxKernel を調整する必要があり、このプロジェクトではまだ試していません。

### Windows とのデュアルブート
- **デュアルブートできます**。パーティションの作り方は[インストールガイド](README-インストールガイド.md)の手順 0・2 を参照してください。`install_internal_efi.sh` は `EFI/Microsoft` を残し、Windows の `EFI/BOOT` も上書きしません。
- **Windows は OpenCore のメニューからではなく BIOS から起動してください**。OpenCore は Mac の SMBIOS（`MacBookPro16,2`）とこの機種の ACPI パッチ（S3 スリープ、EC、GPRW）を、起動するすべての OS に適用します。OpenCore 経由で起動した Windows も影響を受け、スリープ・デバイス・ライセンス認証に問題が出ることがあります。Windows を起動するには、電源投入時に F2 → Exit → Boot Override → **Windows Boot Manager** を選びます。
- **BitLocker**：Let's note は会社のパソコンや法人向け中古品が多く、BitLocker が有効になっていることがよくあります。Secure Boot の無効化（インストールに必須）、起動順の変更、OpenCore からの Windows 起動は、いずれも TPM の測定値を変えるため、次に Windows を起動したときに回復キーの入力画面が出ます。作業前に Windows で管理者として：
  1. `manage-bde -status`：C: が暗号化されているか確認します。
  2. `manage-bde -protectors -get C:`：48 桁の回復パスワードを控え、このパソコン以外の場所に保存します（Microsoft アカウントを使っている場合は <https://aka.ms/myrecoverykey> でも確認できます）。
  3. `manage-bde -protectors -disable C: -RebootCount 0`：手動で再開するまで保護を一時停止します。インストールが終わり、Windows を BIOS から起動する運用に決めたら、Windows で `manage-bde -protectors -enable C:` を実行して再開します。
  4. **会社が管理するパソコン**：回復キーは会社の IT 部門（Active Directory／Entra ID／Intune）が持っており、Secure Boot の無効化が社内規定に反することもあります。回復キーを入手できない場合は作業しないでください。
- Windows の大型アップデート後に OpenCore が出ず Windows が直接起動するようになったら、F2 で OpenCore を起動順の先頭に戻します。
- 時計が 8 時間ずれる場合：インストールガイドの 3-6 を参照してください。

### 主な修正内容
- **スリープ**：BIOS は Modern Standby（S0ix）のみで、`_S3_` がありません。SSDT-S3 で S3 を追加しました。SSDT-GPRW と `GPRW→XPRW` パッチで、GPE 0x6D によってすぐ復帰してしまうのを防ぎます。SSDT-ECSLEEP と `_PTS/_WAK` のリネームで、Windows と同じように EC54 に書き込みます。
- **Bluetooth**：上記の NVRAM の値が 2 つとも無いと、bluetoothd が `OI_HciIfc_Init_USB -- Initialization failed` で失敗し、約 17 秒ごとに落ち続けます。
- **タッチパッド**：SYNA0102 には Precision Touchpad インターフェースがなく、VoodooI2CHID ではシングルタッチのマウスとしてしか扱えないため、VoodooRMI が必要です。
- **Apple Music**：ストリーミングの曲が 0:00 で止まるのは、FairPlay が鍵リクエストの作成に失敗するためです（`ckb_createRequestData … err -15842`）。Intel 内蔵 GPU の VA モジュール（`AppleIntelCFLGraphicsVAME`）が Intel ME でハードウェア鍵交換を行おうとしますが、Comet Lake の ME では完了せず、ソフトウェアにも切り替わりません。WhateverGreen の `unfairgva=4` で ME を使わない経路で再生します。また、Intel Bluetooth は A2DP 接続時に Bluetooth クロックを読めず AirPods が切断・再接続するため、BlueToolFixup 2.7.3 の `-btlfxa2dpcheck` で修正しています。
- **HiDPI**：framebuffer には 2x モードがありますが、WindowServer がこの内蔵パネルの density 2.0 モードをすべて使用不可としています（CGError 1007）。
- **ファン**：ファンは EC のファームウェアが制御しており、macOS のファンソフト（SMC を読み書きするもの）からは操作できません。BIOS の Intel DPTF テーブル（SSDT `DptfTabl`）が `EC0` の下に OS 向けのメソッドを用意しています：`TFN1._FSL`（回転数 0–100%、2% 刻み）、`SEFM`（ファンカーブ）、`SEPL`（CPU 電力制限）。PanaFanControl.kext はこれらのメソッドだけを呼び出し、起動時には何も変更しません。手動の回転数は最低 20%、スリープとシャットダウンの前に自動へ戻します。EC 自身の過熱保護は常に有効です。同じシリーズでも機種ごとに EC の値が違う（CF-SV9 のカーブ値は Linux パッチの CF-SR4 と逆）ため、EC には直接書き込みません。

### ディレクトリ
| パス | 内容 |
|---|---|
| `USB/P1_OPENCORE/EFI` | OpenCore EFI |
| `src/PanaFanControl` | ファン制御 kext のソースコード、`build.sh`（Xcode が必要）、コマンドラインツール `fanctl` |
| `USB/P2_MACOS15` | オフラインインストールスクリプト、`install_internal_efi.sh`、`btleadv.sh`、PostInstall（CircleScroll、hidpi.sh、HeliPort）、ガイド |
| `tools/` | ビルド・ダウンロード用スクリプト、SSDT ジェネレータ、`install_internal_efi.sh`、`btleadv.sh`、`package_efi.py`、`cgsmodes.m` |
| `gen_smbios.ps1` / `make_usb.ps1` | Windows：シリアル生成／USB 作成 |

### ライセンス
このプロジェクト独自の部分（スクリプト、SSDT ジェネレータ、USBMap、CircleScroll、PanaFanControl）は [BSD-3-Clause](LICENSE) です。EFI に含まれるサードパーティ製 kext はそれぞれ元のライセンス（BSD-3-Clause、GPL-2.0、GPL-3.0、APSL-2.0 など）に従います。一覧・ソースコードへのリンク・ライセンス全文は [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) と [`licenses/`](licenses/) にあります。Releases の zip にもこれらのファイルを同梱し、GPL の Wi-Fi ドライバのソースコードも Releases に添付しています。

---

## English

macOS 15 Sequoia on the Panasonic Let's note CF-SV9 with OpenCore. The installer USB can be made on Windows, and **the whole installation runs offline**; no network connection is needed during the install.

> **Public repo note**: `SystemSerialNumber`, `MLB`, `SystemUUID` and `ROM` in `config.plist` are empty. Before use, run `gen_smbios.ps1` (Windows; it also writes the I219-V MAC address as ROM), or generate a `MacBookPro16,2` serial with GenSMBIOS. Do not commit a config.plist that contains your serial to a public repo.

### Downloads ([Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases))
| File | Contents |
|---|---|
| `CF-SV9-OpenCore-1.0.8-EFI.zip` | Complete EFI (serial numbers and MAC address removed), with license files. **The Wi-Fi driver is included**: ForbiddenItlwm 0.7.0-beta.2 + BTLEAdvFixup 0.9.11 (AirDrop) are enabled by default; AirportItlwm 2.4.0 and itlwm 2.3.0 are also included, disabled, as fallbacks |
| `CircleScroll-1.5.1.pkg` | Circle scrolling for the round touchpad, power-switch sleep, Bluetooth handling during sleep, fan control menu |
| `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip` | AirportItlwm 2.4.0 + itlwm 2.3.0 on their own. The EFI zip already contains them, so **a normal install does not need this**; it is only for rebuilding the EFI or using the drivers on another machine |
| `ForbiddenItlwm-v0.7.0-beta.2-source.zip`, `laobamac-itlwm-7204c69-source.zip` | Source code of the GPL Wi-Fi drivers above |

**Switching the Wi-Fi driver** (for example back to AirportItlwm if AirDrop causes problems): in `EFI/OC/config.plist` under `Kernel → Add`, disable `ForbiddenItlwm.kext` and `BTLEAdvFixup.kext`, enable `AirportItlwm.kext` and `IntelBTPatcher.kext`, and remove `-btleadv` from boot-args. Section 3-2 of the guide has the details.

### Status
| Feature | Status | Notes |
|---|---|---|
| iGPU acceleration | ✅ | Metal 3 |
| Wi-Fi | ✅ | [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 0.7.0-beta.2 (AirportItlwm fork); native Wi-Fi menu; AirportItlwm 2.4.0 kept as a fallback |
| AirDrop | ✅ beta | ForbiddenItlwm + BTLEAdvFixup; tested both ways, fine after sleep. Remove `-btleadv` before a macOS update (see [Updating macOS](#updating-macos)) |
| Universal Clipboard | ✅ | Copy and paste between iPhone and Mac, both ways, tested |
| AirPods automatic switching | ✅ | AirPods Pro settings, iPhone ↔ Mac automatic switching, switching to the iPhone for a call and resuming playback on the Mac afterwards: all tested |
| Bluetooth | ✅ | IntelBluetoothFirmware 2.4.0 + BlueToolFixup 2.7.3 (`-btlfxa2dpcheck`) + BTLEAdvFixup (replaces IntelBTPatcher), NVRAM `bluetoothExternalDongleFailed` / `bluetoothInternalControllerInfo` |
| Apple Music (streaming, Bluetooth headphones) | ✅ | `unfairgva=4` keeps FairPlay off the Intel ME hardware key exchange; `-btlfxa2dpcheck` stops AirPods disconnecting as soon as Apple Music plays. Playback tested on a Cisco headset |
| Ethernet, battery, backlight, USB (9 ports), CPU power management | ✅ | |
| Audio | ✅ | AppleALC `layout-id = 13` (speaker on node 0x14; layout 3 is silent) |
| Touchpad | ✅ | VoodooRMI 1.4.3 (RMII2C): multitouch, tap to click, two-finger scrolling |
| Circle scrolling | ✅ | CircleScroll: draw a circle starting on the outer ring to scroll; the cursor stays still while scrolling |
| Fan control | ✅ | This project's PanaFanControl.kext calls the firmware's own ACPI methods (it never writes the EC directly): automatic or a fixed fan level, a quiet fan curve, and removing the CPU power limit, from CircleScroll's Fan menu. The firmware does not report the actual fan speed, so Stats and similar apps show no RPM |
| Sleep / wake | ✅ | Closing the lid or the power slide switch puts the Mac to sleep; it wakes normally (SSDT-S3, SSDT-GPRW, CircleScroll) |
| Keyboard and Bluetooth after wake | ✅ | VoodooPS2 `WakeDelay` 500 ms, CircleScroll turns Bluetooth off before sleep. After an overnight sleep (about 7 hours, 5% battery used), keyboard, Bluetooth, Wi-Fi and AirDrop all work |
| Panasonic sleep / wake beep | ✅ | SSDT-ECSLEEP writes the EC the way Windows does; the beep is confirmed |
| HiDPI | ⚠️ | macOS 15 rejects every HiDPI mode for this panel; a scaled 1x 1440×900 mode is used instead (`tools/cgsmodes.m`) |
| HDMI | ✅ | Connector 2 / BusID 0x02 + LSPCON (LS mode); picture appears instantly. Boot with the lid open: with the lid closed the BIOS lights only HDMI, and the built-in panel stays black after the lid is opened until a reboot |
| USB-C dock (video, USB, Ethernet) | ✅ | Tested with a Dell DA310: 1080p external monitor (connector 1), USB 3 hub and Realtek RTL8153 Ethernet all work |
| Fingerprint, Thunderbolt hot-plug, Sidecar / Universal Control over Wi-Fi | ❌ | Not supported |

### Installation
The full guide is in Traditional Chinese ([README-安裝指南.md](README-安裝指南.md)) and Japanese ([README-インストールガイド.md](README-インストールガイド.md)). In short:
1. On Windows, run `gen_smbios.ps1` to generate a serial, then run `make_usb.ps1` as Administrator to make the USB.
2. In the BIOS (F2), disable Secure Boot.
3. Boot from the USB into Recovery, create an APFS partition in Disk Utility, then run `sh /Volumes/MACOS15/offline-install.sh`.
4. When the installation is finished and the desktop appears, **leave the USB plugged in** and run this in Terminal:
   ```
   sudo sh /Volumes/MACOS15/install_internal_efi.sh
   ```
   It writes the USB's EFI (the `OPENCORE` partition) to the internal SSD, so the Mac boots without the USB. The script first backs up the whole internal EFI partition to `~/EFI-backup-<time>/`, and keeps `EFI/Microsoft` if Windows is installed.
   - **Serial number**: on a first install the internal EFI holds only Windows Boot Manager, so there is no serial to keep; the script uses the serial in the USB's config.plist (filled in by `gen_smbios.ps1` in step 1). Only later, when you update from this repo's public EFI (empty serial) with `sudo sh tools/install_internal_efi.sh`, does it carry over the serial, MLB, UUID and ROM from the internal EFI. If neither has a serial, the script stops without writing anything.

### CircleScroll (circle scrolling)
A menu bar app with a fan icon (it shows the percentage next to it while a fixed fan level is set):
- Put one finger on the **outer ring** of the touchpad and move it around the circle to scroll: clockwise scrolls down, counter-clockwise scrolls up. The cursor stays still while scrolling. Only the built-in touchpad is used; an external Apple Magic Trackpad is left alone.
- The **power slide switch** puts the Mac to sleep (macOS itself ignores this switch).
- Bluetooth is turned off before sleep and back on after wake.
- The menu sets sensitivity, ring width, reverse direction and launch at login. Its language follows the system (English, Japanese, Traditional Chinese).
- **Fan** submenu (needs PanaFanControl.kext from the EFI): automatic (default) or a fixed 30/50/70/100%, a quiet fan curve, and removing the CPU power limit. The settings are saved and applied again after wake; at the defaults nothing is sent. Quitting CircleScroll puts the fan back to automatic. From Terminal, `fanctl` (`src/PanaFanControl`) does the same.

To install (the package has no Apple Developer signature, and macOS 15 no longer lets you bypass Gatekeeper with right-click → Open):
1. Download `CircleScroll-1.5.1.pkg` and double-click it. When the "Not Opened" warning appears, click **Done**.
2. Open **System Settings → Privacy & Security**, scroll down to **Security**, and click **Open Anyway** next to the message that CircleScroll-1.5.1.pkg was blocked. Enter your password. The button only appears for about an hour after the block.
3. Click **Open Anyway** again in the confirmation dialog and follow the installer.
4. Turn on CircleScroll in **System Settings → Privacy & Security → Accessibility**.

Alternatively, run `xattr -d com.apple.quarantine ~/Downloads/CircleScroll-1.5.1.pkg` in Terminal first; the package then opens with a double-click. The source is in `USB/P2_MACOS15/PostInstall/CircleScroll/`; `build.sh` builds it and `package.sh` makes the installer.

### Updating macOS
These Wi-Fi and Bluetooth drivers support only macOS 15 (Darwin 24). A badly handled update can break Wi-Fi and Bluetooth together, which is hard to recover from if you installed offline and have no wired network.

**Turn off automatic updates first**: in **System Settings → General → Software Update**, click ⓘ next to **Automatic updates** and turn off **Download new updates when available** and **Install macOS updates**. **Install Security Responses and system files** can stay on. Do **not** click **Upgrade to macOS Tahoe** when Software Update offers it.

**Minor 15.x updates**:
1. Check [ForbiddenItlwm Releases](https://github.com/retropineaple/ForbiddenItlwm/releases) that the new macOS version is supported; if there is a newer Sequoia build, install it first.
2. Remove `-btleadv` and restart once:
   ```
   sudo sh tools/btleadv.sh off          # or /Volumes/MACOS15/btleadv.sh on the USB
   ```
3. Have a way back ready: a rescue USB with a working EFI, and a wired network (the built-in I219-V or a USB-C adapter). Then install the update from Software Update.
4. After the update, check that Wi-Fi and Bluetooth work; `kmutil showloaded --list-only | grep -iE 'itlwm|btleadv'` should list ForbiddenItlwm and BTLEAdvFixup. Then run `sudo sh tools/btleadv.sh on` and restart to get AirDrop back.

**Upgrading to macOS 26 Tahoe**: the current ForbiddenItlwm, BTLEAdvFixup and AirportItlwm are limited to Darwin 24 (MaxKernel 24.99.99) and will not load after the upgrade. **Wi-Fi will certainly stop working, and Bluetooth may too**; wired networking usually still works. Upgrading needs the Tahoe builds of these drivers and adjusted MaxKernel values first, which this project has not tested.

### Dual boot with Windows
- **Dual boot works.** Steps 0 and 2 of the guide cover partitioning. `install_internal_efi.sh` keeps `EFI/Microsoft` and does not overwrite Windows' `EFI/BOOT`.
- **Start Windows from the BIOS, not from the OpenCore menu.** OpenCore applies the Mac SMBIOS (`MacBookPro16,2`) and this machine's ACPI patches (S3 sleep, EC, GPRW) to every OS it boots, so Windows started from OpenCore is affected too: sleep, devices and Windows activation can all misbehave. To start Windows, press F2 at power-on → Exit → Boot Override → **Windows Boot Manager**.
- **BitLocker**: many Let's notes are company or ex-corporate machines with BitLocker turned on. Disabling Secure Boot (required for the install), changing the boot order, or starting Windows from OpenCore all change the TPM measurements, and the next Windows boot asks for the recovery key. Before you start, in Windows as Administrator:
  1. `manage-bde -status`: check whether C: is encrypted.
  2. `manage-bde -protectors -get C:`: note the 48-digit recovery password and keep it somewhere other than this computer (with a Microsoft account it is also at <https://aka.ms/myrecoverykey>).
  3. `manage-bde -protectors -disable C: -RebootCount 0`: suspend protection until you resume it. Once everything is installed and you always start Windows from the BIOS, run `manage-bde -protectors -enable C:` in Windows to resume.
  4. **Company-managed machines**: the recovery key is held by your IT department (Active Directory / Entra ID / Intune), and disabling Secure Boot may break company policy. Do not proceed without the key.
- If a big Windows update makes the machine boot straight into Windows without OpenCore, press F2 and move OpenCore back to the top of the boot order.
- If the clock is off by several hours between the two systems, see section 3-6 of the guide.

### Key fixes
- **Sleep**: the BIOS supports only Modern Standby (S0ix) and has no `_S3_`. SSDT-S3 adds S3. SSDT-GPRW with a `GPRW→XPRW` patch stops GPE 0x6D from waking the Mac right after it sleeps. SSDT-ECSLEEP with `_PTS`/`_WAK` renames writes EC54 the same way Windows does.
- **Bluetooth**: without the two NVRAM keys above, bluetoothd fails with `OI_HciIfc_Init_USB -- Initialization failed` and crash-loops every ~17 s.
- **Touchpad**: the SYNA0102 has no Precision Touchpad interface, so VoodooI2CHID can only drive it as a single-touch mouse; VoodooRMI is required.
- **Apple Music**: streamed songs stuck at 0:00 because FairPlay failed to create the key request (`ckb_createRequestData … err -15842`). The Intel iGPU's VA module (`AppleIntelCFLGraphicsVAME`) tries a hardware key exchange through the Intel ME, which the Comet Lake ME cannot complete, and it does not fall back to software. WhateverGreen's `unfairgva=4` plays through a path that does not need the ME. Separately, Intel Bluetooth cannot answer the Bluetooth clock read when an A2DP link starts, so AirPods disconnected and reconnected; BlueToolFixup 2.7.3 with `-btlfxa2dpcheck` fixes that.
- **HiDPI**: the framebuffer provides the 2x modes, but WindowServer marks every density 2.0 mode for this built-in panel as unusable (CGError 1007).
- **Fan**: the fan is controlled by the EC firmware, which macOS fan apps (they read and write the SMC) cannot reach. The BIOS's Intel DPTF table (SSDT `DptfTabl`) provides methods for the OS under `EC0`: `TFN1._FSL` (fan level 0–100% in 2% steps), `SEFM` (fan curve) and `SEPL` (CPU power limit). PanaFanControl.kext calls only these methods, changes nothing at boot, raises fixed levels below 20% to 20%, and puts the fan back to automatic before sleep and shutdown; the EC's own over-temperature protection stays active. EC values differ between models of the same family (the CF-SV9's curve codes are the reverse of the CF-SR4 in the Linux patches), so the EC is never written directly.

### Repository layout
| Path | Contents |
|---|---|
| `USB/P1_OPENCORE/EFI` | OpenCore EFI |
| `src/PanaFanControl` | Fan control kext source, `build.sh` (needs Xcode), command-line tool `fanctl` |
| `USB/P2_MACOS15` | Offline install script, `install_internal_efi.sh`, `btleadv.sh`, PostInstall (CircleScroll, hidpi.sh, HeliPort), guides |
| `tools/` | Build and download scripts, SSDT generators, `install_internal_efi.sh`, `btleadv.sh`, `package_efi.py`, `cgsmodes.m` |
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

### License
The original parts of this project (scripts, SSDT generators, USBMap, CircleScroll, PanaFanControl) are licensed under [BSD-3-Clause](LICENSE). The third-party kexts in the EFI keep their own licenses (BSD-3-Clause, GPL-2.0, GPL-3.0, APSL-2.0 and others); the component list, source links and full license texts are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [`licenses/`](licenses/). The Releases zips include these files, and the source archives of the GPL Wi-Fi drivers are attached to the Releases.

### Credits
[OpenCore](https://github.com/acidanthera/OpenCorePkg), [Acidanthera](https://github.com/acidanthera) kexts (Lilu, VirtualSMC, WhateverGreen, AppleALC, VoodooPS2, BrcmPatchRAM/BlueToolFixup, …), [OpenIntelWireless](https://github.com/OpenIntelWireless) (itlwm, IntelBluetoothFirmware), [ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) (AirDrop; GPL-2.0 / BTLEAdvFixup GPL-3.0), [laobamac/itlwm](https://github.com/laobamac/itlwm) (AirportItlwm 2.4.0 Sequoia build), [VoodooI2C](https://github.com/VoodooI2C/VoodooI2C), [VoodooRMI](https://github.com/VoodooSMBus/VoodooRMI), [Dortania guides](https://dortania.github.io/). The fan interface was found with the help of the Linux `panasonic-laptop` fan patches by Alex Yeo and [panafanpwr](https://sr.ht/~szern/panafanpwr/).

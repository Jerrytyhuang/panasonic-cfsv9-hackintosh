# Panasonic Let's note CF-SV9 → macOS 15 Sequoia 離線安裝指南

| 項目 | 內容 |
|---|---|
| 機型 | CF-SV9-1L / i5-10210U（Comet Lake-U）/ UHD (9B41) / 16GB / Crucial P3 NVMe |
| 引導 | OpenCore 1.0.8、SMBIOS `MacBookPro16,2` |
| 安裝檔 | macOS 15.8.3 (24H241) 完整安裝檔，**全程不需網路** |
| Recovery | macOS 15.6.1，只用來啟動安裝程式，實際安裝的是 15.8.3 |

---

## 0. 動手前（在 Windows 裡做）
1. **BitLocker**：以系統管理員身分執行 `manage-bde -status`。若 C: 有加密：
   - 先**備份修復金鑰**：`manage-bde -protectors -get C:`，把 48 位數的修復密碼存到這台電腦以外的地方（用 Microsoft 帳戶也可在 <https://aka.ms/myrecoverykey> 查）。
   - 再暫停保護：`manage-bde -protectors -disable C: -RebootCount 0`（到手動恢復為止）。下一步關閉 Secure Boot 會改變 TPM 量測值，沒暫停就會在下次進 Windows 時要求修復金鑰。
   - 裝完、確定固定從 BIOS 開 Windows 後（見 3-1 第 4 點），在 Windows 執行 `manage-bde -protectors -enable C:` 恢復保護。
   - **公司管理的電腦**：修復金鑰在公司 IT 手上，關 Secure Boot 也可能違反公司規定，拿不到金鑰就不要動。
2. **雙系統**：在「磁碟管理」對 C: 按「壓縮磁碟區」，空出 **至少 120 GB** 給 macOS（保持未配置即可）。
   **清空整顆硬碟**：先把 Windows 資料備份好。
3. 執行 `gen_smbios.ps1` 產生這台專屬的序號（用於 iMessage/FaceTime），然後以**系統管理員**身分執行 `make_usb.ps1` 製作 USB（32 GB 以上）。

## 1. BIOS 設定（開機在 Panasonic 標誌時按 F2）
- **Secure Boot：Disabled**（必要）
- 開機模式：UEFI
- 若有以下選項：**Fast Boot 關閉**、**Thunderbolt Security Level → No Security / User Authorization**、**VT-d 可開可關**（config 已設 DisableIoMapper）
- Panasonic BIOS 不能關 CFG Lock / 調 DVMT，config 已用 `AppleXcpmCfgLock` 和 framebuffer stolenmem 補好，不用處理。

## 2. 開機安裝
1. 插上 USB，F2 進 BIOS → Exit → Boot Override 選 USB（或把 USB 開機排第一）。
2. OpenCore 選單選 **macOS Sequoia Recovery**（第一次會跑一長串文字，屬正常，`-v` 模式）。
3. Recovery 裡開 **磁碟工具程式** → 左上「顯示方式」→「顯示所有裝置」：
   - **雙系統**：選 Crucial 硬碟 → 分割 → 「+」新增分割區，格式 **APFS**，名稱 `Macintosh HD`，用掉剛才空出的空間。**不要動 Windows 和 EFI 分割區。**
   - **整顆清空**：選 Crucial 硬碟（最上層）→ 清除 → 名稱 `Macintosh HD`、格式 APFS、配置 GUID。
   **Wi-Fi**：Recovery 和安裝程式裡就能用 Wi-Fi（Wi-Fi 驅動是從 OpenCore 注入的，Recovery 15.6.1 和安裝程式都是 Darwin 24，在它可載入的範圍內。目前的 ForbiddenItlwm 在 Recovery 裡的表現還沒實測，若沒有 Wi-Fi，照 3-2 的「備援」改回 AirportItlwm）。右上角選單列會出現 Wi-Fi 圖示，可以直接連線。安裝本身是離線的，但完成後的「設定助理」要求連網時，就從這裡選 Wi-Fi；也可以選「我的電腦未連接網際網路」略過。
4. 關掉磁碟工具程式 → 選單列「工具程式 → 終端機」，輸入：
   ```
   sh /Volumes/MACOS15/offline-install.sh
   ```
   腳本會建立暫存卷宗 `InstallerTemp`，從 USB 展開 15 GB 安裝檔（約 5–15 分鐘），然後啟動安裝程式。選 **1（圖形介面）**，目的地選 `Macintosh HD`。
5. 安裝過程會重開機數次：OpenCore 選單每次都選 **macOS Installer**，最後一次選 **Macintosh HD**。完成設定助理（**建議先略過 Apple ID**，等 SMBIOS 確認後再登入）。

## 3. 安裝完成後
### 3-1 讓硬碟自己開機（不用再插 USB）
**快速方式**：裝好 macOS、進到桌面後，**USB 先不要拔**，打開終端機執行
```
sudo sh /Volumes/MACOS15/install_internal_efi.sh
```
（腳本在 USB 的 `MACOS15` 分割區；之後若已 clone 本 repo，也可以在 repo 裡執行 `sudo sh tools/install_internal_efi.sh`。）
會自動找到系統所在硬碟的 EFI 分割區、先完整備份到 `~/EFI-backup-<時間>/`，再寫入 `EFI/OC`（沒有 Windows 時一併寫入 `EFI/BOOT`），並把內建那份的 `LauncherOption` 設為 `Full`。
- 來源 EFI：在 repo 裡執行時用 `USB/P1_OPENCORE/EFI`，從 USB 執行時用 USB 的 `/Volumes/OPENCORE/EFI`（也可用 `EFI_SRC=路徑` 指定）。
- **序號**：第一次安裝時，內建 EFI 只有 Windows Boot Manager，沒有序號可沿用，所以會直接用 USB config.plist 裡的序號（第 0 步 `gen_smbios.ps1` 填入的）。之後用 repo 公開版（序號空白）更新時，才會沿用內建 EFI 原有的序號、MLB、UUID、ROM。兩邊都沒有序號時腳本會停止，不寫入任何東西。

以下是手動方式：
1. 下載/使用 **MountEFI** 或終端機 `sudo diskutil mount disk0s1`（內建硬碟 EFI 分割區，代號用 `diskutil list` 確認）。
2. 把 USB `OPENCORE` 裡的 `EFI/OC` 整個複製到內建 EFI 的 `EFI/OC`（雙系統時 **保留 `EFI/Microsoft`**，`EFI/BOOT` 若是 Windows 的就不要覆蓋）。
3. 編輯內建 EFI 的 `config.plist`（用 ProperTree）：
   - `Misc → Boot → LauncherOption` 改成 `Full`（OpenCore 會把自己加入 BIOS 開機項目，防止 Windows 更新蓋掉）
   - `NVRAM → Add → 7C436110… → boot-args` 移除 `-v`（不想看文字開機時）
   - `Misc → Debug → AppleDebug / ApplePanic` 可改 `false`
   - `Misc → Boot → HideAuxiliary` 改 `true`（隱藏 Recovery 等項目，需要時按空白鍵叫出）
4. **Windows 請從 BIOS 開**：開機按 F2 → Exit → Boot Override → **Windows Boot Manager**。OpenCore 選單雖然也會列出 Windows，但 OpenCore 會把 Mac 的 SMBIOS 和本機的 ACPI 補丁（S3、EC、GPRW）一起套用給 Windows，也會讓 BitLocker 的 TPM 量測值和從 BIOS 開機時不同。

### 3-2 Wi-Fi 與 AirDrop
- **AirDrop 可以用了（beta）**：EFI 預設使用 **[ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 0.7.0-beta.2（Sequoia 版）**，這是 AirportItlwm 的分支，加上 AirDrop 需要的 AWDL；同時搭配 **BTLEAdvFixup 0.9.11**，讓 Intel 藍牙能發出 AirDrop 的 LE 廣播。
  - 本機實測（AX201、15.8.3 24H241）：iPhone → Mac、Mac → iPhone 都成功，AirDrop 頻道 149，睡眠喚醒後 Wi-Fi、藍牙、AirDrop 都正常。專案說明裡接力、共用剪貼板也能用；隨航、通用控制透過 Wi-Fi 不能用。
  - 設定：`IntelBTPatcher.kext` 必須停用（和 BTLEAdvFixup hook 同一個函式，同時載入會 panic），boot-args 加 `-btleadv`（另有 `-btlfxa2dpcheck`、`unfairgva=4`，見下方 Apple Music），載入順序為 IntelBluetoothFirmware → BlueToolFixup → BTLEAdvFixup。
  - AirDrop 需要 Mac 連著 Wi-Fi；AirDrop 監聽運作時一般 Wi-Fi 會稍微慢一點。
  - ⚠️ **更新 macOS 前**：先把 boot-args 的 `-btleadv` 拿掉開一次機再更新（`sudo sh /Volumes/MACOS15/btleadv.sh off`），否則增量更新可能失敗；更新後確認新版本在 ForbiddenItlwm 的支援清單裡再加回來（`btleadv.sh on`）。完整步驟見 3-7。
  - 這是 beta 的核心驅動，作者聲明大部分程式碼由 AI 輔助撰寫。驅動以 GPL-2.0、BTLEAdvFixup 以 GPL-3.0 授權，原始碼見上方連結的 `v0.7.0-beta.2` tag。
- **沒有 AirDrop 的備用驅動**：EFI 裡仍保留（已停用）**AirportItlwm 2.4.0（Sequoia 版）**，由 [laobamac/itlwm](https://github.com/laobamac/itlwm)（commit `7204c69`，OpenIntelWireless/itlwm 的分支）編譯的 Sequoia 版，已內含在 EFI 中；單獨下載見 [Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases) 的 `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip`（HP x360 830 G6 + AX200 與本機 AX201 在 15.8.3 實測可用）。授權 GPL-2.0，原始碼：<https://github.com/laobamac/itlwm/tree/7204c69d1bfa7f5cc0f7864e08fb03e55d0ec29e>（Releases 也附原始碼封存檔）。
- 直接用 macOS **原生 Wi-Fi 選單**連線，**不需要 HeliPort**，SIP 不用關，也不需要 OCLP root patch。
- 設定和該 repo 一致：`SecureBootModel = Disabled`、AirportItlwm 限定 Darwin 24（MinKernel 24.0.0 / MaxKernel 24.99.99），boot-args 加 `-btlfxallowanyaddr`（藍牙）。
- 這台 AX201 的韌體 `iwlwifi-QuZ-a0-hr-b0-68` 和 PCI ID `8086:02F0` 都在這個 kext 裡，安裝階段就能用 Wi-Fi。
- **備援 1（改回 AirportItlwm，沒有 AirDrop）**：config.plist 裡停用 `ForbiddenItlwm.kext`、`BTLEAdvFixup.kext`，啟用 `AirportItlwm.kext`、`IntelBTPatcher.kext`，並拿掉 boot-args 的 `-btleadv`。
- **備援 2**：如果 AirportItlwm 也不能用，把 `itlwm.kext` 設成 `true`（其他 Wi-Fi kext 停用），然後安裝 `PostInstall/HeliPort.dmg`，從 HeliPort 選單連線。
- **升級到 macOS 26 前**：ForbiddenItlwm 和 BTLEAdvFixup 用的是 Sequoia 版，只會在 15.x 載入（MaxKernel 24.99.99），升級後會沒有 Wi-Fi，要先換成 ForbiddenItlwm 的 Tahoe 版或改用 itlwm。
- 有線網路（I219-V）插上即用。

### 3-3 HDMI
HDMI 已可使用（實測 1920×1080 螢幕）。這台的 HDMI 口在 **connector 2、BusID 0x02**，而且經過 LSPCON 晶片（DP 轉 HDMI），config 已設定好：
- `framebuffer-con2-busid = 02000000`（原生的 0x04 收不到插拔訊號）
- `enable-lspcon-support = 01000000`、`framebuffer-con2-has-lspcon = 01000000`
- `framebuffer-con2-preferred-lspcon-mode = 00000000`（LS 模式，HDMI 1.4）

沒開 LSPCON 時，系統偵測得到螢幕但畫面全黑。用 PCON 模式（`01000000`，HDMI 2.0）時，重插後要等將近一分鐘才有畫面；改成 LS 模式後插上即亮。4K60 螢幕才需要 PCON 模式。

**注意：不要蓋著上蓋開機。** 蓋著開機時，BIOS 只從 HDMI 輸出開機畫面，內建面板完全沒被初始化；macOS 的顯示驅動只會沿用 BIOS 已點亮的內建面板，所以之後打開上蓋，內建螢幕仍然全黑，睡眠喚醒也救不回來，只能重開機。請打開上蓋開機，進桌面後再蓋上（外接螢幕模式）就沒問題。要是開機畫面只出現在外接螢幕上，可以先拔掉 HDMI，進桌面後再接。（同樣的症狀：acidanthera/bugtracker#1927，未修正；用 SSDT 假裝開機時上蓋是打開的也試過，無效。）
4. USB-C 輸出影像也可以用（DP Alt Mode，走 connector 1）。實測 Dell DA310 擴充座：1080p 螢幕、USB 3 Hub、RTL8153 有線網路都正常，不需要額外設定。

### 3-4 音效（風險項目）
- 實測（15.8.3）：HDA 控制器在 macOS 下可正常使用，AppleHDA 能驅動 ALC295（codec `10EC:0295`，子系統 `10F7:8369`），**不是 SST 問題**。
- **layout 3 會沒聲音**：它把喇叭設在 node 0x17，這台的喇叭應在 node 0x14（ALC295 筆電常見接法）。config 已改為 `layout-id = 13`。
- 13 仍沒聲音時，依序改 `DeviceProperties → PciRoot(0x0)/Pci(0x1f,0x3) → layout-id`，**先試喇叭在 0x14 的 layout**：
  `13 → 21 → 15 → 77 → 33 → 75 → 22 → 28 → 69 → 23 → 24`，最後才試喇叭在 0x17 的 `1 → 14`
  （寫法：13 = `0D000000`，21 = `15000000`，15 = `0F000000`，77 = `4D000000`，33 = `21000000`，75 = `4B000000`）
- 快速測試：不想改 config 時，可在 boot-args 暫加 `alcid=21` 這類參數（AppleALC 會覆寫 layout-id）。
- 判斷方式：插耳機若有聲音、喇叭沒有 → 喇叭 node 不對，換 layout；耳機也沒聲音 → 檢查「系統設定 → 聲音 → 輸出」是否選到內建喇叭。

### 3-5 轉圈捲動（CircleScroll）
**最簡單：用安裝包。** 從 [Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases) 下載 `CircleScroll-1.5.1.pkg`。安裝包沒有 Apple 開發者簽章，macOS 15 也已經不能用「右鍵 → 打開」略過 Gatekeeper，所以要這樣開：
1. 點兩下 pkg，出現「無法打開」的警告時按「完成」。
2. 「系統設定 → 隱私權與安全性」捲到最下面的「安全性」，按 pkg 旁邊的「**強制打開**」並輸入密碼（被擋下後約一小時內才會出現）。
3. 確認視窗再按一次「強制打開」，照安裝程式完成。
（或先在終端機執行 `xattr -d com.apple.quarantine ~/Downloads/CircleScroll-1.5.1.pkg`，之後點兩下就能安裝。）

會安裝到 `/Applications/CircleScroll.app`、設定登入時啟動並直接執行，接著做下面第 3 步。安裝包可用 `sh PostInstall/CircleScroll/package.sh` 自己產生。

**自己編譯：**
1. 安裝編譯工具：終端機 `xcode-select --install`（需網路，約 1 GB）。
2. ```
   cd /Volumes/MACOS15/PostInstall/CircleScroll
   sh build.sh
   ```
   會安裝到 `~/Applications/CircleScroll.app`，並設定登入時自動啟動。
3. 到「系統設定 → 隱私權與安全性 → 輔助使用」打開 **CircleScroll**（每次重新編譯後要移除舊項目再加一次）。
4. 選單列出現風扇圖示。一根手指從**觸控板外圈**開始沿著圓轉：順時針往下捲、逆時針往上捲（可在選單「反向」）。轉超過約 10° 才會進入捲動，捲動時游標會固定不動；中間區域照常移動游標，雙指捲動也照常可用。
5. 選單可調靈敏度（低/中/高/極高）、外圈寬度（窄/中/寬）、登入時自動啟動。選單語言跟隨系統語言（繁中／日文／英文）。
6. 若圖示旁顯示 `?`，代表沒有抓到多點觸控裝置：觸控板必須由 **VoodooRMI（RMII2C）** 驅動。用 `ioreg -rc VoodooI2CDeviceNub` 檢查 TPD0 底下是不是 `RMII2C`；若是 `VoodooI2CHIDDevice`，觸控板只是滑鼠模式，無法轉圈捲動。`◎!` 代表還沒給「輔助使用」權限。

### 3-5a 風扇（CircleScroll「風扇」選單）
風扇由 EC 韌體控制，Macs Fan Control 這類軟體（讀寫 SMC）碰不到。EFI 裡的 **PanaFanControl.kext**（本專案自製，原始碼在 `src/PanaFanControl`）呼叫 BIOS 的 Intel DPTF 表本來就提供給作業系統的方法，不直接寫 EC：
- **自動（原廠）**：EC 自己決定轉速，開機預設就是這個。
- **固定 30／50／70／100%**（`EC0.TFN1._FSL`）：低於 20% 會被提高到 20%。睡眠、關機前自動恢復自動，CircleScroll 會在喚醒後重新套用。
- **安靜風扇曲線**（`EC0.SEFM(1)`）。
- **解除 CPU 功耗上限**（`EC0.SEPL(0)`）：CPU 能維持較高效能，但較熱、風扇較吵。

CircleScroll 會記住設定；維持預設值時什麼都不送，結束 CircleScroll 時風扇恢復自動。EC 自己的過熱保護一直有效。韌體不提供實際轉速，所以 Stats 等軟體看不到 RPM。終端機可用 `fanctl`（`sh src/PanaFanControl/build.sh` 產生，需要 Xcode）：`fanctl`、`fanctl 70`、`fanctl auto`、`fanctl curve 1`、`fanctl limit 0`。選單顯示「PanaFanControl.kext 未載入」時，確認 config.plist 的 `Kernel → Add` 有 `PanaFanControl.kext` 而且 `Enabled=true`。

### 3-5b HiDPI（文字太小）
面板是 12.1" 1920×1200，預設以 1:1 顯示，文字很小。
1. 終端機執行：
   ```
   sudo sh /Volumes/MACOS15/PostInstall/hidpi.sh
   ```
   會建立 `/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-6af/DisplayProductID-1068`，加入 HiDPI 模式 1680×1050、1600×1000、1440×900、1280×800、1152×720、1024×640、960×600。
2. 重新開機 →「系統設定 → 顯示器」選 **1280×800**（接近 MacBook 預設字體大小）或 **1440×900**。
3. 還原：`sudo sh /Volumes/MACOS15/PostInstall/hidpi.sh uninstall` 後重開機。
   - 設定檔每個模式寫兩筆（`2W 2H 1` 與 `2W 2H 1 0x200000`，同 one-key-hidpi），並帶入面板自己的 `IODisplayEDID`；macOS 14/15 的內建面板只有名稱+scale-resolutions 時常常只改名、不出現 HiDPI 模式。腳本也會清掉 WindowServer 的顯示模式快取。
   - config 已移除 `framebuffer-fbmem`（`0x3EA50009` 原生為動態），只保留 `framebuffer-stolenmem = 19MB`。
   - **目前狀態：原生 HiDPI 不可用。** framebuffer 已有 2560×1600 等 2x 模式，但 macOS 15 的 WindowServer 把這台內建面板所有 density 2.0 模式都標成不可用，強制切換回傳 CGError 1007（`Mode … not available`）。暫時改用 1x 縮放模式：
     ```
     cd tools && clang -fobjc-arc -framework Foundation -framework ApplicationServices -sectcreate __TEXT __info_plist tool-Info.plist -o cgsmodes cgsmodes.m
     ./cgsmodes            # 列出 WindowServer 內部所有模式
     ./cgsmodes 40 save    # 1440×900（#40），46 = 1600×1000，34 = 1280×800，18 = 原生 1920×1200
     ```
     編號依實際列表為準。要清晰的 HiDPI 只能用虛擬螢幕＋鏡像（例如 BetterDisplay）。
4. OpenCore 開機選單已設 `UIScale = 2`（`NVRAM → 4D1EDE05… → UIScale`），開機選單和開機文字也會放大。

### 3-6 其他
- 鍵盤：日文 JIS 配列已預設（`prev-lang:kbd = zh-Hant:16384`），「系統設定 → 鍵盤」可再調整。
- 電池、亮度、亮度快捷鍵：ECEnabler + SMCBatteryManager + SSDT-PNLF + BrightnessKeys。Panasonic 的 Fn 亮度鍵若沒反應，可在「鍵盤快速鍵」改用 F14/F15。
- 睡眠：**這台 BIOS 只支援 Windows 的新式待命（Modern Standby / S0ix）**：DSDT 只有 `_S0_ _S4_ _S5_`、沒有 `_S3_`，FACP 設了 `LOW_POWER_S0_IDLE_CAPABLE`。macOS 不支援 S0ix，因此合蓋、按電源鍵都不會睡（上蓋 `Notify(LID0,0x80)` 與電源鍵 `Notify(PWRB,0x80)` 其實都有送到 macOS）。
  - config 已加入 `SSDT-S3.aml`（由 `tools/make_ssdt_s3.py` 產生，只宣告 `Name(\_S3, Package(){5,5,0,0})`）補上 S3。
  - 能否正常喚醒取決於 BIOS 是否保留 S3 喚醒流程；若喚醒時變成重新開機，到 config 把 `SSDT-S3.aml` 設 `Enabled=false` 即可還原。
  - 搭配設定（終端機）：`sudo pmset -a hibernatemode 0 standby 0 autopoweroff 0 powernap 0 tcpkeepalive 0 proximitywake 0`，並在「系統設定 → 電池 → 選項」關閉「網路喚醒」。
  - 實測：加入 SSDT-S3 後合蓋會進入睡眠（`Clamshell Sleep`）且能正常喚醒（BIOS 保留 S3 resume），但約 5 秒後自己醒來（`DarkWake from Invalid … due to /HID Activity`）。
  - 已加 `SSDT-GPRW.aml`（`tools/make_ssdt_gprw.py` 產生）＋ ACPI 補丁 `GPRW→XPRW`（只改 DSDT 的方法定義，Count 1）：GPE 0x6D（USB/音效/網卡 PME）不再能喚醒系統，其他喚醒來源不變。副作用：睡眠中按 USB 鍵盤／滑鼠不會喚醒，請用開蓋或電源鍵。
  - 電源開關：會送到 macOS（EC `_QF0` → `Notify(PWRB,0x80)` → AppleACPIButton，HID consumer page），但 macOS 不會因此睡眠。CircleScroll 會接手：收到電源鍵就呼叫 `IOPMSleepSystem`（選單「撥電源開關進入睡眠」可關閉；剛喚醒 5 秒內忽略）。
  - Panasonic 入睡/喚醒提示音：Windows 新式待命時由 `PEPD._DSM` 呼叫 `EC0.EC54(x)` 寫 EC 暫存器 0x0A（螢幕關 0x80 → 進入待命 0x83 → 離開待命 0x80 → 螢幕開 0x00）。macOS 走 S3 不會呼叫，所以沒聲音。已加 `SSDT-ECSLEEP.aml`（`tools/make_ssdt_ecsleep.py`）＋ `_PTS→ZPTS`、`_WAK→ZWAK` 補丁，在 S3 入睡/喚醒時照同樣順序寫入。若喚醒異常，把這三項設 `Enabled=false` 即可。
  - **藍牙完全不能用（開機就失效）**：系統紀錄出現 `OI_HciIfc_Init_USB -- Initialization failed`，bluetoothd 每 17 秒崩潰一次，可能讓系統週期性卡頓。原因是缺少 NVRAM `7C436110…` 的 `bluetoothExternalDongleFailed = 00` 和 `bluetoothInternalControllerInfo = 00×14`（macOS 12 以後 Intel 藍牙需要，見 Dortania 藍牙指南）。config 已加入 Add 與 Delete。
  - 喚醒後藍牙失效：AX201 的藍牙在 S3 會斷電，每次喚醒都在 USB 上重新連線（`HS10 … hardware connection lost`），macOS 15 的 bluetoothd 常常因此反覆崩潰，只能重開機。CircleScroll 1.2 會在睡眠前關閉藍牙、完整喚醒 3 秒後再打開（選單「睡眠時暫時關閉藍牙」，預設開啟；第一次可能會詢問藍牙權限）。
  - 喚醒後鍵盤失效：VoodooPS2Controller 的 `WakeDelay` 由 10 ms 改為 500 ms，讓 Panasonic EC 的 PS/2 鍵盤在控制器重新初始化前先恢復。
- 不支援：指紋（Synaptics，已從 USB 對應表排除）、Thunderbolt 熱插拔、透過 Wi-Fi 的隨航／通用控制（AirDrop 見 3-2）。
- Windows 時間錯亂：在 Windows 用系統管理員執行
  `reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f`

### 3-7 更新 macOS
Wi-Fi／藍牙驅動（ForbiddenItlwm、BTLEAdvFixup、AirportItlwm）只支援 macOS 15（Darwin 24）。更新沒處理好，Wi-Fi 和藍牙可能一起失效，離線安裝又沒有有線網路時很難救回來。
1. **關掉自動更新**：「系統設定 → 一般 → 軟體更新」→「自動更新」旁的 ⓘ，關閉「有可用更新時下載新的更新項目」和「安裝 macOS 更新項目」；「安裝安全性回應和系統檔案」可保持開啟。出現「升級到 macOS Tahoe」時不要按。
2. **15.x 小版本更新前**：到 [ForbiddenItlwm Releases](https://github.com/retropineaple/ForbiddenItlwm/releases) 確認新版本 macOS 已被支援（有新的 Sequoia 版就先換上），然後執行 `sudo sh /Volumes/MACOS15/btleadv.sh off`（或 repo 裡的 `tools/btleadv.sh`）拿掉 `-btleadv`，重新開機一次。
3. 準備好救援 USB（能開機的 EFI）和有線網路（I219-V 或 USB-C 網卡），再從「軟體更新」安裝。
4. 更新完確認 Wi-Fi、藍牙正常（`kmutil showloaded --list-only | grep -iE 'itlwm|btleadv'` 會列出 ForbiddenItlwm 和 BTLEAdvFixup），再執行 `btleadv.sh on`，重新開機恢復 AirDrop。
5. **macOS 26**：上述驅動限定 MaxKernel 24.99.99，升級後一定沒有 Wi-Fi，藍牙也可能失效，有線網路通常還能用。要先換成 Tahoe 版驅動並調整 MaxKernel，本專案尚未測試。

---

## 疑難排解
| 症狀 | 處理 |
|---|---|
| OpenCore 選單看不到 Recovery | 按空白鍵顯示隱藏項目；確認 USB `OPENCORE/com.apple.recovery.boot/BaseSystem.dmg` 存在 |
| 卡在 `[EB|#LOG:EXITBS:START]` | config 改 `Booter → Quirks → SetupVirtualMap = false` 再試；仍不行改 `DevirtualiseMmio = false` |
| 卡在 `IOConsoleUsers: gIOScreenLock…` / 黑屏 | 內顯問題：boot-args 暫加 `-igfxvesa` 進系統後檢查 framebuffer |
| 觸控板不動 | 外接滑鼠先裝完；確認 SSDT-XOSI 與 `_OSI→XOSI` 補丁都啟用；`ioreg -rc VoodooI2CDeviceNub` 看 `TPD0` 下是 `RMII2C`（正常）或 `VoodooI2CHIDDevice`（備援） |
| 觸控板只能移游標、沒有雙指捲動／手勢 | 代表 RMII2C 沒接上、退回 VoodooI2CHID 滑鼠模式。確認 config 中 `VoodooRMI.kext`、`VoodooRMI…/VoodooInput.kext`、`RMII2C.kext` 都是 `Enabled=true`，且 `VoodooI2C…/VoodooInput.kext` 為 `false`（同時只能載入一份 VoodooInput） |
| 安裝到一半 "An error occurred..." | 磁碟工具程式確認目標為 APFS；改用腳本選項 2（startosinstall） |
| Apple Music 串流停在 0:00、AirPods 一播就斷線 | boot-args 要有 `unfairgva=4`（FairPlay 不走 Intel ME）和 `-btlfxa2dpcheck`（需要 BlueToolFixup 2.7.3 以上），確認：`nvram boot-args` |
| 想回到乾淨狀態 | OpenCore 選單按空白鍵 → Reset NVRAM |

## EFI 內容摘要
- **ACPI**：SSDT-PLUG、SSDT-EC-USBX-LAPTOP（保留真 EC0）、SSDT-AWAC-DISABLE、SSDT-PMC、SSDT-PNLF、SSDT-SBUS-MCHC、SSDT-XOSI ＋ `_OSI→XOSI` 補丁、SSDT-S3、SSDT-GPRW ＋ `GPRW→XPRW`、SSDT-ECSLEEP ＋ `_PTS→ZPTS`／`_WAK→ZWAK`
- **Kexts**：Lilu、VirtualSMC(+Processor/Battery)、WhateverGreen、AppleALC、ECEnabler、NVMeFix、IntelMausi、ForbiddenItlwm 0.7.0-beta.2（AirportItlwm 2.4.0、itlwm 停用作為備援）、IntelBluetoothFirmware、BlueToolFixup 2.7.3、BTLEAdvFixup 0.9.11（IntelBTPatcher 停用）、VoodooPS2(僅鍵盤)、VoodooI2C(+GPIO/Services)、VoodooRMI 1.4.3(+VoodooInput/RMII2C，觸控板多點觸控)、VoodooI2CHID（備援，滑鼠模式）、BrightnessKeys、USBMap、PanaFanControl（風扇，本專案自製）
- **USBMap**（依 Panasonic ACPI `_UPC` 與實機裝置位置產生，共 9 port）：HS01/SS01、HS03/SS03、HS04/SS04（三個 USB-A）、HS02（USB-C 的 USB2）、HS06（鏡頭）、HS10（藍牙）
- **iGPU**：platform-id `0900A53E`、device-id `9B3E0000`、stolenmem 19MB、con2 = HDMI（BusID 0x02 + LSPCON）、背光暫存器修正

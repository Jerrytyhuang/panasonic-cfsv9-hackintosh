# Panasonic Let's note CF-SV9 → macOS 15 Sequoia 離線安裝指南

| 項目 | 內容 |
|---|---|
| 機型 | CF-SV9-1L / i5-10210U（Comet Lake-U）/ UHD (9B41) / 16GB / Crucial P3 NVMe |
| 引導 | OpenCore 1.0.8、SMBIOS `MacBookPro16,2` |
| 安裝檔 | macOS 15.8.3 (24H241) 完整安裝檔，**全程不需網路** |
| Recovery | macOS 15.6.1，只用來啟動安裝程式，實際安裝的是 15.8.3 |

---

## 0. 動手前（在 Windows 裡做）
1. **BitLocker**：以系統管理員身分執行 `manage-bde -status`。若 C: 有加密，先**備份修復金鑰**，再暫停保護（`manage-bde -protectors -disable C:`）或解密。
2. **雙系統**：在「磁碟管理」對 C: 按「壓縮磁碟區」，空出 **至少 120 GB** 給 macOS（保持未配置即可）。
   **清空整顆硬碟**：先把 Windows 資料備份好。
3. 執行 `gen_smbios.ps1` 產生這台專屬的序號（用於 iMessage/FaceTime），然後以**系統管理員**身分執行 `make_usb.ps1` 製作 USB（32 GB 以上）。

## 1. BIOS 設定（開機在 Panasonic 標誌時按 F2）
- **Secure Boot：Disabled**（必要）
- 開機模式：UEFI
- 若有以下選項：**Fast Boot 關閉**、**Thunderbolt Security Level → No Security / User Authorization**、**VT-d 可開可關**（config 已設 DisableIoMapper）
- Panasonic BIOS 不能關 CFG Lock / 調 DVMT，config 已用 `AppleXcpmCfgLock` 和 framebuffer stolenmem/fbmem 補好，不用處理。

## 2. 開機安裝
1. 插上 USB，F2 進 BIOS → Exit → Boot Override 選 USB（或把 USB 開機排第一）。
2. OpenCore 選單選 **macOS Sequoia Recovery**（第一次會跑一長串文字，屬正常，`-v` 模式）。
3. Recovery 裡開 **磁碟工具程式** → 左上「顯示方式」→「顯示所有裝置」：
   - **雙系統**：選 Crucial 硬碟 → 分割 → 「+」新增分割區，格式 **APFS**，名稱 `Macintosh HD`，用掉剛才空出的空間。**不要動 Windows 和 EFI 分割區。**
   - **整顆清空**：選 Crucial 硬碟（最上層）→ 清除 → 名稱 `Macintosh HD`、格式 APFS、配置 GUID。
   **Wi-Fi**：Recovery 和安裝程式裡就能用 Wi-Fi（AirportItlwm 是從 OpenCore 注入的，Recovery 15.6.1 和安裝程式都是 Darwin 24，在它可載入的範圍內）。右上角選單列會出現 Wi-Fi 圖示，可以直接連線。安裝本身是離線的，但完成後的「設定助理」要求連網時，就從這裡選 Wi-Fi；也可以選「我的電腦未連接網際網路」略過。
4. 關掉磁碟工具程式 → 選單列「工具程式 → 終端機」，輸入：
   ```
   sh /Volumes/MACOS15/offline-install.sh
   ```
   腳本會建立暫存卷宗 `InstallerTemp`，從 USB 展開 15 GB 安裝檔（約 5–15 分鐘），然後啟動安裝程式。選 **1（圖形介面）**，目的地選 `Macintosh HD`。
5. 安裝過程會重開機數次：OpenCore 選單每次都選 **macOS Installer**，最後一次選 **Macintosh HD**。完成設定助理（**建議先略過 Apple ID**，等 SMBIOS 確認後再登入）。

## 3. 安裝完成後
### 3-1 讓硬碟自己開機（不用再插 USB）
1. 下載/使用 **MountEFI** 或終端機 `sudo diskutil mount disk0s1`（內建硬碟 EFI 分割區，代號用 `diskutil list` 確認）。
2. 把 USB `OPENCORE` 裡的 `EFI/OC` 整個複製到內建 EFI 的 `EFI/OC`（雙系統時 **保留 `EFI/Microsoft`**，`EFI/BOOT` 若是 Windows 的就不要覆蓋）。
3. 編輯內建 EFI 的 `config.plist`（用 ProperTree）：
   - `Misc → Boot → LauncherOption` 改成 `Full`（OpenCore 會把自己加入 BIOS 開機項目，防止 Windows 更新蓋掉）
   - `NVRAM → Add → 7C436110… → boot-args` 移除 `-v`（不想看文字開機時）
   - `Misc → Debug → AppleDebug / ApplePanic` 可改 `false`
   - `Misc → Boot → HideAuxiliary` 改 `true`（隱藏 Recovery 等項目，需要時按空白鍵叫出）
4. 開機選單選 Windows 就會進 Windows（OpenCore 會自動偵測 Windows Boot Manager）。

### 3-2 Wi-Fi
- 使用 **AirportItlwm 2.4.0（Sequoia 版）**，來源：<https://github.com/Jerrytyhuang/hp-x360-830g6-hackintosh>（私人 repo，HP x360 830 G6 + AX200 在 15.8.3 實測可用）。
- 直接用 macOS **原生 Wi-Fi 選單**連線，**不需要 HeliPort**，SIP 不用關，也不需要 OCLP root patch。
- 設定和該 repo 一致：`SecureBootModel = Disabled`、AirportItlwm 限定 Darwin 24（MinKernel 24.0.0 / MaxKernel 24.99.99），boot-args 加 `-btlfxallowanyaddr`（藍牙）。
- 這台 AX201 的韌體 `iwlwifi-QuZ-a0-hr-b0-68` 和 PCI ID `8086:02F0` 都在這個 kext 裡，安裝階段就能用 Wi-Fi。
- **備援**：如果 AirportItlwm 不能用，到 config.plist 把 `AirportItlwm.kext` 設成 `Enabled=false`、`itlwm.kext` 設成 `true`，然後安裝 `PostInstall/HeliPort.dmg`，從 HeliPort 選單連線。
- **升級到 macOS 26 前**：這個 AirportItlwm 只會在 15.x 載入（MaxKernel 24.99.99），升級後會沒有 Wi-Fi，要先換成支援新版的 kext 或改用 itlwm。
- 有線網路（I219-V）插上即用。

### 3-3 HDMI
config 已把外接 connector 1 和 2 都設成 HDMI。若插 HDMI 沒畫面：
1. 安裝 **Hackintool** → Patch → Connectors，插/拔 HDMI 看哪個 index 變紅。
2. 確認 `framebuffer-con<index>-type = 00080000`、`-enable = 01000000` 有在 `DeviceProperties → PciRoot(0x0)/Pci(0x2,0x0)`。
3. 黑屏或閃爍：加 `enable-lspcon-support = 01000000`（若有 LSPCON），4K60 需要再加 `enable-hdmi20 = 01000000`。
4. USB-C（Thunderbolt）輸出影像大機率不能用，外接螢幕請走 HDMI。

### 3-4 音效（風險項目）
- 這台的音效控制器在 Windows 下是 **SST/DSP 模式（類別碼 0401）**，macOS 可能**完全沒聲音**。
- config 預設 `layout-id = 3`。沒聲音時依序改 `DeviceProperties → PciRoot(0x0)/Pci(0x1f,0x3) → layout-id`：
  `3 → 15 → 13 → 77 → 1 → 14 → 22 → 21 → 11 → 23 → 24 → 28 → 33 → 69 → 75`
  （寫法：layout 15 = `0F000000`，13 = `0D000000`，77 = `4D000000`）
- 都不行：代表 HDA 沒有暴露給 macOS，可改用 USB 音效卡 / 藍牙耳機。

### 3-5 轉圈捲動（CircleScroll）
1. 安裝編譯工具：終端機 `xcode-select --install`（需網路，約 1 GB）。
2. ```
   cd /Volumes/MACOS15/PostInstall/CircleScroll
   sh build.sh
   ```
3. 到「系統設定 → 隱私權與安全性 → 輔助使用」打開 **CircleScroll**。
4. 選單列出現 `◎`。手指放在**觸控板外圈**沿著圓轉：順時針往下捲、逆時針往上捲（可在選單「反向」）。中間區域照常移動游標，雙指捲動也照常可用。
5. 選單可調靈敏度（低/中/高/極高）與外圈寬度。
6. 若圖示顯示 `◎?`，代表沒有抓到多點觸控裝置（VoodooI2C 未正常載入）。

### 3-6 其他
- 鍵盤：日文 JIS 配列已預設（`prev-lang:kbd = zh-Hant:16384`），「系統設定 → 鍵盤」可再調整。
- 電池、亮度、亮度快捷鍵：ECEnabler + SMCBatteryManager + SSDT-PNLF + BrightnessKeys。Panasonic 的 Fn 亮度鍵若沒反應，可在「鍵盤快速鍵」改用 F14/F15。
- 睡眠：先在「系統設定 → 電池 → 選項」關閉「網路喚醒」；終端機 `sudo pmset -a hibernatemode 0 proximitywake 0 tcpkeepalive 0`。
- 不支援：指紋（Synaptics，已從 USB 對應表排除）、Thunderbolt 熱插拔、AirDrop／接力／隨航（Intel 網卡限制，AirportItlwm 也一樣）。
- Windows 時間錯亂：在 Windows 用系統管理員執行
  `reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f`

---

## 疑難排解
| 症狀 | 處理 |
|---|---|
| OpenCore 選單看不到 Recovery | 按空白鍵顯示隱藏項目；確認 USB `OPENCORE/com.apple.recovery.boot/BaseSystem.dmg` 存在 |
| 卡在 `[EB|#LOG:EXITBS:START]` | config 改 `Booter → Quirks → SetupVirtualMap = false` 再試；仍不行改 `DevirtualiseMmio = false` |
| 卡在 `IOConsoleUsers: gIOScreenLock…` / 黑屏 | 內顯問題：boot-args 暫加 `-igfxvesa` 進系統後檢查 framebuffer |
| 觸控板不動 | 外接滑鼠先裝完；確認 SSDT-XOSI 與 `_OSI→XOSI` 補丁都啟用；IORegistryExplorer 看 `TPD0` 下是否有 VoodooI2CHIDDevice |
| 安裝到一半 "An error occurred..." | 磁碟工具程式確認目標為 APFS；改用腳本選項 2（startosinstall） |
| 想回到乾淨狀態 | OpenCore 選單按空白鍵 → Reset NVRAM |

## EFI 內容摘要
- **ACPI**：SSDT-PLUG、SSDT-EC-USBX-LAPTOP（保留真 EC0）、SSDT-AWAC-DISABLE、SSDT-PMC、SSDT-PNLF、SSDT-SBUS-MCHC、SSDT-XOSI ＋ `_OSI→XOSI` 補丁
- **Kexts**：Lilu、VirtualSMC(+Processor/Battery)、WhateverGreen、AppleALC、ECEnabler、NVMeFix、IntelMausi、AirportItlwm 2.4.0（itlwm 停用作為備援）、BlueToolFixup、IntelBTPatcher、IntelBluetoothFirmware、VoodooPS2(僅鍵盤)、VoodooI2C(+GPIO/Services/Input)、VoodooI2CHID、BrightnessKeys、USBMap
- **USBMap**（依 Panasonic ACPI `_UPC` 與實機裝置位置產生，共 9 port）：HS01/SS01、HS03/SS03、HS04/SS04（三個 USB-A）、HS02（USB-C 的 USB2）、HS06（鏡頭）、HS10（藍牙）
- **iGPU**：platform-id `0900A53E`、device-id `9B3E0000`、stolenmem 19MB / fbmem 9MB、con1/con2 = HDMI、背光暫存器修正

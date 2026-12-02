# Panasonic Let's note CF-SV9 — macOS 15 Sequoia OpenCore（離線安裝 USB）

用 Windows 製作的 OpenCore 1.0.8 離線安裝 USB，macOS 15.8.3。**本 repo 含本機有線網卡 MAC（PlatformInfo ROM），跑過 `gen_smbios.ps1` 後也會含 SMBIOS 序號，請保持 Private。**

完整安裝步驟：[README-安裝指南.md](README-安裝指南.md)

## 硬體
| 項目 | 規格 |
|---|---|
| 機型 | Panasonic CF-SV9-1L |
| CPU | Intel Core i5-10210U（Comet Lake-U） |
| GPU | Intel UHD（9B41 → 偽裝 9B3E，platform-id `0900A53E`） |
| RAM / SSD | 16 GB / Crucial P3 1TB NVMe |
| Wi-Fi / BT | Intel AX201（CNVi，8086:02F0） |
| 有線網路 | Intel I219-V |
| 音效 | Realtek ALC295（控制器為 SST/DSP 模式，風險項目） |
| 觸控板 | Synaptics SYNA0102，I2C HID，圓形觸控板 |
| SMBIOS | MacBookPro16,2 |

## 目錄
| 路徑 | 內容 |
|---|---|
| `USB/P1_OPENCORE/EFI` | OpenCore EFI（複製到 USB FAT32 分割區） |
| `USB/P2_MACOS15` | 離線安裝腳本 `offline-install.sh`、CircleScroll（轉圈捲動）、HeliPort、指南 |
| `tools/` | 建置與下載腳本（見下） |
| `gen_smbios.ps1` | 用 macserial 產生序號寫入 config.plist |
| `make_usb.ps1` | 分割並寫入 USB（系統管理員） |

## 重新產生全部檔案
```powershell
python -I tools\fetch_releases.py            # OpenCore + kexts -> downloads\（再用 7-Zip 解壓到 work\）
python -I tools\fetch_macos.py download 15   # macOS 15 完整安裝檔 -> macos\
python -I tools\fetch_recovery.py work\recovery Mac-937A206F2EE63C01 latest   # Recovery + chunklist 驗證
python -I tools\build_efi.py                 # 組 EFI + config.plist + USBMap
python -I tools\check_config.py              # 對照 OpenCore Sample.plist 檢查結構
```
AirportItlwm 2.4.0（Sequoia 版）取自私人 repo `Jerrytyhuang/hp-x360-830g6-hackintosh`，需放到 `work\AirportItlwm-2.4.0-x360\`。

## 狀態
- ✅ EFI 建置完成、config 結構檢查通過、安裝檔與 Recovery 已驗證
- ✅ SMBIOS 已產生（2026-12-02）
- ✅ 安裝 USB 已製作（Kingston DataTraveler Max 256GB），`tools/verify_usb.py` 全檔 SHA-256 驗證通過
- ✅ Wi-Fi（AirportItlwm）在 Recovery / 安裝程式中即可使用
- ✅ 實機（15.8.3，2026-12-02）確認：內顯 Metal 3 加速、HDA 控制器與 ALC295 codec（10EC:0295，子系統 10F7:8369）可被 AppleHDA 驅動（非 SST 問題）、AX201 Wi-Fi、藍牙、I219-V、電池、背光、CPU 電源管理（X86PlatformPlugin）、USBMap 9 port、觸控板 GPIO 中斷
- 🔧 觸控板：SYNA0102（06CB:CDEA）的 HID 描述元沒有 Precision Touchpad 介面，只有滑鼠報告 + Synaptics RMI4 廠商報告，VoodooI2CHID 只能當單點滑鼠。已加入 **VoodooRMI 1.4.3（RMII2C）** 取得多點觸控／手勢，VoodooI2CHID 保留為備援 —— 待重開機驗證
- 🔧 音效：layout-id 3 時裝置出現但**沒聲音** —— layout 3 把喇叭設在 node 0x17，ALC295 筆電多半接在 0x14。已改為 **layout-id 13**（喇叭 0x14 / 耳機 0x21 / 數位麥克風 0x12）—— 待重開機驗證
- 🔧 CircleScroll：原本 repo 中 `CircleScroll.m` / `build.sh` 是 0 bytes 空檔，已重寫（MultitouchSupport 讀外圈角度 → 捲動事件，捲動中凍結游標）—— 需 VoodooRMI 生效後驗證
- 🔧 HiDPI：新增 `PostInstall/hidpi.sh`（面板 AUO 06AF:1068），OpenCore `UIScale = 2`
- ⏳ 尚未實機測試：HDMI connector index

## 不支援
指紋、Thunderbolt 熱插拔、AirDrop／接力／隨航（Intel 網卡）、USB-C 影像輸出（大機率）。

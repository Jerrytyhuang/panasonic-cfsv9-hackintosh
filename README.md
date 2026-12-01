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
- ⏳ 尚未實機測試：音效（SST 模式）、HDMI connector index、AX201 Wi-Fi、CircleScroll

## 不支援
指紋、Thunderbolt 熱插拔、AirDrop／接力／隨航（Intel 網卡）、USB-C 影像輸出（大機率）。

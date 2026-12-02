# Panasonic Let's note CF-SV9 — macOS 15 Sequoia OpenCore（離線安裝 USB）

用 Windows 製作的 OpenCore 1.0.8 離線安裝 USB，macOS 15.8.3。**本 repo 為公開版：`config.plist` 的序號、MLB、UUID、ROM 都是空的。使用前請執行 `gen_smbios.ps1`（Windows，會順便填入 I219-V 的 MAC 當 ROM）或用 GenSMBIOS 產生 `MacBookPro16,2` 的序號；產生後的 config.plist 不要再提交到公開 repo。**

完整安裝步驟：[README-安裝指南.md](README-安裝指南.md)　｜　日本語：[README.ja.md](README.ja.md)、[README-インストールガイド.md](README-インストールガイド.md)

**下載**：[Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases) 有 CircleScroll 安裝包（.pkg）、EFI 壓縮檔（已移除序號與 MAC，需自行產生 SMBIOS）和 Wi-Fi 驅動（AirportItlwm）。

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
| `tools/` | 建置與下載腳本（見下）、`package_efi.py`（Release 用 EFI 壓縮檔） |
| `USB/P2_MACOS15/PostInstall/CircleScroll/package.sh` | 產生 CircleScroll 安裝包 `dist/CircleScroll-<版本>.pkg` |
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
AirportItlwm 2.4.0（Sequoia 版，OpenIntelWireless/itlwm commit `7204c69`）可從 [Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases) 下載 `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip`，重建時解壓到 `work\AirportItlwm-2.4.0-x360\`。

## 狀態
- ✅ EFI 建置完成、config 結構檢查通過、安裝檔與 Recovery 已驗證
- ✅ SMBIOS 已產生（2026-12-02）
- ✅ 安裝 USB 已製作（Kingston DataTraveler Max 256GB），`tools/verify_usb.py` 全檔 SHA-256 驗證通過
- ✅ Wi-Fi（AirportItlwm）在 Recovery / 安裝程式中即可使用
- ✅ 實機（15.8.3，2026-12-02）確認：內顯 Metal 3 加速、HDA 控制器與 ALC295 codec（10EC:0295，子系統 10F7:8369）可被 AppleHDA 驅動（非 SST 問題）、AX201 Wi-Fi、藍牙、I219-V、電池、背光、CPU 電源管理（X86PlatformPlugin）、USBMap 9 port、觸控板 GPIO 中斷
- ✅ 音效：AppleALC `layout-id = 13`（ALC295 喇叭在 node 0x14；layout 3 沒聲音）
- ✅ 觸控板：VoodooRMI 1.4.3（RMII2C）取得多點觸控，輕點、雙指捲動、手勢可用（SYNA0102 沒有 Precision Touchpad 介面，VoodooI2CHID 只保留作備援）
- ✅ 轉圈捲動：CircleScroll（選單列 `◎`），從外圈畫圈捲動、捲動時游標不動；選單有繁中／日文／英文
- ✅ 睡眠：合蓋、撥電源開關都會睡，可正常喚醒（SSDT-S3、SSDT-GPRW）；Panasonic 入睡／喚醒提示音由 SSDT-ECSLEEP 處理，尚待確認
- ✅ 內建硬碟開機：`tools/install_internal_efi.sh`
- ⚠️ HiDPI：macOS 15 的 WindowServer 拒絕這片面板所有 HiDPI 模式，改用 1x 縮放 1440×900（`tools/cgsmodes.m`）
- ⏳ 尚未實機測試：HDMI connector index

## 不支援
指紋、Thunderbolt 熱插拔、AirDrop／接力／隨航（Intel 網卡）、USB-C 影像輸出（大機率）。

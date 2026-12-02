# Panasonic Let's note CF-SV9 — macOS 15 Sequoia OpenCore（オフラインインストール USB）

Windows で作成する OpenCore 1.0.8 のオフラインインストール USB です。対象は macOS 15.8.3。**このリポジトリは公開版です。`config.plist` のシリアル番号・MLB・UUID・ROM は空になっています。使う前に `gen_smbios.ps1`（Windows。I219-V の MAC を ROM として入力）か GenSMBIOS で `MacBookPro16,2` のシリアルを生成してください。生成後の config.plist は公開リポジトリにコミットしないでください。**

インストール手順：[README-インストールガイド.md](README-インストールガイド.md)　｜　中文：[README.md](README.md)、[README-安裝指南.md](README-安裝指南.md)

**ダウンロード**：[Releases](https://github.com/Jerrytyhuang/panasonic-cfsv9-hackintosh/releases) に CircleScroll のインストーラ（.pkg）、EFI の zip、Wi-Fi ドライバ（AirportItlwm）があります。EFI からはシリアル番号と MAC アドレスを削除済みなので、SMBIOS は各自で生成してください。

## ハードウェア
| 項目 | 仕様 |
|---|---|
| 機種 | Panasonic CF-SV9-1L |
| CPU | Intel Core i5-10210U（Comet Lake-U） |
| GPU | Intel UHD（9B41 → 9B3E に偽装、platform-id `0900A53E`） |
| メモリ / SSD | 16 GB / Crucial P3 1TB NVMe |
| Wi-Fi / Bluetooth | Intel AX201（CNVi、8086:02F0） |
| 有線 LAN | Intel I219-V |
| サウンド | Realtek ALC295 |
| タッチパッド | Synaptics SYNA0102、I2C HID、円形タッチパッド |
| SMBIOS | MacBookPro16,2 |

## ディレクトリ
| パス | 内容 |
|---|---|
| `USB/P1_OPENCORE/EFI` | OpenCore EFI（USB の FAT32 パーティションにコピー） |
| `USB/P2_MACOS15` | オフラインインストールスクリプト `offline-install.sh`、CircleScroll（サークルスクロール）、HeliPort、ガイド |
| `USB/P2_MACOS15/PostInstall/CircleScroll/package.sh` | CircleScroll のインストーラ `dist/CircleScroll-<バージョン>.pkg` を作成 |
| `tools/` | ビルド・ダウンロード用スクリプト、`package_efi.py`（Release 用の EFI zip） |
| `gen_smbios.ps1` | macserial でシリアル番号を生成して config.plist に書き込む |
| `make_usb.ps1` | USB のパーティション作成と書き込み（管理者権限） |

## 動作状況（macOS 15.8.3 実機、2026-12-02）
- ✅ 内蔵 GPU の Metal 3 アクセラレーション、Wi-Fi（AirportItlwm、リカバリ／インストーラ内でも使用可）、Bluetooth、有線 LAN、バッテリー、バックライト、CPU 電源管理、USB（9 ポート）
- ✅ サウンド：AppleALC `layout-id = 13`（ALC295 のスピーカーは node 0x14。layout 3 では音が出ません）
- ✅ タッチパッド：VoodooRMI 1.4.3（RMII2C）でマルチタッチ。タップでクリック、2 本指スクロール、ジェスチャーが使えます（SYNA0102 には Precision Touchpad インターフェースがなく、VoodooI2CHID はバックアップとして残しています）
- ✅ サークルスクロール：CircleScroll（メニューバーの `◎`）。外周リングから円を描くとスクロールし、スクロール中はカーソルが動きません。メニューは日本語・中国語（繁体字）・英語に対応
- ✅ スリープ：蓋を閉じる／電源スライドスイッチでスリープし、正常に復帰します（SSDT-S3、SSDT-GPRW）。Panasonic のスリープ／復帰音は SSDT-ECSLEEP で対応していますが、まだ確認中です
- ✅ 内蔵 SSD からの起動：`tools/install_internal_efi.sh`
- ⚠️ HiDPI：macOS 15 の WindowServer がこのパネルの HiDPI モードをすべて拒否するため、1x スケーリングの 1440×900 を使用しています（`tools/cgsmodes.m`）
- ⏳ 未検証：HDMI の connector index

## 非対応
指紋認証、Thunderbolt のホットプラグ、AirDrop／Handoff／Sidecar（Intel 製無線のため）、USB-C からの映像出力（おそらく不可）。

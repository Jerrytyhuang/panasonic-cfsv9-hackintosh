# Third-party components

本 repo 自己寫的部分（腳本、SSDT 產生器、`USBMap.kext`、CircleScroll、`PanaFanControl.kext`）以 [BSD-3-Clause](LICENSE) 授權。下列第三方元件維持各自原本的授權，授權全文在 [`licenses/`](licenses/)。
このリポジトリ独自の部分（スクリプト、SSDT ジェネレータ、`USBMap.kext`、CircleScroll、`PanaFanControl.kext`）は [BSD-3-Clause](LICENSE) です。以下のサードパーティ製コンポーネントはそれぞれ元のライセンスに従います。全文は [`licenses/`](licenses/) にあります。

The original parts of this repository (scripts, SSDT generators, `USBMap.kext`, CircleScroll, `PanaFanControl.kext`) are licensed under [BSD-3-Clause](LICENSE). The third-party components below are redistributed unmodified, as binaries, under their own licenses; full texts are in [`licenses/`](licenses/). The source code for each one is at the tag or commit linked in the Source column.

## In the EFI (`USB/P1_OPENCORE/EFI`, `CF-SV9-OpenCore-1.0.8-EFI.zip`)

| Component | Version | License | Source | License text |
|---|---|---|---|---|
| OpenCore (`OpenCore.efi`, `BOOTx64.efi`, OpenRuntime, OpenCanopy, ResetNvramEntry, OpenShell, ACPI samples SSDT-PLUG / AWAC-DISABLE / PMC / PNLF / SBUS-MCHC) | 1.0.8 | BSD-3-Clause | [acidanthera/OpenCorePkg@1.0.8](https://github.com/acidanthera/OpenCorePkg/tree/1.0.8) | [licenses/acidanthera-OpenCorePkg.txt](licenses/acidanthera-OpenCorePkg.txt) |
| `HfsPlus.efi`, OpenCanopy `Resources/` | master | No license file upstream (`HfsPlus.efi` is Apple's driver) | [acidanthera/OcBinaryData](https://github.com/acidanthera/OcBinaryData) | — |
| SSDT-EC-USBX-LAPTOP, SSDT-XOSI (prebuilt) | — | No license file upstream | [dortania/Getting-Started-With-ACPI](https://github.com/dortania/Getting-Started-With-ACPI/tree/master/extra-files/compiled) | — |
| Lilu | 1.7.2 | BSD-3-Clause | [acidanthera/Lilu@1.7.2](https://github.com/acidanthera/Lilu/tree/1.7.2) | [licenses/acidanthera-Lilu.txt](licenses/acidanthera-Lilu.txt) |
| VirtualSMC, SMCProcessor, SMCBatteryManager | 1.3.8 | BSD-3-Clause | [acidanthera/VirtualSMC@1.3.8](https://github.com/acidanthera/VirtualSMC/tree/1.3.8) | [licenses/acidanthera-VirtualSMC.txt](licenses/acidanthera-VirtualSMC.txt) |
| WhateverGreen | 1.7.1 | BSD-3-Clause | [acidanthera/WhateverGreen@1.7.1](https://github.com/acidanthera/WhateverGreen/tree/1.7.1) | [licenses/acidanthera-WhateverGreen.txt](licenses/acidanthera-WhateverGreen.txt) |
| AppleALC | 1.9.8 | BSD-3-Clause | [acidanthera/AppleALC@1.9.8](https://github.com/acidanthera/AppleALC/tree/1.9.8) | [licenses/acidanthera-AppleALC.txt](licenses/acidanthera-AppleALC.txt) |
| NVMeFix | 1.1.3 | BSD-3-Clause; includes Linux kernel code under GPL-2.0 | [acidanthera/NVMeFix@1.1.3](https://github.com/acidanthera/NVMeFix/tree/1.1.3) | [licenses/acidanthera-NVMeFix.txt](licenses/acidanthera-NVMeFix.txt) |
| IntelMausi | 1.0.8 | GPL-2.0 | [acidanthera/IntelMausi@1.0.8](https://github.com/acidanthera/IntelMausi/tree/1.0.8) | [licenses/acidanthera-IntelMausi.txt](licenses/acidanthera-IntelMausi.txt) |
| BlueToolFixup | 2.7.3 (CI build of master, includes the A2DP Fast-Connect patch from PR #38) | GPL-2.0 | [acidanthera/BrcmPatchRAM@eea2846](https://github.com/acidanthera/BrcmPatchRAM/tree/eea28464a08d92789e1d7d691a259b9f1816d489) | [licenses/acidanthera-BrcmPatchRAM.txt](licenses/acidanthera-BrcmPatchRAM.txt) |
| VoodooPS2Controller (+ VoodooPS2Keyboard) | 2.3.7 | APSL-2.0 | [acidanthera/VoodooPS2@2.3.7](https://github.com/acidanthera/VoodooPS2/tree/2.3.7) | [licenses/acidanthera-VoodooPS2.txt](licenses/acidanthera-VoodooPS2.txt) |
| VoodooInput (inside VoodooI2C and VoodooRMI) | 1.1.6 / 1.1.7 | GPL-2.0 | [acidanthera/VoodooInput](https://github.com/acidanthera/VoodooInput) | [licenses/acidanthera-VoodooInput.txt](licenses/acidanthera-VoodooInput.txt) |
| BrightnessKeys | 1.0.3 | BSD-3-Clause | [acidanthera/BrightnessKeys@1.0.3](https://github.com/acidanthera/BrightnessKeys/tree/1.0.3) | [licenses/acidanthera-BrightnessKeys.txt](licenses/acidanthera-BrightnessKeys.txt) |
| ECEnabler | 1.0.6 | No license file upstream | [1Revenger1/ECEnabler@1.0.6](https://github.com/1Revenger1/ECEnabler/tree/1.0.6) | — |
| **ForbiddenItlwm** (AirDrop / AWDL Wi-Fi) | 0.7.0-beta.2 (Sequoia) | **GPL-2.0** | [retropineaple/ForbiddenItlwm@v0.7.0-beta.2](https://github.com/retropineaple/ForbiddenItlwm/tree/v0.7.0-beta.2); source archive also attached to this repo's Releases | [licenses/retropineaple-ForbiddenItlwm.txt](licenses/retropineaple-ForbiddenItlwm.txt) |
| **BTLEAdvFixup** | 0.9.11 (Sequoia) | **GPL-3.0** | [retropineaple/ForbiddenItlwm@v0.7.0-beta.2, `BTLEAdvFixup/`](https://github.com/retropineaple/ForbiddenItlwm/tree/v0.7.0-beta.2/BTLEAdvFixup); same source archive | [licenses/retropineaple-BTLEAdvFixup.txt](licenses/retropineaple-BTLEAdvFixup.txt) |
| **AirportItlwm** (fallback, disabled) | 2.4.0 (Sequoia build) | **GPL-2.0** | [laobamac/itlwm@7204c69](https://github.com/laobamac/itlwm/tree/7204c69d1bfa7f5cc0f7864e08fb03e55d0ec29e); source archive also attached to this repo's Releases | [licenses/laobamac-itlwm.txt](licenses/laobamac-itlwm.txt) |
| itlwm (fallback, disabled) | 2.3.0 | GPL-2.0 | [OpenIntelWireless/itlwm@v2.3.0](https://github.com/OpenIntelWireless/itlwm/tree/v2.3.0) | [licenses/OpenIntelWireless-itlwm.txt](licenses/OpenIntelWireless-itlwm.txt) |
| Intel Wi-Fi firmware (embedded in the itlwm-family kexts) | — | Intel firmware license (redistribution permitted) | [linux-firmware](https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git) | [licenses/Intel-iwlwifi-firmware.txt](licenses/Intel-iwlwifi-firmware.txt) |
| IntelBluetoothFirmware, IntelBTPatcher (disabled) | 2.4.0 | GPL-3.0 | [OpenIntelWireless/IntelBluetoothFirmware@v2.4.0](https://github.com/OpenIntelWireless/IntelBluetoothFirmware/tree/v2.4.0) | [licenses/OpenIntelWireless-IntelBluetoothFirmware.txt](licenses/OpenIntelWireless-IntelBluetoothFirmware.txt) |
| VoodooI2C (+ VoodooGPIO, VoodooI2CServices), VoodooI2CHID | 2.9.1 | GPL-3.0 | [VoodooI2C/VoodooI2C@v2.9.1](https://github.com/VoodooI2C/VoodooI2C/tree/v2.9.1) | [licenses/VoodooI2C-VoodooI2C.txt](licenses/VoodooI2C-VoodooI2C.txt) |
| VoodooRMI (+ RMII2C, RMISMBus) | 1.4.3 | GPL-2.0 | [VoodooSMBus/VoodooRMI@1.4.3](https://github.com/VoodooSMBus/VoodooRMI/tree/1.4.3) | [licenses/VoodooSMBus-VoodooRMI.txt](licenses/VoodooSMBus-VoodooRMI.txt) |
| `libkmod.a` (kext start/stop glue statically linked into this repo's `PanaFanControl.kext`; kernel headers used at build time) | master | APSL-2.0 | [acidanthera/MacKernelSDK](https://github.com/acidanthera/MacKernelSDK) | [licenses/acidanthera-MacKernelSDK.txt](licenses/acidanthera-MacKernelSDK.txt) |

## Elsewhere

| Component | Where | License | Source | License text |
|---|---|---|---|---|
| HeliPort 1.5.0 | `USB/P2_MACOS15/PostInstall/HeliPort.dmg` | BSD-3-Clause | [OpenIntelWireless/HeliPort@v1.5.0](https://github.com/OpenIntelWireless/HeliPort/tree/v1.5.0) | [licenses/OpenIntelWireless-HeliPort.txt](licenses/OpenIntelWireless-HeliPort.txt) |
| AirportItlwm 2.4.0 + itlwm 2.3.0 | `CF-SV9-WiFi-AirportItlwm-2.4.0-Sequoia.zip` (Releases) | GPL-2.0 | see the rows above | see the rows above |

## GPL source code

The GPL binaries are passed on unmodified. Their complete corresponding source is at the linked tag or commit. For the two Wi-Fi drivers, the release also attaches the source archives directly:

- `ForbiddenItlwm-v0.7.0-beta.2-source.zip`: source of ForbiddenItlwm and BTLEAdvFixup
- `laobamac-itlwm-7204c69-source.zip`: source of the AirportItlwm 2.4.0 Sequoia build

If a link stops working, open an issue in this repository and the source will be provided.

#!/bin/sh
# Build PanaFanControl.kext (and the fanctl command-line tool).   Needs Xcode (not only Command Line Tools).
#   sh src/PanaFanControl/build.sh            -> src/PanaFanControl/build/PanaFanControl.kext, build/fanctl
#   sh src/PanaFanControl/build.sh --install  -> also copy the kext into USB/P1_OPENCORE/EFI/OC/Kexts
# Kernel headers and libkmod.a come from acidanthera/MacKernelSDK (cloned into build/, not committed).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
cd "$HERE"
if [ -z "$DEVELOPER_DIR" ] && [ -d /Applications/Xcode.app ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
xcrun --find clang >/dev/null 2>&1 || { echo "需要 Xcode"; exit 1; }

B="$HERE/build"
SDK="$B/MacKernelSDK"
[ -d "$SDK/Headers" ] || git clone -q --depth 1 https://github.com/acidanthera/MacKernelSDK.git "$SDK"

K="$B/PanaFanControl.kext"
rm -rf "$K" "$B/obj"; mkdir -p "$K/Contents/MacOS" "$B/obj"
COMMON="-arch x86_64 -mkernel -fno-builtin -fno-common -nostdinc -mmacosx-version-min=10.15 -O2 -Wall
 -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT -I$SDK/Headers"
# shellcheck disable=SC2086
xcrun clang $COMMON -c kmod_info.c -o "$B/obj/kmod_info.o"
# shellcheck disable=SC2086
xcrun clang++ $COMMON -std=c++17 -fapple-kext -fno-rtti -fno-exceptions -c PanaFanControl.cpp -o "$B/obj/PanaFanControl.o"
xcrun clang++ -arch x86_64 -mkernel -nostdlib -mmacosx-version-min=10.15 -Xlinker -kext -Xlinker -export_dynamic \
    "$B/obj/kmod_info.o" "$B/obj/PanaFanControl.o" "$SDK/Library/x86_64/libkmod.a" -lkmodc++ -lcc_kext \
    -o "$K/Contents/MacOS/PanaFanControl"
cp Info.plist "$K/Contents/"
rm -rf "$B/obj"
nm "$K/Contents/MacOS/PanaFanControl" | grep -q ' _kmod_info' || { echo "缺少 _kmod_info"; exit 1; }

xcrun clang -O2 -Wall -framework IOKit -framework CoreFoundation -o "$B/fanctl" fanctl.c
echo "$K"
echo "$B/fanctl"

if [ "$1" = "--install" ]; then
    DST="$REPO/USB/P1_OPENCORE/EFI/OC/Kexts/PanaFanControl.kext"
    rm -rf "$DST"; cp -R "$K" "$DST"
    echo "-> $DST"
fi

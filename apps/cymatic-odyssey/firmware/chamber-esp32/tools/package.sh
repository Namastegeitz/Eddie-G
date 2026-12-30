#!/usr/bin/env bash
# Builds both boards and writes one flashable image per board (load at address 0x0) to dist/:
#   cymatic-light-chamber-esp32s3-<version>.bin   (ESP32-S3 DevKitC-1 and similar)
#   cymatic-light-chamber-esp32-<version>.bin     (classic ESP32 DevKit)
# Flash from Chrome on a computer with Espressif's web flasher, or: pio run -e esp32s3 -t upload
set -euo pipefail
cd "$(dirname "$0")/.."
VER=$(grep -o 'CLC_FW_VERSION=\\"[^\\]*' platformio.ini | head -1 | sed 's/.*"//')
ESPTOOL="$HOME/.platformio/packages/tool-esptoolpy/esptool.py"
BOOT_APP0="$HOME/.platformio/packages/framework-arduinoespressif32/tools/partitions/boot_app0.bin"
mkdir -p dist
pio run -e esp32s3 -e esp32dev
python3 "$ESPTOOL" --chip esp32s3 merge_bin -o "dist/cymatic-light-chamber-esp32s3-$VER.bin" --flash_mode dio --flash_size 8MB \
  0x0 .pio/build/esp32s3/bootloader.bin 0x8000 .pio/build/esp32s3/partitions.bin 0xe000 "$BOOT_APP0" 0x10000 .pio/build/esp32s3/firmware.bin
python3 "$ESPTOOL" --chip esp32 merge_bin -o "dist/cymatic-light-chamber-esp32-$VER.bin" --flash_mode dio --flash_size 4MB \
  0x1000 .pio/build/esp32dev/bootloader.bin 0x8000 .pio/build/esp32dev/partitions.bin 0xe000 "$BOOT_APP0" 0x10000 .pio/build/esp32dev/firmware.bin
( cd dist && sha256sum ./*.bin > SHA256SUMS.txt )
ls -la dist

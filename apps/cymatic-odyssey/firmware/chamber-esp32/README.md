# Chamber controller firmware (ESP32, PlatformIO)

Runs the chamber on its own: makes the drive tone, runs the LED ring, talks to the app over **USB serial** and **Bluetooth LE**, and enforces the same safety rules as the app's Safety Guardian (spec 3.2, 9.1, 9.4). Wiring, parts and flashing for builders: [docs/BUILD_GUIDE.md](../../docs/BUILD_GUIDE.md). Safety: [docs/HARDWARE_SAFETY.md](../../docs/HARDWARE_SAFETY.md).

## What it does

| | |
|---|---|
| Synth | 4 voices (sine, triangle, band-limited soft square), phase-continuous exponential glides, linear amplitude ramps, I2S stereo out at 44.1 kHz |
| Ceiling | hard output ceiling 0.8 of full scale with a tanh soft clip; lower ceiling below 20 Hz |
| Drive guard | two tones beating at 3-60 Hz (drive or water) → the weaker one at 10 % (`lab:true` allowed only when built with `CLC_ALLOW_LAB=1`) |
| Watchdog | no message for 3 s → drive and lights fade to idle over 2 s; silent until the next `drive` |
| LEDs | FastLED, SK6812 RGBW, at most 60 fps, per-LED flicker guard (≤3 transitions per second, ≤1 for saturated red, fades ≥333 ms), LED current budget (`LED_MAX_MA`) |
| Thermal | optional NTC thermistors: drive cut above 70 °C (amplifier) / 60 °C (transducer), 5 °C hysteresis |
| Transport | newline-delimited JSON v1 over USB serial (115200 baud) and BLE GATT (service `c1a10001-4a5e-4c1e-9b1d-6c7e0a1d0001`, write `…0002`, notify `…0003`, 180-byte chunks, name `LightChamber-XXXX`) |

Messages are defined in [packages/core-protocol](../../packages/core-protocol/src/index.ts). The app's TypeScript tests and this firmware's C++ tests both run the same cases from [vectors.json](../../packages/core-protocol/vectors.json), so the two sides can't drift apart.

## Layout

```
lib/chamber_core/   platform-independent core (protocol, flicker guard, drive guard, synth, lights, watchdog)
src/main.cpp        ESP32 glue: I2S audio task, FastLED, BLE, USB serial, thermistors
include/config.h    pins, LED count, LED current budget, thermistor constants
test/test_core/     Unity tests, run on the computer (env:native)
tools/package.sh    builds both boards and writes one flashable image per board to dist/
```

## Build, test, flash

Needs [PlatformIO Core](https://platformio.org) (free, open source; `pip install platformio`).

```bash
pio test -e native              # 11 tests: protocol vectors, flicker property test, drive guard, ceiling, glides, watchdog, thermal
pio run -e esp32s3              # ESP32-S3 DevKitC (default)
pio run -e esp32dev             # classic ESP32 DevKit
pio run -e esp32s3 -t upload    # build and flash over USB
bash tools/package.sh           # dist/cymatic-light-chamber-<board>-<version>.bin + SHA256SUMS.txt (flash at 0x0)
```

Images in `dist/` are complete (bootloader, partition table and app merged), so any flasher writes them at address `0x0`: Espressif's browser flasher (esptool-js) in Chrome or Edge, or `esptool.py --chip esp32s3 write_flash 0x0 <file>.bin`.

## Not in this version

- **Wi-Fi WebSocket transport** (spec 3.2). Not built yet: a website served over HTTPS can't open a plain `ws://` connection to a device on your network, so it needs either the native apps (P8) or a certificate scheme. USB and Bluetooth cover the app today.
- **WLED** as a lights-only alternative: the app can't drive WLED yet.
- **Signed OTA updates**: only after Eddie approves (spec 3.2). The classic ESP32 build uses a single large app partition for now, with no OTA slot.
- Not yet run on real hardware. Everything above is verified by the native tests and by compiling both board images; the app side is verified against a simulated chamber that mirrors this firmware.

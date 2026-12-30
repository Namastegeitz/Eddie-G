# Build guide: the smart chamber (reference build v1)

A dark bowl of water sits on a small vibration driver. An LED ring above it lights the surface at a low angle, so every ripple throws bright reflections. An ESP32 controller makes the drive tone itself, runs the LED ring, and talks to the app over USB or Bluetooth. The app and the controller each enforce the same safety rules, so a crashed phone or a dropped connection can't leave the chamber running.

**Read [HARDWARE_SAFETY.md](HARDWARE_SAFETY.md) first.** It has the power, water and heat rules and the checklist to tick before first power-on.

> Prices are **estimates** (late 2026, US retail) for budgeting only. Every part is listed by class in [BOM.csv](BOM.csv), with an example spec and a "verify current quote" column. Buy any part that matches the spec.

| | |
|---|---|
| Size | about 25-30 cm across, 15-20 cm tall (depends on your bowl) |
| Drive | 5-1440 Hz (most patterns live at 20-120 Hz), up to 4 tones, sine / triangle / soft square |
| Light | SK6812 RGBW ring, 60 frames per second, flicker-guarded |
| Control | the app's **Chamber** page over USB (Web Serial) or Bluetooth LE; or the app's drive audio through a USB audio adapter |
| Power | 24 V DC from a listed adapter on a GFCI / RCD outlet |
| Parts cost | about $135-345 (estimate; see BOM.csv) |

## 1. How it fits together

```
                 LED ring (SK6812 RGBW), 15-30 deg above the water
                 .-o--o--o--o--o--o--o-.
                /                       \
               |   ~~~~~ water ~~~~~     |   <- dark bowl, 15-25 cm, water 5-20 mm deep
                \_______________________/
                      [ transducer ]          <- bonded or clamped to the bowl base
          =========== printed base with splash skirt ===========
          | DRY ZONE (raised, above the water line, vented)     |
          |  ESP32-S3 -> I2S DAC -> class-D amp -> transducer   |
          |  24 V in -> fuse -> amp + 5 V buck -> ESP32, ring   |
          =======================================================
                 ^ drip loop on every cable
     24 V listed adapter, plugged into a GFCI / RCD outlet, outside the splash zone
```

There are two ways to make the drive sound:

| Path | Signal chain | When to use it |
|---|---|---|
| **Standalone** (recommended) | app → USB/Bluetooth message → ESP32 synth → I2S DAC → amplifier → transducer | The chamber makes its own tone, so the firmware's ceiling, ramps and watchdog protect the transducer even if the phone dies. |
| **Desktop / USB audio** | app's Tone Studio → **Drive bus device** (a USB audio adapter) → amplifier → transducer | You want the full Tone Studio sound on the transducer. The app's own guard and limiter apply; the firmware watchdog does not (it never sees that audio). Use the Chamber connection for the lights at the same time. |

## 2. Parts

See [BOM.csv](BOM.csv). The essentials:

- **Bowl:** shallow, dark interior (black glass, glazed ceramic or anodised metal), 15-25 cm across. Water depth 5-20 mm; write the depth down, the app's Bowl Profile will ask for it.
- **Driver:** a tactile transducer (bass shaker / exciter) coupled to the bowl base. Or a 3-4 inch woofer under a sealed membrane cup. Bass shakers fade out above about 200 Hz; to use the top of the drive range (up to 1440 Hz), pick a full-range exciter or a small woofer.
- **Amplifier:** a TPA3116D2-class stereo class-D board on 24 V.
- **I2S DAC:** a PCM5102A-class breakout (standalone path), or a USB audio adapter (desktop path).
- **Controller:** an ESP32-S3 board built on a **pre-certified radio module** (for example an ESP32-S3-WROOM-1 DevKitC). A classic ESP32 DevKit also works.
- **Light:** an SK6812 RGBW ring or strip.
- **Power:** 24 V 3-5 A listed adapter, fuse, DC jack, and a 24 → 5 V buck converter (3 A or more).

## 3. Wiring

Everything shares one ground. Wire with the power unplugged.

```
 24 V adapter --(+)--[ 5 A fuse ]--+------------------> amplifier V+
                                   |
                                   +--> buck 24->5 V --+--> ESP32 5V (or VBUS)
                                                       +--> LED ring 5V  (1000 uF cap across 5V/GND at the ring)
 24 V adapter --(-)----------------+-- common GND -----+--> amplifier GND, buck GND, ESP32 GND, DAC GND, ring GND

 ESP32 GPIO (see table) --> I2S DAC: BCK, LRCK, DIN.   DAC SCK -> GND.   DAC VIN -> 3V3
 I2S DAC line out L/R ----> amplifier input L/R
 amplifier out (L or both) -> transducer(s)
 ESP32 LED pin --[ 74AHCT125, powered at 5 V ]--[ 330 ohm ]--> ring DIN
 (optional) 3V3 --[ 10 k ]--+-- NTC pin --[ NTC 10 k ]-- GND      (one per thermistor)
```

| Signal | ESP32-S3 DevKitC | Classic ESP32 DevKit |
|---|---|---|
| I2S BCK (bit clock) | GPIO 4 | GPIO 26 |
| I2S LRCK (word select) | GPIO 5 | GPIO 25 |
| I2S DIN (data out) | GPIO 6 | GPIO 22 |
| LED ring data | GPIO 16 | GPIO 16 |
| Thermistor, amplifier heatsink | GPIO 1 | not used |
| Thermistor, transducer | GPIO 2 | not used |

Change the pins, the LED count (`LED_COUNT`, default 24) and the LED current budget (`LED_MAX_MA`, default 2000 mA) in [firmware/chamber-esp32/include/config.h](../firmware/chamber-esp32/include/config.h) and rebuild if your wiring differs.

Notes:

- The firmware sends the same signal to both DAC channels. One transducer on one amplifier channel is enough; two transducers can go one per channel.
- The level shifter is cheap insurance: SK6812 LEDs on 5 V often misread 3.3 V data, which shows up as random flashes.
- No thermistors? Leave those pins unconnected. The firmware reads an open input as "no sensor".

## 4. Mechanical build

1. **Base.** Print the base and splash skirt in **PETG or ASA** (not PLA: it softens at 55-60 °C near warm LEDs and amplifiers). The electronics compartment is raised and walled off from the wet zone.
2. **Driver.** Bond the transducer to the centre of the bowl base with its adhesive pad, or clamp it with a printed cradle. Tape or coat its terminals.
3. **Bowl.** Seat the bowl on 3-4 rubber or Sorbothane feet so table vibration stays out, and level it with a bubble level.
4. **LED ring.** Mount it on printed posts so it sits **15-30° above the water surface** as seen from the bowl centre (for a 20 cm bowl, roughly 3-6 cm above the rim and slightly outside it). That angle gives the strongest reflections.
5. **Cables.** Strain relief at every entry, and a **drip loop** before each one.
6. **Optional:** a top spotlight through printed gobos, and an overhead phone mount for the camera features (P5).

## 5. Flash the firmware

The firmware is in [firmware/chamber-esp32](../firmware/chamber-esp32). Ready-made images are on the app's **Build** page (one file per board, flashed at address **0x0**):

- `cymatic-light-chamber-esp32s3-1.0.0.bin` for ESP32-S3 boards
- `cymatic-light-chamber-esp32-1.0.0.bin` for classic ESP32 boards
- `SHA256SUMS.txt` to check the download

Three ways to flash, easiest first:

1. **In Chrome or Edge on a computer:** open Espressif's browser flasher (esptool-js, on espressif.github.io), connect the board by USB, add the `.bin` file at address `0x0`, and press Program. If it won't connect, hold the board's BOOT button while you press RESET, then try again.
2. **With esptool** (Python): `esptool.py --chip esp32s3 write_flash 0x0 cymatic-light-chamber-esp32s3-1.0.0.bin` (use `--chip esp32` and the other file for a classic board).
3. **From source with PlatformIO:** `cd firmware/chamber-esp32 && pio run -e esp32s3 -t upload` (or `-e esp32dev`). Run the firmware's own tests with `pio test -e native`.

On an ESP32-S3 DevKitC, plug into the port marked **USB** (the board's native USB), not the one marked UART.

## 6. Connect from the app

Open the app, go to **Home → Your chamber** (or the address `#/chamber`).

| Where | USB cable | Bluetooth |
|---|---|---|
| Chrome or Edge on a computer | yes | yes |
| Chrome on Android (the website) | depends on the Chrome version (the button only shows if it works) | yes |
| The installed Android app | not yet | not yet (needs a native Bluetooth plugin, planned) |
| iPhone / iPad | no (Apple's browsers can't reach USB or Bluetooth devices) | no |

The chamber appears as **LightChamber-XXXX** in the Bluetooth list. Once connected the page shows the board, the firmware version and the chamber's **own limits**, then a status line that updates every 2 seconds.

No hardware yet? Press **Simulated chamber**. It runs the same rules as the firmware inside the app, so you can try everything first.

## 7. First power-on and calibration

1. Tick every line of the checklist in [HARDWARE_SAFETY.md](HARDWARE_SAFETY.md#8-builder-safety-checklist-tick-every-line-before-first-power-on).
2. Fill the bowl to 5-10 mm. Turn the amplifier gain to minimum.
3. Connect, set **Drive test** to 40 Hz at 10 %, press **Play**.
4. Raise the amplifier gain slowly until a pattern appears. Then raise the app level until the first droplets jump: that's the **splash point**. Back the amplifier gain off so the app's top level (60 %) stays below it.
5. Try the LED ring: **Palette**, then **Pattern-sync** with the symmetry you see on the water.
6. **Watchdog test:** tick "Watchdog test: pause the heartbeat". Within about 3 seconds the chamber fades sound and lights out over 2 seconds by itself. Untick it; the chamber stays quiet until you press Play.
7. Press **FADE ALL** (top right): the chamber fades out in 2 seconds.

### The high range (200-1440 Hz)

The drive goes up to 1440 Hz. Up there the water answers at half the drive frequency with **very fine ripples**: about 3.6 mm at 200 Hz, 2.3 mm at 400 Hz, 1.4 mm at 800 Hz and about **1 mm at 1440 Hz** (5 mm of water, 20 °C; **Estimated** from the dispersion relation). Expect:

- much more shake before a pattern appears (the onset rises steeply with frequency);
- a pattern that needs a close camera or a magnifier to see; projected caustics become a fine shimmer;
- a **clearly audible tone**: start at a low level and raise it slowly;
- a bass shaker that barely moves at all: use a full-range exciter or a small woofer for this range.

## 8. What the controller enforces on its own

The firmware doesn't trust the app. It applies the same rules as the app's Safety Guardian:

- drive range 5-1440 Hz; hard output ceiling (80 % of full scale), soft-clipped, and a lower ceiling below 20 Hz;
- glides and ramps on every change, never a jump; stop fades of at least 2 s;
- two tones beating at 3-60 Hz: the weaker is turned down to 10 %;
- watchdog: 3 s without any message → fade to idle over 2 s;
- LEDs: at most 3 transitions per second per LED (1 for saturated red), fades of at least 333 ms, 60 fps, and an LED current budget;
- optional thermal cut: amplifier 70 °C, transducer 60 °C, with 5 °C hysteresis;
- refuses unknown modes (there is no strobe mode) and clamps every number to its range.

The message format is documented in [packages/core-protocol](../packages/core-protocol/src/index.ts); the app and the firmware are tested against the same file of example messages ([vectors.json](../packages/core-protocol/vectors.json)).

## 9. Other builds

- **The projector chamber** in [BUILD_SPECS.md](BUILD_SPECS.md) (LED below, lens and mirror above) can use the same controller: feed the DAC output into its amplifier, and use the LED ring as its colour light.
- **WLED** (free LED firmware) works as a lights-only alternative on a second ESP32. The app doesn't control WLED yet; that is planned.

## 10. Troubleshooting

| Symptom | Fix |
|---|---|
| The app can't find the chamber over Bluetooth | Use Chrome (not an iPhone). Make sure no other phone is connected to it. Power-cycle the chamber. |
| USB connects but nothing answers | You may be on the S3's UART port: use the port marked USB. Or reflash. |
| "The chamber didn't answer" | Wrong firmware or baud rate: reflash the image for your board. |
| LEDs flash randomly or show wrong colours | Add the level shifter and the 330 ohm resistor; check the common ground; set `LED_COUNT`. |
| LEDs are dimmer than expected | The 2 A LED budget is dimming them. Raise `LED_MAX_MA` only if your 5 V converter can supply it. |
| Sound stops by itself after a few seconds | That's the watchdog: the app stopped sending (phone locked, tab in the background). Keep the Chamber page open and the screen on. |
| Hum or buzz | Ground loop: power the ESP32 from the buck converter, not from a computer USB port, once flashed. |
| Second tone very quiet | The flicker guard: those two tones beat in the 3-60 Hz band. |
| Water splashes | The amplifier gain is too high: redo step 4 of the calibration. |

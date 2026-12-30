# Hardware safety: the smart chamber

Read this before you wire, fill or switch on a chamber. It covers the reference build in [BUILD_GUIDE.md](BUILD_GUIDE.md) (bowl, transducer, amplifier, LED ring and ESP32 controller). The general rules in [SAFETY.md](SAFETY.md) still apply, including keeping any Tesla coil away from the water.

> **Disclaimer.** These are build notes for a do-it-yourself project, not a certified product. You build and use it at your own risk. Nothing here is electrical, legal or medical advice. If you aren't comfortable with low-voltage wiring, ask someone who is.

## 1. Power: low voltage only, from outside the splash zone

| Rule | Why |
|---|---|
| **Only low-voltage DC (24 V or less) inside the chamber.** No mains wiring in the enclosure, ever. | Water plus mains voltage can kill. 24 V DC can't push a dangerous current through dry skin. |
| Use a **listed or certified external power supply** (UL or ETL in the US, CE/UKCA in Europe). | A cheap unlisted adapter is the most common cause of fires and shocks in hobby builds. |
| Plug the adapter into a **GFCI outlet (US) or an RCD-protected socket (EU/UK)**. Keep the adapter itself outside the splash zone. | If water ever reaches the mains side, the outlet cuts the power in milliseconds. |
| **Fuse the DC line** close to the input jack (5 A blade or glass fuse for a 24 V 5 A supply). | A shorted amplifier or a pinched wire then blows a fuse instead of melting cables. |
| Add **strain relief** to every cable where it enters the enclosure, and a **drip loop** (a downward U-bend) before every entry point. | A tug can't pull a wire loose, and water running along a cable drips off at the bottom of the loop instead of following it inside. |
| Unplug before you fill, empty, top up or clean the bowl. | |

## 2. Keep the wet zone and the dry zone apart

- The **electronics compartment** (amplifier, DAC, ESP32, buck converter, fuse) sits **above the water line** or is sealed. Never directly under the bowl.
- A **splash skirt** on the base catches spills and sends them away from the electronics.
- The transducer under the bowl is in the wet zone's shadow: tape or conformal-coat its terminals and keep the bowl's outside dry.
- Route the LED ring cable up and away from the bowl, with a drip loop.
- Wipe up any spill before you switch back on.

## 3. Liquids

- **Water**, ideally distilled. A little **glycerin** raises viscosity (calmer, crisper patterns), and a non-toxic food dye adds contrast.
- **Never mercury**, gallium, or any other toxic or reactive metal, even though a "liquid mirror" is tempting. Mercury vapour is poisonous, and spills are a hazardous-materials job.
- No flammable liquids (alcohol, oils near warm LEDs).

## 4. Drive level: below the splash point, ramps only

- **Find the splash point once**, during your first calibration: start at the lowest level, raise it slowly, and note the level where droplets first jump off the surface. Set the amplifier's gain knob so that the app's highest level (60 % in the Chamber page) stays **below** that point.
- The firmware has a **hard amplitude ceiling** (80 % of full scale, set in `clc_limits.h`) and soft-clips everything above it. The app adds its own −1 dBFS ceiling and a −18 dBFS default.
- **Ramps only, no instant jumps.** Every level change glides over at least 20 ms; drive starts over 800 ms by default; stop fades over at least 2 s.
- Below 20 Hz the firmware lowers the maximum level in proportion (big, slow strokes splash more easily).
- **Above about 200 Hz the drive is clearly audible** (the range goes up to 1440 Hz). Start at a low level, raise it slowly, and keep long sessions at a comfortable listening level. The app's −18 dBFS default and −1 dBFS ceiling apply, but your amplifier's gain sets the real loudness.
- Two tones that beat at 3–60 Hz would make the light on the water flicker in the seizure-risk band. Both the app and the firmware turn the weaker tone down to 10 %.

## 5. What the controller does if something goes wrong

| Event | What happens |
|---|---|
| The app crashes, the phone sleeps, or Bluetooth/USB drops | No message for **3 s** → the chamber fades drive and lights to idle over **2 s**, then stays silent until you press Play again. |
| FADE ALL in the app | The app sends `stop` with a 2 s fade. |
| Amplifier heatsink above **70 °C** or transducer above **60 °C** (optional NTC thermistors) | Drive is cut with a fade and stays off until it cools **5 °C** below the limit. |
| A message asks for a strobe, an unknown mode or out-of-range values | The chamber refuses it (`bad_mode`) or clamps it to the safe range. There is **no strobe mode** in the app or the firmware. |
| LED changes | The firmware runs its own flicker guard: at most 3 transitions per second per LED (1 per second for saturated red), fades of at least 333 ms, at most 60 frames per second. |

These are defence in depth. They don't replace a GFCI outlet, a fuse or common sense.

## 6. Light

- Steady light only. No strobe or photic-entrainment mode exists, by design.
- People with epilepsy or light sensitivity should check with their clinician first.
- Don't stare into a bright LED ring from close range. Point it at the water at 15–30°, not at eyes.

## 7. Heat and printed parts

- **PLA softens at about 55–60 °C.** Use **PETG or ASA** for every printed part near the LED ring, the amplifier heatsink or the buck converter.
- Leave air gaps and vents around the amplifier. A TPA3116-class board gets warm under steady low-frequency drive.

## 8. Builder safety checklist (tick every line before first power-on)

- [ ] Power adapter is listed (UL/ETL/CE/UKCA), 24 V or less, and sits outside the splash zone.
- [ ] Outlet is GFCI (US) or RCD-protected (EU/UK). Pressed its TEST button: it tripped.
- [ ] DC line fused near the input jack.
- [ ] Every cable has strain relief and a drip loop.
- [ ] Electronics compartment above the water line or sealed; none of it under the bowl.
- [ ] Transducer terminals taped or coated; bowl outside dry.
- [ ] Splash skirt fitted.
- [ ] Liquid is water (with optional glycerin and non-toxic dye). No metals, no flammables.
- [ ] Printed parts near warm parts are PETG or ASA.
- [ ] Amplifier gain at minimum for the first power-on.
- [ ] Splash point found and the gain set below it.
- [ ] Watchdog tested: on the Chamber page, tick "Watchdog test", and the chamber fades out within about 5 s.
- [ ] FADE ALL tested: the chamber fades to silence in 2 s.

## 9. Before any assembled unit is sold

A blueprint or kit you sell to other builders comes with this checklist and the disclaimer above. **Selling assembled units is a different matter** and needs a proper review first:

- **United States:** an electrical safety review through an NRTL listing path (UL or ETL), or at minimum listed power supplies and a documented hazard review; **FCC Part 15** for the radio, which the ESP32-S3 on a **pre-certified radio module** makes much simpler (the module's FCC ID goes on the label).
- **European Union:** **CE** marking under the Low Voltage Directive (LVD), EMC Directive, Radio Equipment Directive (RED) and RoHS. The UK has the equivalent UKCA route.
- Keep the test reports, the bill of materials and the risk assessment on file.

Ask a compliance lab for a quote before you plan prices. This document doesn't make a product compliant.

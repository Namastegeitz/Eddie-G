#pragma once
// Pins and hardware options. Change these to match your wiring (docs/BUILD_GUIDE.md).
#if defined(CONFIG_IDF_TARGET_ESP32S3)
#define I2S_BCK 4      // to the I2S DAC (e.g. PCM5102A BCK) feeding the class-D amp
#define I2S_WS 5       // LRCK
#define I2S_DOUT 6     // DIN
#define LED_PIN 16     // SK6812 RGBW ring data (through a 330 ohm resistor)
#define NTC_AMP_PIN 1  // optional thermistor on the amp heatsink (-1 = none)
#define NTC_TRANSDUCER_PIN 2
#else
#define I2S_BCK 26
#define I2S_WS 25
#define I2S_DOUT 22
#define LED_PIN 16
#define NTC_AMP_PIN -1
#define NTC_TRANSDUCER_PIN -1
#endif
#define LED_COUNT 24     // LEDs on the ring (or the strip cut to the bowl's circumference)
#define LED_MAX_MA 2000  // current budget for the LEDs at 5 V; FastLED dims the whole ring to stay under it
#define SAMPLE_RATE 44100
// NTC: 10 kΩ at 25 °C, beta 3950, in a divider with a 10 kΩ resistor to 3.3 V
#define NTC_R0 10000.0f
#define NTC_BETA 3950.0f
#define NTC_RFIXED 10000.0f

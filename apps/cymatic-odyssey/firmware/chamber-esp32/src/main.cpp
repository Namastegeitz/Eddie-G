// Cymatic Light Chamber controller (spec 3.2). The platform-independent core lives in lib/chamber_core;
// this file wires it to the ESP32: I2S audio out, the SK6812 RGBW ring (FastLED), USB serial and BLE GATT.
#include <Arduino.h>
#include <BLE2902.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <FastLED.h>
#include <driver/i2s.h>
#include <deque>
#include <string>
#include "chamber.h"
#include "config.h"

using namespace clc;

static const char* SERVICE_UUID = "c1a10001-4a5e-4c1e-9b1d-6c7e0a1d0001";
static const char* RX_UUID = "c1a10002-4a5e-4c1e-9b1d-6c7e0a1d0001";
static const char* TX_UUID = "c1a10003-4a5e-4c1e-9b1d-6c7e0a1d0001";
static const size_t BLE_CHUNK = 180;

static Chamber chamber(SAMPLE_RATE, LED_COUNT);
static SemaphoreHandle_t chamberLock;  // the audio task, the LED loop and the message handler share the chamber
static CRGB leds[LED_COUNT];

static BLECharacteristic* txChar = nullptr;
static bool bleConnected = false;
static std::string bleIn;
static std::deque<std::string> bleLines;
static portMUX_TYPE bleMux = portMUX_INITIALIZER_UNLOCKED;
static std::string serialIn;

// ---------- audio: render the drive synth into the I2S DAC (same signal on both channels)
static void audioTask(void*) {
  const int N = 256;
  static float f[N];
  static int16_t pcm[N * 2];
  for (;;) {
    xSemaphoreTake(chamberLock, portMAX_DELAY);
    chamber.renderAudio(f, N);
    xSemaphoreGive(chamberLock);
    for (int i = 0; i < N; i++) {
      const int16_t s = int16_t(f[i] * 32767.f);  // the core already keeps |f| below the ceiling
      pcm[2 * i] = s;
      pcm[2 * i + 1] = s;
    }
    size_t written = 0;
    i2s_write(I2S_NUM_0, pcm, sizeof pcm, &written, portMAX_DELAY);
  }
}

static void setupI2S() {
  i2s_config_t cfg = {};
  cfg.mode = i2s_mode_t(I2S_MODE_MASTER | I2S_MODE_TX);
  cfg.sample_rate = SAMPLE_RATE;
  cfg.bits_per_sample = I2S_BITS_PER_SAMPLE_16BIT;
  cfg.channel_format = I2S_CHANNEL_FMT_RIGHT_LEFT;
  cfg.communication_format = I2S_COMM_FORMAT_STAND_I2S;
  cfg.dma_buf_count = 6;
  cfg.dma_buf_len = 256;
  cfg.tx_desc_auto_clear = true;
  i2s_pin_config_t pins = {};
  pins.mck_io_num = I2S_PIN_NO_CHANGE;
  pins.bck_io_num = I2S_BCK;
  pins.ws_io_num = I2S_WS;
  pins.data_out_num = I2S_DOUT;
  pins.data_in_num = I2S_PIN_NO_CHANGE;
  i2s_driver_install(I2S_NUM_0, &cfg, 0, nullptr);
  i2s_set_pin(I2S_NUM_0, &pins);
}

// ---------- BLE GATT: the app writes lines to RX, the chamber notifies on TX
class ServerCb : public BLEServerCallbacks {
  void onConnect(BLEServer*) override { bleConnected = true; }
  void onDisconnect(BLEServer* s) override {
    bleConnected = false;
    s->getAdvertising()->start();  // let the app reconnect; the watchdog handles the silence meanwhile
  }
};
class RxCb : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* c) override {
    std::string v = c->getValue();
    portENTER_CRITICAL(&bleMux);
    bleIn += v;
    size_t i;
    while ((i = bleIn.find('\n')) != std::string::npos) {
      bleLines.push_back(bleIn.substr(0, i));
      bleIn.erase(0, i + 1);
    }
    if (bleIn.size() > 4096) bleIn.clear();
    portEXIT_CRITICAL(&bleMux);
  }
};

static void bleSend(const std::string& text) {
  if (!bleConnected || !txChar || text.empty()) return;
  for (size_t i = 0; i < text.size(); i += BLE_CHUNK) {
    txChar->setValue((uint8_t*)text.data() + i, std::min(BLE_CHUNK, text.size() - i));
    txChar->notify();
    delay(4);
  }
}

static void setupBLE() {
  char name[32];
  const uint64_t mac = ESP.getEfuseMac();
  snprintf(name, sizeof name, "LightChamber-%04X", unsigned(mac >> 32) & 0xFFFF);
  BLEDevice::init(name);
  BLEDevice::setMTU(247);
  BLEServer* server = BLEDevice::createServer();
  server->setCallbacks(new ServerCb());
  BLEService* svc = server->createService(SERVICE_UUID);
  BLECharacteristic* rx = svc->createCharacteristic(RX_UUID, BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  rx->setCallbacks(new RxCb());
  txChar = svc->createCharacteristic(TX_UUID, BLECharacteristic::PROPERTY_NOTIFY);
  txChar->addDescriptor(new BLE2902());
  svc->start();
  BLEAdvertising* adv = BLEDevice::getAdvertising();
  adv->addServiceUUID(SERVICE_UUID);
  adv->setScanResponse(true);
  BLEDevice::startAdvertising();
}

// ---------- optional NTC thermistors (spec 3.2 thermal cut)
static float readNtc(int pin) {
  if (pin < 0) return NAN;
  const float mv = analogReadMilliVolts(pin);
  if (mv < 30 || mv > 3270) return NAN;  // open or shorted: treat as "no sensor"
  const float r = NTC_RFIXED * mv / (3300.f - mv);
  return 1.f / (1.f / 298.15f + logf(r / NTC_R0) / NTC_BETA) - 273.15f;
}

static void handle(const std::string& text, bool fromBle) {
  std::string reply;
  xSemaphoreTake(chamberLock, portMAX_DELAY);
  chamber.handleLine(text.c_str(), millis(), reply);
  xSemaphoreGive(chamberLock);
  if (fromBle) bleSend(reply);
  else Serial.print(reply.c_str());
}

void setup() {
  Serial.begin(115200);
  chamberLock = xSemaphoreCreateMutex();
  FastLED.addLeds<WS2812, LED_PIN, GRB>(leds, LED_COUNT).setRgbw(RgbwDefault());
  FastLED.setMaxRefreshRate(LED_FPS);
  FastLED.setMaxPowerInVoltsAndMilliamps(5, LED_MAX_MA);  // protects the 5 V converter; scales smoothly with content
  FastLED.clear(true);
  setupI2S();
  xTaskCreatePinnedToCore(audioTask, "audio", 4096, nullptr, configMAX_PRIORITIES - 2, nullptr, 0);
  setupBLE();
  Serial.println("{\"v\":1,\"type\":\"event\",\"kind\":\"guard\",\"detail\":\"chamber ready: send {\\\"v\\\":1,\\\"type\\\":\\\"hello\\\"}\"}");
}

void loop() {
  // USB serial lines
  while (Serial.available()) {
    const char c = char(Serial.read());
    if (c == '\n') { if (!serialIn.empty()) handle(serialIn, false); serialIn.clear(); }
    else if (c != '\r' && serialIn.size() < 4096) serialIn += c;
  }
  // BLE lines
  for (;;) {
    std::string line;
    portENTER_CRITICAL(&bleMux);
    const bool has = !bleLines.empty();
    if (has) { line = bleLines.front(); bleLines.pop_front(); }
    portEXIT_CRITICAL(&bleMux);
    if (!has) break;
    handle(line, true);
  }
  // watchdog, thermal, LEDs (FastLED caps the rate at LED_FPS)
  static uint32_t lastTemp = 0, lastLed = 0;
  const uint32_t now = millis();
  if (now - lastTemp > 500) {
    lastTemp = now;
    const float a = readNtc(NTC_AMP_PIN), t = readNtc(NTC_TRANSDUCER_PIN);
    xSemaphoreTake(chamberLock, portMAX_DELAY);
    chamber.setTemps(a, t);
    xSemaphoreGive(chamberLock);
  }
  std::string events;
  xSemaphoreTake(chamberLock, portMAX_DELAY);
  chamber.tick(now, events);
  const clc::RGB* px = nullptr;
  if (now - lastLed >= 1000 / LED_FPS) {
    lastLed = now;
    px = chamber.lightFrame(now);
    for (int i = 0; i < LED_COUNT; i++) leds[i] = CRGB(uint8_t(px[i].r * 255.f), uint8_t(px[i].g * 255.f), uint8_t(px[i].b * 255.f));
  }
  xSemaphoreGive(chamberLock);
  if (px) FastLED.show();
  if (!events.empty()) { Serial.print(events.c_str()); bleSend(events); }
  delay(1);
}

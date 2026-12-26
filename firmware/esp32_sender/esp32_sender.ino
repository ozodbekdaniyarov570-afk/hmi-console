/*
 * ESP32 Sender/Bridge: Telefon Hotspot (UDP) -> NRF24L01
 * Kutubxona: "RF24" by TMRh20 (Library Manager). Board: ESP32 Dev Module.
 *
 * NRF24L01: VCC=3V3 (YL-105 adapter bilan: VCC=5V/VIN) +10..100uF, GND, CE=4, CSN=5,
 *           SCK=18, MOSI=23, MISO=19
 */
#include <WiFi.h>
#include <WiFiUdp.h>
#include <SPI.h>
#include <RF24.h>

// ====== SOZLAMALAR ======
#define CHANNEL_ID 1                       // 1-qurilma: 1, 2-qurilma: 2
const char* WIFI_SSID = "HMI_NET";         // telefon hotspot nomi
const char* WIFI_PASS = "hmi12345678";     // telefon hotspot paroli
const uint16_t HB_PORT = 4210;             // ilovadagi port bilan bir xil
const uint16_t CMD_PORT = 4211;
// ========================

const uint8_t PIN_CE = 4, PIN_CSN = 5;
const uint8_t RF_ADDR[2][6] = {"HMI01", "HMI02"};  // har kanalga alohida pipe
const uint8_t RF_CH[2] = {80, 82};                 // 2480 / 2482 MHz

// Radio paketi 4 bayt: yuqori 6 bit - belgi, pastki 26 bit - LED maskasi
const uint32_t RF_MAGIC = 0xA8000000UL;
const uint32_t RF_MAGIC_BITS = 0xFC000000UL;

RF24 radio(PIN_CE, PIN_CSN);
WiFiUDP udp;
char deviceId[8];

uint32_t lastMask = 0;
bool synced = false;      // ilovadan kamida bitta buyruq keldimi
int rfState = -1;         // -1 noma'lum, 0 xato, 1 OK
bool radioReady = false;
uint32_t tHeartbeat = 0, tRepeat = 0, tReconnect = 0, tRadio = 0;
bool udpOpen = false;
uint32_t cmdCount = 0, tStatus = 0;

bool initRadio() {
  if (!radio.begin() || !radio.isChipConnected()) return false;
  radio.setChannel(RF_CH[CHANNEL_ID - 1]);
  radio.setDataRate(RF24_250KBPS);   // klon modul ishlamasa: RF24_1MBPS (ikkala tomonda)
  radio.setPALevel(RF24_PA_LOW);     // masofa uchun RF24_PA_HIGH (quvvat barqaror bo'lsin)
  radio.setRetries(5, 15);
  radio.setPayloadSize(sizeof(uint32_t));
  radio.openWritingPipe(RF_ADDR[CHANNEL_ID - 1]);
  radio.stopListening();
  return true;
}

bool initRadio();

bool rfSend() {
  if (!radioReady) return false;
  uint32_t p = RF_MAGIC | lastMask;
  bool sent = radio.write(&p, sizeof(p));
  // ketma-ket xato bo'lsa (quvvat tebranishi) radioni qayta sozlaymiz
  static uint8_t fails = 0;
  if (sent) fails = 0;
  else if (++fails >= 5) {
    fails = 0;
    radioReady = initRadio();
  }
  return sent;
}

// {"key":123} ko'rinishidagi musbat sonni o'qiydi
bool jsonU32(const char* json, const char* key, uint32_t& out) {
  char pattern[16];
  snprintf(pattern, sizeof(pattern), "\"%s\":", key);
  const char* p = strstr(json, pattern);
  if (!p) return false;
  p += strlen(pattern);
  while (*p == ' ') p++;
  if (*p < '0' || *p > '9') return false;
  out = strtoul(p, nullptr, 10);
  return true;
}

void sendUdp(IPAddress ip, uint16_t port, const char* text) {
  udp.beginPacket(ip, port);
  udp.write(reinterpret_cast<const uint8_t*>(text), strlen(text));
  udp.endPacket();
}

void sendHeartbeat() {
  char msg[160];
  snprintf(msg, sizeof(msg),
           "{\"t\":\"hb\",\"id\":\"%s\",\"ip\":\"%s\",\"ch\":%d,\"port\":%u,\"syn\":%d,\"rf\":%d}",
           deviceId, WiFi.localIP().toString().c_str(), CHANNEL_ID,
           (unsigned)CMD_PORT, synced ? 1 : 0, rfState);
  IPAddress ip = WiFi.localIP(), mask = WiFi.subnetMask(), bc;
  for (int i = 0; i < 4; i++) bc[i] = ip[i] | (uint8_t)~mask[i];
  sendUdp(bc, HB_PORT, msg);                 // broadcast
  sendUdp(WiFi.gatewayIP(), HB_PORT, msg);   // telefonning o'ziga ham (ishonchlilik)
}

void handleCommand() {
  int size = udp.parsePacket();
  if (size <= 0) return;
  char buf[160];
  int n = udp.read(buf, sizeof(buf) - 1);
  if (n <= 0) return;
  buf[n] = '\0';

  uint32_t ch, seq, mask;
  if (!strstr(buf, "\"cmd\"")) return;
  if (!jsonU32(buf, "ch", ch) || !jsonU32(buf, "seq", seq) || !jsonU32(buf, "mask", mask)) return;
  if (ch != CHANNEL_ID) return;

  lastMask = mask & 0x03FFFFFFUL;
  synced = true;
  cmdCount++;
  rfState = rfSend() ? 1 : 0;
  tRepeat = millis();

  char ack[96];
  snprintf(ack, sizeof(ack), "{\"t\":\"ack\",\"id\":\"%s\",\"ch\":%d,\"seq\":%lu,\"ok\":%d}",
           deviceId, CHANNEL_ID, (unsigned long)seq, rfState);
  sendUdp(udp.remoteIP(), udp.remotePort(), ack);
  Serial.printf("seq=%lu mask=0x%07lX rf=%d\n", (unsigned long)seq, (unsigned long)lastMask, rfState);
}

void setup() {
  Serial.begin(115200);
  delay(1000);            // NRF quvvati barqarorlashsin
  snprintf(deviceId, sizeof(deviceId), "ESP_%d", CHANNEL_ID);
  radioReady = initRadio();
  Serial.println(radioReady ? "NRF24 OK" : "NRF24 TOPILMADI (ulanish/quvvatni tekshiring)");
  WiFi.mode(WIFI_STA);
  WiFi.setSleep(false);   // UDP kechikishini kamaytiradi
  WiFi.setTxPower(WIFI_POWER_11dBm);  // kamroq tok, NRF ga kamroq xalaqit
  WiFi.begin(WIFI_SSID, WIFI_PASS);
}

void loop() {
  uint32_t now = millis();

  if (now - tStatus >= 2000) {
    tStatus = now;
    Serial.printf("[SENDER] NRF=%s WIFI=%s telefondan_buyruq=%lu mask=0x%07lX receiver=%s\n",
                  radioReady ? "OK" : "YOQ", WiFi.status() == WL_CONNECTED ? "OK" : "YOQ",
                  (unsigned long)cmdCount, (unsigned long)lastMask,
                  rfState == 1 ? "JAVOB BERDI" : rfState == 0 ? "JAVOB YOQ" : "?");
  }

  if (!radioReady && now - tRadio > 2000) {
    tRadio = now;
    radioReady = initRadio();
  }

  // RF orqali oxirgi maskani takrorlash (receiver o'chib yonsa tiklanadi)
  if (synced && now - tRepeat >= 1000) {
    tRepeat = now;
    rfState = rfSend() ? 1 : 0;
  }

  if (WiFi.status() != WL_CONNECTED) {
    udpOpen = false;
    if (now - tReconnect > 8000) {
      tReconnect = now;
      Serial.println("Hotspotga ulanmoqda...");
      WiFi.disconnect();
      WiFi.begin(WIFI_SSID, WIFI_PASS);
    }
    delay(10);
    return;
  }

  if (!udpOpen) {
    udp.stop();
    udpOpen = udp.begin(CMD_PORT);
    Serial.print("Ulandi, IP: ");
    Serial.println(WiFi.localIP());
  }

  handleCommand();

  if (now - tHeartbeat >= 1500) {
    tHeartbeat = now;
    sendHeartbeat();
  }
  delay(2);
}

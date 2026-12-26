/*
 * ESP32 Receiver: NRF24L01 -> UART -> Arduino Mega 2560 yoki Nano
 * Kutubxona: "RF24" by TMRh20. Board: ESP32 Dev Module.
 *
 * NRF24L01: VCC=3V3 (YL-105 adapter bilan: VCC=5V/VIN) +10..100uF, GND, CE=4, CSN=5, SCK=18, MOSI=23, MISO=19
 * UART - qaysi plata ishlatilsa, o'sha oyoqlarga ulang:
 *
 *   ESP32              MEGA 2560          NANO
 *   GPIO17 (TX2) --->  D19 (RX1)          D2 (RX)
 *   GPIO16 (RX2) <---  D18 (TX1)          D3 (TX)    [1k/2k bo'lgich orqali!]
 *   GND          <-->  GND                GND
 *
 *   Bo'lgich: 5V TX --[1k]--+--> GPIO16,  nuqtadan --[2k]--> GND
 */
#include <SPI.h>
#include <RF24.h>

#define CHANNEL_ID 1   // shu receiver qaysi kanalni qabul qiladi: 1 yoki 2

const uint8_t PIN_CE = 4, PIN_CSN = 5, PIN_RX = 16, PIN_TX = 17;
const uint8_t RF_ADDR[2][6] = {"HMI01", "HMI02"};
const uint8_t RF_CH[2] = {80, 82};

// Radio paketi 4 bayt: yuqori 6 bit - belgi, pastki 26 bit - LED maskasi
const uint32_t RF_MAGIC = 0xA8000000UL;
const uint32_t RF_MAGIC_BITS = 0xFC000000UL;

RF24 radio(PIN_CE, PIN_CSN);
HardwareSerial mega(2);

uint32_t mask = 0;
bool haveMask = false, radioReady = false, linkUp = false;
uint32_t tRx = 0, tUart = 0, tRadio = 0;
uint32_t rfCount = 0, echoBytes = 0, tStatus = 0;

// CRC-8, polinom 0x07 (Mega bilan bir xil)
uint8_t crc8(const uint8_t* d, uint8_t len) {
  uint8_t c = 0;
  while (len--) {
    c ^= *d++;
    for (uint8_t i = 0; i < 8; i++) c = (c & 0x80) ? (uint8_t)((c << 1) ^ 0x07) : (uint8_t)(c << 1);
  }
  return c;
}

// Paket: AA 55 b0 b1 b2 b3 crc   (b0 = mask ning kichik bayti)
void sendToMega() {
  uint8_t f[7] = {0xAA, 0x55,
                  (uint8_t)mask, (uint8_t)(mask >> 8),
                  (uint8_t)(mask >> 16), (uint8_t)(mask >> 24), 0};
  f[6] = crc8(f + 2, 4);
  mega.write(f, sizeof(f));
  tUart = millis();
}

bool initRadio() {
  if (!radio.begin() || !radio.isChipConnected()) return false;
  radio.setChannel(RF_CH[CHANNEL_ID - 1]);
  radio.setDataRate(RF24_250KBPS);
  radio.setPALevel(RF24_PA_LOW);
  radio.setRetries(5, 15);
  radio.setPayloadSize(sizeof(uint32_t));
  radio.openReadingPipe(1, RF_ADDR[CHANNEL_ID - 1]);
  radio.startListening();
  return true;
}

void setup() {
  Serial.begin(115200);
  delay(1000);            // NRF quvvati barqarorlashsin
  mega.begin(9600, SERIAL_8N1, PIN_RX, PIN_TX);
  radioReady = initRadio();
  Serial.println(radioReady ? "NRF24 OK" : "NRF24 TOPILMADI");
}

void loop() {
  uint32_t now = millis();

  if (!radioReady) {
    if (now - tRadio > 2000) {
      tRadio = now;
      radioReady = initRadio();
    }
  } else {
    while (radio.available()) {
      uint32_t p;
      radio.read(&p, sizeof(p));
      if ((p & RF_MAGIC_BITS) != RF_MAGIC) continue;
      uint32_t m = p & 0x03FFFFFFUL;
      tRx = now;
      rfCount++;
      linkUp = true;
      if (!haveMask || m != mask) {
        mask = m;
        haveMask = true;
        sendToMega();
        Serial.printf("RX mask=0x%07lX\n", (unsigned long)mask);
      }
    }
  }

  if (linkUp && now - tRx > 3000) {
    linkUp = false;
    Serial.println("RF aloqa yo'q (oxirgi holat saqlanadi)");
  }

  // Mega qayta yuklansa ham holat tiklanadi
  if (haveMask && now - tUart >= 500) sendToMega();

  while (mega.available()) {
    mega.read();
    echoBytes++;
  }
  if (now - tStatus >= 2000) {
    tStatus = now;
    Serial.printf("[RECEIVER] NRF=%s radio_paket=%lu mask=0x%07lX mega_javobi=%lu bayt\n",
                  radioReady ? "OK" : "YOQ", (unsigned long)rfCount,
                  (unsigned long)mask, (unsigned long)echoBytes);
    echoBytes = 0;
  }
}

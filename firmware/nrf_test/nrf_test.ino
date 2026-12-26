/*
 * NRF24L01 tekshiruvi. Ikkala ESP32 ga shu kod yuklanadi.
 * 1-platada  YUBORUVCHI 1,  2-platada  YUBORUVCHI 0.
 * Serial Monitor: 115200
 */
#include <SPI.h>
#include <RF24.h>

#define YUBORUVCHI 1
#define TEZLIK RF24_250KBPS   // ishlamasa ikkalasida RF24_1MBPS

RF24 radio(4, 5);             // CE, CSN
const uint8_t ADDR[6] = "TEST1";
bool ok = false;
uint32_t n = 0, last = 0;

void setup() {
  Serial.begin(115200);
  delay(1000);
  ok = radio.begin() && radio.isChipConnected();
  if (!ok) return;
  radio.setChannel(76);
  bool rate = radio.setDataRate(TEZLIK);
  radio.setPALevel(RF24_PA_LOW);
  radio.setRetries(5, 15);
  radio.setPayloadSize(4);
  if (YUBORUVCHI) {
    radio.openWritingPipe(ADDR);
    radio.stopListening();
  } else {
    radio.openReadingPipe(1, ADDR);
    radio.startListening();
  }
  Serial.println(rate ? "Tezlik OK" : "Tezlik qo'llanmadi: RF24_1MBPS qiling");
}

void loop() {
  if (!ok) {
    Serial.println("1-QADAM XATO: NRF topilmadi (quvvat yoki SPI simlari)");
    delay(2000);
    setup();
    return;
  }
  if (YUBORUVCHI) {
    n++;
    bool sent = radio.write(&n, sizeof(n));
    Serial.printf("NRF OK | yuborildi #%lu -> %s\n", (unsigned long)n, sent ? "JAVOB BOR" : "JAVOB YOQ");
    delay(1000);
  } else {
    if (radio.available()) {
      uint32_t x;
      radio.read(&x, sizeof(x));
      Serial.printf("NRF OK | QABUL QILINDI #%lu\n", (unsigned long)x);
      last = millis();
    } else if (millis() - last > 2000) {
      last = millis();
      Serial.println("NRF OK | kutyapman...");
    }
  }
}

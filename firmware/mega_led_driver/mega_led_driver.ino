/*
 * Arduino Mega 2560 (Pro): UART -> 26 LED (to'g'ridan-to'g'ri, 74HC595 kerak emas)
 *
 * RX1 (D19) <- ESP32 GPIO17
 * TX1 (D18) -> 1k --+--> ESP32 GPIO16,  nuqtadan 2k -> GND
 * GND <-> GND
 *
 * LED: D22..D47 (led_0..led_25) -> 680 Ohm -> LED (+), LED (-) -> GND
 * USB Serial monitor (115200): 't' yuborsangiz LED testi.
 */
const uint8_t FIRST_PIN = 22;
const uint8_t LED_COUNT = 26;
const uint32_t READY_MASK = 1UL << 25;   // READY doim yoniq

uint32_t currentMask = READY_MASK;
uint32_t rxBytes = 0, okFrames = 0, tStatus = 0;

uint8_t crc8(const uint8_t* d, uint8_t len) {
  uint8_t c = 0;
  while (len--) {
    c ^= *d++;
    for (uint8_t i = 0; i < 8; i++) c = (c & 0x80) ? (uint8_t)((c << 1) ^ 0x07) : (uint8_t)(c << 1);
  }
  return c;
}

void writeLeds(uint32_t m) {
  for (uint8_t i = 0; i < LED_COUNT; i++) digitalWrite(FIRST_PIN + i, (m >> i) & 1UL ? HIGH : LOW);
}

void selfTest() {
  for (uint8_t i = 0; i < LED_COUNT; i++) {
    writeLeds(1UL << i);
    delay(150);
  }
  writeLeds(currentMask);
}

// Paket: AA 55 b0 b1 b2 b3 crc
void handleByte(uint8_t b) {
  static uint8_t state = 0, idx = 0, data[4];
  switch (state) {
    case 0: state = (b == 0xAA) ? 1 : 0; break;
    case 1: state = (b == 0x55) ? 2 : (b == 0xAA ? 1 : 0); idx = 0; break;
    case 2:
      data[idx++] = b;
      if (idx == 4) state = 3;
      break;
    case 3:
      state = 0;
      if (crc8(data, 4) != b) {
        Serial.println(F("CRC xato"));
        break;
      }
      uint32_t m = (uint32_t)data[0] | ((uint32_t)data[1] << 8) |
                   ((uint32_t)data[2] << 16) | ((uint32_t)data[3] << 24);
      m = (m & 0x03FFFFFFUL) | READY_MASK;
      if (m != currentMask) {
        Serial.print(F("mask=0x"));
        Serial.println(m, HEX);
      }
      currentMask = m;
      okFrames++;
      writeLeds(currentMask);
      {
        uint8_t echo[7] = {0xAA, 0x55, data[0], data[1], data[2], data[3], b};
        Serial1.write(echo, sizeof(echo));
      }
      break;
  }
}

void setup() {
  for (uint8_t i = 0; i < LED_COUNT; i++) pinMode(FIRST_PIN + i, OUTPUT);
  Serial.begin(115200);
  Serial1.begin(9600);
  Serial.println(F("[MEGA] tayyor"));
  selfTest();
}

void loop() {
  while (Serial1.available()) {
    rxBytes++;
    handleByte((uint8_t)Serial1.read());
  }
  if (millis() - tStatus >= 2000) {
    tStatus = millis();
    Serial.print(F("[MEGA] esp_dan_bayt="));
    Serial.print(rxBytes);
    Serial.print(F(" togri_paket="));
    Serial.print(okFrames);
    Serial.print(F(" mask=0x"));
    Serial.println(currentMask, HEX);
  }
  if (Serial.available() && Serial.read() == 't') selfTest();
}

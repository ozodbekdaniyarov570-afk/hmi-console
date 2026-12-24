/*
 * Arduino Nano: UART -> 4 x 74HC595 -> 26 LED
 *
 * D2  = RX  <- ESP32 GPIO17
 * D3  = TX  -> 1k/2k bo'lgich -> ESP32 GPIO16
 * D8  = DATA  -> 1-chip SER   (pin 14)
 * D9  = LATCH -> RCLK         (pin 12, barcha chiplar)
 * D10 = CLOCK -> SRCLK        (pin 11, barcha chiplar)
 * D11 = OE    -> OE           (pin 13, barcha chiplar) + 10k pull-up 5V
 * SRCLR (pin 10) -> 5V
 * USB Serial monitor (115200): 't' yuborsangiz LED testi ishlaydi.
 */
#include <SoftwareSerial.h>

const uint8_t PIN_RX = 2, PIN_TX = 3;
const uint8_t PIN_DATA = 8, PIN_LATCH = 9, PIN_CLOCK = 10, PIN_OE = 11;
const uint8_t LED_COUNT = 26;
const uint32_t READY_MASK = 1UL << 25;   // READY doim yoniq

SoftwareSerial espLink(PIN_RX, PIN_TX);
uint32_t currentMask = READY_MASK;

uint8_t crc8(const uint8_t* d, uint8_t len) {
  uint8_t c = 0;
  while (len--) {
    c ^= *d++;
    for (uint8_t i = 0; i < 8; i++) c = (c & 0x80) ? (uint8_t)((c << 1) ^ 0x07) : (uint8_t)(c << 1);
  }
  return c;
}

void writeLeds(uint32_t m) {
  digitalWrite(PIN_LATCH, LOW);
  // eng uzoq chip (4-chi) birinchi yuboriladi
  for (int8_t i = 3; i >= 0; i--) shiftOut(PIN_DATA, PIN_CLOCK, MSBFIRST, (uint8_t)(m >> (8 * i)));
  digitalWrite(PIN_LATCH, HIGH);
}

void selfTest() {
  for (uint8_t i = 0; i < LED_COUNT; i++) {
    writeLeds(1UL << i);
    delay(80);
  }
  writeLeds(currentMask);
}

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
      writeLeds(currentMask);
      {
        uint8_t echo[7] = {0xAA, 0x55, data[0], data[1], data[2], data[3], b};
        espLink.write(echo, sizeof(echo));
      }
      break;
  }
}

void setup() {
  digitalWrite(PIN_OE, HIGH);      // yuklanishda LEDlar o'chiq
  pinMode(PIN_OE, OUTPUT);
  pinMode(PIN_DATA, OUTPUT);
  pinMode(PIN_LATCH, OUTPUT);
  pinMode(PIN_CLOCK, OUTPUT);
  writeLeds(0);
  digitalWrite(PIN_OE, LOW);

  Serial.begin(115200);
  espLink.begin(9600);
  selfTest();
}

void loop() {
  while (espLink.available()) handleByte((uint8_t)espLink.read());
  if (Serial.available() && Serial.read() == 't') selfTest();
}

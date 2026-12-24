# HMI Training Console (26 LED)

```
Telefon (Hotspot + ilova) --UDP--> ESP32 Sender --NRF24L01--> ESP32 Receiver --UART--> Nano --4x74HC595--> 26 LED
```

Bu o'quv simulyatori: hech narsani aniqlamaydi/o'lchamaydi. Haqiqiy asbob o'rnida ishlatmang.

## 0. 26-LED haqida (muhim)
Panelda bosiladigan indikator 25 ta: 20 shkala + CH + FAIL, WAIT, H2, BAT.
26-chisi (`led_25`) - READY: u tugma emas, doim yoniq. Reset qolgan 25 tasini o'chiradi.
G,V / HN,AC / L,SA / HD,HL - ustun yozuvlari (LED emas).

## 1. APK yig'ish (Windows / Linux / macOS)
Kerak: Flutter 3.24+ va Android SDK (`flutter doctor` toza bo'lsin). Birinchi build internet talab qiladi.

```
cd flutter_app
flutter create --platforms=android --org uz.hmi --project-name athesi_hmi .
flutter pub get
flutter test
flutter build apk --release
```
`flutter create` mavjud fayllarni (lib/, AndroidManifest.xml) o'zgartirmaydi, faqat yetishmaganlarini qo'shadi.
APK: `build/app/outputs/flutter-apk/app-release.apk`
(Release APK debug kalit bilan imzolanadi; Play Market uchun o'z kalitingiz kerak.)

## 2. Firmware
Arduino IDE: "esp32 by Espressif" board paketi va "RF24 by TMRh20" kutubxonasi.

| Fayl | Plata | Yuklashdan oldin |
|---|---|---|
| firmware/esp32_sender | ESP32 Dev Module | CHANNEL_ID, WIFI_SSID, WIFI_PASS |
| firmware/esp32_receiver | ESP32 Dev Module | CHANNEL_ID |
| firmware/nano_led_driver | Arduino Nano (eski bootloader bo'lishi mumkin) | - |

Ikki kanal uchun: 2 ta Sender (CHANNEL_ID 1 va 2) va har biriga o'z Receiver+Nano.

## 3. Ulanish sxemasi

### NRF24L01 (Sender va Receiver bir xil)
| NRF24 | ESP32 |
|---|---|
| VCC | 3V3 (5V EMAS) |
| GND | GND |
| CE | GPIO4 |
| CSN | GPIO5 |
| SCK | GPIO18 |
| MOSI | GPIO23 |
| MISO | GPIO19 |

VCC-GND orasiga modul yonida 10-100 uF kondensator qo'ying.

### ESP32 <-> Nano (3.3V / 5V !)
```
ESP32 GPIO17 (TX) ------------------> Nano D2 (RX)     to'g'ridan-to'g'ri
Nano D3 (TX) ----[1k]----+----------> ESP32 GPIO16 (RX)
                         +----[2k]---> GND              5V -> 3.33V
ESP32 GND --------------------------- Nano GND
```
Rezistor bo'lgichsiz Nano TX ni ESP32 ga ulamang.

### Nano -> 74HC595
| Nano | 74HC595 pin |
|---|---|
| D8 | 1-chip 14 (SER) |
| D9 | 12 (RCLK), 4 ta chip |
| D10 | 11 (SRCLK), 4 ta chip |
| D11 | 13 (OE), 4 ta chip + 10k -> 5V |
| 5V | 16 (VCC), 10 (SRCLR) |
| GND | 8 |

Zanjir: 1-chip pin 9 -> 2-chip pin 14, va h.k. Har chipga 100 nF kondensator.
Har LED: chiqish -> 470 Ohm -> LED anod; katod -> GND.

### 26 LED pinout
| Raqam | ID | Indikator | Chip | Chiqish | IC pin |
|---|---|---|---|---|---|
| 1 | led_0 | P 1 | 1 | QA | 15 |
| 2 | led_1 | P 2 | 1 | QB | 1 |
| 3 | led_2 | P 3 | 1 | QC | 2 |
| 4 | led_3 | P 4 | 1 | QD | 3 |
| 5 | led_4 | P 5 | 1 | QE | 4 |
| 6 | led_5 | HNO 1 | 1 | QF | 5 |
| 7 | led_6 | HNO 2 | 1 | QG | 6 |
| 8 | led_7 | HNO 3 | 1 | QH | 7 |
| 9 | led_8 | HNO 4 | 2 | QA | 15 |
| 10 | led_9 | HNO 5 | 2 | QB | 1 |
| 11 | led_10 | As 1 | 2 | QC | 2 |
| 12 | led_11 | As 2 | 2 | QD | 3 |
| 13 | led_12 | As 3 | 2 | QE | 4 |
| 14 | led_13 | As 4 | 2 | QF | 5 |
| 15 | led_14 | As 5 | 2 | QG | 6 |
| 16 | led_15 | S 1 | 2 | QH | 7 |
| 17 | led_16 | S 2 | 3 | QA | 15 |
| 18 | led_17 | S 3 | 3 | QB | 1 |
| 19 | led_18 | S 4 | 3 | QC | 2 |
| 20 | led_19 | S 5 | 3 | QD | 3 |
| 21 | led_20 | CH | 3 | QE | 4 |
| 22 | led_21 | FAIL | 3 | QF | 5 |
| 23 | led_22 | WAIT | 3 | QG | 6 |
| 24 | led_23 | H2 | 3 | QH | 7 |
| 25 | led_24 | BAT | 4 | QA | 15 |
| 26 | led_25 | READY (doimiy) | 4 | QB | 1 |

4-chipning QC..QH chiqishlari bo'sh qoladi.

## 4. Protokol
- Heartbeat (ESP -> telefon, UDP 4210, har 1.5 s): `{"t":"hb","id":"ESP_1","ip":"...","ch":1,"port":4211,"syn":0,"rf":-1}`
- Buyruq (telefon -> ESP, UDP 4211): `{"t":"cmd","ch":1,"seq":5,"mask":33554433}`
- Javob: `{"t":"ack","id":"ESP_1","ch":1,"seq":5,"ok":1}` (ok = receiver radio ACK berdi)
- RF: 8 bayt `A5, ch, seq(2), mask(4)`; CH1 = "HMI01"/kanal 76, CH2 = "HMI02"/kanal 82; 250 kbps, CRC16, auto-ACK, 15 retry
- UART 9600: `AA 55 b0 b1 b2 b3 crc8(0x07)`; b0 - kichik bayt

Aloqa uzilsa LEDlar oxirgi holatda qoladi. UDP va RF shifrlanmagan: hotspotga kuchli parol qo'ying.

## 5. Sinov ketma-ketligi
1. **Ilova o'zi:** ⋯ -> Sozlamalar -> Sim ESP 1, keyin 2. Kataklarni bosing, ▲/▼, Reset. Oxirida **Auto** ga qaytaring.
2. **Nano:** yoqilganda 26 LED navbatma-navbat yonadi (USB monitorda `t` - takrorlash). Tartibni tekshiring.
3. **Receiver:** Serial 115200 da `NRF24 OK` va `Nano javobi: N bayt` (maska kelgandan keyin N > 0).
4. **Hotspot:** telefonda SSID `HMI_NET`, parol `hmi12345678`, **2.4 GHz** (ESP32 5 GHz ni ko'rmaydi). Avtomatik o'chishni o'chiring.
5. **Sender:** Serial da `Ulandi, IP`. Ilovada panel 1-2 soniyada chiqadi.
6. Katak bosing: Debug logda `TX` va `ACK ... RF=OK`, LED yonadi.
7. ESP2 ni yoqing: ikkinchi panel chiqadi. O'chiring: ~5 s da yo'qoladi.

## Muammolar
| Belgi | Tekshiring |
|---|---|
| Panel chiqmaydi | Sim = Auto, SSID/parol, port 4210, mobil internetni o'chirib ko'ring, VPN o'chiq |
| RF ✕ | Receiver yoqilganmi, CHANNEL_ID mosmi, NRF quvvati/kondensator, 1 MBPS ga o'tkazib ko'ring |
| LED yonmaydi | Umumiy GND, OE, SRCLR=5V, D2/GPIO17 |

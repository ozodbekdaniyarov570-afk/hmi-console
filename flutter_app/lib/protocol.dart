import 'dart:convert';

/// Bit xaritasi: bit N = led_N, ekrandagi raqam = N + 1.
/// Firmware (Arduino Nano) bilan bir xil bo'lishi shart.
class Led {
  static const int pBase = 0; // led_0..led_4   (P 1..5)
  static const int hnoBase = 5; // led_5..led_9   (HNO 1..5)
  static const int asBase = 10; // led_10..led_14 (As 1..5)
  static const int sBase = 15; // led_15..led_19 (S 1..5)
  static const int ch = 20;
  static const int fail = 21;
  static const int wait = 22;
  static const int h2 = 23;
  static const int bat = 24;
  static const int ready = 25; // doimiy yoniq, tugma emas
  static const int count = 26;

  static const int allMask = 0x03FFFFFF;
  static const int readyMask = 1 << ready;
}

/// READY doim 1, 26 bitdan yuqorisi doim 0.
int normalizeMask(int mask) => (mask & Led.allMask) | Led.readyMask;

int toggleBit(int mask, int bit) {
  if (bit == Led.ready) return normalizeMask(mask);
  return normalizeMask(mask ^ (1 << bit));
}

/// Shkaladagi eng yuqori yoniq daraja (0..5).
int scaleLevel(int mask, int base) {
  for (var i = 4; i >= 0; i--) {
    if (mask & (1 << (base + i)) != 0) return i + 1;
  }
  return 0;
}

/// ▲/▼: shkalani 1..level gacha to'liq ustun qilib yoqadi.
int stepScale(int mask, int base, int delta) {
  final level = (scaleLevel(mask, base) + delta).clamp(0, 5);
  var m = mask & ~(0x1F << base);
  m |= ((1 << level) - 1) << base;
  return normalizeMask(m);
}

String encodeCommand(int channel, int seq, int mask) => jsonEncode({
      't': 'cmd',
      'ch': channel,
      'seq': seq,
      'mask': normalizeMask(mask),
    });

class Heartbeat {
  Heartbeat(this.id, this.channel, this.port, this.synced, this.rf);
  final String id;
  final int channel;
  final int port;
  final bool synced;
  final int rf; // 1 = OK, 0 = xato, -1 = noma'lum
}

class Ack {
  Ack(this.id, this.channel, this.seq, this.rfOk);
  final String id;
  final int channel;
  final int seq;
  final bool rfOk;
}

/// Heartbeat yoki Ack qaytaradi; buzuq paket uchun null.
Object? decodePacket(String text) {
  try {
    final j = jsonDecode(text);
    if (j is! Map) return null;
    final id = j['id'];
    final ch = j['ch'];
    if (id is! String || ch is! int || (ch != 1 && ch != 2)) return null;
    if (j['t'] == 'ack') {
      final seq = j['seq'];
      if (seq is! int) return null;
      return Ack(id, ch, seq, j['ok'] == true || j['ok'] == 1);
    }
    final port = j['port'];
    final rf = j['rf'];
    return Heartbeat(
      id,
      ch,
      port is int && port > 0 && port < 65536 ? port : 4211,
      j['syn'] == 1,
      rf is int ? rf : -1,
    );
  } on FormatException {
    return null;
  }
}

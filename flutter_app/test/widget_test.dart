import 'package:athesi_hmi/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('READY doim yoniq', () {
    expect(normalizeMask(0), Led.readyMask);
    expect(toggleBit(Led.readyMask, Led.ready), Led.readyMask);
    expect(normalizeMask(0xFFFFFFFF), Led.allMask);
  });

  test('shkala bosqichi', () {
    var m = stepScale(0, Led.hnoBase, 1);
    m = stepScale(m, Led.hnoBase, 1);
    expect(scaleLevel(m, Led.hnoBase), 2);
    m = stepScale(m, Led.hnoBase, -5);
    expect(scaleLevel(m, Led.hnoBase), 0);
  });

  test('paketlarni ajratish', () {
    final hb = decodePacket('{"id":"ESP_1","ip":"1.2.3.4","ch":1}');
    expect(hb, isA<Heartbeat>());
    expect(decodePacket('{"t":"ack","id":"ESP_2","ch":2,"seq":7,"ok":1}'), isA<Ack>());
    expect(decodePacket('axlat'), isNull);
  });
}

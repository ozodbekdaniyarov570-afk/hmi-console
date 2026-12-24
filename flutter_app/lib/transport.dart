import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'protocol.dart';

class EspDevice {
  EspDevice(this.id, this.channel, this.address, this.port);
  final String id;
  final int channel;
  InternetAddress address;
  int port;
  int rf = -1;
  DateTime lastSeen = DateTime.now();
}

class _Pending {
  _Pending(this.seq, this.payload);
  final int seq;
  final List<int> payload;
  int tries = 0;
  Timer? timer;
}

/// UDP: heartbeat qabul qilish, maska yuborish, ACK kutish va qayta urinish.
class UdpTransport {
  UdpTransport({
    required this.log,
    required this.onChanged,
    required this.maskFor,
  });

  final void Function(String) log;
  final void Function() onChanged;
  final int Function(int channel) maskFor;

  static const deviceTimeout = Duration(seconds: 5);
  static const _retryDelay = Duration(milliseconds: 250);
  static const _maxTries = 4;

  final Map<int, EspDevice> devices = {};
  final Map<int, _Pending> _pending = {};
  RawDatagramSocket? _socket;
  Timer? _reaper;
  int _seq = Random().nextInt(65000);
  int _generation = 0;

  bool get isOpen => _socket != null;

  Future<void> start(int port) async {
    stop();
    final gen = _generation;
    try {
      final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port,
          reuseAddress: true);
      if (gen != _generation) {
        s.close();
        return;
      }
      s.broadcastEnabled = true;
      s.listen(_onEvent, onError: (Object e) => log('UDP xato: $e'));
      _socket = s;
      _reaper = Timer.periodic(const Duration(milliseconds: 500), (_) => _reap());
      log('UDP $port portda tinglanmoqda');
    } on SocketException catch (e) {
      log('UDP $port ochilmadi: ${e.message}');
    }
    onChanged();
  }

  void stop() {
    _generation++;
    _reaper?.cancel();
    for (final p in _pending.values) {
      p.timer?.cancel();
    }
    _pending.clear();
    devices.clear();
    _socket?.close();
    _socket = null;
  }

  void _onEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    for (var dg = _socket?.receive(); dg != null; dg = _socket?.receive()) {
      _onDatagram(dg);
    }
  }

  void _onDatagram(Datagram dg) {
    final packet = decodePacket(utf8.decode(dg.data, allowMalformed: true));
    if (packet is Heartbeat) {
      _onHeartbeat(packet, dg.address);
    } else if (packet is Ack) {
      _onAck(packet);
    }
  }

  void _onHeartbeat(Heartbeat hb, InternetAddress from) {
    var d = devices[hb.channel];
    var changed = false;
    if (d != null && d.id != hb.id) {
      log('DIQQAT: CH${hb.channel} da ikkita ESP: ${d.id} va ${hb.id}');
      return;
    }
    if (d == null) {
      d = devices[hb.channel] = EspDevice(hb.id, hb.channel, from, hb.port);
      log('Ulandi: ${hb.id} CH${hb.channel} ${from.address}');
      changed = true;
    }
    d
      ..address = from
      ..port = hb.port
      ..lastSeen = DateTime.now();
    if (d.rf != hb.rf) {
      d.rf = hb.rf;
      changed = true;
    }
    // Yangi yoki qayta yuklangan ESP: joriy maskani tiklaymiz.
    if (!hb.synced && !_pending.containsKey(hb.channel)) {
      send(hb.channel, maskFor(hb.channel));
    }
    if (changed) onChanged();
  }

  void _onAck(Ack ack) {
    final p = _pending[ack.channel];
    if (p == null || p.seq != ack.seq) return;
    p.timer?.cancel();
    _pending.remove(ack.channel);
    devices[ack.channel]?.rf = ack.rfOk ? 1 : 0;
    log('ACK ${ack.id} seq=${ack.seq} RF=${ack.rfOk ? "OK" : "XATO"}');
    onChanged();
  }

  void send(int channel, int mask) {
    final d = devices[channel];
    if (d == null || _socket == null) return;
    _pending[channel]?.timer?.cancel();
    _seq = (_seq + 1) & 0xFFFF;
    final p = _Pending(_seq, utf8.encode(encodeCommand(channel, _seq, mask)));
    _pending[channel] = p;
    final hex = normalizeMask(mask).toRadixString(16).padLeft(7, '0');
    log('TX CH$channel seq=$_seq mask=0x${hex.toUpperCase()}');
    _transmit(channel, p);
  }

  void _transmit(int channel, _Pending p) {
    final d = devices[channel];
    if (d == null || _socket == null || _pending[channel] != p) return;
    if (p.tries >= _maxTries) {
      _pending.remove(channel);
      log('CH$channel seq=${p.seq}: ESP javob bermadi');
      return;
    }
    p.tries++;
    try {
      _socket!.send(p.payload, d.address, d.port);
    } on SocketException catch (e) {
      log('Yuborish xatosi: ${e.message}');
    }
    p.timer = Timer(_retryDelay, () => _transmit(channel, p));
  }

  void _reap() {
    final now = DateTime.now();
    final dead = devices.values
        .where((d) => now.difference(d.lastSeen) > deviceTimeout)
        .toList();
    for (final d in dead) {
      devices.remove(d.channel);
      _pending.remove(d.channel)?.timer?.cancel();
      log('Uzildi: ${d.id} CH${d.channel}');
    }
    if (dead.isNotEmpty) onChanged();
  }
}

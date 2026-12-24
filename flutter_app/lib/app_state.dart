import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'protocol.dart';
import 'transport.dart';

class AppState extends ChangeNotifier {
  AppState() {
    transport = UdpTransport(
      log: addLog,
      onChanged: notifyListeners,
      maskFor: (ch) => masks[ch]!,
    );
  }

  late final UdpTransport transport;
  SharedPreferences? _prefs;

  final Map<int, int> masks = {1: Led.readyMask, 2: Led.readyMask};
  final List<String> logs = [];

  String ssid = 'HMI_NET';
  String password = 'hmi12345678';
  int port = 4210;
  int simCount = -1; // -1 = Auto (haqiqiy ESP), 0/1/2 = simulyatsiya
  bool watermark = true;
  bool numbers = false;
  bool arrows = true;
  String deviceName = 'AP4C SIM';
  String title1 = 'Septentrio - North';
  String title2 = 'Aquilo - North-East';
  List<String> localIps = [];

  Future<void> init() async {
    final p = _prefs = await SharedPreferences.getInstance();
    ssid = p.getString('ssid') ?? ssid;
    password = p.getString('password') ?? password;
    port = p.getInt('port') ?? port;
    simCount = p.getInt('sim') ?? simCount;
    watermark = p.getBool('watermark') ?? watermark;
    numbers = p.getBool('numbers') ?? numbers;
    arrows = p.getBool('arrows') ?? arrows;
    deviceName = p.getString('deviceName') ?? deviceName;
    title1 = p.getString('title1') ?? title1;
    title2 = p.getString('title2') ?? title2;
    for (final ch in [1, 2]) {
      masks[ch] = normalizeMask(p.getInt('mask$ch') ?? 0);
    }
    await transport.start(port);
    await refreshIps();
  }

  Future<void> refreshIps() async {
    final list = await NetworkInterface.list(type: InternetAddressType.IPv4);
    localIps = [
      for (final i in list)
        for (final a in i.addresses) '${i.name}: ${a.address}'
    ];
    notifyListeners();
  }

  /// Ekranda ko'rsatiladigan kanallar.
  List<int> get visibleChannels {
    if (simCount >= 0) return [1, 2].sublist(0, simCount);
    return transport.devices.keys.toList()..sort();
  }

  void toggle(int channel, int bit) {
    if (bit == Led.ready) return;
    _apply(channel, toggleBit(masks[channel]!, bit));
  }

  void step(int channel, int base, int delta) =>
      _apply(channel, stepScale(masks[channel]!, base, delta));

  void _apply(int channel, int mask) {
    if (mask == masks[channel]) return;
    masks[channel] = mask;
    _prefs?.setInt('mask$channel', mask);
    if (transport.devices.containsKey(channel)) {
      transport.send(channel, mask);
    } else {
      addLog('SIM CH$channel mask=0x${mask.toRadixString(16).toUpperCase()}');
    }
    notifyListeners();
  }

  /// OK tugmasi: joriy maskani qayta yuborish.
  void resync() {
    if (transport.devices.isEmpty) addLog('OK: faol ESP yo\'q');
    for (final ch in transport.devices.keys.toList()) {
      transport.send(ch, masks[ch]!);
    }
  }

  /// Reset: hamma LED o'chadi (READY yoniq qoladi).
  void resetAll() {
    for (final ch in [1, 2]) {
      masks[ch] = Led.readyMask;
      _prefs?.setInt('mask$ch', Led.readyMask);
    }
    addLog('RESET');
    resync();
    notifyListeners();
  }

  void setSim(int v) {
    simCount = v;
    _prefs?.setInt('sim', v);
    notifyListeners();
  }

  void setFlag(String key, bool v) {
    if (key == 'watermark') watermark = v;
    if (key == 'numbers') numbers = v;
    if (key == 'arrows') arrows = v;
    _prefs?.setBool(key, v);
    notifyListeners();
  }

  Future<void> saveNetwork(String s, String pw, int newPort) async {
    ssid = s;
    password = pw;
    await _prefs?.setString('ssid', s);
    await _prefs?.setString('password', pw);
    if (newPort > 0 && newPort < 65536 && newPort != port) {
      port = newPort;
      await _prefs?.setInt('port', newPort);
      await transport.start(newPort);
    }
    notifyListeners();
  }

  void saveTitles(String dev, String t1, String t2) {
    deviceName = dev;
    title1 = t1;
    title2 = t2;
    _prefs?.setString('deviceName', dev);
    _prefs?.setString('title1', t1);
    _prefs?.setString('title2', t2);
    notifyListeners();
  }

  void addLog(String text) {
    final time = DateTime.now().toIso8601String().substring(11, 23);
    logs.insert(0, '$time  $text');
    if (logs.length > 300) logs.removeLast();
    notifyListeners();
  }

  void clearLog() {
    logs.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    transport.stop();
    super.dispose();
  }
}

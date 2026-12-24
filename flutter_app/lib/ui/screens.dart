import 'package:flutter/material.dart';

import '../app_state.dart';
import 'panel.dart';
import 'watermark.dart';

class PanelView extends StatelessWidget {
  const PanelView({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final channels = state.visibleChannels;
    return Stack(children: [
      if (state.watermark)
        Positioned.fill(child: ClipRect(child: CustomPaint(painter: WatermarkPainter()))),
      Positioned.fill(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: channels.isEmpty
              ? Center(
                  child: Text(
                    'ESP32 kutilmoqda...\n\nHotspot: ${state.ssid}   Parol: ${state.password}\n'
                    'UDP port: ${state.port}\n\nSinov uchun: ⋯ → Sozlamalar → Sim ESP',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, color: Colors.black87),
                  ),
                )
              : FittedBox(
                  fit: BoxFit.contain,
                  alignment: const Alignment(0, -0.2),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < channels.length; i++) ...[
                          if (i > 0) const SizedBox(width: 56),
                          ChannelPanel(state: state, channel: channels[i]),
                        ],
                      ],
                    ),
                  ),
                ),
        ),
      ),
    ]);
  }
}

class SettingsView extends StatefulWidget {
  const SettingsView({super.key, required this.state});
  final AppState state;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late final _ssid = TextEditingController(text: widget.state.ssid);
  late final _pass = TextEditingController(text: widget.state.password);
  late final _port = TextEditingController(text: '${widget.state.port}');
  late final _dev = TextEditingController(text: widget.state.deviceName);
  late final _t1 = TextEditingController(text: widget.state.title1);
  late final _t2 = TextEditingController(text: widget.state.title2);

  @override
  void dispose() {
    for (final c in [_ssid, _pass, _port, _dev, _t1, _t2]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(TextEditingController c, String label, {TextInputType? type}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: TextField(
          controller: c,
          keyboardType: type,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder(), isDense: true),
        ),
      );

  Widget _switch(String title, String key, bool value) => SwitchListTile(
        title: Text(title),
        value: value,
        onChanged: (v) => widget.state.setFlag(key, v),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Sim ESP (sinov rejimi)', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: -1, label: Text('Auto')),
          ButtonSegment(value: 0, label: Text('0')),
          ButtonSegment(value: 1, label: Text('1')),
          ButtonSegment(value: 2, label: Text('2')),
        ],
        selected: {s.simCount},
        onSelectionChanged: (v) => s.setSim(v.first),
      ),
      _switch('"Training mode" suvbelgisi', 'watermark', s.watermark),
      _switch('Test rejimi: LED raqamlari (1..26)', 'numbers', s.numbers),
      _switch('▲ / ▼ strelkalar', 'arrows', s.arrows),
      const Divider(),
      const Text('Hotspot (telefon sozlamasida va ESP kodida ham shunday bo\'lsin)'),
      _field(_ssid, 'SSID'),
      _field(_pass, 'Parol'),
      _field(_port, 'UDP heartbeat porti', type: TextInputType.number),
      FilledButton(
        onPressed: () async {
          await s.saveNetwork(
              _ssid.text.trim(), _pass.text, int.tryParse(_port.text) ?? s.port);
          await s.refreshIps();
        },
        child: const Text('Tarmoqni saqlash'),
      ),
      const SizedBox(height: 8),
      Text('Telefon IP manzillari:\n${s.localIps.join('\n')}'),
      const Divider(),
      _field(_dev, 'Qurilma nomi'),
      _field(_t1, 'Channel 1 sarlavhasi'),
      _field(_t2, 'Channel 2 sarlavhasi'),
      FilledButton(
        onPressed: () => s.saveTitles(_dev.text, _t1.text, _t2.text),
        child: const Text('Nomlarni saqlash'),
      ),
    ]);
  }
}

class LogView extends StatelessWidget {
  const LogView({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final devices = state.transport.devices.values
        .map((d) => '${d.id} CH${d.channel} ${d.address.address}')
        .join('  |  ');
    return ColoredBox(
      color: const Color(0xFF101418),
      child: Column(children: [
        ListTile(
          dense: true,
          title: Text(devices.isEmpty ? 'Faol ESP yo\'q' : devices,
              style: const TextStyle(color: Colors.white)),
          trailing: TextButton(onPressed: state.clearLog, child: const Text('Tozalash')),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: state.logs.length,
            itemBuilder: (_, i) => Text(
              state.logs[i],
              style: const TextStyle(
                  color: Colors.greenAccent, fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
      ]),
    );
  }
}

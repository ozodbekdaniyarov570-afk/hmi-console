import 'package:flutter/material.dart';

import '../app_state.dart';
import '../protocol.dart';

/// Bitta kanal paneli. Koordinatalar rasmdan olingan (796x535),
/// tashqarida FittedBox bilan proporsional kattalashadi.
class ChannelPanel extends StatelessWidget {
  const ChannelPanel({super.key, required this.state, required this.channel});

  final AppState state;
  final int channel;

  static const width = 796.0;
  static const height = 535.0;

  // Ustun markazlari va qatorlarning yuqori chegarasi (row 1..5).
  static const _xP = 92.0, _xHno = 224.0, _xCh = 398.0;
  static const _xAs = 572.0, _xS = 704.0;
  static const _rowTop = [414.0, 343.0, 272.0, 201.0, 132.0];

  static const _red = Color(0xFFFF2D20);
  static const _amber = Color(0xFFFFB000);

  bool _on(int bit) => state.masks[channel]! & (1 << bit) != 0;

  @override
  Widget build(BuildContext context) {
    final device = state.transport.devices[channel];
    final id = device?.id ?? 'SIM';
    final scales = [
      (_xP, Led.pBase, 'P', 'G,V'),
      (_xHno, Led.hnoBase, 'HNO', 'HN,AC'),
      (_xAs, Led.asBase, 'As', 'L, SA'),
      (_xS, Led.sBase, 'S', 'HD,HL'),
    ];

    return SizedBox(
      width: width,
      height: height,
      child: Stack(children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFF0B5CE6))),
        // Sarlavha
        Positioned(
          left: 0,
          top: 0,
          width: width,
          height: 77,
          child: ColoredBox(
            color: const Color(0xFFBF7433),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _text(channel == 1 ? state.title1 : state.title2, 24, bold: true),
                _text('Channel $channel - ${state.deviceName} - $id', 23),
              ],
            ),
          ),
        ),
        if (device != null)
          Positioned(
            right: 12,
            top: 10,
            child: _text(
              switch (device.rf) { 1 => 'RF ●', 0 => 'RF ✕', _ => 'RF ?' },
              18,
              color: device.rf == 0 ? Colors.red.shade900 : Colors.white,
            ),
          ),
        _frame(29, 93, 746, 392),
        _frame(285, 183, 226, 213),
        Positioned(
            left: 285,
            top: 291,
            width: 226,
            height: 2.5,
            child: const ColoredBox(color: Colors.white)),

        // Raqamlar 1..5
        for (var row = 0; row < 5; row++)
          for (final x in [158.0, 638.0]) _label('${row + 1}', x, _rowTop[row] + 21, 27),

        // P, HNO, As, S shkalalari
        for (final (x, base, top, bottom) in scales) ...[
          _label(top, x, 113, 25),
          _label(bottom, x, 466, 25),
          for (var row = 0; row < 5; row++) _cell(base + row, x, _rowTop[row], _red),
          if (state.arrows) ...[
            _arrow(Icons.keyboard_arrow_up, x - 45, () => state.step(channel, base, 1)),
            _arrow(Icons.keyboard_arrow_down, x + 3, () => state.step(channel, base, -1)),
          ],
        ],

        _label('CH', _xCh, 113, 25),
        _cell(Led.ch, _xCh, _rowTop[4], _red),

        _label('FAIL', 340, 210, 18),
        _label('WAIT', 456, 210, 18),
        _lamp(Led.fail, 340, 254, _red),
        _lamp(Led.wait, 456, 254, _amber),
        _label('H2', 340, 318, 24, bold: true),
        _label('BAT', 456, 318, 18),
        _lamp(Led.h2, 340, 360, _amber),
        _lamp(Led.bat, 456, 360, _amber),

        // READY - tugma emas, doim yashil
        _lamp(Led.ready, _xCh, 430, const Color(0xFF17C52B), tappable: false),
        _label('READY', _xCh, 465, 18),
      ]),
    );
  }

  Widget _text(String s, double size, {bool bold = false, Color color = Colors.white}) =>
      Text(
        s,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: color,
          fontSize: size,
          height: 1.15,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      );

  Widget _label(String s, double cx, double cy, double size, {bool bold = false}) =>
      Positioned(
        left: cx - 60,
        top: cy - 20,
        width: 120,
        height: 40,
        child: IgnorePointer(child: Center(child: _text(s, size, bold: bold))),
      );

  Widget _frame(double l, double t, double w, double h) => Positioned(
        left: l,
        top: t,
        width: w,
        height: h,
        child: DecoratedBox(
          decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 2.5)),
        ),
      );

  Widget _number(int bit) => Positioned(
        right: 1,
        top: 0,
        child: _text('${bit + 1}', 15, bold: true, color: Colors.yellowAccent),
      );

  /// To'rtburchak katak. Bosiladigan maydon ko'rinishidan katta.
  Widget _cell(int bit, double cx, double top, Color active) {
    final on = _on(bit);
    return Positioned(
      key: ValueKey('led_$bit'),
      left: cx - 52,
      top: top - 19,
      width: 104,
      height: 70,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => state.toggle(channel, bit),
        child: Center(
          child: Container(
            width: 88,
            height: 32,
            decoration: BoxDecoration(
              color: on ? active : const Color(0xFF2B2E3F),
              borderRadius: BorderRadius.circular(3),
              border: Border.all(
                  color: on ? Colors.white70 : const Color(0xFF17307A), width: 2),
              boxShadow: on
                  ? [BoxShadow(color: active.withOpacity(0.8), blurRadius: 14)]
                  : null,
            ),
            child: state.numbers ? Stack(children: [_number(bit)]) : null,
          ),
        ),
      ),
    );
  }

  /// Oval indikator.
  Widget _lamp(int bit, double cx, double cy, Color active, {bool tappable = true}) {
    final on = _on(bit);
    return Positioned(
      key: ValueKey('led_$bit'),
      left: cx - 52,
      top: cy - 26,
      width: 104,
      height: 52,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tappable ? () => state.toggle(channel, bit) : null,
        child: Center(
          child: Container(
            width: 68,
            height: 33,
            decoration: BoxDecoration(
              color: on ? active : const Color(0xFF30344A),
              borderRadius: const BorderRadius.all(Radius.elliptical(34, 16.5)),
              boxShadow: on
                  ? [BoxShadow(color: active.withOpacity(0.7), blurRadius: 14)]
                  : const [BoxShadow(color: Color(0x88000000), offset: Offset(0, 2))],
            ),
            child: state.numbers ? Stack(children: [_number(bit)]) : null,
          ),
        ),
      ),
    );
  }

  Widget _arrow(IconData icon, double left, VoidCallback onTap) => Positioned(
        left: left,
        top: 490,
        width: 42,
        height: 40,
        child: Material(
          color: const Color(0x33FFFFFF),
          borderRadius: BorderRadius.circular(5),
          child: InkWell(
            onTap: onTap,
            child: Icon(icon, color: Colors.white, size: 34),
          ),
        ),
      );
}

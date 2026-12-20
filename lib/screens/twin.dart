import 'dart:math';
import 'package:flutter/material.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class TwinScreen extends StatefulWidget {
  const TwinScreen({super.key});
  @override
  State<TwinScreen> createState() => _TwinScreenState();
}

class _TwinScreenState extends State<TwinScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(seconds: 3))
    ..repeat();
  double _horizon = .32;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hs = appState.hazards.take(6).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            height: 360,
            decoration: BoxDecoration(
                border: Border.all(color: kBorder, width: 1.5),
                borderRadius: BorderRadius.circular(26)),
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => CustomPaint(
                size: Size.infinite,
                painter: _TwinPainter(_c.value, _horizon, hs),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        PCard(
          child: Row(children: [
            const Icon(Icons.threed_rotation),
            const SizedBox(width: 10),
            Text(tr('View angle'), style: TextStyle(fontWeight: FontWeight.w700)),
            Expanded(
              child: Slider(
                value: _horizon,
                min: .18,
                max: .5,
                activeColor: kPurple,
                inactiveColor: kBorder,
                onChanged: (v) => setState(() => _horizon = v),
              ),
            ),
          ]),
        ),
        SectionTitle(tr('Hazards on this road')),
        for (var i = 0; i < hs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PCard(
              child: Row(children: [
                CircleAvatar(
                    radius: 14,
                    backgroundColor: riskColor(hs[i].risk),
                    child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))),
                const SizedBox(width: 12),
                Expanded(child: Text('${tr(hs[i].type)} • ${hs[i].place}', style: const TextStyle(fontWeight: FontWeight.w700))),
                RiskChip(hs[i].risk),
              ]),
            ),
          ),
      ],
    );
  }
}

class _TwinPainter extends CustomPainter {
  final double t, hz;
  final List<Hazard> hs;
  _TwinPainter(this.t, this.hz, this.hs);

  @override
  void paint(Canvas canvas, Size size) {
    final horizon = size.height * hz;
    final sky = Rect.fromLTWH(0, 0, size.width, horizon);
    canvas.drawRect(
        sky,
        Paint()
          ..shader = const LinearGradient(
                  colors: [Color(0xFFE6D3FA), Colors.white],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter)
              .createShader(sky));
    canvas.drawRect(Rect.fromLTWH(0, horizon, size.width, size.height - horizon),
        Paint()..color = const Color(0xFFF7F0FF));

    final cx = size.width / 2, maxHalf = size.width * .44;
    Offset pt(double d, double lat) {
      final s = 1 / (1 + 5 * d);
      return Offset(cx + lat * maxHalf * s, horizon + (size.height - horizon) * s);
    }

    Path quad(double d0, double d1, double l0, double l1) => Path()
      ..moveTo(pt(d0, l0).dx, pt(d0, l0).dy)
      ..lineTo(pt(d0, l1).dx, pt(d0, l1).dy)
      ..lineTo(pt(d1, l1).dx, pt(d1, l1).dy)
      ..lineTo(pt(d1, l0).dx, pt(d1, l0).dy)
      ..close();

    canvas.drawPath(quad(0, 40, -1, 1), Paint()..color = const Color(0xFF6A4C93));
    canvas.drawPath(quad(0, 40, -1.0, -.94), Paint()..color = Colors.white);
    canvas.drawPath(quad(0, 40, .94, 1.0), Paint()..color = Colors.white);

    // moving dashes
    for (var i = 0; i < 10; i++) {
      final d = ((i + t * 1) % 10) / 10 * 7;
      canvas.drawPath(quad(d, d + .3, -.025, .025), Paint()..color = Colors.white);
    }

    // hazards (far -> near)
    final items = [for (var i = 0; i < hs.length; i++) i]
      ..sort((a, b) => (1 + a * .85).compareTo(1 + b * .85));
    for (final i in items.reversed) {
      final h = hs[i];
      final d = .25 + i * .85;
      final lat = i.isEven ? -.45 : .4;
      final p = pt(d, lat);
      final s = 1 / (1 + 5 * d);
      final col = riskColor(h.risk);
      final pulse = 1 + .25 * sin(t * 2 * pi + i);
      canvas.drawOval(
          Rect.fromCenter(center: p, width: 90 * s * 1.6, height: 26 * s * 1.6),
          Paint()..color = col.withOpacity(.35));
      canvas.drawCircle(p.translate(0, -50 * s - 6), 18 * s * 1.6 * pulse,
          Paint()..color = col.withOpacity(.25));
      canvas.drawCircle(p.translate(0, -50 * s - 6), 11 * s * 1.6, Paint()..color = col);
      canvas.drawLine(p, p.translate(0, -50 * s - 6),
          Paint()..color = col..strokeWidth = 2.5 * s * 1.6);
      final tp = TextPainter(
          text: TextSpan(
              text: '${i + 1}',
              style: TextStyle(color: Colors.white, fontSize: 12 * s * 1.6 + 3, fontWeight: FontWeight.w800)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, p.translate(-tp.width / 2, -50 * s - 6 - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_TwinPainter old) => true;
}

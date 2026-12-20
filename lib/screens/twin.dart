import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../i18n.dart';
import '../share.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

/// A hazard placed relative to the user: [fwd] metres ahead, [right] metres to the right.
class _Item {
  final Hazard h;
  final int n;
  final double dist, fwd, right;
  _Item(this.h, this.n, this.dist, this.fwd, this.right);
}

/// Perspective helper shared by the painter and the tap detection.
class _Proj {
  final Size size;
  final double hz;
  _Proj(this.size, this.hz);

  double get horizon => size.height * hz;

  Offset pt(double d, double lat) {
    final s = 1 / (1 + 5 * d);
    return Offset(size.width / 2 + lat * size.width * .44 * s,
        horizon + (size.height - horizon) * s);
  }

  static double depth(_Item i, double range) => sqrt(max(i.fwd, 0) / range) * 2.6;
  static double lat(_Item i) => (i.right / 12).clamp(-1.3, 1.3).toDouble();
  static double scale(double s) => .5 + s * 1.6;
  Offset head(_Item i, double range) {
    final d = depth(i, range), s = 1 / (1 + 5 * d);
    return pt(d, lat(i)).translate(0, -(14 + 40 * s));
  }
}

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
  Timer? _timer;
  double _horizon = .32;
  double _range = 500;
  double? _lat, _lng;
  double _heading = 0;
  bool _headingKnown = false, _gps = false, _loaded = false, _busy = false;
  int? _sel;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_busy) return;
    _busy = true;
    try {
      double? lat, lng;
      var heading = 0.0, known = false, gps = false;
      try {
        if (!await Geolocator.isLocationServiceEnabled()) throw 'off';
        var p = await Geolocator.checkPermission();
        if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
        if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
          throw 'denied';
        }
        final pos = await Geolocator.getCurrentPosition()
            .timeout(const Duration(seconds: 6));
        lat = pos.latitude;
        lng = pos.longitude;
        gps = true;
        if (pos.speed > 1 && pos.heading >= 0) {
          heading = pos.heading;
          known = true;
        }
      } catch (_) {}
      if (lat == null) {
        // no GPS: demo view around the newest saved hazard
        final hs = appState.hazards;
        if (hs.isNotEmpty) {
          lat = hs.first.lat;
          lng = hs.first.lng;
        }
      }
      if (!mounted) return;
      setState(() {
        _lat = lat;
        _lng = lng;
        _heading = heading;
        _headingKnown = known;
        _gps = gps;
        _loaded = true;
      });
    } finally {
      _busy = false;
    }
  }

  /// (hazards ahead within range, number of hazards behind within range)
  (List<_Item>, int) _items() {
    final la = _lat, ln = _lng;
    if (la == null || ln == null) return (<_Item>[], 0);
    final kx = 111320 * cos(la * pi / 180), ky = 110540.0;
    final hr = _heading * pi / 180;
    final tmp = <(Hazard, double, double, double)>[];
    var behind = 0;
    for (final h in appState.hazards) {
      final x = (h.lng - ln) * kx, y = (h.lat - la) * ky;
      final dist = sqrt(x * x + y * y);
      if (dist > _range) continue;
      final fwd = x * sin(hr) + y * cos(hr);
      final right = x * cos(hr) - y * sin(hr);
      if (fwd < -15) {
        behind++;
      } else {
        tmp.add((h, dist, fwd, right));
      }
    }
    tmp.sort((a, b) => a.$2.compareTo(b.$2));
    return ([
      for (var i = 0; i < tmp.length; i++)
        _Item(tmp[i].$1, i + 1, tmp[i].$2, tmp[i].$3, tmp[i].$4)
    ], behind);
  }

  String _side(_Item i) => i.right > 4
      ? tr('on your right')
      : (i.right < -4 ? tr('on your left') : tr('straight ahead'));

  void _tap(Offset pos, Size size, List<_Item> items) {
    final pr = _Proj(size, _horizon);
    _Item? best;
    var bd = double.infinity;
    for (final it in items) {
      final d = _Proj.depth(it, _range), s = 1 / (1 + 5 * d);
      final head = pr.head(it, _range), base = pr.pt(d, _Proj.lat(it));
      final dd = min((pos - head).distance, (pos - base).distance);
      final reach = max(26.0, 11 * _Proj.scale(s) + 12);
      if (dd <= reach && dd < bd) {
        bd = dd;
        best = it;
      }
    }
    setState(() => _sel = best?.n);
  }

  @override
  Widget build(BuildContext context) {
    final (items, behind) = _items();
    final sel = items.where((i) => i.n == _sel).firstOrNull;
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
            child: LayoutBuilder(
              builder: (ctx, box) {
                final size = Size(box.maxWidth, box.maxHeight);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (t) => _tap(t.localPosition, size, items),
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (_, __) => CustomPaint(
                      size: Size.infinite,
                      painter: _TwinPainter(_c.value, _horizon, items, _range, _sel),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          for (final r in const [200.0, 500.0, 1000.0])
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(r < 1000 ? tr('{n} m', {'n': r.round()}) : tr('1 km')),
                selected: _range == r,
                showCheckmark: false,
                selectedColor: kPurple,
                backgroundColor: Colors.white,
                side: const BorderSide(color: kBorder),
                labelStyle: TextStyle(
                    color: _range == r ? Colors.white : kPurple,
                    fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() {
                  _range = r;
                  _sel = null;
                }),
              ),
            ),
          const Spacer(),
          IconButton(
            tooltip: tr('Refresh'),
            icon: const Icon(Icons.my_location_rounded),
            onPressed: _refresh,
          ),
        ]),
        Text(
          !_gps && _loaded
              ? tr('GPS unavailable: demo view around the newest saved hazard.')
              : (_headingKnown
                  ? tr('Direction: your direction of travel is ahead.')
                  : tr('Direction: north is ahead. Move to set your direction.')),
          style: const TextStyle(color: kMuted, fontSize: 12),
        ),
        const SizedBox(height: 10),
        PCard(
          child: Row(children: [
            const Icon(Icons.threed_rotation),
            const SizedBox(width: 10),
            Text(tr('View angle'), style: const TextStyle(fontWeight: FontWeight.w700)),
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
        if (sel != null) ...[
          const SizedBox(height: 10),
          PCard(
            color: kLavender,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text('${sel.n}. ${tr(sel.h.type)}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                RiskChip(sel.h.risk),
              ]),
              const SizedBox(height: 6),
              Text(
                  tr('{d} m ahead • {side}',
                      {'d': sel.fwd.round(), 'side': _side(sel)}),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('${sel.h.place} • ${tr(sel.h.source)} • ${ago(sel.h.time)}',
                  style: const TextStyle(color: kMuted, fontSize: 12)),
              if (sel.h.note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(sel.h.note),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => shareHazard(context, sel.h),
                icon: const Icon(Icons.share_outlined),
                label: Text(tr('Copy location link')),
              ),
            ]),
          ),
        ],
        SectionTitle(tr('Hazards on this road')),
        if (!_loaded)
          PCard(child: Text(tr('Getting your location...'), style: const TextStyle(color: kMuted)))
        else if (items.isEmpty)
          PCard(
              child: Text(
                  tr('No hazards within {r} m ahead.', {'r': _range.round()}),
                  style: const TextStyle(color: kMuted))),
        for (final it in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PCard(
              onTap: () => setState(() => _sel = it.n),
              child: Row(children: [
                CircleAvatar(
                    radius: 14,
                    backgroundColor: riskColor(it.h.risk),
                    child: Text('${it.n}',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(it.h.type), style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                        tr('{n} m', {'n': it.dist.round()}) + ' • ' + it.h.place,
                        style: const TextStyle(color: kMuted, fontSize: 12),
                        overflow: TextOverflow.ellipsis),
                  ]),
                ),
                RiskChip(it.h.risk),
              ]),
            ),
          ),
        if (behind > 0)
          Text(tr('{n} more hazard(s) behind you.', {'n': behind}),
              style: const TextStyle(color: kMuted, fontSize: 12)),
      ],
    );
  }
}

class _TwinPainter extends CustomPainter {
  final double t, hz, range;
  final List<_Item> items;
  final int? selected;
  _TwinPainter(this.t, this.hz, this.items, this.range, this.selected);

  @override
  void paint(Canvas canvas, Size size) {
    final pr = _Proj(size, hz);
    final horizon = pr.horizon;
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

    Path quad(double d0, double d1, double l0, double l1) => Path()
      ..moveTo(pr.pt(d0, l0).dx, pr.pt(d0, l0).dy)
      ..lineTo(pr.pt(d0, l1).dx, pr.pt(d0, l1).dy)
      ..lineTo(pr.pt(d1, l1).dx, pr.pt(d1, l1).dy)
      ..lineTo(pr.pt(d1, l0).dx, pr.pt(d1, l0).dy)
      ..close();

    canvas.drawPath(quad(0, 40, -1, 1), Paint()..color = const Color(0xFF6A4C93));
    canvas.drawPath(quad(0, 40, -1.0, -.94), Paint()..color = Colors.white);
    canvas.drawPath(quad(0, 40, .94, 1.0), Paint()..color = Colors.white);

    // moving dashes
    for (var i = 0; i < 10; i++) {
      final d = ((i + t) % 10) / 10 * 7;
      canvas.drawPath(quad(d, d + .3, -.025, .025), Paint()..color = Colors.white);
    }

    // you (bottom centre)
    final me = Offset(size.width / 2, size.height - 20);
    canvas.drawPath(
        Path()
          ..moveTo(me.dx, me.dy - 14)
          ..lineTo(me.dx + 11, me.dy + 9)
          ..lineTo(me.dx, me.dy + 4)
          ..lineTo(me.dx - 11, me.dy + 9)
          ..close(),
        Paint()..color = Colors.white);
    canvas.drawPath(
        Path()
          ..moveTo(me.dx, me.dy - 14)
          ..lineTo(me.dx + 11, me.dy + 9)
          ..lineTo(me.dx, me.dy + 4)
          ..lineTo(me.dx - 11, me.dy + 9)
          ..close(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = kPurple);

    // hazards, far -> near, at their real distance
    final order = [...items]..sort((a, b) => b.fwd.compareTo(a.fwd));
    for (final it in order) {
      final d = _Proj.depth(it, range);
      final s = 1 / (1 + 5 * d);
      final sc = _Proj.scale(s);
      final p = pr.pt(d, _Proj.lat(it));
      final headC = p.translate(0, -(14 + 40 * s));
      final col = riskColor(it.h.risk);
      final pulse = 1 + .25 * sin(t * 2 * pi + it.n);
      canvas.drawOval(Rect.fromCenter(center: p, width: 60 * sc, height: 18 * sc),
          Paint()..color = col.withOpacity(.35));
      canvas.drawLine(p, headC, Paint()..color = col..strokeWidth = 2.5 * sc);
      canvas.drawCircle(headC, 18 * sc * pulse, Paint()..color = col.withOpacity(.25));
      canvas.drawCircle(headC, 11 * sc, Paint()..color = col);
      if (it.n == selected) {
        canvas.drawCircle(
            headC,
            17 * sc,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = kPurple);
      }
      final tp = TextPainter(
          text: TextSpan(
              text: '${it.n}',
              style: TextStyle(
                  color: Colors.white, fontSize: 7 + 5 * sc, fontWeight: FontWeight.w800)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, headC.translate(-tp.width / 2, -tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_TwinPainter old) => true;
}

import 'dart:math';
import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

int _weight(Risk r) => switch (r) { Risk.low => 1, Risk.medium => 2, Risk.high => 3 };

Risk _levelFor(int score, {int med = 4, int high = 7}) =>
    score >= high ? Risk.high : (score >= med ? Risk.medium : Risk.low);

class Hotspot {
  final String name;
  final double lat, lng;
  final List<Hazard> items;
  Hotspot(this.name, this.lat, this.lng, this.items);
  int get score => items.fold(0, (a, h) => a + _weight(h.risk));
  Risk get risk => _levelFor(score);
}

/// Groups hazards into ~1 km grid cells and ranks them by risk score.
List<Hotspot> buildHotspots(List<Hazard> hs) {
  final cells = <String, List<Hazard>>{};
  for (final h in hs) {
    final key = '${(h.lat / .01).floor()}_${(h.lng / .01).floor()}';
    cells.putIfAbsent(key, () => []).add(h);
  }
  final out = <Hotspot>[];
  for (final items in cells.values) {
    final lat = items.map((h) => h.lat).reduce((a, b) => a + b) / items.length;
    final lng = items.map((h) => h.lng).reduce((a, b) => a + b) / items.length;
    final named = items.where((h) => h.place.isNotEmpty && !RegExp(r'^-?\d').hasMatch(h.place));
    final name = named.isNotEmpty
        ? named.first.place
        : 'Area ${lat.toStringAsFixed(3)}, ${lng.toStringAsFixed(3)}';
    out.add(Hotspot(name, lat, lng, items));
  }
  out.sort((a, b) => b.score.compareTo(a.score));
  return out;
}

class _Near {
  final Hazard h;
  final double t, dist;
  _Near(this.h, this.t, this.dist);
}

class _RouteResult {
  final double km;
  final List<_Near> near;
  final int score;
  _RouteResult(this.km, this.near, this.score);
  Risk get risk => _levelFor(score, med: 3, high: 7);
}

/// Hazards within [corridorM] metres of the straight line A -> B.
_RouteResult checkRoute(LatLng a, LatLng b, List<Hazard> hs, {double corridorM = 300}) {
  final lat0 = (a.lat + b.lat) / 2;
  final kx = 111320 * cos(lat0 * pi / 180), ky = 110540.0;
  double x(double lng) => (lng - a.lng) * kx;
  double y(double lat) => (lat - a.lat) * ky;
  final bx = x(b.lng), by = y(b.lat);
  final len2 = bx * bx + by * by;
  final near = <_Near>[];
  for (final h in hs) {
    final px = x(h.lng), py = y(h.lat);
    var t = len2 == 0 ? 0.0 : (px * bx + py * by) / len2;
    t = t.clamp(0.0, 1.0);
    final dx = px - t * bx, dy = py - t * by;
    final d = sqrt(dx * dx + dy * dy);
    if (d <= corridorM) near.add(_Near(h, t, d));
  }
  near.sort((p, q) => p.t.compareTo(q.t));
  final score = near.fold<int>(0, (s, n) => s + _weight(n.h.risk));
  return _RouteResult(sqrt(len2) / 1000, near, score);
}

class SafeRouteScreen extends StatelessWidget {
  const SafeRouteScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Safe Route & Hotspots'),
          bottom: const TabBar(
            labelColor: kPurple,
            unselectedLabelColor: kMuted,
            indicatorColor: kPurple,
            tabs: [Tab(text: 'Hotspots'), Tab(text: 'Route check')],
          ),
        ),
        body: ListenableBuilder(
          listenable: appState,
          builder: (_, __) => const TabBarView(children: [_HotspotsTab(), _RouteTab()]),
        ),
      ),
    );
  }
}

class _HotspotsTab extends StatelessWidget {
  const _HotspotsTab();
  @override
  Widget build(BuildContext context) {
    final spots = buildHotspots(appState.hazards);
    if (spots.isEmpty) return const Center(child: Text('No hazards saved yet'));
    final total = spots.fold<int>(0, (a, s) => a + s.score);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        PCard(
          color: kLavender,
          child: Row(children: [
            const Icon(Icons.shield_outlined, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Area danger index', style: TextStyle(fontWeight: FontWeight.w800)),
                Text('${spots.length} hotspots • total score $total',
                    style: const TextStyle(color: kMuted, fontSize: 12)),
              ]),
            ),
          ]),
        ),
        const SectionTitle('Ranked hotspots (most dangerous first)'),
        for (var i = 0; i < spots.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PCard(
              onTap: () => _sheet(context, spots[i]),
              child: Row(children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: riskColor(spots[i].risk),
                  child: Text('${i + 1}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(spots[i].name, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${spots[i].items.length} hazard(s) • score ${spots[i].score}',
                        style: const TextStyle(color: kMuted, fontSize: 12)),
                  ]),
                ),
                RiskChip(spots[i].risk),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        const Text(
          'Score = High 3 + Medium 2 + Low 1 for every hazard within the same ~1 km area.',
          style: TextStyle(color: kMuted, fontSize: 12),
        ),
      ],
    );
  }

  void _sheet(BuildContext context, Hotspot s) => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (_) => Padding(
          padding: const EdgeInsets.all(22),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(s.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
              RiskChip(s.risk),
            ]),
            const SizedBox(height: 4),
            Text('${s.lat.toStringAsFixed(4)}, ${s.lng.toStringAsFixed(4)}', style: const TextStyle(color: kMuted)),
            const SizedBox(height: 10),
            for (final h in s.items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.warning_rounded, color: riskColor(h.risk)),
                title: Text(h.type, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${h.source} • ${ago(h.time)}'),
                trailing: RiskChip(h.risk),
              ),
          ]),
        ),
      );
}

class _RouteTab extends StatefulWidget {
  const _RouteTab();
  @override
  State<_RouteTab> createState() => _RouteTabState();
}

class _RouteTabState extends State<_RouteTab> {
  int _from = -1, _to = 0; // -1 = my location
  bool _busy = false;
  _RouteResult? _res;
  String _label = '';

  Future<void> _check(List<Hotspot> spots) async {
    setState(() => _busy = true);
    final a = _from == -1 ? await currentLocation() : LatLng(spots[_from].lat, spots[_from].lng);
    final b = LatLng(spots[_to].lat, spots[_to].lng);
    final r = checkRoute(a, b, appState.hazards);
    if (!mounted) return;
    setState(() {
      _res = r;
      _busy = false;
      _label = '${_from == -1 ? 'My location' : spots[_from].name} → ${spots[_to].name}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final spots = buildHotspots(appState.hazards);
    if (spots.length < 2) return const Center(child: Text('Need at least 2 hotspots'));
    if (_to >= spots.length) _to = 0;
    if (_from >= spots.length) _from = -1;
    final r = _res;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        DropdownButtonFormField<int>(
          value: _from,
          decoration: const InputDecoration(labelText: 'From', prefixIcon: Icon(Icons.trip_origin)),
          items: [
            const DropdownMenuItem(value: -1, child: Text('My location (GPS)')),
            for (var i = 0; i < spots.length; i++)
              DropdownMenuItem(value: i, child: Text(spots[i].name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _from = v!),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: _to,
          decoration: const InputDecoration(labelText: 'To', prefixIcon: Icon(Icons.flag_outlined)),
          items: [
            for (var i = 0; i < spots.length; i++)
              DropdownMenuItem(value: i, child: Text(spots[i].name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _to = v!),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy ? null : () => _check(spots),
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.alt_route_rounded),
          label: const Text('Check route safety'),
        ),
        if (r != null) ...[
          const SectionTitle('Result'),
          PCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(_label, style: const TextStyle(fontWeight: FontWeight.w800))),
                RiskChip(r.risk),
              ]),
              const SizedBox(height: 6),
              Text('${r.km.toStringAsFixed(1)} km • ${r.near.length} hazard(s) within 300 m • score ${r.score}',
                  style: const TextStyle(color: kMuted, fontSize: 12)),
              const SizedBox(height: 12),
              SizedBox(height: 56, child: CustomPaint(painter: _StripPainter(r.near), size: Size.infinite)),
              const SizedBox(height: 10),
              Text(
                switch (r.risk) {
                  Risk.low => 'Route looks fairly safe. Stay alert as usual.',
                  Risk.medium => 'Some hazards on this route. Reduce speed near the marked points.',
                  Risk.high => 'High-risk route. Consider another road or travel in daylight, slowly.',
                },
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ]),
          ),
          if (r.near.isNotEmpty) const SectionTitle('Hazards along the way'),
          for (final n in r.near)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PCard(
                child: Row(children: [
                  Icon(Icons.warning_rounded, color: riskColor(n.h.risk)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(n.h.type, style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('${(n.t * r.km).toStringAsFixed(1)} km from start • ${n.dist.round()} m off the line',
                          style: const TextStyle(color: kMuted, fontSize: 12)),
                    ]),
                  ),
                  RiskChip(n.h.risk),
                ]),
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            'Note: this checks a straight-line corridor between two points. Real road routing needs Google Maps Directions (planned).',
            style: TextStyle(color: kMuted, fontSize: 12),
          ),
        ],
      ],
    );
  }
}

class _StripPainter extends CustomPainter {
  final List<_Near> near;
  _StripPainter(this.near);
  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height * .55;
    canvas.drawLine(Offset(10, y), Offset(s.width - 10, y),
        Paint()..color = kPurple..strokeWidth = 5..strokeCap = StrokeCap.round);
    canvas.drawCircle(Offset(10, y), 7, Paint()..color = kPurple);
    canvas.drawCircle(Offset(s.width - 10, y), 7, Paint()..color = kPurple);
    for (final n in near) {
      final x = 10 + n.t * (s.width - 20);
      canvas.drawCircle(Offset(x, y - 16), 8, Paint()..color = riskColor(n.h.risk));
      canvas.drawLine(Offset(x, y - 8), Offset(x, y), Paint()..color = riskColor(n.h.risk)..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) => true;
}

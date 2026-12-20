import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' as ll;
import '../i18n.dart';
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
        : tr('Area {a}, {b}', {'a': lat.toStringAsFixed(3), 'b': lng.toStringAsFixed(3)});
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
  final List<ll.LatLng> points;
  final bool real; // true = real road route from OSRM
  final double corridorM;
  final double? minutes;
  _RouteResult(this.km, this.near, this.score, this.points,
      {this.real = false, this.corridorM = 300, this.minutes});
  Risk get risk => _levelFor(score, med: 3, high: 7);
}

/// Hazards within [corridorM] metres of a path (list of points).
_RouteResult checkPath(List<ll.LatLng> pts, List<Hazard> hs,
    {double corridorM = 300, bool real = false, double? minutes}) {
  final o = pts.first;
  final kx = 111320 * cos(o.latitude * pi / 180), ky = 110540.0;
  final xs = [for (final p in pts) (p.longitude - o.longitude) * kx];
  final ys = [for (final p in pts) (p.latitude - o.latitude) * ky];
  final cum = List<double>.filled(pts.length, 0);
  for (var i = 1; i < pts.length; i++) {
    final dx = xs[i] - xs[i - 1], dy = ys[i] - ys[i - 1];
    cum[i] = cum[i - 1] + sqrt(dx * dx + dy * dy);
  }
  final total = cum.last;
  final near = <_Near>[];
  for (final h in hs) {
    final px = (h.lng - o.longitude) * kx, py = (h.lat - o.latitude) * ky;
    var best = double.infinity, along = 0.0;
    for (var i = 0; i < pts.length - 1; i++) {
      final dx = xs[i + 1] - xs[i], dy = ys[i + 1] - ys[i];
      final l2 = dx * dx + dy * dy;
      final t = l2 == 0 ? 0.0 : (((px - xs[i]) * dx + (py - ys[i]) * dy) / l2).clamp(0.0, 1.0).toDouble();
      final ex = px - (xs[i] + t * dx), ey = py - (ys[i] + t * dy);
      final d = sqrt(ex * ex + ey * ey);
      if (d < best) {
        best = d;
        along = cum[i] + t * sqrt(l2);
      }
    }
    if (best <= corridorM) near.add(_Near(h, total == 0 ? 0 : along / total, best));
  }
  near.sort((p, q) => p.t.compareTo(q.t));
  final score = near.fold<int>(0, (s, n) => s + _weight(n.h.risk));
  return _RouteResult(total / 1000, near, score, pts,
      real: real, corridorM: corridorM, minutes: minutes);
}

/// Straight line A -> B (fallback when there is no internet).
_RouteResult checkRoute(LatLng a, LatLng b, List<Hazard> hs, {double corridorM = 300}) =>
    checkPath([ll.LatLng(a.lat, a.lng), ll.LatLng(b.lat, b.lng)], hs, corridorM: corridorM);

/// Real road route from the free OSRM demo server. Returns null on any failure.
Future<(List<ll.LatLng>, double)?> _osrm(ll.LatLng a, ll.LatLng b) async {
  try {
    final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${a.longitude},${a.latitude};${b.longitude},${b.latitude}'
        '?overview=full&geometries=geojson');
    final res = await http
        .get(url, headers: {'User-Agent': 'SynapseX/1.0 (student project)'})
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return null;
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    if (j['code'] != 'Ok') return null;
    final r = (j['routes'] as List).first as Map<String, dynamic>;
    final coords = [
      for (final c in (r['geometry']['coordinates'] as List))
        ll.LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())
    ];
    if (coords.length < 2) return null;
    return (coords, (r['duration'] as num).toDouble());
  } catch (_) {
    return null;
  }
}

class SafeRouteScreen extends StatelessWidget {
  const SafeRouteScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('Safe Route & Hotspots')),
          bottom: TabBar(
            labelColor: kPurple,
            unselectedLabelColor: kMuted,
            indicatorColor: kPurple,
            tabs: [Tab(text: tr('Hotspots')), Tab(text: tr('Route check'))],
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
    if (spots.isEmpty) return Center(child: Text(tr('No hazards saved yet')));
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
                Text(tr('Area danger index'), style: TextStyle(fontWeight: FontWeight.w800)),
                Text(tr('{n} hotspots • total score {t}', {'n': spots.length, 't': total}),
                    style: const TextStyle(color: kMuted, fontSize: 12)),
              ]),
            ),
          ]),
        ),
        SectionTitle(tr('Ranked hotspots (most dangerous first)')),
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
                    Text(tr('{n} hazard(s) • score {s}', {'n': spots[i].items.length, 's': spots[i].score}),
                        style: const TextStyle(color: kMuted, fontSize: 12)),
                  ]),
                ),
                RiskChip(spots[i].risk),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        Text(tr('Score = High 3 + Medium 2 + Low 1 for every hazard within the same ~1 km area.'),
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
                title: Text(tr(h.type), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${tr(h.source)} • ${ago(h.time)}'),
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
  String _note = '';

  Future<void> _check(List<Hotspot> spots) async {
    setState(() {
      _busy = true;
      _note = '';
    });
    final a0 = _from == -1 ? await currentLocation() : LatLng(spots[_from].lat, spots[_from].lng);
    final a = ll.LatLng(a0.lat, a0.lng);
    final b = ll.LatLng(spots[_to].lat, spots[_to].lng);
    _RouteResult r;
    var note = '';
    if (appState.offlineMode) {
      r = checkPath([a, b], appState.hazards);
      note = 'Offline mode: straight-line check used. Turn offline mode off for the real road route.';
    } else {
      final f = await _osrm(a, b);
      if (f == null) {
        r = checkPath([a, b], appState.hazards);
        note = 'Could not reach the routing service, so a straight-line check was used.';
      } else {
        r = checkPath(f.$1, appState.hazards,
            corridorM: 150, real: true, minutes: f.$2 / 60);
      }
    }
    if (!mounted) return;
    setState(() {
      _res = r;
      _busy = false;
      _note = note;
      _label = '${_from == -1 ? tr('My location') : spots[_from].name} → ${spots[_to].name}';
    });
  }

  Widget _routeMap(_RouteResult r) {
    Marker pin(ll.LatLng p, IconData i, Color c, double s) => Marker(
          point: p,
          width: s,
          height: s,
          alignment: Alignment.topCenter,
          child: Icon(i, size: s, color: c),
        );
    return Container(
      height: 260,
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kBorder, width: 1.5)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: FlutterMap(
          key: ValueKey(r.hashCode),
          options: MapOptions(
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(r.points),
              padding: const EdgeInsets.all(36),
              maxZoom: 16,
            ),
            interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.synapse_x',
            ),
            PolylineLayer(polylines: [
              Polyline(points: r.points, strokeWidth: 5, color: kPurple),
            ]),
            MarkerLayer(markers: [
              for (final n in r.near)
                pin(ll.LatLng(n.h.lat, n.h.lng), Icons.location_on, riskColor(n.h.risk), 34),
              pin(r.points.first, Icons.trip_origin, kPurple, 26),
              pin(r.points.last, Icons.flag, kPurple, 34),
            ]),
            const RichAttributionWidget(
              attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spots = buildHotspots(appState.hazards);
    if (spots.length < 2) return Center(child: Text(tr('Need at least 2 hotspots')));
    if (_to >= spots.length) _to = 0;
    if (_from >= spots.length) _from = -1;
    final r = _res;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        DropdownButtonFormField<int>(
          value: _from,
          decoration: InputDecoration(labelText: tr('From'), prefixIcon: Icon(Icons.trip_origin)),
          items: [
            DropdownMenuItem(value: -1, child: Text(tr('My location (GPS)'))),
            for (var i = 0; i < spots.length; i++)
              DropdownMenuItem(value: i, child: Text(spots[i].name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _from = v!),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: _to,
          decoration: InputDecoration(labelText: tr('To'), prefixIcon: Icon(Icons.flag_outlined)),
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
          label: Text(tr('Check route safety')),
        ),
        if (r != null) ...[
          SectionTitle(tr('Result')),
          PCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(_label, style: const TextStyle(fontWeight: FontWeight.w800))),
                RiskChip(r.risk),
              ]),
              const SizedBox(height: 6),
              Text(
                  tr('{km} km', {'km': r.km.toStringAsFixed(1)}) +
                      (r.minutes != null ? ' • ${tr('~{m} min', {'m': r.minutes!.round()})}' : '') +
                      ' • ' +
                      tr(r.real ? '{n} hazard(s) within {d} m of the road' : '{n} hazard(s) within {d} m',
                          {'n': r.near.length, 'd': r.corridorM.round()}) +
                      ' • ' +
                      tr('score {s}', {'s': r.score}),
                  style: const TextStyle(color: kMuted, fontSize: 12)),
              if (_note.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(tr(_note), style: const TextStyle(color: kMuted, fontSize: 12)),
              ],
              if (r.real)
                _routeMap(r)
              else ...[
                const SizedBox(height: 12),
                SizedBox(height: 56, child: CustomPaint(painter: _StripPainter(r.near), size: Size.infinite)),
              ],
              const SizedBox(height: 10),
              Text(
                switch (r.risk) {
                  Risk.low => tr('Route looks fairly safe. Stay alert as usual.'),
                  Risk.medium => tr('Some hazards on this route. Reduce speed near the marked points.'),
                  Risk.high => tr('High-risk route. Consider another road or travel in daylight, slowly.'),
                },
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ]),
          ),
          if (r.near.isNotEmpty) SectionTitle(tr('Hazards along the way')),
          for (final n in r.near)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PCard(
                child: Row(children: [
                  Icon(Icons.warning_rounded, color: riskColor(n.h.risk)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(n.h.type), style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(tr(r.real ? '{km} km from start • {m} m from the road' : '{km} km from start • {m} m off the line', {'km': (n.t * r.km).toStringAsFixed(1), 'm': n.dist.round()}),
                          style: const TextStyle(color: kMuted, fontSize: 12)),
                    ]),
                  ),
                  RiskChip(n.h.risk),
                ]),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            tr(r.real
                ? 'Route: real road route from the free OSRM service (driving). Hazards within 150 m of the road are counted.'
                : 'Note: this is a straight-line corridor between two points, not a real road route.'),
            style: const TextStyle(color: kMuted, fontSize: 12),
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

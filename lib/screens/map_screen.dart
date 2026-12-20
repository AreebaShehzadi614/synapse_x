import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import '../i18n.dart';
import '../photo.dart';
import '../share.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  Risk? _filter;
  late bool _street = !appState.offlineMode; // street map needs internet
  final _mc = MapController();
  final _tc = TransformationController(Matrix4.diagonal3Values(.6, .6, 1));
  ll.LatLng? _me;
  static const double _size = 700;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    final l = await currentLocation();
    final p = ll.LatLng(l.lat, l.lng);
    if (!mounted) return;
    setState(() => _me = p);
    if (_street) _mc.move(p, 15);
  }

  @override
  Widget build(BuildContext context) {
    final all = appState.hazards;
    final hs = all.where((h) => _filter == null || h.risk == _filter).toList();

    return Column(children: [
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          children: [
            _chip(tr('All'), _filter == null, () => setState(() => _filter = null)),
            for (final r in Risk.values.reversed)
              _chip(riskLabel(r), _filter == r, () => setState(() => _filter = r)),
            const SizedBox(width: 8),
            _chip(_street ? tr('Street map') : tr('Basic map'), true,
                () => setState(() => _street = !_street),
                icon: _street ? Icons.public : Icons.grid_4x4),
          ],
        ),
      ),
      Expanded(
        child: Container(
          margin: const EdgeInsets.fromLTRB(18, 4, 18, 16),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: kBorder, width: 1.5)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(children: [
              Positioned.fill(child: _street ? _streetMap(all, hs) : _basicMap(all, hs)),
              Positioned(
                right: 12,
                bottom: 12,
                child: FloatingActionButton.small(
                  heroTag: 'locate',
                  backgroundColor: kPurple,
                  foregroundColor: Colors.white,
                  onPressed: _locate,
                  child: const Icon(Icons.my_location),
                ),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }

  // ---------- real map (OpenStreetMap) ----------
  Widget _streetMap(List<Hazard> all, List<Hazard> hs) {
    var lat = 33.6844, lng = 73.0479;
    if (all.isNotEmpty) {
      lat = all.map((h) => h.lat).reduce((a, b) => a + b) / all.length;
      lng = all.map((h) => h.lng).reduce((a, b) => a + b) / all.length;
    }
    return FlutterMap(
      mapController: _mc,
      options: MapOptions(
        initialCenter: ll.LatLng(lat, lng),
        initialZoom: 12,
        interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.synapse_x',
        ),
        MarkerLayer(markers: [
          for (final h in hs)
            Marker(
              point: ll.LatLng(h.lat, h.lng),
              width: 44,
              height: 44,
              alignment: Alignment.topCenter,
              child: GestureDetector(
                onTap: () => _sheet(h),
                child: Icon(Icons.location_on, size: 44, color: riskColor(h.risk)),
              ),
            ),
        ]),
        if (_me != null)
          MarkerLayer(markers: [
            Marker(
              point: _me!,
              width: 26,
              height: 26,
              child: Container(
                decoration: BoxDecoration(
                  color: kPurple,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [BoxShadow(color: kPurple.withOpacity(.4), blurRadius: 8)],
                ),
              ),
            ),
          ]),
        const RichAttributionWidget(
          attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
        ),
      ],
    );
  }

  // ---------- basic offline canvas map ----------
  Widget _basicMap(List<Hazard> all, List<Hazard> hs) {
    if (all.isEmpty) return Center(child: Text(tr('No hazards yet')));
    final minLat = all.map((h) => h.lat).reduce(min), maxLat = all.map((h) => h.lat).reduce(max);
    final minLng = all.map((h) => h.lng).reduce(min), maxLng = all.map((h) => h.lng).reduce(max);
    final spanLat = max(maxLat - minLat, .002), spanLng = max(maxLng - minLng, .002);
    Offset pos(Hazard h) => Offset(
          (h.lng - minLng) / spanLng * _size * .8 + _size * .1,
          (1 - (h.lat - minLat) / spanLat) * _size * .8 + _size * .1,
        );
    return InteractiveViewer(
      transformationController: _tc,
      constrained: false,
      minScale: .4,
      maxScale: 3,
      boundaryMargin: const EdgeInsets.all(150),
      child: SizedBox(
        width: _size,
        height: _size,
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _MapPainter())),
          for (final h in hs)
            Positioned(
              left: pos(h).dx - 20,
              top: pos(h).dy - 40,
              child: GestureDetector(
                onTap: () => _sheet(h),
                child: Icon(Icons.location_on, size: 40, color: riskColor(h.risk)),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _chip(String l, bool on, VoidCallback f, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          avatar: icon == null ? null : Icon(icon, size: 16, color: on ? Colors.white : kPurple),
          label: Text(l),
          selected: on,
          showCheckmark: false,
          selectedColor: kPurple,
          backgroundColor: Colors.white,
          side: const BorderSide(color: kBorder),
          labelStyle: TextStyle(
              color: on ? Colors.white : kPurple, fontWeight: FontWeight.w700),
          onSelected: (_) => f(),
        ),
      );

  void _sheet(Hazard h) => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (_) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(tr(h.type), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
              RiskChip(h.risk),
            ]),
            const SizedBox(height: 10),
            Text(h.place, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${h.lat.toStringAsFixed(5)}, ${h.lng.toStringAsFixed(5)}', style: const TextStyle(color: kMuted)),
            const SizedBox(height: 8),
            Text('${tr(h.source)} • ${ago(h.time)} • ${statusLabel(h.status)} • ${h.synced ? tr('Synced') : tr('Pending sync')}',
                style: const TextStyle(color: kMuted)),
            if (h.note.isNotEmpty) ...[const SizedBox(height: 8), Text(h.note)],
            if (h.hasPhoto || h.photoPath.isNotEmpty) ...[const SizedBox(height: 12), HazardPhoto(h)],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => shareHazard(context, h),
              icon: const Icon(Icons.share_outlined),
              label: Text(tr('Copy location link')),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      );
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFFAF6FE));
    final block = Paint()..color = kLavender;
    for (var i = 0; i < 7; i++) {
      for (var j = 0; j < 7; j++) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(i * 100 + 18, j * 100 + 18, 64, 64), const Radius.circular(10)),
            block);
      }
    }
    final road = Paint()..color = kBorder..strokeWidth = 10..strokeCap = StrokeCap.round;
    for (var i = 0; i <= 7; i++) {
      canvas.drawLine(Offset(i * 100, 0), Offset(i * 100, s.height), road);
      canvas.drawLine(Offset(0, i * 100), Offset(s.width, i * 100), road);
    }
    final main = Paint()..color = const Color(0xFFD1B3EA)..strokeWidth = 16..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(0, 100), Offset(s.width, 500), main);
    canvas.drawLine(const Offset(300, 0), Offset(400, s.height), main);
  }

  @override
  bool shouldRepaint(_) => false;
}

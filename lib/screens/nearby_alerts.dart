import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../i18n.dart';
import '../notifications.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

double distanceM(double la1, double ln1, double la2, double ln2) {
  const r = 6371000.0;
  double rad(double d) => d * pi / 180;
  final dLat = rad(la2 - la1), dLng = rad(ln2 - ln1);
  final a = pow(sin(dLat / 2), 2) +
      cos(rad(la1)) * cos(rad(la2)) * pow(sin(dLng / 2), 2);
  return 2 * r * asin(sqrt(a));
}

class _Near {
  final Hazard h;
  final double m;
  _Near(this.h, this.m);
}

/// Shows hazards within 1 km of the user's GPS position and vibrates when a
/// high-risk hazard is within 500 m.
class NearbyAlerts extends StatefulWidget {
  const NearbyAlerts({super.key});
  @override
  State<NearbyAlerts> createState() => _NearbyAlertsState();
}

class _NearbyAlertsState extends State<NearbyAlerts> {
  Timer? _timer;
  LatLng? _loc;
  bool _busy = false;
  String? _lastWarned;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<_Near> _near() {
    final l = _loc;
    if (l == null) return [];
    final list = [
      for (final h in appState.hazards)
        _Near(h, distanceM(l.lat, l.lng, h.lat, h.lng))
    ].where((n) => n.m <= 1000).toList()
      ..sort((a, b) => a.m.compareTo(b.m));
    return list;
  }

  Future<void> _refresh() async {
    if (_busy || !appState.alerts) return;
    setState(() => _busy = true);
    final loc = await currentLocation();
    if (!mounted) return;
    setState(() {
      _loc = loc;
      _busy = false;
    });
    final danger = _near().where((n) => n.h.risk == Risk.high && n.m <= 500);
    if (danger.isNotEmpty && danger.first.h.id != _lastWarned) {
      _lastWarned = danger.first.h.id;
      HapticFeedback.heavyImpact();
      Notifier.show(tr('Slow down!'),
          tr('{type} within 500 m of you.', {'type': tr(danger.first.h.type)}));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appState, langCtl]),
      builder: (context, _) {
        if (!appState.alerts) {
          return PCard(
            child: Row(children: [
              const Icon(Icons.notifications_off_outlined),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(tr('Hazard alerts are off. Turn them on in Profile.'),
                      style: const TextStyle(fontWeight: FontWeight.w600))),
            ]),
          );
        }
        final near = _near();
        final top = near.take(3).toList();
        final hasHigh = near.any((n) => n.h.risk == Risk.high && n.m <= 500);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(tr('Nearby alerts (1 km)'),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: kPurple))
                : IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: _refresh),
          ]),
          const SizedBox(height: 6),
          if (_loc == null)
            PCard(child: Text(tr('Getting your location...'), style: const TextStyle(color: kMuted)))
          else if (top.isEmpty)
            PCard(
              child: Row(children: [
                const Icon(Icons.check_circle_outline),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(tr('All clear. No saved hazards within 1 km.'),
                        style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            )
          else ...[
            if (hasHigh)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: riskColor(Risk.high).withOpacity(.1),
                    borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Icon(Icons.warning_amber_rounded, color: riskColor(Risk.high)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(tr('High-risk hazard ahead. Slow down!'),
                          style: const TextStyle(fontWeight: FontWeight.w800))),
                ]),
              ),
            for (final n in top)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PCard(
                  child: Row(children: [
                    Icon(Icons.warning_rounded, color: riskColor(n.h.risk)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr(n.h.type), style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(tr('{d} away • {p}', {'d': n.m < 1000 ? tr('{n} m', {'n': n.m.round()}) : tr('1 km'), 'p': n.h.place}),
                            style: const TextStyle(color: kMuted, fontSize: 12),
                            overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                    RiskChip(n.h.risk),
                  ]),
                ),
              ),
          ],
        ]);
      },
    );
  }
}

import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'nearby_alerts.dart';
import 'safe_route.dart';

class DashboardScreen extends StatelessWidget {
  final void Function(int) onGo;
  const DashboardScreen({super.key, required this.onGo});

  @override
  Widget build(BuildContext context) {
    final hs = appState.hazards;
    final weekly = appState.weeklyCounts();
    final maxW = weekly.fold<int>(1, (a, b) => b > a ? b : a);
    final days = List.generate(7, (i) {
      final d = DateTime.now().subtract(Duration(days: 6 - i));
      return const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][d.weekday - 1];
    });
    int c(Risk r) => hs.where((h) => h.risk == r).length;
    final total = hs.isEmpty ? 1 : hs.length;
    final hot = hs.where((h) => h.risk == Risk.high).take(3).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      children: [
        Text('Hello, ${appState.name} 👋',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const Text('Your road intelligence overview',
            style: TextStyle(color: kMuted)),
        const SizedBox(height: 16),
        if (appState.offlineMode)
          PCard(
            color: kLavender,
            child: Row(children: [
              const Icon(Icons.cloud_off),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(
                      'Offline mode: ${appState.pending} report(s) saved on device, waiting to sync.',
                      style: const TextStyle(fontWeight: FontWeight.w600))),
            ]),
          ),
        if (appState.offlineMode) const SizedBox(height: 14),
        const NearbyAlerts(),
        const SizedBox(height: 14),
        Row(children: [
          _stat('Total hazards', '${hs.length}', Icons.warning_amber_rounded),
          const SizedBox(width: 12),
          _stat('High risk', '${appState.highCount}', Icons.local_fire_department_rounded),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _stat('Pending sync', '${appState.pending}', Icons.sync_problem_rounded),
          const SizedBox(width: 12),
          _stat('This week', '${weekly.fold<int>(0, (a, b) => a + b)}', Icons.calendar_month_rounded),
        ]),
        const SectionTitle('Quick actions'),
        Row(children: [
          _action(Icons.center_focus_strong, 'Scan road', () => onGo(1)),
          _action(Icons.map, 'Hazard map', () => onGo(2)),
          _action(Icons.view_in_ar, '3D twin', () => onGo(3)),
          _action(Icons.add_location_alt, 'Report', () => onGo(4)),
        ]),
        const SizedBox(height: 14),
        PCard(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SafeRouteScreen())),
          child: Row(children: const [
            Icon(Icons.alt_route_rounded, size: 28),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Safe Route & Hotspots',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                Text('Ranked danger zones and route risk check',
                    style: TextStyle(color: kMuted, fontSize: 12)),
              ]),
            ),
            Icon(Icons.chevron_right),
          ]),
        ),
        const SectionTitle('Weekly detection trend'),
        PCard(
          child: SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(7, (i) {
                final h = 14 + 90 * (weekly[i] / maxW);
                return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text('${weekly[i]}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    width: 26,
                    height: h,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [kPurple, Color(0xFFBA68C8)],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(days[i], style: const TextStyle(color: kMuted, fontSize: 12)),
                ]);
              }),
            ),
          ),
        ),
        const SectionTitle('Risk distribution'),
        PCard(
          child: Column(children: [
            for (final r in Risk.values.reversed) ...[
              Row(children: [
                SizedBox(width: 64, child: Text(riskLabel(r), style: const TextStyle(fontWeight: FontWeight.w700))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                        value: c(r) / total,
                        minHeight: 12,
                        color: riskColor(r),
                        backgroundColor: kLavender),
                  ),
                ),
                const SizedBox(width: 10),
                Text('${c(r)}', style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
              if (r != Risk.low) const SizedBox(height: 12),
            ]
          ]),
        ),
        SectionTitle('High-risk hotspots',
            trailing: TextButton(
                onPressed: () => onGo(2),
                child: const Text('View map', style: TextStyle(color: kPurple)))),
        if (hot.isEmpty)
          const PCard(child: Text('No high-risk hazards 🎉')),
        for (final h in hot)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PCard(
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: riskColor(h.risk).withOpacity(.12),
                      borderRadius: BorderRadius.circular(14)),
                  child: Icon(Icons.warning_rounded, color: riskColor(h.risk)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(h.type, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${h.place} • ${ago(h.time)}',
                        style: const TextStyle(color: kMuted, fontSize: 12)),
                  ]),
                ),
                RiskChip(h.risk),
              ]),
            ),
          ),
      ],
    );
  }

  Widget _stat(String l, String v, IconData i) => Expanded(
        child: PCard(
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: kLavender, borderRadius: BorderRadius.circular(14)),
              child: Icon(i),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                Text(l, style: const TextStyle(color: kMuted, fontSize: 12)),
              ]),
            ),
          ]),
        ),
      );

  Widget _action(IconData i, String l, VoidCallback f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: Column(children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                  color: kLavender,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kBorder)),
              child: Icon(i, size: 26),
            ),
            const SizedBox(height: 6),
            Text(l, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

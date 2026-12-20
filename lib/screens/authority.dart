import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../i18n.dart';
import '../photo.dart';
import '../share.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'safe_route.dart';

int _w(Risk r) => switch (r) { Risk.low => 1, Risk.medium => 2, Risk.high => 3 };

/// Higher = fix sooner. Risk matters most, then how long it has been open.
int priorityOf(Hazard h) {
  final days = DateTime.now().difference(h.time).inDays.clamp(0, 30);
  return _w(h.risk) * 10 + days;
}

class AuthorityScreen extends StatefulWidget {
  const AuthorityScreen({super.key});
  @override
  State<AuthorityScreen> createState() => _AuthorityScreenState();
}

class _AuthorityScreenState extends State<AuthorityScreen> {
  String _status = 'all';
  Risk? _risk;

  String _csv(List<Hazard> hs) {
    String q(String v) => '"${v.replaceAll('"', '""')}"';
    final b = StringBuffer(
        'id,type,risk,status,priority,lat,lng,place,source,confidence,reported,note\n');
    for (final h in hs) {
      b.writeln([
        h.id,
        q(h.type),
        riskLabel(h.risk),
        statusLabel(h.status),
        priorityOf(h),
        h.lat.toStringAsFixed(6),
        h.lng.toStringAsFixed(6),
        q(h.place),
        h.source,
        h.conf.toStringAsFixed(2),
        h.time.toIso8601String(),
        q(h.note),
      ].join(','));
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appState, langCtl]),
      builder: (context, _) {
        final all = appState.hazards;
        int n(String s) => all.where((h) => h.status == s).length;
        final open = n('open'), prog = n('in_progress'), fixed = n('fixed');
        final highOpen =
            all.where((h) => h.risk == Risk.high && h.status != 'fixed').length;
        final rate = all.isEmpty ? 0.0 : fixed / all.length;

        final list = all
            .where((h) =>
                (_status == 'all' || h.status == _status) &&
                (_risk == null || h.risk == _risk))
            .toList()
          ..sort((a, b) {
            final fa = a.status == 'fixed' ? 1 : 0, fb = b.status == 'fixed' ? 1 : 0;
            if (fa != fb) return fa - fb;
            return priorityOf(b).compareTo(priorityOf(a));
          });

        final spots =
            buildHotspots(all.where((h) => h.status != 'fixed').toList())
                .take(3)
                .toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(tr('Authority Dashboard')),
            actions: [
              IconButton(
                tooltip: tr('Copy report as CSV'),
                icon: const Icon(Icons.copy_all_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _csv(list)));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(tr('CSV copied. Paste it into Excel or Notepad.'))));
                  }
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
            children: [
              Row(children: [
                _stat(tr('Open'), '$open', Icons.error_outline),
                const SizedBox(width: 12),
                _stat(tr('In progress'), '$prog', Icons.build_circle_outlined),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                _stat(tr('Fixed'), '$fixed', Icons.check_circle_outline),
                const SizedBox(width: 12),
                _stat(tr('High-risk pending'), '$highOpen', Icons.local_fire_department_outlined),
              ]),
              const SizedBox(height: 12),
              PCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                        child: Text(tr('Resolution rate'),
                            style: TextStyle(fontWeight: FontWeight.w800))),
                    Text('${(rate * 100).round()}%',
                        style: const TextStyle(fontWeight: FontWeight.w900)),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                        value: rate, minHeight: 10, color: kPurple, backgroundColor: kLavender),
                  ),
                ]),
              ),
              if (spots.isNotEmpty) ...[
                SectionTitle(tr('Areas needing repair first')),
                for (var i = 0; i < spots.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PCard(
                      child: Row(children: [
                        CircleAvatar(
                            radius: 14,
                            backgroundColor: riskColor(spots[i].risk),
                            child: Text('${i + 1}',
                                style: const TextStyle(
                                    color: Colors.white, fontWeight: FontWeight.w800))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(spots[i].name,
                                style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text(tr('{n} pending • score {s}', {'n': spots[i].items.length, 's': spots[i].score}),
                                style: const TextStyle(color: kMuted, fontSize: 12)),
                          ]),
                        ),
                        RiskChip(spots[i].risk),
                      ]),
                    ),
                  ),
              ],
              SectionTitle(tr('Hazard queue (highest priority first)')),
              SizedBox(
                height: 44,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  _chip(tr('All'), _status == 'all', () => setState(() => _status = 'all')),
                  _chip(tr('Open'), _status == 'open', () => setState(() => _status = 'open')),
                  _chip(tr('In progress'), _status == 'in_progress',
                      () => setState(() => _status = 'in_progress')),
                  _chip(tr('Fixed'), _status == 'fixed', () => setState(() => _status = 'fixed')),
                ]),
              ),
              SizedBox(
                height: 44,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  _chip(tr('Any risk'), _risk == null, () => setState(() => _risk = null)),
                  for (final r in Risk.values.reversed)
                    _chip(riskLabel(r), _risk == r, () => setState(() => _risk = r)),
                ]),
              ),
              const SizedBox(height: 8),
              if (list.isEmpty) PCard(child: Text(tr('No hazards match this filter.'))),
              for (final h in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(Icons.warning_rounded, color: riskColor(h.risk)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(tr(h.type), style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text('${h.place} • ${tr(h.source)} • ${ago(h.time)}',
                                style: const TextStyle(color: kMuted, fontSize: 12),
                                overflow: TextOverflow.ellipsis),
                          ]),
                        ),
                        RiskChip(h.risk),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.share_outlined, size: 20),
                          onPressed: () => shareHazard(context, h),
                        ),
                      ]),
                      if (h.note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(h.note, style: const TextStyle(fontSize: 13)),
                      ],
                      if (h.hasPhoto || h.photoPath.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        HazardPhoto(h),
                      ],
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, children: [
                        for (final s in const ['open', 'in_progress', 'fixed'])
                          ChoiceChip(
                            label: Text(statusLabel(s)),
                            selected: h.status == s,
                            showCheckmark: false,
                            selectedColor: statusColor(s),
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: kBorder),
                            labelStyle: TextStyle(
                                color: h.status == s ? Colors.white : kPurple,
                                fontWeight: FontWeight.w700,
                                fontSize: 12),
                            onSelected: (_) => appState.setStatus(h.id, s),
                          ),
                      ]),
                    ]),
                  ),
                ),
              const SizedBox(height: 6),
              Text(tr('Priority = risk level x 10 + days open (max 30). Access is granted per account by the administrator in Firebase.'),
                style: TextStyle(color: kMuted, fontSize: 12),
              ),
            ],
          ),
        );
      },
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

  Widget _chip(String l, bool on, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 4),
        child: ChoiceChip(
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
}

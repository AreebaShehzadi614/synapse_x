import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Risk? _filter;

  @override
  Widget build(BuildContext context) {
    final hs = appState.hazards.where((h) => _filter == null || h.risk == _filter).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kPurple,
        foregroundColor: Colors.white,
        onPressed: _add,
        icon: const Icon(Icons.add_location_alt),
        label: Text(tr('Report hazard')),
      ),
      body: Column(children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: [
              _chip(tr('All'), null),
              for (final r in Risk.values.reversed) _chip(riskLabel(r), r),
            ],
          ),
        ),
        Expanded(
          child: hs.isEmpty
              ? Center(child: Text(tr('No reports')))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 90),
                  itemCount: hs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final h = hs[i];
                    return Dismissible(
                      key: ValueKey(h.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 22),
                        decoration: BoxDecoration(color: kLavender, borderRadius: BorderRadius.circular(20)),
                        child: const Icon(Icons.delete_outline),
                      ),
                      onDismissed: (_) => appState.deleteHazard(h.id),
                      child: PCard(
                        child: Row(children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: riskColor(h.risk).withOpacity(.12), borderRadius: BorderRadius.circular(14)),
                            child: Icon(hazardIcon(h.type), color: riskColor(h.risk)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(tr(h.type), style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text('${h.place} • ${tr(h.source)} • ${ago(h.time)}${h.status == 'open' ? '' : ' • ${statusLabel(h.status)}'}', style: const TextStyle(color: kMuted, fontSize: 12)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            RiskChip(h.risk),
                            const SizedBox(height: 6),
                            Icon(h.synced ? Icons.cloud_done_outlined : Icons.cloud_off_outlined, size: 16, color: kMuted),
                          ]),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }

  Widget _chip(String l, Risk? r) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(l),
          selected: _filter == r,
          showCheckmark: false,
          selectedColor: kPurple,
          backgroundColor: Colors.white,
          side: const BorderSide(color: kBorder),
          labelStyle: TextStyle(color: _filter == r ? Colors.white : kPurple, fontWeight: FontWeight.w700),
          onSelected: (_) => setState(() => _filter = r),
        ),
      );

  void _add() {
    String type = hazardTypes.keys.first;
    Risk risk = hazardTypes[type]!;
    final note = TextEditingController();
    bool busy = false;
    Uint8List? photo;
    final picker = ImagePicker();
    Future<void> pick(ImageSource src, void Function(void Function()) set, BuildContext ctx) async {
      try {
        final x = await picker.pickImage(
            source: src, maxWidth: 480, maxHeight: 480, imageQuality: 70);
        if (x == null) return;
        final bytes = await x.readAsBytes();
        set(() => photo = bytes);
      } catch (_) {
        if (ctx.mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(
              SnackBar(content: Text(tr('Could not open the camera or gallery'))));
        }
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(22, 24, 22, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('Report a hazard'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: type,
              decoration: InputDecoration(labelText: tr('Hazard type')),
              items: [for (final t in hazardTypes.keys) DropdownMenuItem(value: t, child: Text(tr(t)))],
              onChanged: (v) => set(() {
                type = v!;
                risk = hazardTypes[v]!;
              }),
            ),
            const SizedBox(height: 14),
            Text(tr('Severity'), style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SegmentedButton<Risk>(
              showSelectedIcon: false,
              segments: [for (final r in Risk.values) ButtonSegment(value: r, label: Text(riskLabel(r)))],
              selected: {risk},
              onSelectionChanged: (s) => set(() => risk = s.first),
              style: ButtonStyle(
                foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : kPurple),
                backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kPurple : Colors.white),
              ),
            ),
            const SizedBox(height: 14),
            TextField(controller: note, maxLines: 2, decoration: InputDecoration(labelText: tr('Note (optional)'))),
            const SizedBox(height: 12),
            Text(tr('Photo (optional)'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (photo != null)
              Stack(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(photo!, height: 140, width: double.infinity, fit: BoxFit.cover),
                ),
                PositionedDirectional(
                  top: 6,
                  end: 6,
                  child: CircleAvatar(
                    radius: 15,
                    backgroundColor: Colors.white,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () => set(() => photo = null),
                    ),
                  ),
                ),
              ])
            else
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => pick(ImageSource.camera, set, ctx),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(tr('Take photo')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => pick(ImageSource.gallery, set, ctx),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(tr('Gallery')),
                  ),
                ),
              ]),
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.my_location, size: 16),
              const SizedBox(width: 6),
              Text(tr('GPS location will be attached automatically'), style: TextStyle(color: kMuted, fontSize: 12)),
            ]),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      set(() => busy = true);
                      final loc = await currentLocation();
                      await appState.addHazard(type, loc: loc, note: note.text.trim(), risk: risk, photo: photo);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(appState.offlineMode ? tr('Saved offline. Will sync later.') : tr('Hazard reported'))));
                      }
                    },
              child: busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : Text(tr('Submit report')),
            ),
          ]),
        ),
      ),
    );
  }
}

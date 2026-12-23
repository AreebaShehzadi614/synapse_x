import 'dart:async';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';
import '../i18n.dart';
import '../offline_bot.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'safe_route.dart';

/// Models are tried in this order. If Google renames or retires one, the next is used.
/// To change them later, see the "available model names" list in the Firebase AI Logic docs.
const _models = ['gemini-3.5-flash-lite', 'gemini-3.1-flash-lite', 'gemini-2.5-flash-lite'];

class _Msg {
  final bool user;
  final String text;
  final bool error;
  _Msg(this.user, this.text, {this.error = false});
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _msgs = <_Msg>[];
  final _hist = <Content>[];
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Instructions + a small summary of the saved data (no names, email or user location).
  String _system() {
    final hs = appState.hazards;
    int risk(Risk r) => hs.where((h) => h.risk == r).length;
    int st(String s) => hs.where((h) => h.status == s).length;
    final types = <String, int>{};
    for (final h in hs) {
      types[h.type] = (types[h.type] ?? 0) + 1;
    }
    final spots =
        buildHotspots(hs.where((h) => h.status != 'fixed').toList()).take(5).toList();
    final b = StringBuffer()
      ..writeln('You are the SYNAPSE X Assistant, the in-app helper of SYNAPSE X, a student-project '
          'road safety app (tagline: Detect. Predict. Protect.).')
      ..writeln('Scope: road damage and road safety (potholes, alligator / longitudinal / transverse '
          'cracks, road marking wear), safe driving advice, and how to use this app. If asked about '
          'anything unrelated, politely say you only help with road safety and this app.')
      ..writeln('Reply in the same language the user writes in (English, Urdu script, or Roman Urdu). '
          'Keep answers short (at most 6 sentences unless asked for more). Plain text only: no '
          'markdown, no asterisks, no tables.')
      ..writeln('App features: Dashboard (counts, weekly trend, risk distribution, nearby alerts within '
          '1 km); AI Scanner (live camera, YOLO11n model with 5 classes, auto-saves with GPS when '
          'confidence is above 50%); Hazard Map (OpenStreetMap, filters, tap a pin for details); '
          '3D Twin (hazards ahead at their real distance); Reports (citizen report with type, '
          'severity, note, photo and GPS); Safe Route & Hotspots (ranked danger areas and a route '
          'risk check on real roads); Profile (language English/Urdu, offline mode, alerts, sync, '
          'authority access); Authority dashboard (only for accounts approved by the administrator: '
          'status Open / In progress / Fixed, priority queue, CSV copy). Offline mode saves reports '
          'on the device and syncs later.')
      ..writeln('Risk rules in the app: High = Pothole and Alligator Crack; Medium = Transverse and '
          'Longitudinal Crack; Low = Road Marking Wear. Priority = risk x 10 + days open (max 30).')
      ..writeln('Be honest about limits: the detection model is a prototype (mAP50 about 0.40), it '
          'misses some damage and can raise false alarms, and the app is not a certified safety '
          'system. Never replace traffic laws or emergency services. In an emergency in Pakistan '
          'tell the user to call Rescue 1122 or Police 15.')
      ..writeln('Saved data summary (may be partial): total ${hs.length}; high ${risk(Risk.high)}, '
          'medium ${risk(Risk.medium)}, low ${risk(Risk.low)}; open ${st('open')}, in progress '
          '${st('in_progress')}, fixed ${st('fixed')}; pending sync ${appState.pending}.');
    if (types.isNotEmpty) {
      b.writeln('By type: ${types.entries.map((e) => '${e.key} ${e.value}').join(', ')}.');
    }
    if (spots.isNotEmpty) {
      b.writeln('Top unresolved danger areas: ${[
        for (final s in spots) '${s.name} (score ${s.score}, ${s.items.length} hazards)'
      ].join('; ')}.');
    } else {
      b.writeln('There are no saved hazards yet.');
    }
    return b.toString();
  }

  String _clean(String t) {
    var s = t.replaceAll('**', '').replaceAll('__', '');
    s = s.replaceAll(RegExp(r'^\s*[\*\-]\s+', multiLine: true), '• ');
    s = s.replaceAll(RegExp(r'^#+\s*', multiLine: true), '');
    return s.trim();
  }

  bool _noNet(Object? e) {
    final s = (e ?? '').toString().toLowerCase();
    return s.contains('socket') || s.contains('network') || s.contains('host') ||
        s.contains('timeout');
  }

  String _offlineTag() =>
      langCtl.ur ? '(آف لائن جواب)' : '(Offline answer)';

  String _errText(Object? e) {
    final s = (e ?? '').toString().toLowerCase();
    if (s.contains('quota') || s.contains('429') || s.contains('rate limit')) {
      return tr('The free limit was reached. Please try again in a minute.');
    }
    if (s.contains('permission') || s.contains('403') || s.contains('not been used') || s.contains('not enabled')) {
      return tr('AI Logic is not enabled for this project. Enable it in the Firebase console (AI Services, AI Logic).');
    }
    final short = (e ?? '').toString();
    return '${tr('The assistant could not answer. Please try again.')}\n(${short.length > 140 ? short.substring(0, 140) : short})';
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _busy) return;
    setState(() {
      _msgs.add(_Msg(true, text));
      _busy = true;
      _input.clear();
    });
    _toEnd();

    // no cloud: answer from the built-in rules
    if (!appState.cloudReady || appState.offlineMode) {
      setState(() {
        _busy = false;
        _msgs.add(_Msg(false, offlineReply(text)));
      });
      _toEnd();
      return;
    }

    String? reply;
    Object? err;
    for (final name in _models) {
      try {
        final model = FirebaseAI.googleAI()
            .generativeModel(model: name, systemInstruction: Content.system(_system()));
        final chat = model.startChat(history: List<Content>.of(_hist));
        final res = await chat.sendMessage(Content.text(text)).timeout(const Duration(seconds: 40));
        final t = res.text;
        if (t != null && t.trim().isNotEmpty) {
          reply = _clean(t);
          break;
        }
        err = 'empty answer';
      } catch (e) {
        err = e;
        final s = e.toString().toLowerCase();
        // these will fail the same way with another model, so stop trying
        if (s.contains('quota') || s.contains('429') || s.contains('socket') ||
            s.contains('network') || s.contains('host') || s.contains('timeout') ||
            s.contains('permission') || s.contains('403')) {
          break;
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (reply != null) {
        _msgs.add(_Msg(false, reply));
        _hist.add(Content('user', [TextPart(text)]));
        _hist.add(Content.model([TextPart(reply)]));
        while (_hist.length > 12) {
          _hist.removeAt(0);
        }
      } else if (_noNet(err)) {
        _msgs.add(_Msg(false, '${_offlineTag()}\n${offlineReply(text)}'));
      } else {
        _msgs.add(_Msg(false, _errText(err), error: true));
      }
    });
    _toEnd();
  }

  Widget _bubble(String text, {required bool user, bool error = false}) {
    return Align(
      alignment: user ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .82),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: user ? kPurple : (error ? const Color(0xFFFFEBEE) : kLavender),
            borderRadius: BorderRadius.circular(18),
          ),
          child: SelectableText(
            text,
            style: TextStyle(
                color: user ? Colors.white : (error ? kMuted : null), height: 1.4),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appState, langCtl]),
      builder: (context, _) {
        final online = appState.cloudReady && !appState.offlineMode;
        final tips = [
          'How do I report a hazard?',
          'Which area is most dangerous?',
          'What is an alligator crack?',
          'Tips for driving on damaged roads',
        ];
        return Scaffold(
          appBar: AppBar(
            title: Text(tr('Ask SYNAPSE')),
            actions: [
              IconButton(
                tooltip: tr('Clear chat'),
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _msgs.clear();
                          _hist.clear();
                        }),
              ),
            ],
          ),
          body: Column(children: [
            if (!online)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                child: PCard(
                  color: kLavender,
                  child: Row(children: [
                    const Icon(Icons.cloud_off),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(
                            langCtl.ur
                                ? 'آف لائن اسسٹنٹ: تیار شدہ جوابات، اے آئی نہیں۔'
                                : 'Offline assistant: ready-made answers, not AI.',
                            style: const TextStyle(fontWeight: FontWeight.w600))),
                  ]),
                ),
              ),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                children: [
                  _bubble(
                      tr('Hi! I am the SYNAPSE X assistant. Ask me about road damage, safe driving, or how to use this app.'),
                      user: false),
                  if (_msgs.isEmpty)
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final q in tips)
                        ActionChip(
                          label: Text(tr(q)),
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: kBorder),
                          labelStyle: const TextStyle(color: kPurple, fontWeight: FontWeight.w600),
                          onPressed: () => _send(tr(q)),
                        ),
                    ]),
                  for (final m in _msgs) _bubble(m.text, user: m.user, error: m.error),
                  if (_busy)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: kPurple)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                online
                    ? tr('AI answers can be wrong. Do not use them for real safety decisions.')
                    : (langCtl.ur
                        ? 'حقیقی حفاظتی فیصلوں کے لیے ان جوابات پر انحصار نہ کریں۔'
                        : 'Do not rely on these answers for real safety decisions.'),
                style: const TextStyle(color: kMuted, fontSize: 11),
                textAlign: TextAlign.center,
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(
                          hintText: tr('Ask about road safety or this app...')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: kPurple),
                    onPressed: _busy ? null : () => _send(_input.text),
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                  ),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }
}

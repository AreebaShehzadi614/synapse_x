import 'dart:async';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../detector.dart';
import '../photo.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});
  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat(reverse: true);
  final Detector _det = Detector();
  CameraController? _cam;
  CameraImage? _lastFrame;
  String? _camError, _modelError;
  bool _modelReady = false, _running = false, _busy = false, _autoSave = true;
  double _thr = .35;
  int _ms = 0, _saved = 0;
  List<Detection> _dets = [];
  DateTime _lastSave = DateTime(2000);

  bool get _camReady => _cam != null && _cam!.value.isInitialized;

  @override
  void initState() {
    super.initState();
    _initCam();
    _initModel();
  }

  Future<void> _initCam() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) throw 'No camera';
      final back = cams.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => cams.first);
      final ctrl = CameraController(back, ResolutionPreset.medium,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
      await ctrl.initialize();
      if (!mounted) {
        ctrl.dispose();
        return;
      }
      setState(() => _cam = ctrl);
    } catch (e) {
      if (mounted) setState(() => _camError = 'Camera unavailable');
    }
  }

  Future<void> _initModel() async {
    try {
      await _det.init();
      if (mounted) setState(() => _modelReady = true);
    } catch (e) {
      if (mounted) setState(() => _modelError = 'Model failed to load: $e');
    }
  }

  Future<void> _toggle() async {
    if (!_camReady || !_modelReady) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(_modelError ?? _camError ?? 'Camera/model still loading...'))));
      return;
    }
    if (_running) {
      setState(() => _running = false);
      try {
        await _cam!.stopImageStream();
      } catch (_) {}
      if (mounted) setState(() => _dets = []);
    } else {
      setState(() => _running = true);
      await _cam!.startImageStream(_onFrame);
    }
  }

  Future<void> _onFrame(CameraImage img) async {
    if (_busy || !_running) return;
    _busy = true;
    _lastFrame = img;
    try {
      final sw = Stopwatch()..start();
      final res = await _det.detect(
          img, _cam!.description.sensorOrientation, _thr);
      if (!mounted || !_running) return;
      setState(() {
        _dets = res;
        _ms = sw.elapsedMilliseconds;
      });
      if (_autoSave && res.isNotEmpty) {
        final best = res.reduce((a, b) => a.conf > b.conf ? a : b);
        if (best.conf > .5 &&
            DateTime.now().difference(_lastSave).inSeconds > 6) {
          _lastSave = DateTime.now();
          _save(best);
        }
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _save(Detection d) async {
    // grab a photo of the current camera frame, with the detection box drawn
    Uint8List? jpg;
    final f = _lastFrame;
    if (f != null && f.planes.length >= 3 && _cam != null) {
      try {
        jpg = await compute(encodeFrameJpeg, <Object>[
          f.width,
          f.height,
          f.planes[0].bytesPerRow,
          f.planes[1].bytesPerRow,
          f.planes[1].bytesPerPixel ?? 1,
          _cam!.description.sensorOrientation,
          f.planes[0].bytes,
          f.planes[1].bytes,
          f.planes[2].bytes,
          <double>[d.box.left, d.box.top, d.box.right, d.box.bottom],
        ]);
      } catch (_) {}
    }
    final loc = await currentLocation();
    await appState.addHazard(d.name,
        loc: loc, source: 'AI Scan', conf: d.conf, photo: jpg);
    if (!mounted) return;
    setState(() => _saved++);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('{name} saved ({p}%)', {'name': tr(d.name), 'p': (d.conf * 100).toStringAsFixed(0)}) +
            (appState.offlineMode ? ' • ${tr('offline')}' : ''))));
  }

  @override
  void dispose() {
    _scan.dispose();
    _cam?.dispose();
    _det.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aspect = _camReady
        ? _cam!.value.previewSize!.height / _cam!.value.previewSize!.width
        : .75;
    final status = _modelError ??
        (_camError ??
            (!_modelReady
                ? 'Loading AI model...'
                : (_camReady ? 'YOLO11n V2 ready' : 'Starting camera...')));

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      children: [
        AspectRatio(
          aspectRatio: aspect,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Container(
              decoration: BoxDecoration(
                color: kLavender,
                border: Border.all(color: kPurple, width: 2),
                borderRadius: BorderRadius.circular(26),
              ),
              child: LayoutBuilder(builder: (context, c) {
                return Stack(children: [
                  if (_camReady)
                    Positioned.fill(child: CameraPreview(_cam!))
                  else
                    const Center(
                        child: Icon(Icons.videocam_outlined, size: 64, color: kPurple)),
                  if (_running)
                    AnimatedBuilder(
                      animation: _scan,
                      builder: (_, __) => Positioned(
                        top: _scan.value * (c.maxHeight - 4),
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                              color: kPurple.withOpacity(.8),
                              boxShadow: [BoxShadow(color: kPurple.withOpacity(.6), blurRadius: 12)]),
                        ),
                      ),
                    ),
                  for (final d in _dets)
                    Positioned(
                      left: d.box.left * c.maxWidth,
                      top: d.box.top * c.maxHeight,
                      width: d.box.width * c.maxWidth,
                      height: d.box.height * c.maxHeight,
                      child: Container(
                        decoration: BoxDecoration(
                            border: Border.all(color: riskColor(hazardTypes[d.name]!), width: 2.5),
                            borderRadius: BorderRadius.circular(4)),
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: Container(
                            color: riskColor(hazardTypes[d.name]!),
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            child: Text('${tr(d.name)} ${(d.conf * 100).toStringAsFixed(0)}%',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.circle, size: 10, color: _running ? Colors.red : kMuted),
                        const SizedBox(width: 6),
                        Text(_running ? tr('LIVE • {ms} ms', {'ms': _ms}) : tr('PAUSED'),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  ),
                ]);
              }),
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _toggle,
          icon: Icon(_running ? Icons.stop_rounded : Icons.play_arrow_rounded),
          label: Text(_running ? tr('Stop scanning') : tr('Start scanning')),
        ),
        const SizedBox(height: 6),
        Center(child: Text(tr(status), style: const TextStyle(color: kMuted, fontSize: 12))),
        const SizedBox(height: 10),
        PCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _autoSave,
              onChanged: (v) => setState(() => _autoSave = v),
              title: Text(tr('Auto-save with GPS'), style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr('Saved this session: {n}', {'n': _saved}), style: const TextStyle(color: kMuted)),
            ),
            Row(children: [
              Text(tr('Confidence'), style: TextStyle(fontWeight: FontWeight.w700)),
              Expanded(
                child: Slider(
                  value: _thr,
                  min: .2,
                  max: .7,
                  activeColor: kPurple,
                  inactiveColor: kBorder,
                  onChanged: (v) => setState(() => _thr = v),
                ),
              ),
              Text('${(_thr * 100).toStringAsFixed(0)}%', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
        SectionTitle(tr('Live detections')),
        if (_dets.isEmpty)
          PCard(child: Text(tr('No detections. Start scanning and point the camera at the road.'), style: const TextStyle(color: kMuted))),
        for (final d in _dets)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PCard(
              child: Row(children: [
                Icon(hazardIcon(d.name)),
                const SizedBox(width: 12),
                Expanded(child: Text(tr(d.name), style: const TextStyle(fontWeight: FontWeight.w800))),
                Text('${(d.conf * 100).toStringAsFixed(0)}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 10),
                RiskChip(hazardTypes[d.name]!),
                IconButton(icon: const Icon(Icons.save_alt_rounded), onPressed: () => _save(d)),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        Text(tr('Model accuracy is moderate (V2, mAP50 ≈ 0.40). Use it as a prototype, not for real safety decisions.'),
          style: TextStyle(color: kMuted, fontSize: 12),
        ),
      ],
    );
  }
}

import 'dart:async';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Rect;
import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:tflite_flutter/tflite_flutter.dart';

/// Same order as the YOLO11n training (data.yaml).
const modelClasses = <String>[
  'Longitudinal Crack',
  'Transverse Crack',
  'Alligator Crack',
  'Road Marking Wear',
  'Pothole',
];

class Detection {
  final int cls;
  final double conf;
  final Rect box; // fractions 0..1 of the upright camera frame
  const Detection(this.cls, this.conf, this.box);
  String get name => modelClasses[cls];
}

/// Runs the TFLite model in a background isolate so the UI never freezes.
class Detector {
  Isolate? _iso;
  SendPort? _send;
  final ReceivePort _recv = ReceivePort();
  Completer<List<Detection>>? _pending;
  bool ready = false;

  Future<void> init() async {
    final data = await rootBundle.load('assets/models/best.tflite');
    final bytes =
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final ready0 = Completer<SendPort>();
    _recv.listen((m) {
      if (m is SendPort) {
        if (!ready0.isCompleted) ready0.complete(m);
      } else if (m is List) {
        _pending?.complete(_decode(m.cast<double>()));
        _pending = null;
      } else if (m is String) {
        if (!ready0.isCompleted) {
          ready0.completeError(m);
        } else {
          _pending?.complete(const []);
          _pending = null;
        }
      }
    });
    _iso = await Isolate.spawn(
        _entry, [_recv.sendPort, TransferableTypedData.fromList([bytes])]);
    _send = await ready0.future.timeout(const Duration(seconds: 20));
    ready = true;
  }

  Future<List<Detection>> detect(CameraImage img, int rotation, double thr) {
    if (!ready || _pending != null || img.planes.length < 3) {
      return Future.value(const []);
    }
    _pending = Completer<List<Detection>>();
    _send!.send([
      img.width,
      img.height,
      img.planes[0].bytesPerRow,
      img.planes[1].bytesPerRow,
      img.planes[1].bytesPerPixel ?? 1,
      rotation,
      thr,
      img.planes[0].bytes,
      img.planes[1].bytes,
      img.planes[2].bytes,
    ]);
    return _pending!.future;
  }

  List<Detection> _decode(List<double> f) {
    final out = <Detection>[];
    for (var i = 0; i + 5 < f.length; i += 6) {
      out.add(Detection(
          f[i].toInt(), f[i + 1], Rect.fromLTRB(f[i + 2], f[i + 3], f[i + 4], f[i + 5])));
    }
    return out;
  }

  void dispose() {
    _iso?.kill(priority: Isolate.immediate);
    _recv.close();
    ready = false;
  }
}

// ---------------- background isolate ----------------

void _entry(List args) {
  final SendPort out = args[0] as SendPort;
  final bytes = (args[1] as TransferableTypedData).materialize().asUint8List();
  late Interpreter interp;
  try {
    interp = Interpreter.fromBuffer(bytes,
        options: InterpreterOptions()..threads = 4);
  } catch (e) {
    out.send('error: $e');
    return;
  }
  final port = ReceivePort();
  out.send(port.sendPort);
  port.listen((msg) {
    try {
      out.send(_infer(interp, msg as List));
    } catch (e) {
      out.send('error: $e');
    }
  });
}

List<double> _infer(Interpreter interp, List m) {
  final int w = m[0], h = m[1], yRow = m[2], uvRow = m[3], uvPix = m[4];
  final int rot = m[5];
  final double thr = m[6] as double;
  final Uint8List yp = m[7], up = m[8], vp = m[9];

  const int s = 640;
  final swap = rot == 90 || rot == 270;
  final pw = swap ? h : w; // upright frame size
  final ph = swap ? w : h;
  final scale = min(s / pw, s / ph);
  final nw = (pw * scale).round(), nh = (ph * scale).round();
  final dx = ((s - nw) / 2).floor(), dy = ((s - nh) / 2).floor();

  // NCHW float32 input, letterboxed with grey (114/255) like YOLO training.
  const plane = s * s;
  final input = Float32List(3 * plane);
  input.fillRange(0, input.length, 114 / 255);
  final yMax = yp.length - 1, uMax = up.length - 1, vMax = vp.length - 1;

  for (var oy = 0; oy < nh; oy++) {
    final py = min(ph - 1, (oy / scale).floor());
    for (var ox = 0; ox < nw; ox++) {
      final px = min(pw - 1, (ox / scale).floor());
      int sx, sy;
      if (rot == 90) {
        sx = py;
        sy = h - 1 - px;
      } else if (rot == 270) {
        sx = w - 1 - py;
        sy = px;
      } else {
        sx = px;
        sy = py;
      }
      final yv = yp[min(yMax, sy * yRow + sx)];
      final ui = (sy >> 1) * uvRow + (sx >> 1) * uvPix;
      final u = up[min(uMax, ui)] - 128;
      final v = vp[min(vMax, ui)] - 128;
      final r = (yv + 1.402 * v).clamp(0, 255);
      final g = (yv - 0.344136 * u - 0.714136 * v).clamp(0, 255);
      final b = (yv + 1.772 * u).clamp(0, 255);
      final idx = (oy + dy) * s + (ox + dx);
      input[idx] = r / 255;
      input[plane + idx] = g / 255;
      input[2 * plane + idx] = b / 255;
    }
  }

  interp.getInputTensor(0).data = input.buffer.asUint8List();
  interp.invoke();
  final raw = interp.getOutputTensor(0).data;
  const n = 8400;
  final o = Float32List.view(raw.buffer, raw.offsetInBytes, 9 * n);

  // Box values are normalised (0..1) for this export; guard for pixel values.
  var maxBox = 0.0;
  for (var a = 0; a < n; a++) {
    if (o[a] > maxBox) maxBox = o[a];
  }
  final mul = maxBox <= 2 ? s.toDouble() : 1.0;

  final cand = <List<double>>[];
  for (var a = 0; a < n; a++) {
    var best = 0, bs = 0.0;
    for (var c = 0; c < 5; c++) {
      final sc = o[(4 + c) * n + a];
      if (sc > bs) {
        bs = sc;
        best = c;
      }
    }
    if (bs < thr) continue;
    final cx = o[a] * mul, cy = o[n + a] * mul;
    final bw = o[2 * n + a] * mul, bh = o[3 * n + a] * mul;
    final l = ((cx - bw / 2 - dx) / scale / pw).clamp(0.0, 1.0);
    final t = ((cy - bh / 2 - dy) / scale / ph).clamp(0.0, 1.0);
    final r = ((cx + bw / 2 - dx) / scale / pw).clamp(0.0, 1.0);
    final b = ((cy + bh / 2 - dy) / scale / ph).clamp(0.0, 1.0);
    if (r - l < .01 || b - t < .01) continue;
    cand.add([best.toDouble(), bs, l, t, r, b]);
  }

  cand.sort((a, b) => b[1].compareTo(a[1]));
  final keep = <List<double>>[];
  for (final c in cand) {
    var ok = true;
    for (final k in keep) {
      if (k[0] == c[0] && _iou(k, c) > .45) {
        ok = false;
        break;
      }
    }
    if (ok) keep.add(c);
    if (keep.length >= 12) break;
  }
  return [for (final k in keep) ...k];
}

double _iou(List<double> a, List<double> b) {
  final il = max(a[2], b[2]), it = max(a[3], b[3]);
  final ir = min(a[4], b[4]), ib = min(a[5], b[5]);
  final iw = max(0.0, ir - il), ih = max(0.0, ib - it);
  final inter = iw * ih;
  final ua = (a[4] - a[2]) * (a[5] - a[3]) + (b[4] - b[2]) * (b[5] - b[3]) - inter;
  return ua <= 0 ? 0 : inter / ua;
}

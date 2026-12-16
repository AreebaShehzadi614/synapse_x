import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'state.dart';
import 'theme.dart';

/// Runs in a background isolate (via compute): camera YUV frame -> upright JPEG
/// with the detection box drawn on it.
Uint8List encodeFrameJpeg(List a) {
  final int w = a[0], h = a[1], yRow = a[2], uvRow = a[3], uvPix = a[4];
  final int rot = a[5];
  final Uint8List yp = a[6], up = a[7], vp = a[8];
  final box = (a[9] as List).cast<double>();

  final swap = rot == 90 || rot == 270;
  final ow = swap ? h : w; // upright size
  final oh = swap ? w : h;
  const outW = 480;
  final scale = outW / ow;
  final outH = (oh * scale).round();
  final image = img.Image(width: outW, height: outH);
  final yMax = yp.length - 1, uMax = up.length - 1, vMax = vp.length - 1;

  for (var y = 0; y < outH; y++) {
    final py = min(oh - 1, (y / scale).floor());
    for (var x = 0; x < outW; x++) {
      final px = min(ow - 1, (x / scale).floor());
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
      final r = (yv + 1.402 * v).clamp(0, 255).toInt();
      final g = (yv - 0.344136 * u - 0.714136 * v).clamp(0, 255).toInt();
      final b = (yv + 1.772 * u).clamp(0, 255).toInt();
      image.setPixelRgb(x, y, r, g, b);
    }
  }

  img.drawRect(
    image,
    x1: (box[0] * outW).round(),
    y1: (box[1] * outH).round(),
    x2: (box[2] * outW).round(),
    y2: (box[3] * outH).round(),
    color: img.ColorRgb8(229, 56, 59),
    thickness: 3,
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: 70));
}

/// Shows a hazard's photo (local file, or downloaded from the cloud on demand).
class HazardPhoto extends StatelessWidget {
  final Hazard h;
  const HazardPhoto(this.h, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!h.hasPhoto && h.photoPath.isEmpty) return const SizedBox.shrink();
    return FutureBuilder<Uint8List?>(
      future: appState.loadPhoto(h),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Container(
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: kLavender, borderRadius: BorderRadius.circular(14)),
            child: const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: kPurple)),
          );
        }
        final bytes = snap.data;
        if (bytes == null) {
          return const Text('Photo not available (offline?)',
              style: TextStyle(color: kMuted, fontSize: 12));
        }
        return GestureDetector(
          onTap: () => showDialog(
            context: context,
            builder: (_) => Dialog(
              backgroundColor: Colors.white,
              insetPadding: const EdgeInsets.all(12),
              child: InteractiveViewer(child: Image.memory(bytes)),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(bytes,
                height: 170, width: double.infinity, fit: BoxFit.cover),
          ),
        );
      },
    );
  }
}

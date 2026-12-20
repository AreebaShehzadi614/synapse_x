import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'i18n.dart';
import 'state.dart';

/// Builds a message with a Google Maps link and copies it, so the user can
/// paste it into WhatsApp, SMS, etc. (no extra plugin needed).
Future<void> shareHazard(BuildContext context, Hazard h) async {
  final text = '⚠ ${h.type} (${riskLabel(h.risk)})\n'
      '${h.place}\n'
      'https://www.google.com/maps?q=${h.lat.toStringAsFixed(6)},${h.lng.toStringAsFixed(6)}\n'
      '— SYNAPSE X';
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Location link copied. Paste it in WhatsApp or SMS.'))));
  }
}

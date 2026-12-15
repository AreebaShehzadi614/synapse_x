import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Risk { low, medium, high }

/// 5 YOLO classes + risk mapping (rule-based demo scoring).
const hazardTypes = <String, Risk>{
  'Pothole': Risk.high,
  'Alligator Crack': Risk.high,
  'Transverse Crack': Risk.medium,
  'Longitudinal Crack': Risk.medium,
  'Road Marking Wear': Risk.low,
};

Color riskColor(Risk r) => switch (r) {
      Risk.low => const Color(0xFF2E9E5B),
      Risk.medium => const Color(0xFFF59E0B),
      Risk.high => const Color(0xFFE5383B),
    };

String riskLabel(Risk r) => switch (r) {
      Risk.low => 'Low',
      Risk.medium => 'Medium',
      Risk.high => 'High',
    };

String statusLabel(String s) => switch (s) {
      'in_progress' => 'In progress',
      'fixed' => 'Fixed',
      _ => 'Open',
    };

Color statusColor(String s) => switch (s) {
      'in_progress' => const Color(0xFFF59E0B),
      'fixed' => const Color(0xFF2E9E5B),
      _ => const Color(0xFF6A1B9A),
    };

class LatLng {
  final double lat, lng;
  const LatLng(this.lat, this.lng);
}

class Hazard {
  final String id, type, place, note, source;
  String uid;
  String status;
  final Risk risk;
  final double lat, lng, conf;
  final DateTime time;
  bool synced;

  Hazard({
    required this.id,
    required this.type,
    required this.risk,
    required this.lat,
    required this.lng,
    required this.time,
    this.place = '',
    this.note = '',
    this.source = 'Citizen',
    this.conf = 1,
    this.synced = true,
    this.uid = '',
    this.status = 'open',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'risk': risk.index,
        'lat': lat,
        'lng': lng,
        'time': time.toIso8601String(),
        'place': place,
        'note': note,
        'source': source,
        'conf': conf,
        'synced': synced,
        'uid': uid,
        'status': status,
      };

  factory Hazard.fromJson(Map<String, dynamic> j) => Hazard(
        id: j['id'],
        type: j['type'],
        risk: Risk.values[j['risk']],
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        time: DateTime.parse(j['time']),
        place: j['place'] ?? '',
        note: j['note'] ?? '',
        source: j['source'] ?? 'Citizen',
        conf: (j['conf'] as num).toDouble(),
        synced: j['synced'] ?? true,
        uid: j['uid'] ?? '',
        status: j['status'] ?? 'open',
      );
}

String ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}

const _baseLat = 33.6844, _baseLng = 73.0479; // Islamabad fallback

Future<LatLng> currentLocation() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) throw 'off';
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied ||
        p == LocationPermission.deniedForever) {
      throw 'denied';
    }
    final pos = await Geolocator.getCurrentPosition()
        .timeout(const Duration(seconds: 6));
    return LatLng(pos.latitude, pos.longitude);
  } catch (_) {
    final r = Random();
    return LatLng(_baseLat + (r.nextDouble() - .5) * .03,
        _baseLng + (r.nextDouble() - .5) * .03);
  }
}

class AppState extends ChangeNotifier {
  bool loaded = false, loggedIn = false, offlineMode = false;
  bool alerts = true, syncing = false;
  bool authority = false;
  bool cloudReady = false; // set by main() when Firebase started OK
  String name = 'Guest', email = '', uid = '';
  List<Hazard> hazards = [];
  late SharedPreferences _p;

  int get pending => hazards.where((h) => !h.synced).length;
  int get highCount => hazards.where((h) => h.risk == Risk.high).length;
  bool get cloudUser => cloudReady && uid.isNotEmpty && !offlineMode;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    loggedIn = _p.getBool('loggedIn') ?? false;
    offlineMode = _p.getBool('offline') ?? false;
    alerts = _p.getBool('alerts') ?? true;
    authority = _p.getBool('authority') ?? false;
    name = _p.getString('name') ?? 'Guest';
    email = _p.getString('email') ?? '';
    uid = _p.getString('uid') ?? '';
    if (cloudReady && loggedIn && !offlineMode && uid.isNotEmpty) {
      try {
        if (FirebaseAuth.instance.currentUser == null) loggedIn = false;
      } catch (_) {}
    }
    final raw = _p.getString('hazards');
    if (raw != null) {
      hazards = (jsonDecode(raw) as List)
          .map((e) => Hazard.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      hazards = _seed();
      await _save();
    }
    loaded = true;
    notifyListeners();
    if (loggedIn && cloudUser) syncNow();
  }

  List<Hazard> _seed() {
    Hazard h(String type, String place, double dLat, double dLng, int hrs,
            {String src = 'AI Scan', double c = .9, bool synced = true}) =>
        Hazard(
          id: '${type.hashCode}$hrs',
          type: type,
          risk: hazardTypes[type]!,
          lat: _baseLat + dLat,
          lng: _baseLng + dLng,
          time: DateTime.now().subtract(Duration(hours: hrs)),
          place: place,
          source: src,
          conf: c,
          synced: synced,
        );
    return [
      h('Pothole', 'Faizabad Interchange', .012, .004, 2),
      h('Alligator Crack', 'Blue Area, Jinnah Ave', .004, -.006, 6, c: .87),
      h('Transverse Crack', 'Kashmir Highway', -.008, .01, 20, src: 'Citizen'),
      h('Road Marking Wear', 'Constitution Ave', .009, -.012, 30),
      h('Pothole', 'Murree Road', .02, .015, 52, src: 'Citizen'),
      h('Longitudinal Crack', 'IJP Road', -.015, .002, 75, c: .78),
      h('Pothole', 'Srinagar Highway', -.004, .02, 100),
      h('Alligator Crack', 'G-9 Markaz', .001, -.02, 130, src: 'Citizen'),
      h('Transverse Crack', 'Zero Point', .006, .001, 150),
    ];
  }

  Future<void> _save() async {
    await _p.setBool('loggedIn', loggedIn);
    await _p.setBool('offline', offlineMode);
    await _p.setBool('alerts', alerts);
    await _p.setBool('authority', authority);
    await _p.setString('name', name);
    await _p.setString('email', email);
    await _p.setString('uid', uid);
    await _p.setString(
        'hazards', jsonEncode(hazards.map((e) => e.toJson()).toList()));
  }

  // ---------------- Firebase Auth ----------------

  String _authMsg(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'Wrong email or password';
        case 'email-already-in-use':
          return 'This email is already registered. Please login.';
        case 'weak-password':
          return 'Password is too weak (min 6 characters)';
        case 'invalid-email':
          return 'Invalid email address';
        case 'network-request-failed':
          return 'No internet. You can use Offline Mode.';
        case 'too-many-requests':
          return 'Too many attempts. Try again later.';
      }
      return 'Login failed (${e.code})';
    }
    return 'Something went wrong. You can use Offline Mode.';
  }

  Future<void> _afterAuth(User u, String? displayName) async {
    loggedIn = true;
    offlineMode = false;
    uid = u.uid;
    email = u.email ?? '';
    name = (displayName != null && displayName.isNotEmpty)
        ? displayName
        : ((u.displayName ?? '').isNotEmpty ? u.displayName! : email.split('@').first);
    await _save();
    notifyListeners();
    syncNow();
  }

  /// Returns an error message, or null on success.
  Future<String?> signIn(String mail, String pass) async {
    if (!cloudReady) return 'Cloud is not available. Use Offline Mode.';
    try {
      final c = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: mail, password: pass);
      await _afterAuth(c.user!, null);
      return null;
    } catch (e) {
      return _authMsg(e);
    }
  }

  Future<String?> signUp(String n, String mail, String pass) async {
    if (!cloudReady) return 'Cloud is not available. Use Offline Mode.';
    try {
      final c = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: mail, password: pass);
      await c.user!.updateDisplayName(n);
      await _afterAuth(c.user!, n);
      return null;
    } catch (e) {
      return _authMsg(e);
    }
  }

  Future<void> continueOffline() async {
    loggedIn = true;
    offlineMode = true;
    name = 'Offline User';
    email = '';
    uid = '';
    await _save();
    notifyListeners();
  }

  Future<void> logout() async {
    if (cloudReady) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    loggedIn = false;
    offlineMode = false;
    uid = '';
    await _save();
    notifyListeners();
  }

  Future<void> setOffline(bool v) async {
    offlineMode = v;
    await _save();
    notifyListeners();
    if (!v && cloudUser) syncNow();
  }

  Future<void> setAlerts(bool v) async {
    alerts = v;
    await _save();
    notifyListeners();
  }

  // ---------------- hazards + cloud sync ----------------

  static const authorityCode = 'SYNAPSE-AUTH'; // demo only

  Future<bool> unlockAuthority(String code) async {
    if (code.trim() != authorityCode) return false;
    authority = true;
    await _save();
    notifyListeners();
    return true;
  }

  Future<void> lockAuthority() async {
    authority = false;
    await _save();
    notifyListeners();
  }

  Future<void> setStatus(String id, String status) async {
    final i = hazards.indexWhere((h) => h.id == id);
    if (i < 0) return;
    hazards[i].status = status;
    await _save();
    notifyListeners();
    if (cloudUser) {
      try {
        await FirebaseFirestore.instance
            .collection('hazards')
            .doc(id)
            .update({'status': status, 'statusBy': name})
            .timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
  }

  Future<void> addHazard(String type,
      {required LatLng loc,
      String note = '',
      String source = 'Citizen',
      double conf = 1,
      Risk? risk}) async {
    final h = Hazard(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: type,
      risk: risk ?? hazardTypes[type] ?? Risk.medium,
      lat: loc.lat,
      lng: loc.lng,
      time: DateTime.now(),
      place: '${loc.lat.toStringAsFixed(4)}, ${loc.lng.toStringAsFixed(4)}',
      note: note,
      source: source,
      conf: conf,
      uid: uid,
      synced: cloudReady ? false : !offlineMode,
    );
    hazards.insert(0, h);
    await _save();
    notifyListeners();
    if (cloudUser) {
      if (await _upload(h)) {
        await _save();
        notifyListeners();
      }
    }
  }

  Future<void> deleteHazard(String id) async {
    final idx = hazards.indexWhere((h) => h.id == id);
    final mine = idx >= 0 && hazards[idx].uid == uid && uid.isNotEmpty;
    hazards.removeWhere((h) => h.id == id);
    await _save();
    notifyListeners();
    if (mine && cloudUser) {
      try {
        await FirebaseFirestore.instance
            .collection('hazards')
            .doc(id)
            .delete()
            .timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
  }

  Future<bool> _upload(Hazard h) async {
    try {
      await FirebaseFirestore.instance
          .collection('hazards')
          .doc(h.id)
          .set({...h.toJson(), 'synced': true, 'uid': uid, 'by': name})
          .timeout(const Duration(seconds: 8));
      h.synced = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Uploads pending hazards, then downloads everyone's hazards (community).
  Future<bool> syncNow() async {
    if (!cloudUser || syncing) return false;
    syncing = true;
    notifyListeners();
    var ok = true;
    try {
      // one-time cleanup of local sample data from before cloud login
      if (!(_p.getBool('cloudInit') ?? false)) {
        hazards.removeWhere((h) => h.uid.isEmpty && h.synced);
        for (final h in hazards.where((h) => h.uid.isEmpty)) {
          h.uid = uid;
        }
        await _p.setBool('cloudInit', true);
      }
      for (final h in hazards.where((h) => !h.synced).toList()) {
        if (!await _upload(h)) ok = false;
      }
      final snap = await FirebaseFirestore.instance
          .collection('hazards')
          .orderBy('time', descending: true)
          .limit(300)
          .get()
          .timeout(const Duration(seconds: 15));
      final known = {for (final h in hazards) h.id: h};
      for (final d in snap.docs) {
        if (known.containsKey(d.id)) {
          final st = d.data()['status'];
          if (st is String) known[d.id]!.status = st;
          continue;
        }
        try {
          final data = Map<String, dynamic>.from(d.data());
          data['id'] = d.id;
          data['synced'] = true;
          final h = Hazard.fromJson(data);
          if (h.uid != uid) {
            hazards.add(Hazard(
              id: h.id, type: h.type, risk: h.risk, lat: h.lat, lng: h.lng,
              time: h.time, place: h.place, note: h.note,
              source: 'Community', conf: h.conf, synced: true, uid: h.uid, status: h.status,
            ));
          } else {
            hazards.add(h);
          }
        } catch (_) {}
      }
      hazards.sort((a, b) => b.time.compareTo(a.time));
    } catch (_) {
      ok = false;
    }
    syncing = false;
    await _save();
    notifyListeners();
    return ok;
  }

  List<int> weeklyCounts() {
    final now = DateTime.now();
    return List.generate(7, (i) {
      final d = now.subtract(Duration(days: 6 - i));
      return hazards
          .where((h) =>
              h.time.year == d.year &&
              h.time.month == d.month &&
              h.time.day == d.day)
          .length;
    });
  }
}

final appState = AppState();

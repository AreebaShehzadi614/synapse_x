import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'i18n.dart';
import 'notifications.dart';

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
      Risk.low => tr('Low'),
      Risk.medium => tr('Medium'),
      Risk.high => tr('High'),
    };

String statusLabel(String s) => switch (s) {
      'in_progress' => tr('In progress'),
      'fixed' => tr('Fixed'),
      _ => tr('Open'),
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
  String photoPath;
  bool hasPhoto;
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
    this.photoPath = '',
    this.hasPhoto = false,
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
        'photoPath': photoPath,
        'hasPhoto': hasPhoto,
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
        photoPath: j['photoPath'] ?? '',
        hasPhoto: j['hasPhoto'] ?? false,
      );
}

String ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return tr('just now');
  if (d.inMinutes < 60) return tr('{n}m ago', {'n': d.inMinutes});
  if (d.inHours < 24) return tr('{n}h ago', {'n': d.inHours});
  return tr('{n}d ago', {'n': d.inDays});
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

double haversineM(double la1, double ln1, double la2, double ln2) {
  const r = 6371000.0;
  double rad(double d) => d * pi / 180;
  final dLat = rad(la2 - la1), dLng = rad(ln2 - ln1);
  final a = pow(sin(dLat / 2), 2) +
      cos(rad(la1)) * cos(rad(la2)) * pow(sin(dLng / 2), 2);
  return 2 * r * asin(sqrt(a));
}

class AppState extends ChangeNotifier {
  bool loaded = false, loggedIn = false, offlineMode = false;
  bool alerts = true, syncing = false;
  bool authority = false;
  bool cloudReady = false; // set by main() when Firebase started OK
  String name = 'Guest', email = '', uid = '';
  List<Hazard> hazards = [];
  late SharedPreferences _p;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _watch;
  bool _firstSnap = true;
  bool _gsiReady = false;

  int get pending => hazards.where((h) => !h.synced).length;
  int get highCount => hazards.where((h) => h.risk == Risk.high).length;
  bool get cloudUser => cloudReady && uid.isNotEmpty && !offlineMode;

  // ---------------- profile name + photo ----------------

  String get _who => uid.isEmpty ? 'local' : uid;

  /// Profile photo of the current account (stays on this phone only).
  String get avatarPath => _p.getString('avatar_$_who') ?? '';

  Future<void> setName(String v) async {
    final n = v.trim();
    if (n.isEmpty) return;
    name = n;
    await _p.setString('name_$_who', n);
    await _save();
    notifyListeners();
    if (cloudUser) {
      try {
        await FirebaseAuth.instance.currentUser
            ?.updateDisplayName(n)
            .timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
  }

  /// Pass null to remove the photo.
  Future<void> setAvatar(Uint8List? bytes) async {
    final old = avatarPath;
    if (bytes == null) {
      await _p.remove('avatar_$_who');
    } else {
      final dir = await getApplicationDocumentsDirectory();
      // a new file name each time, so the old picture is not shown from cache
      final f = File(
          '${dir.path}/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await f.writeAsBytes(bytes);
      await _p.setString('avatar_$_who', f.path);
    }
    if (old.isNotEmpty) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
    notifyListeners();
  }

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
      // one-time clean up: remove the old built-in sample hazards
      if (!(_p.getBool('seedRemoved') ?? false)) {
        const demoPlaces = {
          'Faizabad Interchange', 'Blue Area, Jinnah Ave', 'Kashmir Highway',
          'Constitution Ave', 'Murree Road', 'IJP Road', 'Srinagar Highway',
          'G-9 Markaz', 'Zero Point',
        };
        hazards.removeWhere((h) => h.uid.isEmpty && h.synced && demoPlaces.contains(h.place));
        await _p.setBool('seedRemoved', true);
        await _save();
      }
    } else {
      hazards = []; // start empty: only real reports and detections
      await _p.setBool('seedRemoved', true);
      await _save();
    }
    loaded = true;
    notifyListeners();
    if (loggedIn && cloudUser) {
      syncNow();
      startWatch();
      checkAuthority();
    } else if (authority) {
      authority = false;
      await _save();
    }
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
        case 'account-exists-with-different-credential':
          return 'This email is registered with a password. Login with email.';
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
    name = _p.getString('name_$uid') ??
        ((displayName != null && displayName.isNotEmpty)
            ? displayName
            : ((u.displayName ?? '').isNotEmpty
                ? u.displayName!
                : email.split('@').first));
    await _save();
    notifyListeners();
    syncNow();
    startWatch();
    checkAuthority();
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

  /// Google login: phone's account picker -> Google ID token -> Firebase.
  Future<String?> signInWithGoogle() async {
    if (!cloudReady) return 'Cloud is not available. Use Offline Mode.';
    try {
      if (!_gsiReady) {
        await GoogleSignIn.instance.initialize();
        _gsiReady = true;
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        return 'Google gave no token. Re-download google-services.json.';
      }
      final cred = GoogleAuthProvider.credential(idToken: idToken);
      final c = await FirebaseAuth.instance.signInWithCredential(cred);
      await _afterAuth(c.user!, null);
      return null;
    } catch (e) {
      if (e is FirebaseAuthException) return _authMsg(e);
      final t = e.toString().toLowerCase();
      if (t.contains('cancel')) return 'Google sign-in was cancelled';
      if (t.contains('serverclientid') || t.contains('clientconfiguration')) {
        return 'Google setup incomplete. Re-download google-services.json.';
      }
      final msg = e.toString();
      return 'Google sign-in failed: ${msg.length > 90 ? msg.substring(0, 90) : msg}';
    }
  }

  // ---------------- live hazard notifications ----------------

  void startWatch() {
    stopWatch();
    if (!cloudUser || !alerts) return;
    _firstSnap = true;
    try {
      _watch = FirebaseFirestore.instance
          .collection('hazards')
          .orderBy('time', descending: true)
          .limit(50)
          .snapshots()
          .listen(_onSnap, onError: (_) {});
    } catch (_) {}
  }

  void stopWatch() {
    _watch?.cancel();
    _watch = null;
  }

  Future<void> _onSnap(QuerySnapshot<Map<String, dynamic>> snap) async {
    if (_firstSnap) {
      _firstSnap = false;
      return;
    }
    LatLng? me;
    var changed = false;
    for (final c in snap.docChanges) {
      final d = c.doc.data();
      if (d == null) continue;
      final id = c.doc.id;
      if (c.type == DocumentChangeType.added) {
        if (hazards.any((h) => h.id == id)) continue;
        try {
          final h = Hazard.fromJson({...d, 'id': id, 'synced': true});
          if (h.uid == uid) continue;
          hazards.insert(
            0,
            Hazard(
              id: h.id, type: h.type, risk: h.risk, lat: h.lat, lng: h.lng,
              time: h.time, place: h.place, note: h.note, source: 'Community',
              conf: h.conf, synced: true, uid: h.uid, status: h.status, hasPhoto: h.hasPhoto,
            ),
          );
          changed = true;
          final fresh = DateTime.now().difference(h.time).inMinutes < 30;
          if (alerts && fresh && h.risk != Risk.low) {
            me ??= await currentLocation();
            final m = haversineM(me.lat, me.lng, h.lat, h.lng);
            if (m <= 3000) {
              final dist = m < 1000
                  ? '${m.round()} m'
                  : '${(m / 1000).toStringAsFixed(1)} km';
              Notifier.show(
                tr(h.risk == Risk.high ? 'High-risk {type} nearby' : 'New {type} nearby',
                    {'type': tr(h.type)}),
                tr('{dist} from you. Drive carefully.', {'dist': dist}),
              );
            }
          }
        } catch (_) {}
      } else if (c.type == DocumentChangeType.modified) {
        final i = hazards.indexWhere((h) => h.id == id);
        final st = d['status'];
        if (i < 0 || st is! String || st == hazards[i].status) continue;
        hazards[i].status = st;
        changed = true;
        if (alerts && hazards[i].uid == uid && uid.isNotEmpty) {
          Notifier.show(tr('Your report was updated'),
              tr('{type} is now: {status}', {'type': tr(hazards[i].type), 'status': statusLabel(st)}));
        }
      }
    }
    if (changed) {
      await _save();
      notifyListeners();
    }
  }

  Future<void> continueOffline() async {
    loggedIn = true;
    offlineMode = true;
    name = _p.getString('name_local') ?? 'Offline User';
    email = '';
    uid = '';
    await _save();
    notifyListeners();
  }

  Future<void> logout() async {
    stopWatch();
    if (_gsiReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    if (cloudReady) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    loggedIn = false;
    offlineMode = false;
    authority = false;
    uid = '';
    await _save();
    notifyListeners();
  }

  Future<void> setOffline(bool v) async {
    offlineMode = v;
    await _save();
    notifyListeners();
    if (v) {
      stopWatch();
    } else if (cloudUser) {
      syncNow();
      startWatch();
    }
  }

  Future<void> setAlerts(bool v) async {
    alerts = v;
    await _save();
    notifyListeners();
    if (v) {
      startWatch();
    } else {
      stopWatch();
    }
  }

  // ---------------- hazards + cloud sync ----------------

  final Map<String, Uint8List> _photoCache = {};

  Future<File> _photoFile(String id) async {
    final dir = await getApplicationDocumentsDirectory();
    final d = Directory('${dir.path}/photos');
    if (!await d.exists()) await d.create(recursive: true);
    return File('${d.path}/$id.jpg');
  }

  /// Local file first; otherwise download from the cloud once and cache it.
  Future<Uint8List?> loadPhoto(Hazard h) async {
    final c = _photoCache[h.id];
    if (c != null) return c;
    try {
      if (h.photoPath.isNotEmpty) {
        final f = File(h.photoPath);
        if (await f.exists()) {
          final b = await f.readAsBytes();
          _photoCache[h.id] = b;
          return b;
        }
      }
      if (h.hasPhoto && cloudUser) {
        final doc = await FirebaseFirestore.instance
            .collection('photos')
            .doc(h.id)
            .get()
            .timeout(const Duration(seconds: 12));
        final data = doc.data()?['data'];
        if (data is String) {
          final b = base64Decode(data);
          _photoCache[h.id] = b;
          try {
            final f = await _photoFile(h.id);
            await f.writeAsBytes(b);
            h.photoPath = f.path;
            await _save();
          } catch (_) {}
          return b;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Authority access is real: it exists only if the administrator created
  /// a document authorities/<uid> in Firestore for this account.
  Future<void> checkAuthority() async {
    var ok = false;
    if (cloudUser) {
      try {
        final d = await FirebaseFirestore.instance
            .collection('authorities')
            .doc(uid)
            .get()
            .timeout(const Duration(seconds: 8));
        ok = d.exists;
      } catch (_) {
        ok = authority; // no internet: keep the last known answer
      }
    }
    if (ok != authority) {
      authority = ok;
      await _save();
      notifyListeners();
    }
  }

  Future<void> setStatus(String id, String status) async {
    if (!authority) return;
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
      Risk? risk,
      Uint8List? photo}) async {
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
    if (photo != null) {
      try {
        final f = await _photoFile(h.id);
        await f.writeAsBytes(photo);
        h.photoPath = f.path;
        h.hasPhoto = true;
        _photoCache[h.id] = photo;
      } catch (_) {}
    }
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
      try {
        await FirebaseFirestore.instance
            .collection('photos')
            .doc(id)
            .delete()
            .timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
  }

  Future<bool> _upload(Hazard h) async {
    try {
      if (h.hasPhoto && h.photoPath.isNotEmpty) {
        final pf = File(h.photoPath);
        if (await pf.exists()) {
          await FirebaseFirestore.instance.collection('photos').doc(h.id).set({
            'data': base64Encode(await pf.readAsBytes()),
            'uid': uid,
            'time': h.time.toIso8601String(),
          }).timeout(const Duration(seconds: 15));
        }
      }
      await FirebaseFirestore.instance
          .collection('hazards')
          .doc(h.id)
          .set({...(h.toJson()..remove('photoPath')), 'synced': true, 'uid': uid, 'by': name})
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
              source: 'Community', conf: h.conf, synced: true, uid: h.uid, status: h.status, hasPhoto: h.hasPhoto,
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

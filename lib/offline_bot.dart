import 'i18n.dart';
import 'screens/safe_route.dart';
import 'state.dart';

/// Rule-based assistant used without internet. This is keyword matching, not AI.
String offlineReply(String question) {
  final q = question.toLowerCase();
  final urdu = RegExp(r'[\u0600-\u06FF]').hasMatch(q);
  final roman = !urdu &&
      RegExp(r'\b(kya|kia|hai|hain|kaise|kese|kitne|kitni|kaunsa|konsa|mein|karun|karon|karen|batao|sadak|gadd?ha|gadd?he|khatarna+k)\b')
          .hasMatch(q);

  // answer in the language of the question
  String say(String en, String ro, String ur) =>
      urdu || (langCtl.ur && !roman) ? ur : (roman ? ro : en);

  // Latin keys must start a word; Urdu keys can be anywhere
  bool has(List<String> keys) => keys.any((k) => RegExp(r'^[a-z0-9]').hasMatch(k)
      ? RegExp('(^|[^a-z0-9])$k').hasMatch(q)
      : q.contains(k));

  if (has(['emergency', 'accident', 'hadsa', 'حادثہ', 'ایمرجنسی'])) {
    return say(
        'In an emergency call Rescue 1122 or Police 15. Move to a safe place if you can.',
        'Emergency mein Rescue 1122 ya Police 15 ko call karein. Ho sake to mehfooz jagah par ho jayen.',
        'ایمرجنسی میں ریسکیو 1122 یا پولیس 15 کو کال کریں۔ ہو سکے تو محفوظ جگہ پر ہو جائیں۔');
  }

  final hs = appState.hazards;
  if (has(['how many', 'kitne', 'kitni', 'total', 'count', 'کتنے', 'کتنی'])) {
    final high = hs.where((h) => h.risk == Risk.high).length;
    final fixed = hs.where((h) => h.status == 'fixed').length;
    return say(
        'Saved hazards: ${hs.length}. High risk: $high. Fixed: $fixed. Pending sync: ${appState.pending}.',
        'Saved hazards: ${hs.length}. High risk: $high. Theek ho chuke: $fixed. Sync baqi: ${appState.pending}.',
        'محفوظ خطرات: ${hs.length}۔ زیادہ خطرے والے: $high۔ مرمت شدہ: $fixed۔ سنک باقی: ${appState.pending}۔');
  }

  if (has(['dangerous', 'worst', 'hotspot', 'khatarna', 'خطرناک'])) {
    final spots = buildHotspots(hs.where((h) => h.status != 'fixed').toList());
    if (spots.isEmpty) {
      return say(
          'There are no unresolved hazards saved yet.',
          'Abhi koi aisa hazard saved nahi jo theek hona baqi ho.',
          'ابھی کوئی غیر مرمت شدہ خطرہ محفوظ نہیں۔');
    }
    final s = spots.first;
    return say(
        'The most dangerous saved area is ${s.name} (score ${s.score}, hazards: ${s.items.length}).',
        'Sab se khatarnaak saved area ${s.name} hai (score ${s.score}, hazards: ${s.items.length}).',
        'سب سے خطرناک محفوظ علاقہ ${s.name} ہے (اسکور ${s.score}، خطرات: ${s.items.length})۔');
  }

  if (has(['driv', 'tips', 'rain', 'barish', 'chala', 'ڈرائیو', 'ڈرائیونگ', 'چلائ', 'بارش'])) {
    return say(
        'Slow down, keep more distance, hold the steering firmly and avoid sudden braking or swerving. In rain, water can hide deep potholes.',
        'Raftaar kam rakhein, faasla zyada rakhein, steering mazbooti se pakrein aur achanak brake ya mor se bachein. Barish mein pani gehre gaddhe chhupa sakta hai.',
        'رفتار کم رکھیں، فاصلہ زیادہ رکھیں، اسٹیئرنگ مضبوطی سے پکڑیں اور اچانک بریک یا موڑ سے بچیں۔ بارش میں پانی گہرے گڑھے چھپا سکتا ہے۔');
  }

  if (has(['report', 'رپورٹ'])) {
    return say(
        'Open the Reports tab, press Report hazard, choose type and severity, add a note or photo, then submit. Offline reports sync later.',
        'Reports tab kholein, Report hazard dabayen, type aur severity chunein, note ya photo lagayen aur submit karein. Offline report baad mein sync hoti hai.',
        'رپورٹس ٹیب کھولیں، رپورٹ کا بٹن دبائیں، قسم اور شدت چنیں، نوٹ یا تصویر لگائیں اور جمع کریں۔ آف لائن رپورٹ بعد میں سنک ہوتی ہے۔');
  }

  if (has(['offline', 'sync', 'آف لائن', 'سنک'])) {
    return say(
        'Offline mode saves reports on this phone. Later turn it off, log in online and press Sync now in Profile.',
        'Offline mode mein reports isi phone mein save hoti hain. Baad mein isay band karein, online login karein aur Profile mein Sync now dabayen.',
        'آف لائن موڈ میں رپورٹس اسی فون میں محفوظ ہوتی ہیں۔ بعد میں اسے بند کریں، آن لائن لاگ اِن کریں اور پروفائل میں سنک کریں۔');
  }

  if (has(['scan', 'camera', 'detect', 'اسکین', 'کیمرہ'])) {
    return say(
        'Open the Scan tab and point the camera at the road. Detection runs on the phone, without internet. It can miss damage or give false alarms.',
        'Scan tab kholein aur camera sadak ki taraf karein. Detection phone par hoti hai, internet ke baghair. Kabhi miss ya ghalat bhi ho sakti hai.',
        'اسکین ٹیب کھولیں اور کیمرہ سڑک کی طرف کریں۔ پہچان فون پر ہی ہوتی ہے۔ کبھی چھوٹ یا غلط بھی ہو سکتی ہے۔');
  }

  if (has(['alligator', 'magarmach', 'jaal', 'جال'])) {
    return say(
        'An alligator crack is a net of connected cracks, like reptile skin. It usually means the road layers are failing. The app marks it High risk.',
        'Alligator crack jaal jaisi juri hui daraarein hoti hain. Aksar sadak ki neeche wali tehein kamzor hone ki nishani hai. App isay High risk maanti hai.',
        'جال نما دراڑ آپس میں جڑی دراڑوں کا جال ہوتی ہے۔ یہ اکثر سڑک کی نچلی تہوں کی کمزوری کی نشانی ہے۔ ایپ اسے زیادہ خطرہ مانتی ہے۔');
  }

  if (has(['pothole', 'gadd', 'khadd', 'گڑھ'])) {
    return say(
        'A pothole is a hole in the road surface. It can damage tyres and cause loss of control. The app marks it High risk.',
        'Pothole sadak ka gaddha hota hai. Is se tyre kharab ho sakta hai aur gaadi be-qaabu ho sakti hai. App isay High risk maanti hai.',
        'گڑھا سڑک کی سطح میں سوراخ ہوتا ہے۔ اس سے ٹائر خراب ہو سکتا ہے اور گاڑی بے قابو ہو سکتی ہے۔ ایپ اسے زیادہ خطرہ مانتی ہے۔');
  }

  if (has(['transverse', 'longitudinal', 'crack', 'daraa?r', 'دراڑ'])) {
    return say(
        'A transverse crack runs across the road and a longitudinal crack runs along it. The app marks both Medium risk.',
        'Transverse crack sadak ke aar paar hota hai aur longitudinal sadak ki lambai mein. App dono ko Medium risk maanti hai.',
        'آڑی دراڑ سڑک کے آر پار ہوتی ہے اور طولی دراڑ سڑک کی لمبائی میں۔ ایپ دونوں کو درمیانہ خطرہ مانتی ہے۔');
  }

  if (has(['route', 'map', 'rasta', 'راستہ', 'نقشہ'])) {
    return say(
        'The Map tab shows saved hazards. Safe Route on the Dashboard checks a route. Without internet it uses a straight line, and map tiles may not load.',
        'Map tab saved hazards dikhata hai. Dashboard ka Safe Route raasta check karta hai. Internet ke baghair seedhi line use hoti hai aur map ki tasveer shayad load na ho.',
        'نقشہ ٹیب محفوظ خطرات دکھاتا ہے۔ ڈیش بورڈ کا Safe Route راستہ چیک کرتا ہے۔ انٹرنیٹ کے بغیر سیدھی لکیر استعمال ہوتی ہے۔');
  }

  if (has(['hello', r'hi\b', 'salam', 'assalam', 'سلام'])) {
    return say(
        'Hello! Ask me about road damage, safe driving or this app.',
        'Salam! Sadak ki kharabi, mehfooz driving ya is app ke baare mein poochein.',
        'السلام علیکم! سڑک کی خرابی، محفوظ ڈرائیونگ یا اس ایپ کے بارے میں پوچھیں۔');
  }

  return say(
      'I am offline and can only answer some questions: reporting, scanning, road damage types, driving tips, hazard counts and the most dangerous area.',
      'Main offline hoon aur kuch hi sawalon ka jawab de sakta hoon: report, scan, sadak ki kharabi ki qisam, driving tips, hazards ki ginti aur sab se khatarnaak area.',
      'میں آف لائن ہوں اور کچھ ہی سوالوں کا جواب دے سکتا ہوں: رپورٹ، اسکین، سڑک کی خرابی کی اقسام، ڈرائیونگ کے مشورے، خطرات کی گنتی اور سب سے خطرناک علاقہ۔');
}

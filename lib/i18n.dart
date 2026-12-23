import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the chosen language (English / Urdu) and remembers it.
class LangController extends ChangeNotifier {
  bool ur = false;

  TextDirection get dir => ur ? TextDirection.rtl : TextDirection.ltr;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      ur = p.getBool('lang_ur') ?? false;
    } catch (_) {}
  }

  Future<void> set(bool urdu) async {
    ur = urdu;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('lang_ur', urdu);
    } catch (_) {}
  }
}

final langCtl = LangController();

/// Translate an English text. Unknown texts stay English.
/// Use {name} placeholders and pass args: tr('{n} report(s)', {'n': 3})
String tr(String en, [Map<String, Object>? args]) {
  var s = langCtl.ur ? (_ur[en] ?? en) : en;
  args?.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

/// Rebuilds its child whenever the language changes.
class LangBuilder extends StatelessWidget {
  final WidgetBuilder builder;
  const LangBuilder({super.key, required this.builder});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: langCtl,
        builder: (ctx, _) => builder(ctx),
      );
}

const Map<String, String> _ur = {
  // ---- login ----
  'Making Roads Smarter. Making Journeys Safer.': 'سڑکوں کو ذہین بنائیں۔ سفر کو محفوظ بنائیں۔',
  'Login': 'لاگ اِن',
  'Sign Up': 'سائن اپ',
  'Full name': 'پورا نام',
  'Enter your name': 'اپنا نام درج کریں',
  'Email': 'ای میل',
  'Enter a valid email': 'درست ای میل درج کریں',
  'Password': 'پاس ورڈ',
  'Minimum 6 characters': 'کم از کم 6 حروف',
  'Create account': 'اکاؤنٹ بنائیں',
  'Continue with Google': 'گوگل کے ساتھ جاری رکھیں',
  'or': 'یا',
  'Continue in Offline Mode': 'آف لائن موڈ میں جاری رکھیں',
  'Offline mode saves hazards on your device and syncs them later.':
      'آف لائن موڈ میں خطرات آپ کے فون میں محفوظ ہوتے ہیں اور بعد میں سنک ہو جاتے ہیں۔',
  // ---- profile ----
  'Profile & Settings': 'پروفائل اور سیٹنگز',
  'Local profile (no account)': 'مقامی پروفائل (اکاؤنٹ کے بغیر)',
  'Preferences': 'ترجیحات',
  'Language': 'زبان',
  'Offline mode': 'آف لائن موڈ',
  'Save data on device only': 'ڈیٹا صرف فون میں محفوظ کریں',
  'Hazard alerts': 'خطرے کے الرٹس',
  'Nearby & high-risk warnings': 'قریبی اور زیادہ خطرے والی وارننگز',
  'Data sync': 'ڈیٹا سنک',
  '{n} report(s) pending sync': '{n} رپورٹ سنک ہونے کی منتظر',
  'Turn off offline mode to sync': 'سنک کے لیے آف لائن موڈ بند کریں',
  'Sync now': 'ابھی سنک کریں',
  'All reports synced': 'تمام رپورٹس سنک ہو گئیں',
  'Authority': 'اتھارٹی',
  'Authority access': 'اتھارٹی رسائی',
  'Authority access enabled': 'اتھارٹی رسائی فعال ہے',
  'For municipal / road department staff': 'میونسپل / محکمہ سڑکات کے عملے کے لیے',
  'Open authority dashboard': 'اتھارٹی ڈیش بورڈ کھولیں',
  'Disable authority access': 'اتھارٹی رسائی بند کریں',
  'Enter access code': 'رسائی کوڈ درج کریں',
  'Access code': 'رسائی کوڈ',
  'Cancel': 'منسوخ کریں',
  'Unlock': 'کھولیں',
  'Wrong access code': 'غلط رسائی کوڈ',
  'About': 'تعارف',
  'Logout': 'لاگ آؤٹ',
  'SYNAPSE X v1.0\nAI Detection + GPS Intelligence + Community Reporting + Predictive Road Safety + 3D Visualization.':
      'SYNAPSE X v1.0\nاے آئی ڈیٹیکشن + جی پی ایس انٹیلیجنس + کمیونٹی رپورٹنگ + پیش گوئی پر مبنی سڑک کی حفاظت + تھری ڈی ویژولائزیشن۔',
  // ---- shared ----
  'Low': 'کم',
  'Medium': 'درمیانہ',
  'High': 'زیادہ',
  'Open': 'کھلا',
  'In progress': 'جاری',
  'Fixed': 'مرمت شدہ',
  'just now': 'ابھی ابھی',
  '{n}m ago': '{n} منٹ پہلے',
  '{n}h ago': '{n} گھنٹے پہلے',
  '{n}d ago': '{n} دن پہلے',
  'Pothole': 'گڑھا',
  'Alligator Crack': 'جال نما دراڑ',
  'Transverse Crack': 'عرضی دراڑ',
  'Longitudinal Crack': 'طولی دراڑ',
  'Road Marking Wear': 'سڑک کی لکیروں کی گھساوٹ',
  'AI Scan': 'اے آئی اسکین',
  'Citizen': 'شہری',
  'Community': 'کمیونٹی',
  // ---- home ----
  'Dashboard': 'ڈیش بورڈ',
  'AI Scanner': 'اے آئی اسکینر',
  'Hazard Map': 'خطرات کا نقشہ',
  '3D Digital Twin': 'تھری ڈی ڈیجیٹل ٹوئن',
  'Reports': 'رپورٹس',
  'Offline': 'آف لائن',
  'Online': 'آن لائن',
  'Home': 'ہوم',
  'Scan': 'اسکین',
  'Map': 'نقشہ',
  '3D Twin': 'تھری ڈی ٹوئن',
  // ---- dashboard ----
  'Hello, {name} 👋': 'السلام علیکم، {name} 👋',
  'Your road intelligence overview': 'آپ کی سڑک کی معلومات کا خلاصہ',
  'Offline mode: {n} report(s) saved on device, waiting to sync.': 'آف لائن موڈ: {n} رپورٹ فون میں محفوظ ہیں اور سنک کی منتظر ہیں۔',
  'Total hazards': 'کل خطرات',
  'High risk': 'زیادہ خطرہ',
  'Pending sync': 'سنک باقی',
  'This week': 'اس ہفتے',
  'Quick actions': 'فوری عمل',
  'Scan road': 'سڑک اسکین کریں',
  'Hazard map': 'خطرات کا نقشہ',
  '3D twin': 'تھری ڈی ٹوئن',
  'Report': 'رپورٹ',
  'Safe Route & Hotspots': 'محفوظ راستہ اور ہاٹ سپاٹس',
  'Ranked danger zones and route risk check': 'خطرناک علاقوں کی درجہ بندی اور راستے کے خطرے کی جانچ',
  'Weekly detection trend': 'ہفتہ وار شناخت کا رجحان',
  'Risk distribution': 'خطرے کی تقسیم',
  'High-risk hotspots': 'زیادہ خطرے والے مقامات',
  'View map': 'نقشہ دیکھیں',
  'No high-risk hazards 🎉': 'کوئی زیادہ خطرے والا خطرہ نہیں 🎉',
  // ---- reports ----
  'Report hazard': 'خطرے کی رپورٹ کریں',
  'All': 'سب',
  'No reports': 'کوئی رپورٹ نہیں',
  'Report a hazard': 'خطرے کی رپورٹ بھیجیں',
  'Hazard type': 'خطرے کی قسم',
  'Severity': 'شدت',
  'Note (optional)': 'نوٹ (اختیاری)',
  'GPS location will be attached automatically': 'جی پی ایس لوکیشن خود بخود شامل ہو جائے گی',
  'Saved offline. Will sync later.': 'آف لائن محفوظ ہو گیا۔ بعد میں سنک ہو گا۔',
  'Hazard reported': 'خطرے کی رپورٹ ہو گئی',
  'Submit report': 'رپورٹ جمع کرائیں',
  // ---- scanner ----
  'Camera unavailable': 'کیمرہ دستیاب نہیں',
  'Camera/model still loading...': 'کیمرہ / ماڈل ابھی لوڈ ہو رہا ہے...',
  'Loading AI model...': 'اے آئی ماڈل لوڈ ہو رہا ہے...',
  'YOLO11n V2 ready': 'YOLO11n V2 تیار ہے',
  'Starting camera...': 'کیمرہ شروع ہو رہا ہے...',
  '{name} saved ({p}%)': '{name} محفوظ ہو گیا ({p}%)',
  'offline': 'آف لائن',
  'LIVE • {ms} ms': 'لائیو • {ms} ms',
  'PAUSED': 'رکا ہوا',
  'Stop scanning': 'اسکین بند کریں',
  'Start scanning': 'اسکین شروع کریں',
  'Auto-save with GPS': 'جی پی ایس کے ساتھ خودکار محفوظ',
  'Saved this session: {n}': 'اس سیشن میں محفوظ: {n}',
  'Confidence': 'اعتماد',
  'Live detections': 'لائیو شناخت',
  'No detections. Start scanning and point the camera at the road.': 'کوئی شناخت نہیں۔ اسکین شروع کریں اور کیمرہ سڑک کی طرف کریں۔',
  'Model accuracy is moderate (V2, mAP50 ≈ 0.40). Use it as a prototype, not for real safety decisions.': 'ماڈل کی درستگی درمیانی ہے (V2، mAP50 ≈ 0.40)۔ اسے پروٹوٹائپ سمجھیں، حقیقی حفاظتی فیصلوں کے لیے نہیں۔',
  // ---- twin ----
  'View angle': 'دیکھنے کا زاویہ',
  'Hazards on this road': 'اس سڑک کے خطرات',
  // ---- map ----
  'Street map': 'اسٹریٹ میپ',
  'Basic map': 'بنیادی نقشہ',
  'No hazards yet': 'ابھی کوئی خطرہ نہیں',
  'Synced': 'سنک ہو گیا',
  // ---- authority ----
  'Authority Dashboard': 'اتھارٹی ڈیش بورڈ',
  'Copy report as CSV': 'رپورٹ CSV کے طور پر کاپی کریں',
  'CSV copied. Paste it into Excel or Notepad.': 'CSV کاپی ہو گئی۔ اسے ایکسل یا نوٹ پیڈ میں پیسٹ کریں۔',
  'High-risk pending': 'زیادہ خطرہ، زیر التوا',
  'Resolution rate': 'حل کی شرح',
  'Areas needing repair first': 'جن علاقوں کی مرمت پہلے ہو',
  '{n} pending • score {s}': '{n} زیر التوا • اسکور {s}',
  'Hazard queue (highest priority first)': 'خطرات کی قطار (زیادہ ترجیح پہلے)',
  'Any risk': 'کوئی بھی خطرہ',
  'No hazards match this filter.': 'اس فلٹر سے کوئی خطرہ نہیں ملا۔',
  'Priority = risk level x 10 + days open (max 30). Access is granted per account by the administrator in Firebase.': 'ترجیح = خطرے کا درجہ × 10 + کھلے دن (زیادہ سے زیادہ 30)۔ رسائی ایڈمنسٹریٹر Firebase میں ہر اکاؤنٹ کے لیے دیتا ہے۔',
  // ---- safe route ----
  'Hotspots': 'ہاٹ سپاٹس',
  'Route check': 'راستے کی جانچ',
  'No hazards saved yet': 'ابھی کوئی خطرہ محفوظ نہیں',
  'Area danger index': 'علاقے کا خطرہ اشاریہ',
  '{n} hotspots • total score {t}': '{n} ہاٹ سپاٹس • کل اسکور {t}',
  'Ranked hotspots (most dangerous first)': 'درجہ بند ہاٹ سپاٹس (سب سے خطرناک پہلے)',
  '{n} hazard(s) • score {s}': '{n} خطرہ • اسکور {s}',
  'Score = High 3 + Medium 2 + Low 1 for every hazard within the same ~1 km area.': 'اسکور = ایک ہی ~1 کلومیٹر علاقے کے ہر خطرے کے لیے زیادہ 3 + درمیانہ 2 + کم 1۔',
  'Area {a}, {b}': 'علاقہ {a}، {b}',
  'Need at least 2 hotspots': 'کم از کم 2 ہاٹ سپاٹس چاہییں',
  'From': 'کہاں سے',
  'To': 'کہاں تک',
  'My location (GPS)': 'میری لوکیشن (جی پی ایس)',
  'My location': 'میری لوکیشن',
  'Check route safety': 'راستے کی حفاظت جانچیں',
  'Result': 'نتیجہ',
  'Hazards along the way': 'راستے کے خطرات',
  '{km} km': '{km} کلومیٹر',
  '~{m} min': '~{m} منٹ',
  '{n} hazard(s) within {d} m of the road': 'سڑک سے {d} میٹر کے اندر {n} خطرہ',
  '{n} hazard(s) within {d} m': '{d} میٹر کے اندر {n} خطرہ',
  'score {s}': 'اسکور {s}',
  'Route looks fairly safe. Stay alert as usual.': 'راستہ کافی محفوظ لگتا ہے۔ معمول کے مطابق چوکس رہیں۔',
  'Some hazards on this route. Reduce speed near the marked points.': 'اس راستے پر کچھ خطرات ہیں۔ نشان زدہ مقامات کے قریب رفتار کم کریں۔',
  'High-risk route. Consider another road or travel in daylight, slowly.': 'زیادہ خطرے والا راستہ۔ کوئی اور سڑک چنیں یا دن کی روشنی میں آہستہ سفر کریں۔',
  '{km} km from start • {m} m from the road': 'آغاز سے {km} کلومیٹر • سڑک سے {m} میٹر',
  '{km} km from start • {m} m off the line': 'آغاز سے {km} کلومیٹر • لکیر سے {m} میٹر دور',
  'Offline mode: straight-line check used. Turn offline mode off for the real road route.': 'آف لائن موڈ: سیدھی لکیر کی جانچ استعمال ہوئی۔ اصل سڑک کے راستے کے لیے آف لائن موڈ بند کریں۔',
  'Could not reach the routing service, so a straight-line check was used.': 'روٹنگ سروس سے رابطہ نہیں ہو سکا، اس لیے سیدھی لکیر کی جانچ استعمال ہوئی۔',
  'Route: real road route from the free OSRM service (driving). Hazards within 150 m of the road are counted.': 'راستہ: مفت OSRM سروس سے اصل سڑک کا راستہ (گاڑی)۔ سڑک سے 150 میٹر کے اندر کے خطرات گنے جاتے ہیں۔',
  'Note: this is a straight-line corridor between two points, not a real road route.': 'نوٹ: یہ دو مقامات کے درمیان سیدھی لکیر کی پٹی ہے، اصل سڑک کا راستہ نہیں۔',
  // ---- nearby alerts & notifications ----
  'Slow down!': 'رفتار کم کریں!',
  '{type} within 500 m of you.': '{type} آپ سے 500 میٹر کے اندر ہے۔',
  'Hazard alerts are off. Turn them on in Profile.': 'خطرے کے الرٹس بند ہیں۔ انہیں پروفائل میں آن کریں۔',
  'Nearby alerts (1 km)': 'قریبی الرٹس (1 کلومیٹر)',
  'Getting your location...': 'آپ کی لوکیشن حاصل ہو رہی ہے...',
  'All clear. No saved hazards within 1 km.': 'سب ٹھیک ہے۔ 1 کلومیٹر کے اندر کوئی محفوظ خطرہ نہیں۔',
  'High-risk hazard ahead. Slow down!': 'آگے زیادہ خطرے والا مقام ہے۔ رفتار کم کریں!',
  '{d} away • {p}': '{d} دور • {p}',
  '{n} m': '{n} میٹر',
  '1 km': '1 کلومیٹر',
  'High-risk {type} nearby': 'قریب میں زیادہ خطرے والا: {type}',
  'New {type} nearby': 'قریب میں نیا: {type}',
  '{dist} from you. Drive carefully.': 'آپ سے {dist} دور۔ احتیاط سے چلائیں۔',
  'Your report was updated': 'آپ کی رپورٹ اپڈیٹ ہو گئی',
  '{type} is now: {status}': '{type} اب: {status}',
  // ---- authority role, photo, share ----
  'Authority access is given by the administrator': 'اتھارٹی رسائی ایڈمنسٹریٹر دیتا ہے',
  'Send your user ID to the administrator to get access.': 'رسائی کے لیے اپنی یوزر آئی ڈی ایڈمنسٹریٹر کو بھیجیں۔',
  'Copy my user ID': 'میری یوزر آئی ڈی کاپی کریں',
  'User ID copied': 'یوزر آئی ڈی کاپی ہو گئی',
  'Check access again': 'رسائی دوبارہ چیک کریں',
  'No authority access yet': 'ابھی اتھارٹی رسائی نہیں ملی',
  'Login with an online account to use authority access.': 'اتھارٹی رسائی کے لیے آن لائن اکاؤنٹ سے لاگ اِن کریں۔',
  'Photo (optional)': 'تصویر (اختیاری)',
  'Take photo': 'تصویر کھینچیں',
  'Gallery': 'گیلری',
  'Could not open the camera or gallery': 'کیمرہ یا گیلری نہیں کھل سکی',
  'Copy location link': 'لوکیشن کا لنک کاپی کریں',
  'Location link copied. Paste it in WhatsApp or SMS.': 'لوکیشن کا لنک کاپی ہو گیا۔ اسے واٹس ایپ یا ایس ایم ایس میں پیسٹ کریں۔',
  // ---- 3D twin ----
  'Refresh': 'ریفریش',
  'GPS unavailable: demo view around the newest saved hazard.': 'جی پی ایس دستیاب نہیں: تازہ ترین محفوظ خطرے کے گرد نمونہ منظر۔',
  'Direction: your direction of travel is ahead.': 'سمت: آپ کے سفر کی سمت سامنے ہے۔',
  'Direction: north is ahead. Move to set your direction.': 'سمت: شمال سامنے ہے۔ سمت طے کرنے کے لیے چلیں۔',
  'on your right': 'آپ کے دائیں',
  'on your left': 'آپ کے بائیں',
  'straight ahead': 'بالکل سامنے',
  '{d} m ahead • {side}': '{d} میٹر آگے • {side}',
  'No hazards within {r} m ahead.': 'آگے {r} میٹر کے اندر کوئی خطرہ نہیں۔',
  '{n} more hazard(s) behind you.': 'آپ کے پیچھے {n} اور خطرہ۔',
  // ---- chatbot ----
  'Ask SYNAPSE': 'SYNAPSE سے پوچھیں',
  'AI assistant for road safety and this app': 'سڑک کی حفاظت اور اس ایپ کے لیے اے آئی اسسٹنٹ',
  'Hi! I am the SYNAPSE X assistant. Ask me about road damage, safe driving, or how to use this app.': 'السلام علیکم! میں SYNAPSE X کا اسسٹنٹ ہوں۔ مجھ سے سڑک کی خرابی، محفوظ ڈرائیونگ یا اس ایپ کے استعمال کے بارے میں پوچھیں۔',
  'How do I report a hazard?': 'کسی خطرے کی رپورٹ کیسے کروں؟',
  'Which area is most dangerous?': 'سب سے خطرناک علاقہ کون سا ہے؟',
  'What is an alligator crack?': 'جال نما دراڑ کیا ہوتی ہے؟',
  'Tips for driving on damaged roads': 'خراب سڑکوں پر ڈرائیونگ کے مشورے',
  'Ask about road safety or this app...': 'سڑک کی حفاظت یا اس ایپ کے بارے میں پوچھیں...',
  'Clear chat': 'چیٹ صاف کریں',
  'The chatbot needs internet. Turn off Offline mode and log in with an online account.': 'چیٹ بوٹ کے لیے انٹرنیٹ چاہیے۔ آف لائن موڈ بند کریں اور آن لائن اکاؤنٹ سے لاگ اِن کریں۔',
  'AI answers can be wrong. Do not use them for real safety decisions.': 'اے آئی کے جوابات غلط بھی ہو سکتے ہیں۔ انہیں حقیقی حفاظتی فیصلوں کے لیے استعمال نہ کریں۔',
  'The free limit was reached. Please try again in a minute.': 'مفت حد ختم ہو گئی ہے۔ ایک منٹ بعد دوبارہ کوشش کریں۔',
  'No internet connection.': 'انٹرنیٹ کنکشن نہیں ہے۔',
  'AI Logic is not enabled for this project. Enable it in the Firebase console (AI Services, AI Logic).': 'اس پروجیکٹ میں AI Logic فعال نہیں ہے۔ اسے Firebase کنسول (AI Services، AI Logic) میں فعال کریں۔',
  'The assistant could not answer. Please try again.': 'اسسٹنٹ جواب نہیں دے سکا۔ دوبارہ کوشش کریں۔',
  // ---- profile ----
  'Edit name': 'نام تبدیل کریں',
  'Save': 'محفوظ کریں',
  'Remove photo': 'تصویر ہٹائیں',
};

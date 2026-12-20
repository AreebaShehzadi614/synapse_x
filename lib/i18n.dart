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
};

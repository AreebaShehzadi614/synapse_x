import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'i18n.dart';
import 'notifications.dart';
import 'screens/splash.dart';
import 'state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  try {
    await Firebase.initializeApp(); // reads android/app/google-services.json
    try {
      // App Check debug provider: the debug token must be registered in the Firebase console
      await FirebaseAppCheck.instance.activate(providerAndroid: AndroidDebugProvider());
    } catch (_) {}
    appState.cloudReady = true;
  } catch (_) {
    appState.cloudReady = false; // app still works fully offline
  }
  await langCtl.load();
  await Notifier.init();
  runApp(const SynapseApp());
}

class SynapseApp extends StatelessWidget {
  const SynapseApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: langCtl,
        builder: (_, __) => MaterialApp(
          title: 'SYNAPSE X',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          builder: (ctx, child) =>
              Directionality(textDirection: langCtl.dir, child: child!),
          home: const SplashScreen(),
        ),
      );
}

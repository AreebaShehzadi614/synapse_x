import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home.dart';
import 'login.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500))
    ..forward();

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Future.wait([
      appState.load(),
      Future.delayed(const Duration(milliseconds: 2800)),
    ]);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 600),
      pageBuilder: (_, __, ___) =>
          appState.loggedIn ? const HomeShell() : const LoginScreen(),
      transitionsBuilder: (_, a, __, child) =>
          FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = CurvedAnimation(parent: _c, curve: Curves.elasticOut);
    final fade = CurvedAnimation(parent: _c, curve: const Interval(.4, 1));
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(scale: scale, child: const Logo(size: 120)),
            const SizedBox(height: 28),
            FadeTransition(
              opacity: fade,
              child: Column(children: [
                const Text('SYNAPSE X',
                    style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 5)),
                const SizedBox(height: 8),
                const Text('Detect. Predict. Protect.',
                    style: TextStyle(
                        fontSize: 15, color: kMuted, letterSpacing: 1.2)),
              ]),
            ),
            const SizedBox(height: 60),
            const SizedBox(
              width: 140,
              child: LinearProgressIndicator(
                  color: kPurple,
                  backgroundColor: kLavender,
                  minHeight: 4,
                  borderRadius: BorderRadius.all(Radius.circular(4))),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'menu_screen.dart';

/// Loading / splash screen.
///
/// Works in both portrait and landscape (uses the matching loading artwork).
/// A horizontal progress bar fills left-to-right and only reaches 100% in the
/// final moment right before the game launches.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  double _progress = 0.0;
  int _dotCount = 0;
  Timer? _progressTimer;
  Timer? _dotTimer;
  bool _launched = false;

  @override
  void initState() {
    super.initState();
    // The loading screen may be shown in any orientation.
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);

    _dotTimer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (!mounted) return;
      setState(() => _dotCount = (_dotCount + 1) % 4);
    });

    // Gradually progress toward ~0.9, leaving the final fill for launch time.
    _progressTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (!mounted) return;
      setState(() {
        if (_progress < 0.9) {
          _progress += 0.9 / (2600 / 120); // reach ~0.9 in ~2.6s
          if (_progress > 0.9) _progress = 0.9;
        }
      });
    });

    // Total simulated load, then snap the bar to 100% just before launch.
    Future.delayed(const Duration(milliseconds: 3000), _finishLoading);
  }

  void _finishLoading() {
    if (!mounted || _launched) return;
    _launched = true;
    _progressTimer?.cancel();
    setState(() => _progress = 1.0); // fill completely at the last moment
    Future.delayed(const Duration(milliseconds: 450), _goToMenu);
  }

  Future<void> _goToMenu() async {
    if (!mounted) return;
    // The game itself is strictly portrait.
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const MenuScreen(),
        transitionsBuilder: (context, anim, secondaryAnimation, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _dotTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: JesterColors.deepPurple,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isPortrait = orientation == Orientation.portrait;
          final asset = isPortrait
              ? 'assets/Chaos_Jester Vertical_LoadingScreen.png'
              : 'assets/Chaos_Jester Horizontal_LoadingScreen.png';
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(asset, fit: BoxFit.cover),
              // Dark vignette at the bottom for legible loading UI.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black54],
                  ),
                ),
              ),
              _buildLoadingOverlay(context, isPortrait),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLoadingOverlay(BuildContext context, bool isPortrait) {
    final width = MediaQuery.of(context).size.width;
    final barWidth = isPortrait ? width * 0.8 : width * 0.5;
    final dots = '.' * _dotCount;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(bottom: isPortrait ? 70 : 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Loading$dots',
              style: JesterTextStyles.button(22).copyWith(
                color: JesterColors.brightGold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 14),
            _ProgressBar(width: barWidth, progress: _progress),
            const SizedBox(height: 8),
            Text(
              '${(_progress * 100).round()}%',
              style: JesterTextStyles.button(14)
                  .copyWith(color: Colors.white70, letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.width, required this.progress});

  final double width;
  final double progress;

  @override
  Widget build(BuildContext context) {
    const height = 18.0;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: JesterColors.gold, width: 2),
      ),
      child: Stack(
        children: [
          // Left-to-right fill.
          Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              width: (width - 6) * progress.clamp(0.0, 1.0),
              margin: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    JesterColors.magenta,
                    JesterColors.violet,
                    JesterColors.gold,
                  ],
                ),
                borderRadius: BorderRadius.circular(height),
                boxShadow: [
                  BoxShadow(
                    color: JesterColors.magenta.withValues(alpha: 0.6),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

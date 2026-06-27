import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/jester_button.dart';

// ============================================================
// OFFLINE STAGE — connection-lost screen for the gray flow
// ============================================================
// Uses the project's custom full-screen artwork (orientation
// aware) and overlays a single themed Retry button. Retry simply
// rebuilds whatever screen routed here so the flow resumes from
// the same point once the link returns.
// ============================================================

class OfflineStage extends StatefulWidget {
  const OfflineStage({super.key, required this.onRetryBuild});

  /// Builds the screen to return to when the user taps Retry.
  final WidgetBuilder onRetryBuild;

  @override
  State<OfflineStage> createState() => _OfflineStageState();
}

class _OfflineStageState extends State<OfflineStage> {
  bool _reconnecting = false;

  Future<void> _retry() async {
    if (_reconnecting) return;
    setState(() => _reconnecting = true);
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: JesterColors.deepPurple,
      body: Stack(
        fit: StackFit.expand,
        children: [
          OrientationBuilder(
            builder: (context, orientation) {
              final landscape = orientation == Orientation.landscape;
              final asset = landscape
                  ? 'assets/veil/offline_landscape.webp'
                  : 'assets/veil/offline_portrait.webp';
              return Image.asset(
                asset,
                fit: BoxFit.cover,
                width: size.width,
                height: size.height,
              );
            },
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black87],
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(
                  left: size.width * 0.12,
                  right: size.width * 0.12,
                  bottom: size.height * 0.08,
                ),
                child: _reconnecting
                    ? _busyPill()
                    : JesterButton(
                        label: 'RETRY',
                        gradient: JesterColors.goldButton,
                        onTap: _retry,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _busyPill() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: JesterColors.gold, width: 2.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.6,
              valueColor: AlwaysStoppedAnimation<Color>(JesterColors.gold),
            ),
          ),
          const SizedBox(width: 14),
          Text('Reconnecting…', style: JesterTextStyles.button(16)),
        ],
      ),
    );
  }
}

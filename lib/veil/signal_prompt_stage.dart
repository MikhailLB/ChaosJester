import 'package:flutter/material.dart';

import '../conduit/net_sensor.dart';
import '../conduit/signal_relay.dart';
import '../conduit/vault_keeper.dart';
import '../theme.dart';
import '../widgets/jester_button.dart';
import 'portal_stage.dart' deferred as portal;

// ============================================================
// SIGNAL PROMPT STAGE — push opt-in promo
// ============================================================
// Shown once before the portal opens (unless already granted,
// hard-denied, or still inside the cooldown). Accept triggers the
// OS dialog; Skip arms the cooldown. Either way the portal opens
// afterwards — the promo never blocks content.
// ============================================================

class SignalPromptStage extends StatelessWidget {
  const SignalPromptStage({
    super.key,
    required this.vault,
    required this.relay,
    required this.sensor,
    required this.target,
  });

  final VaultKeeper vault;
  final SignalRelay relay;
  final NetSensor sensor;
  final String target;

  Future<void> _accept(BuildContext context) async {
    final granted = await relay.requestPermission();
    if (!granted) await vault.deferPromo();
    if (context.mounted) _toPortal(context);
  }

  Future<void> _skip(BuildContext context) async {
    await vault.deferPromo();
    if (context.mounted) _toPortal(context);
  }

  Future<void> _toPortal(BuildContext context) async {
    await portal.loadLibrary();
    if (!context.mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => portal.PortalStage(
          target: target,
          vault: vault,
          relay: relay,
          sensor: sensor,
        ),
      ),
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
                  ? 'assets/veil/notify_landscape.webp'
                  : 'assets/veil/notify_portrait.webp';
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
                  bottom: size.height * 0.07,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    JesterButton(
                      label: 'ACCEPT',
                      gradient: JesterColors.goldButton,
                      onTap: () => _accept(context),
                    ),
                    const SizedBox(height: 14),
                    _SkipLink(onTap: () => _skip(context)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkipLink extends StatefulWidget {
  const _SkipLink({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_SkipLink> createState() => _SkipLinkState();
}

class _SkipLinkState extends State<_SkipLink> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedOpacity(
        opacity: _down ? 0.45 : 0.9,
        duration: const Duration(milliseconds: 90),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
          child: Text(
            'Skip',
            style: TextStyle(
              color: JesterColors.brightGold,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              decoration: TextDecoration.underline,
              decorationColor: JesterColors.brightGold,
              shadows: const [
                Shadow(color: Colors.black87, blurRadius: 6, offset: Offset(1, 2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

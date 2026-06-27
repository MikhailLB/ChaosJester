import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../conduit/attribution_conduit.dart';
import '../conduit/net_sensor.dart';
import '../conduit/signal_relay.dart';
import '../conduit/vault_keeper.dart';
import '../conduit/verdict_gateway.dart';
import '../ledger/runtime_mode.dart';
import '../ledger/verdict_payload.dart';
import '../screens/menu_screen.dart';
import '../theme.dart';
import 'offline_stage.dart';
import 'signal_prompt_stage.dart';
import 'portal_stage.dart' deferred as portal;

// ============================================================
// IGNITION GATE — boot orchestrator + loading visuals
// ============================================================
// First screen after runApp. Restores the saved runtime mode and
// runs the routing decision, then hands off to either the portal
// (web) or the native jester game (arcade). The loading artwork
// adapts to both orientations; the progress bar is rendered in
// Flutter (no video assets) and only completes at hand-off.
// ============================================================

class IgnitionGate extends StatefulWidget {
  const IgnitionGate({
    super.key,
    required this.vault,
    required this.sensor,
    required this.attribution,
    required this.gateway,
    required this.relay,
  });

  final VaultKeeper vault;
  final NetSensor sensor;
  final AttributionConduit attribution;
  final VerdictGateway gateway;
  final SignalRelay relay;

  @override
  State<IgnitionGate> createState() => _IgnitionGateState();
}

class _IgnitionGateState extends State<IgnitionGate> {
  double _fill = 0.0;
  bool _handedOff = false;
  Timer? _creep;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    _startCreep();
    _drive();
  }

  void _startCreep() {
    _creep = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (!mounted) return;
      setState(() {
        if (_fill < 0.9) _fill = (_fill + 0.04).clamp(0.0, 0.9);
      });
    });
  }

  Future<void> _settleBar() async {
    _creep?.cancel();
    if (mounted) setState(() => _fill = 1.0);
    await Future.delayed(const Duration(milliseconds: 350));
  }

  // -- routing --------------------------------------------------------

  Future<void> _drive() async {
    widget.relay.onTokenRotated = _onTokenRotated;
    await widget.relay.boot();

    switch (widget.vault.mode) {
      case RuntimeMode.web:
        await _returningWeb();
        break;
      case RuntimeMode.arcade:
        await _settleBar();
        _toArcade();
        break;
      case RuntimeMode.unset:
        await _firstLaunch();
        break;
    }
  }

  Future<void> _firstLaunch() async {
    if (!await widget.sensor.online()) {
      _toOffline();
      return;
    }

    await widget.attribution.boot();
    await Future.wait([
      widget.attribution.awaitInstall(),
      widget.attribution.awaitDeepLink(),
    ]);

    final verdict = await _askVerdict();

    if (verdict.granted && verdict.hasTarget) {
      await widget.vault.rememberMode(RuntimeMode.web);
      await _settleBar();
      _toGray(verdict.target!, allowPromo: true);
    } else {
      await widget.vault.rememberMode(RuntimeMode.arcade);
      await _settleBar();
      _toArcade();
    }
  }

  Future<void> _returningWeb() async {
    if (!await widget.sensor.online()) {
      await _settleBar();
      _toOffline();
      return;
    }

    // A cold-start push tap wins over the normal re-check.
    final pushUrl = await widget.vault.takePushUrl();
    if (pushUrl != null) {
      await _settleBar();
      _toGray(pushUrl, allowPromo: false);
      return;
    }

    final cached = await widget.gateway.cachedTarget();

    await widget.attribution.boot();
    await Future.wait([
      widget.attribution.awaitInstall(limit: const Duration(seconds: 10)),
      widget.attribution.awaitDeepLink(),
    ]);

    final verdict = await _askVerdict();
    await _settleBar();

    if (verdict.granted && verdict.hasTarget) {
      _toGray(verdict.target!, allowPromo: false);
    } else if (cached != null) {
      _toGray(cached, allowPromo: false);
    } else {
      _toOffline();
    }
  }

  Future<VerdictPayload> _askVerdict() async {
    final locale = Platform.localeName.replaceAll('-', '_');
    final body = await widget.attribution.assembleBody(
      locale: locale,
      pushToken: widget.relay.token,
    );
    return widget.gateway.pull(body);
  }

  void _onTokenRotated(String token) async {
    final locale = Platform.localeName.replaceAll('-', '_');
    final body = await widget.attribution.assembleBody(
      locale: locale,
      pushToken: token,
    );
    widget.gateway.pull(body);
  }

  // -- hand-offs ------------------------------------------------------

  Future<void> _toGray(String target, {required bool allowPromo}) async {
    if (_handedOff || !mounted) return;
    _handedOff = true;

    await portal.loadLibrary();
    await portal.warmPortalEngine();
    if (!mounted) return;

    if (allowPromo && widget.vault.shouldOfferPromo) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => SignalPromptStage(
            vault: widget.vault,
            relay: widget.relay,
            sensor: widget.sensor,
            target: target,
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => portal.PortalStage(
            target: target,
            vault: widget.vault,
            relay: widget.relay,
            sensor: widget.sensor,
          ),
        ),
      );
    }
  }

  void _toArcade() async {
    if (_handedOff || !mounted) return;
    _handedOff = true;
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => const MenuScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  void _toOffline() {
    if (_handedOff || !mounted) return;
    _handedOff = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OfflineStage(
          onRetryBuild: (_) => IgnitionGate(
            vault: widget.vault,
            sensor: widget.sensor,
            attribution: widget.attribution,
            gateway: widget.gateway,
            relay: widget.relay,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    widget.relay.onTokenRotated = null;
    _creep?.cancel();
    super.dispose();
  }

  // -- loading UI -----------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: JesterColors.deepPurple,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final portraitMode = orientation == Orientation.portrait;
          final art = portraitMode
              ? 'assets/Chaos_Jester Vertical_LoadingScreen.png'
              : 'assets/Chaos_Jester Horizontal_LoadingScreen.png';
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                art,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: JesterColors.deepPurple),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black54],
                  ),
                ),
              ),
              _progress(context, portraitMode),
            ],
          );
        },
      ),
    );
  }

  Widget _progress(BuildContext context, bool portraitMode) {
    final width = MediaQuery.of(context).size.width;
    final barWidth = portraitMode ? width * 0.78 : width * 0.5;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(bottom: portraitMode ? 64 : 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Summoning the Jesters…',
              style: JesterTextStyles.button(16).copyWith(
                color: JesterColors.brightGold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            _Meter(width: barWidth, value: _fill),
          ],
        ),
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.width, required this.value});

  final double width;
  final double value;

  @override
  Widget build(BuildContext context) {
    const height = 16.0;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: JesterColors.gold, width: 2),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          width: (width - 6) * value.clamp(0.0, 1.0),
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
          ),
        ),
      ),
    );
  }
}

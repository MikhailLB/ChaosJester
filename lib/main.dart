import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'conduit/agent_client.dart';
import 'conduit/attribution_conduit.dart';
import 'conduit/net_sensor.dart';
import 'conduit/signal_relay.dart';
import 'conduit/vault_keeper.dart';
import 'conduit/verdict_gateway.dart';
import 'theme.dart';
import 'veil/ignition_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      androidProvider:
          kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
    );
  } catch (_) {
    // Firebase not provisioned yet — the app still runs the game path.
  }

  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  await netAgent.warmUp();

  final vault = VaultKeeper();
  await vault.warmUp();

  final sensor = NetSensor();
  final attribution = AttributionConduit();
  final gateway = VerdictGateway(vault);
  final relay = SignalRelay(vault);

  runApp(ChaosJesterApp(
    vault: vault,
    sensor: sensor,
    attribution: attribution,
    gateway: gateway,
    relay: relay,
  ));
}

class ChaosJesterApp extends StatelessWidget {
  const ChaosJesterApp({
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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chaos Jesters',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: JesterColors.deepPurple,
        colorScheme: ColorScheme.fromSeed(
          seedColor: JesterColors.violet,
          brightness: Brightness.dark,
        ),
        fontFamily: 'Serif',
      ),
      home: IgnitionGate(
        vault: vault,
        sensor: sensor,
        attribution: attribution,
        gateway: gateway,
        relay: relay,
      ),
    );
  }
}

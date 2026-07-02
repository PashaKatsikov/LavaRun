import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'relay/agent_client.dart';
import 'relay/attribution_relay.dart';
import 'relay/net_probe.dart';
import 'relay/signal_hub.dart';
import 'relay/vault.dart';
import 'relay/verdict_gateway.dart';
import 'shell/boot_gate.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      androidProvider:
          kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
    );
  } catch (_) {
    // Firebase not provisioned yet — the app runs without push/attestation.
  }

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  await AgentClient.instance.prime();

  final vault = Vault.instance;
  await vault.open();

  final relay = AttributionRelay.instance;
  final gateway = VerdictGateway(vault);
  final signalHub = SignalHub(vault);

  runApp(LavaRunApp(
    vault: vault,
    relay: relay,
    gateway: gateway,
    signalHub: signalHub,
  ));
}

class LavaRunApp extends StatelessWidget {
  const LavaRunApp({
    super.key,
    required this.vault,
    required this.relay,
    required this.gateway,
    required this.signalHub,
  });

  final Vault vault;
  final AttributionRelay relay;
  final VerdictGateway gateway;
  final SignalHub signalHub;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lava Run',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: LavaText.family,
        scaffoldBackgroundColor: LavaColors.deepMaroon,
        colorScheme: ColorScheme.fromSeed(
          seedColor: LavaColors.lavaOrange,
          brightness: Brightness.dark,
        ),
      ),
      home: BootGate(
        vault: vault,
        netProbe: NetProbe.instance,
        relay: relay,
        gateway: gateway,
        signalHub: signalHub,
      ),
    );
  }
}

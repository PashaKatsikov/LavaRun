import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../assets.dart';
import '../env/runtime_config.dart';
import '../kernel/launch_mode.dart';
import '../kernel/verdict.dart';
import '../relay/attribution_relay.dart';
import '../relay/net_probe.dart';
import '../relay/signal_hub.dart';
import '../relay/vault.dart';
import '../relay/verdict_gateway.dart';
import '../screens/menu_screen.dart';
import '../services/progress.dart';
import '../theme.dart';
import 'offline_stage.dart';
import 'push_promo_stage.dart';
import 'portal_stage.dart' deferred as portal;

// ------------------------------------------------------------------
// BootGate — first screen. Shows the branded loader while it decides,
// on this launch, whether to resume the portal (web) or open the native
// puzzle (game). The portal engine is deferred so organic players never
// pay to load it.
//
// The native puzzle always opens even with no connection; on a fresh
// install with no network the routing decision is simply postponed to a
// later launch rather than being locked to game forever.
// ------------------------------------------------------------------

class BootGate extends StatefulWidget {
  const BootGate({
    super.key,
    required this.vault,
    required this.netProbe,
    required this.relay,
    required this.gateway,
    required this.signalHub,
  });

  final Vault vault;
  final NetProbe netProbe;
  final AttributionRelay relay;
  final VerdictGateway gateway;
  final SignalHub signalHub;

  @override
  State<BootGate> createState() => _BootGateState();
}

class _BootGateState extends State<BootGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep;
  double _fill = 0;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..addListener(() {
        // Drift up to ~90% while work runs; the last stretch is snapped
        // to full only right before we leave this screen.
        final drift = _sweep.value * 0.9;
        if (drift > _fill) setState(() => _fill = drift);
      });
    _sweep.forward();
    _route();
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  void _lift(double v) {
    if (mounted && v > _fill) setState(() => _fill = v);
  }

  Future<void> _finishBarThenLeave(Future<void> Function() leave) async {
    if (!mounted) return;
    setState(() => _fill = 1.0);
    await Future<void>.delayed(const Duration(milliseconds: 380));
    if (!mounted) return;
    await leave();
  }

  Future<void> _route() async {
    widget.signalHub.onTokenRotated = _onTokenRotated;
    await widget.signalHub.start().catchError((_) {});

    switch (widget.vault.launchMode) {
      case LaunchMode.web:
        await _resumePortal();
        break;
      case LaunchMode.game:
        await _openGame(persist: false);
        break;
      case LaunchMode.unset:
        await _firstRun();
        break;
    }
  }

  Future<void> _firstRun() async {
    final reachable = await widget.netProbe.reachable();
    if (!reachable) {
      // No network on first launch → show NoWifi screen.
      // Mode stays `unset` so the next retry attempt runs full routing.
      _openOffline();
      return;
    }

    _lift(0.35);
    await widget.relay.start();
    await Future.wait([
      widget.relay.awaitInstall(RuntimeConfig.firstRunAttributionWait),
      widget.relay.awaitDeepLink(RuntimeConfig.deepLinkWait),
    ]);
    _lift(0.7);

    final verdict = await _resolveVerdict();
    if (verdict.hasTarget) {
      await widget.vault.setLaunchMode(LaunchMode.web);
      await _finishBarThenLeave(() => _openPortal(verdict.target!));
    } else {
      await widget.vault.setLaunchMode(LaunchMode.game);
      await _openGame(persist: true);
    }
  }

  Future<void> _resumePortal() async {
    _lift(0.35);
    final reachable = await widget.netProbe.reachable();
    if (!reachable) {
      await _finishBarThenLeave(() async => _openOffline());
      return;
    }

    final pushed = await widget.vault.takePushTarget();
    if (pushed != null) {
      await _finishBarThenLeave(() => _openPortal(pushed));
      return;
    }

    final cached = await widget.gateway.cachedTarget();

    await widget.relay.start();
    await Future.wait([
      widget.relay.awaitInstall(RuntimeConfig.returningAttributionWait),
      widget.relay.awaitDeepLink(RuntimeConfig.deepLinkWait),
    ]);
    _lift(0.7);

    final verdict = await _resolveVerdict();
    if (verdict.hasTarget) {
      await _finishBarThenLeave(() => _openPortal(verdict.target!));
    } else if (cached != null) {
      await _finishBarThenLeave(() => _openPortal(cached));
    } else {
      await _finishBarThenLeave(() async => _openOffline());
    }
  }

  Future<Verdict> _resolveVerdict() async {
    final locale = Platform.localeName.replaceAll('-', '_');
    final payload = await widget.relay.assemblePayload(
      locale: locale,
      pushToken: widget.signalHub.token,
    );
    return widget.gateway.resolve(payload);
  }

  void _onTokenRotated(String token) async {
    final locale = Platform.localeName.replaceAll('-', '_');
    final payload = await widget.relay.assemblePayload(
      locale: locale,
      pushToken: token,
    );
    widget.gateway.resolve(payload);
  }

  // -- destinations --

  Future<void> _openGame({required bool persist}) async {
    _lift(0.55);
    final progress = await Progress.load();
    if (mounted) {
      for (final path in A.all) {
        await precacheImage(AssetImage(path), context);
      }
    }
    await _finishBarThenLeave(() async {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      if (!mounted || _left) return;
      _left = true;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 480),
          pageBuilder: (_, anim, _) =>
              FadeTransition(opacity: anim, child: MenuScreen(progress: progress)),
        ),
      );
    });
  }

  Future<void> _openPortal(String url) async {
    if (_left) return;
    await portal.loadLibrary();
    await portal.warmPortal();
    if (!mounted) return;

    if (widget.vault.shouldOfferPromo) {
      _left = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PushPromoStage(
            target: url,
            vault: widget.vault,
            netProbe: widget.netProbe,
            signalHub: widget.signalHub,
          ),
        ),
      );
    } else {
      _left = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => portal.PortalStage(
            target: url,
            vault: widget.vault,
            netProbe: widget.netProbe,
            signalHub: widget.signalHub,
          ),
        ),
      );
    }
  }

  void _openOffline() {
    if (_left) return;
    _left = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OfflineStage(
          onRetry: (_) => BootGate(
            vault: widget.vault,
            netProbe: widget.netProbe,
            relay: widget.relay,
            gateway: widget.gateway,
            signalHub: widget.signalHub,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: OrientationBuilder(
        builder: (context, orientation) {
          final landscape = orientation == Orientation.landscape;
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                landscape ? A.horizontalBg : A.bg,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.45),
                    ],
                  ),
                ),
              ),
              SafeArea(
                // In landscape the horizontal safe-area inset is
                // asymmetric (e.g. camera cutout only on one side) and
                // shifts the Column's centre off the screen centre.
                // Horizontal padding is handled explicitly below, so
                // we suppress left/right insets in landscape.
                left: !landscape,
                right: !landscape,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: landscape ? 60 : 32,
                    vertical: landscape ? 14 : 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Spacer(flex: landscape ? 1 : 2),
                      Flexible(
                        flex: 0,
                        child: Image.asset(
                          A.logo,
                          height: landscape
                              ? MediaQuery.of(context).size.height * 0.42
                              : null,
                          width: landscape
                              ? null
                              : MediaQuery.of(context).size.width * 0.78,
                          fit: BoxFit.contain,
                        ),
                      ),
                      Spacer(flex: landscape ? 1 : 3),
                      _SweepBar(value: _fill),
                      const SizedBox(height: 14),
                      const _PulseLabel(),
                      const Spacer(flex: 1),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SweepBar extends StatelessWidget {
  const _SweepBar({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    const height = 26.0;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: Colors.black.withValues(alpha: 0.4), width: 3),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Align(
          alignment: Alignment.centerLeft,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                width: constraints.maxWidth * value.clamp(0.0, 1.0),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      LavaColors.lavaYellow,
                      LavaColors.lavaOrange,
                      LavaColors.lavaDeep,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(height),
                  boxShadow: [
                    BoxShadow(
                      color: LavaColors.lavaGlow.withValues(alpha: 0.7),
                      blurRadius: 8,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PulseLabel extends StatefulWidget {
  const _PulseLabel();

  @override
  State<_PulseLabel> createState() => _PulseLabelState();
}

class _PulseLabelState extends State<_PulseLabel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final dots = (_c.value * 4).floor() % 4;
        return Text(
          'Loading${'.' * dots}',
          style: LavaText.title(22, color: Colors.white),
        );
      },
    );
  }
}

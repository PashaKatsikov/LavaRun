import 'package:flutter/material.dart';

import '../relay/net_probe.dart';
import '../relay/signal_hub.dart';
import '../relay/vault.dart';
import '../theme.dart';
import 'portal_stage.dart' deferred as portal;

// ------------------------------------------------------------------
// PushPromoStage — single-run promo before the portal opens.
// Background: orientation-aware Notifications assets.
// Buttons: Accept (запрос разрешения) / Skip (отложить на 3 дня).
// ------------------------------------------------------------------

const String _bgPortrait = 'assets/Vertical_Notifications_Screen.jpg';
const String _bgLandscape = 'assets/Horizontal_Notifications_Screen.jpg';

class PushPromoStage extends StatefulWidget {
  const PushPromoStage({
    super.key,
    required this.target,
    required this.vault,
    required this.netProbe,
    required this.signalHub,
  });

  final String target;
  final Vault vault;
  final NetProbe netProbe;
  final SignalHub signalHub;

  @override
  State<PushPromoStage> createState() => _PushPromoStageState();
}

class _PushPromoStageState extends State<PushPromoStage> {
  bool _leaving = false;

  Future<void> _accept() async {
    if (_leaving) return;
    final granted = await widget.signalHub.askPermission();
    if (!granted) await widget.vault.deferPromo();
    await _enterPortal();
  }

  Future<void> _skip() async {
    if (_leaving) return;
    await widget.vault.deferPromo();
    await _enterPortal();
  }

  Future<void> _enterPortal() async {
    _leaving = true;
    await portal.loadLibrary();
    await portal.warmPortal();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => portal.PortalStage(
          target: widget.target,
          vault: widget.vault,
          netProbe: widget.netProbe,
          signalHub: widget.signalHub,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SizedBox(
        width: size.width,
        height: size.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Full-bleed background asset
            Image.asset(
              landscape ? _bgLandscape : _bgPortrait,
              fit: BoxFit.cover,
              width: size.width,
              height: size.height,
            ),

            // Buttons overlay
            if (!landscape)
              // Portrait: buttons pinned to bottom center
              Positioned(
                left: size.width * 0.08,
                right: size.width * 0.08,
                bottom: size.height * 0.07,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _AcceptBtn(onTap: _accept),
                    const SizedBox(height: 18),
                    _SkipLink(onTap: _skip),
                  ],
                ),
              )
            else
              // Landscape: narrower buttons, centered
              Positioned(
                left: 0,
                right: 0,
                bottom: size.height * 0.06,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: size.width * 0.38,
                      child: _AcceptBtn(onTap: _accept, compact: true),
                    ),
                    const SizedBox(height: 10),
                    _SkipLink(onTap: _skip, compact: true),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Accept button — chunky lava-style with glow pulse ──────────────

class _AcceptBtn extends StatefulWidget {
  const _AcceptBtn({required this.onTap, this.compact = false});
  final VoidCallback onTap;
  final bool compact;

  @override
  State<_AcceptBtn> createState() => _AcceptBtnState();
}

class _AcceptBtnState extends State<_AcceptBtn>
    with SingleTickerProviderStateMixin {
  bool _down = false;
  late final AnimationController _glow;
  late final Animation<double> _glowAnim;

  @override
  void initState() {
    super.initState();
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _glowAnim = Tween<double>(begin: 0.35, end: 0.75).animate(
      CurvedAnimation(parent: _glow, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedBuilder(
        animation: _glowAnim,
        builder: (_, _) => AnimatedScale(
          scale: _down ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 80),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              vertical: widget.compact ? 12 : 16,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _down
                    ? [const Color(0xFFE8531B), const Color(0xFFCC4400)]
                    : [LavaColors.lavaOrange, LavaColors.lavaDeep],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(50),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.3),
                width: 2.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: LavaColors.lavaOrange.withValues(
                    alpha: _down ? 0.2 : _glowAnim.value,
                  ),
                  blurRadius: _down ? 8 : 14 + _glowAnim.value * 16,
                  spreadRadius: _down ? 0 : _glowAnim.value * 4,
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Text(
                'Accept',
                style: LavaText.title(
                  widget.compact ? 17 : 21,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Skip link ────────────────────────────────────────────────────────

class _SkipLink extends StatefulWidget {
  const _SkipLink({required this.onTap, this.compact = false});
  final VoidCallback onTap;
  final bool compact;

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
        opacity: _down ? 0.5 : 0.88,
        duration: const Duration(milliseconds: 80),
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: widget.compact ? 4 : 8,
            horizontal: 16,
          ),
          child: Center(
            child: Text(
              'Skip',
              style: LavaText.title(
                widget.compact ? 16 : 20,
                color: Colors.white,
              ).copyWith(
                shadows: const [
                  Shadow(
                    color: Colors.black54,
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../theme.dart';

// ------------------------------------------------------------------
// OfflineStage — no-network screen for the portal flow.
// Background: orientation-aware NoWifi assets (full-bleed).
// Retry button rebuilds the caller's screen.
// ------------------------------------------------------------------

const String _bgPortrait = 'assets/Vertical_Nowifi_Screen.jpg';
const String _bgLandscape = 'assets/Horizontal_Nowifi_Screen.jpg';

class OfflineStage extends StatefulWidget {
  const OfflineStage({super.key, required this.onRetry});

  final WidgetBuilder onRetry;

  @override
  State<OfflineStage> createState() => _OfflineStageState();
}

class _OfflineStageState extends State<OfflineStage>
    with SingleTickerProviderStateMixin {
  bool _busy = false;
  late final AnimationController _pulse;
  late final Animation<double> _pulseAnim;
  late final Animation<double> _btnScale;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _pulseAnim = Tween<double>(begin: 1.0, end: 0.94).animate(
      CurvedAnimation(parent: _pulse, curve: Curves.easeOut),
    );
    _btnScale = _pulseAnim;
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _retry() async {
    if (_busy) return;
    await _pulse.forward();
    await _pulse.reverse();
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: widget.onRetry),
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
            // Full-bleed background
            Image.asset(
              landscape ? _bgLandscape : _bgPortrait,
              fit: BoxFit.cover,
              width: size.width,
              height: size.height,
            ),

            // Retry button pinned to the bottom
            Positioned(
              left: landscape ? size.width * 0.3 : size.width * 0.08,
              right: landscape ? size.width * 0.3 : size.width * 0.08,
              bottom: landscape ? size.height * 0.06 : size.height * 0.07,
              child: ScaleTransition(
                scale: _btnScale,
                child: _busy
                    ? Center(
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              LavaColors.lavaGlow,
                            ),
                          ),
                        ),
                      )
                    : _RetryBtn(onTap: _retry),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Retry button — lava-style with glow ──────────────────────────────

class _RetryBtn extends StatefulWidget {
  const _RetryBtn({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_RetryBtn> createState() => _RetryBtnState();
}

class _RetryBtnState extends State<_RetryBtn>
    with SingleTickerProviderStateMixin {
  bool _down = false;
  late final AnimationController _glow;
  late final Animation<double> _glowAnim;

  @override
  void initState() {
    super.initState();
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _glowAnim = Tween<double>(begin: 0.3, end: 0.7).animate(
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
            height: 54,
            decoration: BoxDecoration(
              gradient: _down
                  ? null
                  : const LinearGradient(
                      colors: [LavaColors.lavaYellow, LavaColors.lavaOrange],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
              color: _down
                  ? LavaColors.lavaOrange.withValues(alpha: 0.75)
                  : null,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.35),
                width: 2.5,
              ),
              boxShadow: _down
                  ? []
                  : [
                      BoxShadow(
                        color: LavaColors.lavaGlow
                            .withValues(alpha: _glowAnim.value),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Center(
              child: Text(
                'Retry',
                style: LavaText.title(18, color: const Color(0xFF1A0A00)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

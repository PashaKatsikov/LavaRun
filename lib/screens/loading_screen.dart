import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../assets.dart';
import '../services/progress.dart';
import '../theme.dart';
import 'menu_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _progress = 0;
  Progress? _progressData;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    // Fill smoothly up to ~92% while assets load, then complete to 100%
    // only at the very last moment before launching the menu.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..addListener(() {
        setState(() => _progress = _controller.value * 0.92);
      });
    _controller.forward();
    _boot();
  }

  Future<void> _boot() async {
    _progressData = await Progress.load();
    // Preload every image so the game runs without hitches.
    if (mounted) {
      for (final path in A.all) {
        await precacheImage(AssetImage(path), context);
      }
    }
    // Ensure the loading animation had time to feel real.
    while (_controller.isAnimating) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
    if (!mounted) return;
    // Complete the bar fully right before launch.
    setState(() => _progress = 1.0);
    await Future<void>.delayed(const Duration(milliseconds: 450));
    _launch();
  }

  Future<void> _launch() async {
    if (_navigated) return;
    _navigated = true;
    // The game itself is strictly portrait.
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (context, a, secondary) =>
            FadeTransition(opacity: a, child: MenuScreen(progress: _progressData!)),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
              Container(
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
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: landscape ? 60 : 32,
                    vertical: landscape ? 14 : 24,
                  ),
                  child: Column(
                    children: [
                      Spacer(flex: landscape ? 1 : 2),
                      // Logo is height-bound in landscape (where vertical
                      // space is tight) and width-bound in portrait.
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
                      _ProgressBar(value: _progress),
                      const SizedBox(height: 14),
                      const _LoadingLabel(),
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

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});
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
                    colors: [LavaColors.lavaYellow, LavaColors.lavaOrange, LavaColors.lavaDeep],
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

class _LoadingLabel extends StatefulWidget {
  const _LoadingLabel();

  @override
  State<_LoadingLabel> createState() => _LoadingLabelState();
}

class _LoadingLabelState extends State<_LoadingLabel>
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

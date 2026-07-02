import 'package:flutter/material.dart';

import '../assets.dart';
import '../services/progress.dart';
import '../theme.dart';
import 'level_select_screen.dart';
import 'web_page_screen.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key, required this.progress});

  final Progress progress;

  static const privacyUrl = 'https://lavvarun.com/privacy-policy.html';
  static const supportUrl = 'https://lavvarun.com/support.html';

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(A.bg, fit: BoxFit.cover),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.1),
                  Colors.black.withValues(alpha: 0.55),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  Image.asset(A.logo, width: size.width * 0.8),
                  const Spacer(flex: 3),
                  LavaButton(
                    label: 'Play',
                    icon: Icons.play_arrow_rounded,
                    fontSize: 28,
                    width: size.width * 0.62,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => LevelSelectScreen(progress: progress),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: LavaButton(
                          label: 'Privacy',
                          icon: Icons.privacy_tip_rounded,
                          color: LavaColors.stone,
                          shadowColor: LavaColors.stoneDark,
                          fontSize: 16,
                          width: double.infinity,
                          onTap: () => _openWeb(context, 'Privacy Policy', privacyUrl),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: LavaButton(
                          label: 'Support',
                          icon: Icons.help_rounded,
                          color: LavaColors.stone,
                          shadowColor: LavaColors.stoneDark,
                          fontSize: 16,
                          width: double.infinity,
                          onTap: () => _openWeb(context, 'Support', supportUrl),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(flex: 1),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openWeb(BuildContext context, String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WebPageScreen(title: title, url: url),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../assets.dart';
import '../data/levels.dart';
import '../services/progress.dart';
import '../theme.dart';
import 'game_screen.dart';

class LevelSelectScreen extends StatefulWidget {
  const LevelSelectScreen({super.key, required this.progress});

  final Progress progress;

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen> {
  Future<void> _openLevel(int index) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            GameScreen(progress: widget.progress, levelIndex: index),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [LavaColors.maroon, LavaColors.deepMaroon],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: LavaColors.lavaOrange,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: Colors.black.withValues(alpha: 0.3), width: 2.5),
                        ),
                        child: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white),
                      ),
                    ),
                    const Spacer(),
                    Text('Select Level', style: LavaText.title(26)),
                    const Spacer(),
                    const SizedBox(width: 46),
                  ],
                ),
              ),
              _progressBadge(),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                  ),
                  itemCount: levelCount,
                  itemBuilder: (context, index) => _levelTile(index),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _progressBadge() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        '${widget.progress.completedCount} / $levelCount completed',
        style: LavaText.body(15, color: LavaColors.creamDim),
      ),
    );
  }

  Widget _levelTile(int index) {
    final unlocked = widget.progress.isUnlocked(index);
    final completed = widget.progress.isCompleted(index);

    Color color;
    if (completed) {
      color = LavaColors.success;
    } else if (unlocked) {
      color = LavaColors.lavaOrange;
    } else {
      color = LavaColors.stoneDark;
    }

    return GestureDetector(
      onTap: unlocked ? () => _openLevel(index) : null,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.black.withValues(alpha: 0.3), width: 3),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (!unlocked)
              const Icon(Icons.lock_rounded, color: Colors.white70, size: 30)
            else
              Text('${index + 1}', style: LavaText.title(28)),
            if (completed)
              Positioned(
                top: 4,
                right: 6,
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: Image.asset(A.villageHut),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

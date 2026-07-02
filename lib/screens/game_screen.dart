import 'package:flutter/material.dart';

import '../assets.dart';
import '../data/levels.dart';
import '../game/game_engine.dart';
import '../services/progress.dart';
import '../theme.dart';
import '../widgets/game_board.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.progress, required this.levelIndex});

  final Progress progress;
  final int levelIndex;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late GameEngine _engine;
  late AnimationController _pulse;
  bool _handledEnd = false;

  @override
  void initState() {
    super.initState();
    _engine = GameEngine(levels[widget.levelIndex]);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _engine.addListener(_onEngineChange);
  }

  void _onEngineChange() {
    if (_engine.isFinished && !_handledEnd) {
      _handledEnd = true;
      if (_engine.phase == GamePhase.won) {
        widget.progress.markCompleted(widget.levelIndex);
      }
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _engine.removeListener(_onEngineChange);
    _pulse.dispose();
    _engine.dispose();
    super.dispose();
  }

  void _restart() {
    setState(() {
      _handledEnd = false;
      _engine.restart();
    });
  }

  void _goToNext() {
    final next = widget.levelIndex + 1;
    if (next < levelCount) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              GameScreen(progress: widget.progress, levelIndex: next),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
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
          child: ListenableBuilder(
            listenable: _engine,
            builder: (context, _) {
              return Stack(
                children: [
                  Column(
                    children: [
                      _topBar(),
                      _objective(),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: AnimatedBuilder(
                            animation: _pulse,
                            builder: (context, _) =>
                                GameBoard(engine: _engine, pulse: _pulse.value),
                          ),
                        ),
                      ),
                      _bottomPanel(),
                    ],
                  ),
                  if (_engine.isFinished) _endOverlay(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          _circleButton(Icons.arrow_back_rounded, () => Navigator.of(context).pop()),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
              color: LavaColors.panel,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black26, width: 2),
            ),
            child: Text('Level ${widget.levelIndex + 1}',
                style: LavaText.title(22)),
          ),
          const Spacer(),
          _circleButton(
            Icons.lightbulb_rounded,
            _engine.isPlanning ? _engine.applyHint : () {},
            color: _engine.isPlanning ? LavaColors.lavaGlow : LavaColors.stone,
          ),
        ],
      ),
    );
  }

  Widget _circleButton(IconData icon, VoidCallback onTap,
      {Color color = LavaColors.lavaOrange}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.black.withValues(alpha: 0.3), width: 2.5),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 3))],
        ),
        child: Icon(icon, color: Colors.white, size: 26),
      ),
    );
  }

  Widget _objective() {
    String text;
    Color color;
    if (_engine.isPlanning) {
      text = 'Build a dam to stop the lava!';
      color = LavaColors.creamDim;
    } else if (_engine.isFlowing) {
      text = 'The lava is flowing...';
      color = LavaColors.lavaGlow;
    } else if (_engine.phase == GamePhase.won) {
      text = 'Village saved!';
      color = LavaColors.success;
    } else {
      text = 'A hut was destroyed!';
      color = LavaColors.danger;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 2),
      child: Text(text, style: LavaText.body(16, color: color)),
    );
  }

  Widget _bottomPanel() {
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LavaColors.panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.black.withValues(alpha: 0.3), width: 3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: _toolChip(
                  ToolType.wall,
                  A.damWall,
                  'Wall',
                  _engine.wallsLeft,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _toolChip(
                  ToolType.cooler,
                  A.iceCooler,
                  'Cooler',
                  _engine.coolersLeft,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              LavaButton(
                label: 'Reset',
                icon: Icons.refresh_rounded,
                color: LavaColors.stone,
                shadowColor: LavaColors.stoneDark,
                fontSize: 18,
                onTap: _restart,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: LavaButton(
                  label: _engine.isFlowing ? 'Flowing...' : 'Start Lava',
                  icon: Icons.play_arrow_rounded,
                  fontSize: 20,
                  enabled: _engine.isPlanning,
                  onTap: _engine.startFlow,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toolChip(ToolType type, String asset, String label, int count) {
    final selected = _engine.selectedTool == type;
    final disabled = !_engine.isPlanning;
    return GestureDetector(
      onTap: disabled ? null : () => setState(() => _engine.selectedTool = type),
      child: Opacity(
        opacity: disabled ? 0.5 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? LavaColors.panelLight : LavaColors.maroon,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? LavaColors.lavaGlow : Colors.black26,
              width: selected ? 3 : 2,
            ),
          ),
          child: Row(
            children: [
              SizedBox(width: 38, height: 38, child: Image.asset(asset)),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: LavaText.body(15)),
                  Text('x$count',
                      style: LavaText.title(18,
                          color: count > 0
                              ? LavaColors.lavaGlow
                              : LavaColors.stone)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _endOverlay() {
    final won = _engine.phase == GamePhase.won;
    final hasNext = widget.levelIndex + 1 < levelCount;
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.6),
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(28),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: won
                    ? [LavaColors.panelLight, LavaColors.panel]
                    : [LavaColors.panel, LavaColors.deepMaroon],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                  color: won ? LavaColors.success : LavaColors.danger, width: 4),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  won ? Icons.emoji_events_rounded : Icons.sentiment_dissatisfied_rounded,
                  color: won ? LavaColors.lavaGlow : LavaColors.danger,
                  size: 72,
                ),
                const SizedBox(height: 8),
                Text(won ? 'Level Complete!' : 'Try Again!',
                    style: LavaText.title(28)),
                const SizedBox(height: 6),
                Text(
                  won
                      ? 'The village is safe from the lava.'
                      : 'The lava reached the village.',
                  textAlign: TextAlign.center,
                  style: LavaText.body(15, color: LavaColors.creamDim),
                ),
                const SizedBox(height: 20),
                if (won && hasNext)
                  LavaButton(
                    label: 'Next Level',
                    icon: Icons.arrow_forward_rounded,
                    width: double.infinity,
                    onTap: _goToNext,
                  )
                else if (won && !hasNext)
                  LavaButton(
                    label: 'All Levels Done!',
                    icon: Icons.star_rounded,
                    color: LavaColors.lavaGlow,
                    shadowColor: LavaColors.lavaDeep,
                    width: double.infinity,
                    onTap: () => Navigator.of(context).pop(),
                  )
                else
                  LavaButton(
                    label: 'Retry',
                    icon: Icons.refresh_rounded,
                    width: double.infinity,
                    onTap: _restart,
                  ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (won)
                      LavaButton(
                        label: 'Replay',
                        color: LavaColors.stone,
                        shadowColor: LavaColors.stoneDark,
                        fontSize: 16,
                        onTap: _restart,
                      ),
                    if (won) const SizedBox(width: 10),
                    LavaButton(
                      label: 'Levels',
                      color: LavaColors.stone,
                      shadowColor: LavaColors.stoneDark,
                      fontSize: 16,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

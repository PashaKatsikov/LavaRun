import 'package:flutter/material.dart';

/// Central place for the cute, cartoony Lava Run palette and text styles.
class LavaColors {
  static const Color deepMaroon = Color(0xFF2A1214);
  static const Color maroon = Color(0xFF3B1A1F);
  static const Color panel = Color(0xFF4A2126);
  static const Color panelLight = Color(0xFF5E2B31);

  static const Color lavaOrange = Color(0xFFFF7A2F);
  static const Color lavaDeep = Color(0xFFE8531B);
  static const Color lavaGlow = Color(0xFFFFC24B);
  static const Color lavaYellow = Color(0xFFFFD666);

  static const Color stone = Color(0xFF8A8F98);
  static const Color stoneDark = Color(0xFF4C4F57);

  static const Color ice = Color(0xFF63C7FF);
  static const Color iceDeep = Color(0xFF2E8FD6);

  static const Color grassGreen = Color(0xFF6FCF54);
  static const Color hutWood = Color(0xFFC98A4B);

  static const Color cream = Color(0xFFFFF3E0);
  static const Color creamDim = Color(0xFFE9D3B8);

  static const Color success = Color(0xFF57C84D);
  static const Color danger = Color(0xFFE84B3C);
}

class LavaText {
  static const String family = 'Baloo';

  static TextStyle title(double size, {Color color = LavaColors.cream}) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: color,
        height: 1.05,
        letterSpacing: 0.5,
      );

  static TextStyle body(double size, {Color color = LavaColors.cream}) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        height: 1.1,
      );
}

/// Reusable chunky cartoon button.
class LavaButton extends StatefulWidget {
  const LavaButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = LavaColors.lavaOrange,
    this.shadowColor = LavaColors.lavaDeep,
    this.textColor = Colors.white,
    this.icon,
    this.fontSize = 22,
    this.width,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final Color color;
  final Color shadowColor;
  final Color textColor;
  final IconData? icon;
  final double fontSize;
  final double? width;
  final bool enabled;

  @override
  State<LavaButton> createState() => _LavaButtonState();
}

class _LavaButtonState extends State<LavaButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final double depth = 6;
    final bool active = widget.enabled;
    return GestureDetector(
      onTapDown: active ? (_) => setState(() => _pressed = true) : null,
      onTapUp: active
          ? (_) {
              setState(() => _pressed = false);
              widget.onTap();
            }
          : null,
      onTapCancel: active ? () => setState(() => _pressed = false) : null,
      child: Opacity(
        opacity: active ? 1 : 0.5,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 70),
          width: widget.width,
          transform: Matrix4.translationValues(0, _pressed ? depth : 0, 0),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.black.withValues(alpha: 0.35), width: 3),
            boxShadow: _pressed
                ? []
                : [
                    BoxShadow(
                      color: widget.shadowColor,
                      offset: Offset(0, depth),
                      blurRadius: 0,
                    ),
                  ],
          ),
          // When the button has a fixed width, use Stack so the label is
          // perfectly centred regardless of the icon. When the button is
          // min-sized (no fixed width), a simple Row is cleaner and avoids
          // the icon overlapping the text on narrow buttons.
          child: widget.icon != null && widget.width != null
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.center,
                      child: Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: LavaText.title(widget.fontSize, color: widget.textColor),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      child: Icon(widget.icon,
                          color: widget.textColor, size: widget.fontSize + 4),
                    ),
                  ],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon,
                          color: widget.textColor, size: widget.fontSize + 4),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: LavaText.title(widget.fontSize, color: widget.textColor),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

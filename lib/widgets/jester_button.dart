import 'package:flutter/material.dart';

import '../theme.dart';

/// A themed, tappable button with a bell-bordered jester look.
class JesterButton extends StatefulWidget {
  const JesterButton({
    super.key,
    required this.label,
    required this.onTap,
    this.gradient = JesterColors.goldButton,
    this.fontSize = 24,
  });

  final String label;
  final VoidCallback onTap;
  final Gradient gradient;
  final double fontSize;

  @override
  State<JesterButton> createState() => _JesterButtonState();
}

class _JesterButtonState extends State<JesterButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          decoration: BoxDecoration(
            gradient: widget.gradient,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: JesterColors.brightGold, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: Text(
              widget.label,
              style: JesterTextStyles.button(widget.fontSize),
            ),
          ),
        ),
      ),
    );
  }
}

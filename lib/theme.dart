import 'package:flutter/material.dart';

/// Central palette for the Chaos Jester theme (purple / gold / chaotic accents).
class JesterColors {
  static const Color deepPurple = Color(0xFF1A0A2E);
  static const Color midPurple = Color(0xFF2D1B4E);
  static const Color violet = Color(0xFF6A1B9A);
  static const Color magenta = Color(0xFFB10DC9);
  static const Color gold = Color(0xFFFFC107);
  static const Color brightGold = Color(0xFFFFE082);
  static const Color toxicGreen = Color(0xFF7CFC00);
  static const Color cardWhite = Color(0xFFF3E9FF);

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF2D1B4E), Color(0xFF120421)],
  );

  static const LinearGradient goldButton = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFD54F), Color(0xFFFFA000)],
  );

  static const LinearGradient purpleButton = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF9C27B0), Color(0xFF6A1B9A)],
  );
}

class JesterTextStyles {
  static const String fontFamily = 'Serif';

  static TextStyle title(double size, {Color color = JesterColors.gold}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w900,
        color: color,
        letterSpacing: 1.5,
        shadows: const [
          Shadow(color: Colors.black87, blurRadius: 6, offset: Offset(2, 2)),
        ],
      );

  static TextStyle button(double size) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: Colors.white,
        letterSpacing: 1.2,
        shadows: const [
          Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(1, 1)),
        ],
      );
}

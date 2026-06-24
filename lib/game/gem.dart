import 'package:flutter/material.dart';

/// The six tile types, mapped to their artwork in /assets.
class GemType {
  static const int count = 6;

  static const List<String> assets = [
    'assets/diamond.webp',
    'assets/eye.webp',
    'assets/skull.webp',
    'assets/star.webp',
    'assets/jester_hat.webp',
    'assets/joker_card.webp',
  ];

  static const List<Color> glow = [
    Color(0xFF29B6F6), // diamond - blue
    Color(0xFFAB47BC), // eye - purple
    Color(0xFF66BB6A), // skull - green
    Color(0xFFFFCA28), // star - gold
    Color(0xFFEF5350), // jester hat - red
    Color(0xFFFF7043), // joker card - orange
  ];
}

/// A single tile instance on the board. Identity is stable so the UI can
/// animate it as it moves, regardless of grid position changes.
class Gem {
  Gem({
    required this.id,
    required this.type,
    required this.row,
    required this.col,
  });

  final int id;
  int type;
  int row;
  int col;
  bool removing = false;
}

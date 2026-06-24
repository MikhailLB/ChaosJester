import 'dart:math';

import 'package:flutter/material.dart';

import '../game/gem.dart';
import '../theme.dart';

const int kRows = 8;
const int kCols = 7;
const int kStartMoves = 25;
const int kChaosMax = 14;
const Duration kAnim = Duration(milliseconds: 220);

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final Random _rng = Random();
  final List<Gem> _gems = [];
  late List<List<Gem?>> _grid;
  int _nextId = 0;

  int _score = 0;
  int _moves = kStartMoves;
  int _chaos = 0;
  bool _busy = false;
  String? _chaosBanner;

  // Swipe tracking.
  Point<int>? _dragStart;

  @override
  void initState() {
    super.initState();
    _initBoard();
  }

  // ---------------------------------------------------------------------------
  // Board setup
  // ---------------------------------------------------------------------------

  void _initBoard() {
    _gems.clear();
    _grid = List.generate(kRows, (_) => List<Gem?>.filled(kCols, null));
    for (int r = 0; r < kRows; r++) {
      for (int c = 0; c < kCols; c++) {
        int type;
        do {
          type = _rng.nextInt(GemType.count);
        } while (_createsInitialMatch(r, c, type));
        final gem = Gem(id: _nextId++, type: type, row: r, col: c);
        _grid[r][c] = gem;
        _gems.add(gem);
      }
    }
  }

  bool _createsInitialMatch(int r, int c, int type) {
    if (c >= 2 &&
        _grid[r][c - 1]?.type == type &&
        _grid[r][c - 2]?.type == type) {
      return true;
    }
    if (r >= 2 &&
        _grid[r - 1][c]?.type == type &&
        _grid[r - 2][c]?.type == type) {
      return true;
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Matching
  // ---------------------------------------------------------------------------

  Set<Gem> _findMatches() {
    final Set<Gem> matched = {};
    // Horizontal runs.
    for (int r = 0; r < kRows; r++) {
      int runStart = 0;
      for (int c = 1; c <= kCols; c++) {
        final same = c < kCols &&
            _grid[r][c] != null &&
            _grid[r][c - 1] != null &&
            _grid[r][c]!.type == _grid[r][c - 1]!.type;
        if (!same) {
          if (c - runStart >= 3) {
            for (int k = runStart; k < c; k++) {
              matched.add(_grid[r][k]!);
            }
          }
          runStart = c;
        }
      }
    }
    // Vertical runs.
    for (int c = 0; c < kCols; c++) {
      int runStart = 0;
      for (int r = 1; r <= kRows; r++) {
        final same = r < kRows &&
            _grid[r][c] != null &&
            _grid[r - 1][c] != null &&
            _grid[r][c]!.type == _grid[r - 1][c]!.type;
        if (!same) {
          if (r - runStart >= 3) {
            for (int k = runStart; k < r; k++) {
              matched.add(_grid[k][c]!);
            }
          }
          runStart = r;
        }
      }
    }
    return matched;
  }

  // ---------------------------------------------------------------------------
  // Player interaction
  // ---------------------------------------------------------------------------

  Future<void> _trySwap(Gem a, Point<int> dir) async {
    if (_busy) return;
    final nr = a.row + dir.y;
    final nc = a.col + dir.x;
    if (nr < 0 || nr >= kRows || nc < 0 || nc >= kCols) return;
    final b = _grid[nr][nc];
    if (b == null) return;

    _busy = true;
    _swapInGrid(a, b);
    setState(() {});
    await Future.delayed(kAnim);

    final matches = _findMatches();
    if (matches.isEmpty) {
      // No match — swap back.
      _swapInGrid(a, b);
      setState(() {});
      await Future.delayed(kAnim);
      _busy = false;
      return;
    }

    setState(() => _moves--);
    await _resolveCascades(comboBase: 1);

    await _maybeTriggerChaos();

    _busy = false;
    setState(() {});
    _checkGameOver();
  }

  void _swapInGrid(Gem a, Gem b) {
    final ar = a.row, ac = a.col, br = b.row, bc = b.col;
    _grid[ar][ac] = b;
    _grid[br][bc] = a;
    a.row = br;
    a.col = bc;
    b.row = ar;
    b.col = ac;
  }

  // ---------------------------------------------------------------------------
  // Cascade resolution
  // ---------------------------------------------------------------------------

  Future<void> _resolveCascades({int comboBase = 1}) async {
    int combo = comboBase;
    while (true) {
      final matches = _findMatches();
      if (matches.isEmpty) break;

      _score += matches.length * 10 * combo;
      _chaos = (_chaos + matches.length).clamp(0, kChaosMax);
      combo++;

      // Pop animation.
      for (final g in matches) {
        g.removing = true;
      }
      setState(() {});
      await Future.delayed(const Duration(milliseconds: 160));

      for (final g in matches) {
        _grid[g.row][g.col] = null;
        _gems.remove(g);
      }
      setState(() {});

      await _collapseAndRefill();
    }
  }

  Future<void> _collapseAndRefill() async {
    final List<Gem> newGems = [];
    for (int c = 0; c < kCols; c++) {
      // Compact existing gems downward.
      int writeRow = kRows - 1;
      for (int r = kRows - 1; r >= 0; r--) {
        final g = _grid[r][c];
        if (g != null) {
          _grid[r][c] = null;
          g.row = writeRow;
          _grid[writeRow][c] = g;
          writeRow--;
        }
      }
      // Spawn new gems above the board for the empty top cells.
      int spawnOffset = 1;
      for (int r = writeRow; r >= 0; r--) {
        final gem = Gem(
          id: _nextId++,
          type: _rng.nextInt(GemType.count),
          row: -spawnOffset, // start above the visible board
          col: c,
        );
        _grid[r][c] = gem; // logical target
        _gems.add(gem);
        newGems.add(gem);
        spawnOffset++;
      }
    }

    // Phase 1: existing gems animate down; new gems are positioned above.
    setState(() {});
    await Future.delayed(const Duration(milliseconds: 30));

    // Phase 2: drop the new gems into their target rows.
    for (final g in newGems) {
      for (int r = 0; r < kRows; r++) {
        if (_grid[r][g.col] == g) {
          g.row = r;
          break;
        }
      }
    }
    setState(() {});
    await Future.delayed(kAnim);
  }

  // ---------------------------------------------------------------------------
  // Chaos events
  // ---------------------------------------------------------------------------

  Future<void> _maybeTriggerChaos() async {
    if (_chaos < kChaosMax) return;
    _chaos = 0;
    final event = _rng.nextInt(3);
    switch (event) {
      case 0:
        await _chaosShuffle();
        break;
      case 1:
        await _chaosColorBomb();
        break;
      default:
        await _chaosJokersGift();
    }
  }

  Future<void> _showBanner(String text) async {
    setState(() => _chaosBanner = text);
    await Future.delayed(const Duration(milliseconds: 1100));
    if (mounted) setState(() => _chaosBanner = null);
  }

  Future<void> _chaosShuffle() async {
    await _showBanner('CHAOS!\nSHUFFLE');
    for (final g in _gems) {
      g.type = _rng.nextInt(GemType.count);
    }
    setState(() {});
    await Future.delayed(const Duration(milliseconds: 250));
    await _resolveCascades(comboBase: 2);
  }

  Future<void> _chaosColorBomb() async {
    final type = _rng.nextInt(GemType.count);
    await _showBanner('CHAOS!\nCOLOR BOMB');
    final victims = _gems.where((g) => g.type == type).toList();
    if (victims.isEmpty) return;
    _score += victims.length * 15;
    for (final g in victims) {
      g.removing = true;
    }
    setState(() {});
    await Future.delayed(const Duration(milliseconds: 200));
    for (final g in victims) {
      _grid[g.row][g.col] = null;
      _gems.remove(g);
    }
    setState(() {});
    await _collapseAndRefill();
    await _resolveCascades(comboBase: 2);
  }

  Future<void> _chaosJokersGift() async {
    await _showBanner("JOKER'S GIFT\n+3 MOVES");
    setState(() => _moves += 3);
  }

  // ---------------------------------------------------------------------------
  // Game over
  // ---------------------------------------------------------------------------

  void _checkGameOver() {
    if (_moves > 0) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: JesterColors.midPurple,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: JesterColors.gold, width: 2),
        ),
        title: Center(
          child: Text('GAME OVER', style: JesterTextStyles.title(28)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/jester_character.webp', height: 120),
            const SizedBox(height: 12),
            Text('Final Score', style: JesterTextStyles.button(16)),
            Text('$_score',
                style: JesterTextStyles.title(40,
                    color: JesterColors.brightGold)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
            child: Text('MENU', style: JesterTextStyles.button(18)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _restart();
            },
            child: Text('REPLAY',
                style: JesterTextStyles.button(18)
                    .copyWith(color: JesterColors.brightGold)),
          ),
        ],
      ),
    );
  }

  void _restart() {
    setState(() {
      _score = 0;
      _moves = kStartMoves;
      _chaos = 0;
      _chaosBanner = null;
      _busy = false;
      _initBoard();
    });
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/bg.webp', fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(color: Colors.black54),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                Expanded(child: Center(child: _buildBoard())),
                _buildChaosMeter(),
                const SizedBox(height: 12),
              ],
            ),
          ),
          if (_chaosBanner != null) _buildBannerOverlay(),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: JesterColors.brightGold),
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: _statChip('SCORE', '$_score', JesterColors.gold),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _statChip('MOVES', '$_moves', JesterColors.magenta),
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 2),
      ),
      child: Column(
        children: [
          Text(label,
              style: JesterTextStyles.button(12).copyWith(color: color)),
          Text(value, style: JesterTextStyles.button(22)),
        ],
      ),
    );
  }

  Widget _buildChaosMeter() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Text('CHAOS METER',
              style: JesterTextStyles.button(12)
                  .copyWith(color: JesterColors.toxicGreen, letterSpacing: 2)),
          const SizedBox(height: 4),
          Container(
            height: 16,
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: JesterColors.toxicGreen, width: 2),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (_chaos / kChaosMax).clamp(0.0, 1.0),
              child: Container(
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [JesterColors.toxicGreen, JesterColors.gold],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoard() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth - 16;
        final maxH = constraints.maxHeight - 16;
        final tile = min(maxW / kCols, maxH / kRows);
        final boardW = tile * kCols;
        final boardH = tile * kRows;
        return Container(
          width: boardW + 12,
          height: boardH + 12,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: JesterColors.gold, width: 3),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: GestureDetector(
              onPanDown: (d) => _onPanDown(d, tile),
              onPanUpdate: (d) => _onPanUpdate(d, tile),
              onPanEnd: (_) => _dragStart = null,
              child: SizedBox(
                width: boardW,
                height: boardH,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    for (final gem in _gems) _buildGem(gem, tile),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGem(Gem gem, double tile) {
    return AnimatedPositioned(
      key: ValueKey(gem.id),
      duration: kAnim,
      curve: Curves.easeInOut,
      left: gem.col * tile,
      top: gem.row * tile,
      width: tile,
      height: tile,
      child: AnimatedScale(
        scale: gem.removing ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeIn,
        child: Padding(
          padding: const EdgeInsets.all(2.5),
          child: Image.asset(GemType.assets[gem.type], fit: BoxFit.contain),
        ),
      ),
    );
  }

  Widget _buildBannerOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: Colors.black.withValues(alpha: 0.3),
          alignment: Alignment.center,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1.0),
            duration: const Duration(milliseconds: 300),
            curve: Curves.elasticOut,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Text(
              _chaosBanner!,
              textAlign: TextAlign.center,
              style: JesterTextStyles.title(46, color: JesterColors.toxicGreen),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Gesture helpers
  // ---------------------------------------------------------------------------

  void _onPanDown(DragDownDetails d, double tile) {
    final c = (d.localPosition.dx / tile).floor();
    final r = (d.localPosition.dy / tile).floor();
    if (r >= 0 && r < kRows && c >= 0 && c < kCols) {
      _dragStart = Point(c, r);
    } else {
      _dragStart = null;
    }
  }

  void _onPanUpdate(DragUpdateDetails d, double tile) {
    if (_dragStart == null || _busy) return;
    final dx = d.localPosition.dx - (_dragStart!.x + 0.5) * tile;
    final dy = d.localPosition.dy - (_dragStart!.y + 0.5) * tile;
    final threshold = tile * 0.45;
    if (dx.abs() < threshold && dy.abs() < threshold) return;

    Point<int> dir;
    if (dx.abs() > dy.abs()) {
      dir = Point(dx > 0 ? 1 : -1, 0);
    } else {
      dir = Point(0, dy > 0 ? 1 : -1);
    }
    final gem = _grid[_dragStart!.y][_dragStart!.x];
    final start = _dragStart;
    _dragStart = null;
    if (gem != null) {
      _trySwap(gem, dir);
    } else {
      _dragStart = start;
    }
  }
}

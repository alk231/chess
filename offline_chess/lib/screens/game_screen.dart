import 'package:chess/chess.dart' as chess;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../models/game_settings.dart';
import '../providers/game_state_provider.dart';
import '../widgets/chess_board.dart';
import '../widgets/game_over_dialog.dart';
import '../widgets/move_commentary_list.dart';
import 'settings_screen.dart';
import '../features/analyze/analyze_screen.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen>
    with WidgetsBindingObserver {
  bool _dialogVisible = false;

  Future<void> _copyFen() async {
    final fen = ref.read(gameProvider).game.fen;
    await Clipboard.setData(ClipboardData(text: fen));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('FEN copied')));
  }

  Future<void> _sharePgn() async {
    final state = ref.read(gameProvider);
    final pgn = state.game.pgn({'newline_char': '\n'});
    await SharePlus.instance.share(
      ShareParams(text: pgn, subject: 'Offline Chess game'),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      ref.read(gameProvider).pauseClocks();
    } else if (state == AppLifecycleState.resumed) {
      ref.read(gameProvider).resumeClocks();
    }
  }

  Future<String?> _choosePromotion() => showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Promote pawn to'),
      content: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        children: [
          _promotionButton(context, 'q', 'Queen'),
          _promotionButton(context, 'r', 'Rook'),
          _promotionButton(context, 'b', 'Bishop'),
          _promotionButton(context, 'n', 'Knight'),
        ],
      ),
    ),
  );

  Widget _promotionButton(BuildContext context, String piece, String label) =>
      TextButton(
        onPressed: () => Navigator.pop(context, piece),
        child: Text(label),
      );

  Future<void> _onSquare(String square) async {
    await ref
        .read(gameProvider)
        .moveTo(square, choosePromotion: _choosePromotion);
  }

  Future<void> _onDragMove(String from, String to) async {
    final state = ref.read(gameProvider);
    state.selectSquare(from);
    await state.moveTo(to, choosePromotion: _choosePromotion);
  }

  Future<void> _confirmResign() async {
    final resign = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resign game?'),
        content: const Text('The game will end and be recorded as a loss.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Resign'),
          ),
        ],
      ),
    );
    if (resign == true) await ref.read(gameProvider).resign();
  }

  Future<void> _offerDraw() async {
    final accepted = await ref.read(gameProvider).offerDraw();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          accepted ? 'Draw accepted' : 'The engine declines the draw offer',
        ),
      ),
    );
  }

  void _showGameOver(String result, GameStateProvider state) {
    if (_dialogVisible || !mounted) return;
    _dialogVisible = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => GameOverDialog(
          result: result,
          win: result.toLowerCase().contains(
            state.playerColor == chess.Color.WHITE
                ? 'white wins'
                : 'black wins',
          ),
          onShare: _sharePgn,
          onAnalyze: () {
            Navigator.pop(dialogContext);
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AnalyzeScreen()),
            );
          },
          onHome: () {
            Navigator.pop(dialogContext);
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
          onRematch: () async {
            Navigator.pop(dialogContext);
            await state.startNewGame(
              color: state.playerColor == chess.Color.WHITE
                  ? PlayerColor.white
                  : PlayerColor.black,
              selectedDifficulty: state.difficulty,
            );
            _dialogVisible = false;
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<GameStateProvider>(gameProvider, (previous, next) {
      if (previous?.gameOver != true && next.gameOver && next.result != null) {
        _showGameOver(next.result!, next);
      }
    });
    final state = ref.watch(gameProvider);
    final humanName = state.playerColor == chess.Color.WHITE
        ? 'You · White'
        : 'You · Black';
    final opponentName = state.playerColor == chess.Color.WHITE
        ? 'Stockfish · Black'
        : 'Stockfish · White';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Game'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Flip board',
            icon: const Icon(Icons.flip),
            onPressed: state.toggleBoard,
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'fen') _copyFen();
              if (value == 'pgn') _sharePgn();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'fen', child: Text('Copy FEN')),
              PopupMenuItem(value: 'pgn', child: Text('Share PGN')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _PlayerStrip(
              name: opponentName,
              rating: 'Stockfish · ${state.difficulty.label}',
              active: state.isThinking,
              clock: state.blackTime,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                children: [
                  ChessBoard(
                    game: state.game,
                    flipped: state.flipped,
                    enabled:
                        !state.isThinking &&
                        !state.gameOver &&
                        state.isPlayersTurn,
                    selectedSquare: state.selectedSquare,
                    legalTargets: state.selectedSquare == null
                        ? const []
                        : state.legalTargets(state.selectedSquare!),
                    lastMove: state.lastMove,
                    hintFrom: state.hintFrom,
                    hintTo: state.hintTo,
                    showLegalMoves: state.settings.showLegalMoves,
                    theme: state.settings.boardTheme,
                    pieceSet: state.settings.pieceSet,
                    coordinatesOn: state.settings.coordinatesOn,
                    onSquare: _onSquare,
                    onMove: _onDragMove,
                  ),
                  if (state.hintSentence != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE7EFF8),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.lightbulb_outline, size: 18),
                          const SizedBox(width: 8),
                          Expanded(child: Text(state.hintSentence!)),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 7),
                  _PlayerStrip(
                    name: humanName,
                    rating: 'Player',
                    active: state.isPlayersTurn && !state.isThinking,
                    clock: state.whiteTime,
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 10, bottom: 5),
                    child: Text(
                      'MOVE COMMENTARY',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 142,
                    child: MoveCommentaryList(entries: state.commentary),
                  ),
                  if (state.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        state.error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 9),
          child: Row(
            children: [
              _ActionButton(
                icon: Icons.undo,
                label: 'Undo',
                onPressed: state.canUndo ? state.undo : null,
              ),
              _ActionButton(
                icon: Icons.handshake_outlined,
                label: 'Draw',
                onPressed: state.gameOver || state.isThinking
                    ? null
                    : _offerDraw,
              ),
              _ActionButton(
                icon: Icons.lightbulb_outline,
                label: 'Hint',
                onPressed:
                    state.isThinking || state.gameOver || !state.isPlayersTurn
                    ? null
                    : state.requestHint,
              ),
              Expanded(
                child: Text(
                  state.isThinking
                      ? 'Thinking...'
                      : state.gameOver
                      ? 'Game over'
                      : state.isPlayersTurn
                      ? 'Your turn'
                      : 'Thinking...',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
              _ActionButton(
                icon: Icons.flag_outlined,
                label: 'Resign',
                onPressed: state.gameOver || state.isThinking
                    ? null
                    : _confirmResign,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerStrip extends StatelessWidget {
  const _PlayerStrip({
    required this.name,
    required this.rating,
    required this.active,
    required this.clock,
  });

  final String name;
  final String rating;
  final bool active;
  final Duration clock;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    child: Row(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: active ? const Color(0xFF2E6B55) : Colors.black12,
          child: Icon(
            Icons.person,
            size: 18,
            color: active ? Colors.white : Colors.black54,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                rating,
                style: const TextStyle(fontSize: 11, color: Colors.black54),
              ),
            ],
          ),
        ),
        Text(
          '${clock.inMinutes.remainder(60).toString().padLeft(2, '0')}:${clock.inSeconds.remainder(60).toString().padLeft(2, '0')}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        if (active) const Icon(Icons.circle, size: 9, color: Color(0xFF4C946E)),
      ],
    ),
  );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      minimumSize: const Size(54, 46),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20),
        Text(label, style: const TextStyle(fontSize: 10)),
      ],
    ),
  );
}

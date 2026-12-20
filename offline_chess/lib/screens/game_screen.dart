import 'dart:async';
import 'dart:math' as math;

import 'package:chess/chess.dart' as chess;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../models/game_settings.dart';
import '../providers/game_state_provider.dart';
import '../core/theme/app_page_route.dart';
import '../widgets/chess_board.dart';
import '../widgets/game_over_dialog.dart';
import '../widgets/move_commentary_list.dart';
import '../data/opening_catalog.dart';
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
  List<OpeningData> _openings = openingCatalog;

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
    unawaited(_loadOpeningCatalog());
  }

  Future<void> _loadOpeningCatalog() async {
    try {
      final catalog = await loadOpeningCatalog();
      if (mounted) setState(() => _openings = catalog);
    } catch (error, stack) {
      debugPrint('Could not load opening catalog: $error\n$stack');
    }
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

  Future<void> _confirmResign() async {
    final resign = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Resign game?',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text('The game will end and be recorded as a loss.'),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep playing'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Resign'),
              ),
            ],
          ),
        ),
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
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        builder: (dialogContext) => GameOverDialog(
          result: result,
          whiteAccuracy: state.accuracyForColor(chess.Color.WHITE),
          blackAccuracy: state.accuracyForColor(chess.Color.BLACK),
          whiteClassifications: state.classificationCountsForColor(
            chess.Color.WHITE,
          ),
          blackClassifications: state.classificationCountsForColor(
            chess.Color.BLACK,
          ),
          win: result.toLowerCase().contains(
            state.playerColor == chess.Color.WHITE
                ? 'white wins'
                : 'black wins',
          ),
          onShare: _sharePgn,
          onAnalyze: () {
            Navigator.pop(dialogContext);
            Navigator.of(
              context,
            ).push(AppPageRoute<void>(builder: (_) => const AnalyzeScreen()));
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

  String? _openingName(GameStateProvider state) {
    final history = state.game.getHistory().cast<String>();
    OpeningData? best;
    var bestLength = 0;
    for (final opening in _openings) {
      final moves = opening.moves
          .replaceAll(RegExp(r'\d+\.(?:\.\.)?'), ' ')
          .split(RegExp(r'\s+'))
          .where((move) => move.isNotEmpty)
          .toList();
      if (moves.length > history.length || moves.length <= bestLength) continue;
      var matches = true;
      for (var index = 0; index < moves.length; index++) {
        if (moves[index] != history[index]) {
          matches = false;
          break;
        }
      }
      if (matches) {
        best = opening;
        bestLength = moves.length;
      }
    }
    return best?.name;
  }

  String _captureDetails(GameStateProvider state, chess.Color side) {
    final history = state.game.getHistory({'verbose': true});
    final won = <String>[];
    var whiteMaterial = 0;
    var blackMaterial = 0;
    const values = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9};
    for (var index = 0; index < history.length; index++) {
      final move = history[index] as Map;
      final captured = move['captured'] as String?;
      if (captured == null) continue;
      final moverIsWhite = index.isEven;
      final value = values[captured.toLowerCase()] ?? 0;
      if (moverIsWhite) {
        whiteMaterial += value;
      } else {
        blackMaterial += value;
      }
      if (moverIsWhite == (side == chess.Color.WHITE)) {
        won.add(captured.toUpperCase());
      }
    }
    final advantage = side == chess.Color.WHITE
        ? whiteMaterial - blackMaterial
        : blackMaterial - whiteMaterial;
    final captures = won.isEmpty ? 'No captures' : 'Captured ${won.join(' ')}';
    return '$captures  ·  Material ${advantage >= 0 ? '+' : ''}$advantage';
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<GameStateProvider>(gameProvider, (previous, next) {
      if (previous?.gameOver != true && next.gameOver && next.result != null) {
        _showGameOver(next.result!, next);
      }
    });
    final watchedState = ref.watch(
      gameProvider.select(
        (state) => (
          positionVersion: state.positionVersion,
          selectedSquare: state.selectedSquare,
          hintFrom: state.hintFrom,
          hintTo: state.hintTo,
          hintSentence: state.hintSentence,
          settings: state.settings,
          difficulty: state.difficulty,
          playerColor: state.playerColor,
          flipped: state.flipped,
          isThinking: state.isThinking,
          gameOver: state.gameOver,
          isPlayersTurn: state.isPlayersTurn,
          canUndo: state.canUndo,
          result: state.result,
          error: state.error,
          evaluation: state.evaluationWhiteCentipawns,
          reviewPly: state.reviewPly,
        ),
      ),
    );
    final state = ref.read(gameProvider);
    assert(watchedState.positionVersion == state.positionVersion);
    final humanName = state.settings.playerName;
    final opponentName = state.playerColor == chess.Color.WHITE
        ? 'Stockfish · Black'
        : 'Stockfish · White';
    final opponentColor = state.playerColor == chess.Color.WHITE
        ? chess.Color.BLACK
        : chess.Color.WHITE;
    final shortScreen = MediaQuery.sizeOf(context).height < 700;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const SizedBox.shrink(),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(
              context,
            ).push(AppPageRoute<void>(builder: (_) => const SettingsScreen())),
          ),
          IconButton(
            tooltip: 'Share game',
            icon: const Icon(Icons.share_outlined),
            onPressed: _sharePgn,
          ),
          IconButton(
            tooltip: 'Flip board',
            icon: const Icon(Icons.sync),
            onPressed: state.toggleBoard,
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'fen') _copyFen();
              if (value == 'draw') _offerDraw();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'draw', child: Text('Offer draw')),
              PopupMenuItem(value: 'fen', child: Text('Copy FEN')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Column(
              children: [
                if (state.reviewPly != null)
                  Material(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    child: ListTile(
                      dense: true,
                      title: const Text('Reviewing an earlier position'),
                      trailing: TextButton(
                        onPressed: () => state.reviewAtPly(null),
                        child: const Text('Back to live game'),
                      ),
                    ),
                  ),
                _ClockedPlayerStrip(
                  clockState: state.clockState,
                  white: opponentColor == chess.Color.WHITE,
                  child: (clock) => _PlayerStrip(
                    name: opponentName,
                    rating:
                        '${state.difficulty.label}${_openingName(state) == null ? '' : ' · ${_openingName(state)}'}',
                    details: _captureDetails(state, opponentColor),
                    active: state.isThinking,
                    clock: clock,
                  ),
                ),
                Expanded(flex: shortScreen ? 8 : 7, child: const _GameBoard()),
                _ClockedPlayerStrip(
                  clockState: state.clockState,
                  white: state.playerColor == chess.Color.WHITE,
                  child: (clock) => _PlayerStrip(
                    name: humanName,
                    rating: state.playerColor == chess.Color.WHITE
                        ? 'White · You'
                        : 'Black · You',
                    details: _captureDetails(state, state.playerColor),
                    active: state.isPlayersTurn && !state.isThinking,
                    clock: clock,
                  ),
                ),
                if (state.hintSentence != null && state.reviewPly == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          children: [
                            const Icon(Icons.lightbulb_outline, size: 18),
                            const SizedBox(width: 8),
                            Expanded(child: Text(state.hintSentence!)),
                          ],
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  child: Row(
                    children: [
                      _ActionButton(
                        icon: Icons.undo_rounded,
                        label: 'Undo',
                        onPressed: state.canUndo ? state.undo : null,
                      ),
                      _ActionButton(
                        icon: Icons.lightbulb_outline,
                        label: 'Hint',
                        onPressed:
                            state.isThinking ||
                                state.gameOver ||
                                !state.isPlayersTurn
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
                      const CircleAvatar(
                        radius: 16,
                        child: Icon(Icons.face_3, size: 20),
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
                Expanded(
                  flex: shortScreen ? 4 : 4,
                  child: const _CommentaryArea(),
                ),
                if (state.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      state.error!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CommentaryArea extends ConsumerWidget {
  const _CommentaryArea();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gameProvider.select((state) => state.commentaryVersion));
    final state = ref.read(gameProvider);
    final shortScreen = MediaQuery.sizeOf(context).height < 700;
    return shortScreen
        ? DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.22,
            maxChildSize: 0.75,
            builder: (context, scrollController) => MoveCommentaryList(
              entries: state.commentary,
              scrollController: scrollController,
              onEntryTap: (entry) => state.reviewAtPly(entry.ply),
            ),
          )
        : MoveCommentaryList(
            entries: state.commentary,
            onEntryTap: (entry) => state.reviewAtPly(entry.ply),
          );
  }
}

class _GameBoard extends ConsumerWidget {
  const _GameBoard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(
      gameProvider.select(
        (state) => (
          positionVersion: state.positionVersion,
          selectedSquare: state.selectedSquare,
          hintFrom: state.hintFrom,
          hintTo: state.hintTo,
          flipped: state.flipped,
          showLegalMoves: state.settings.showLegalMoves,
          boardTheme: state.settings.boardTheme,
          pieceSet: state.settings.pieceSet,
          coordinatesOn: state.settings.coordinatesOn,
          showEvaluationBar: state.settings.showEvaluationBar,
          evaluation: state.evaluationWhiteCentipawns,
          isThinking: state.isThinking,
          gameOver: state.gameOver,
          isPlayersTurn: state.isPlayersTurn,
          reviewPly: state.reviewPly,
        ),
      ),
    );
    final state = ref.read(gameProvider);
    final displayedGame = selected.reviewPly == null
        ? state.game
        : _replayPosition(state.game, selected.reviewPly!);
    final displayedHistory = displayedGame.getHistory({'verbose': true});
    final lastMove = selected.reviewPly == null
        ? state.lastMove
        : displayedHistory.isEmpty
        ? null
        : Map<String, dynamic>.from(displayedHistory.last as Map);

    return LayoutBuilder(
      builder: (context, constraints) {
        final evaluationWidth = selected.showEvaluationBar ? 15.0 : 0.0;
        final boardSize = math.max(
          0.0,
          math.min(
            constraints.maxWidth - evaluationWidth,
            constraints.maxHeight,
          ),
        );
        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected.showEvaluationBar)
                _EvaluationBar(
                  value: selected.evaluation ?? 0,
                  height: boardSize,
                ),
              SizedBox.square(
                dimension: boardSize,
                child: ChessBoard(
                  game: displayedGame,
                  flipped: selected.flipped,
                  enabled:
                      selected.reviewPly == null &&
                      !selected.isThinking &&
                      !selected.gameOver &&
                      selected.isPlayersTurn,
                  selectedSquare: selected.reviewPly == null
                      ? selected.selectedSquare
                      : null,
                  legalTargets:
                      selected.reviewPly == null &&
                          selected.selectedSquare != null
                      ? state.legalTargets(selected.selectedSquare!)
                      : const [],
                  lastMove: lastMove,
                  hintFrom: selected.reviewPly == null
                      ? selected.hintFrom
                      : null,
                  hintTo: selected.reviewPly == null ? selected.hintTo : null,
                  showLegalMoves: selected.showLegalMoves,
                  theme: selected.boardTheme,
                  pieceSet: selected.pieceSet,
                  coordinatesOn: selected.coordinatesOn,
                  onSquare: (square) => _moveTo(context, ref, square),
                  onMove: (from, to) => _moveFromTo(context, ref, from, to),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _moveTo(
    BuildContext context,
    WidgetRef ref,
    String square,
  ) async {
    final state = ref.read(gameProvider);
    await state.moveTo(
      square,
      choosePromotion: state.settings.autoQueen
          ? null
          : () => _choosePromotion(context),
    );
  }

  Future<void> _moveFromTo(
    BuildContext context,
    WidgetRef ref,
    String from,
    String to,
  ) async {
    final state = ref.read(gameProvider);
    state.selectSquare(from);
    await state.moveTo(
      to,
      choosePromotion: state.settings.autoQueen
          ? null
          : () => _choosePromotion(context),
    );
  }
}

chess.Chess _replayPosition(chess.Chess game, int ply) {
  final position = chess.Chess();
  for (final san in game.getHistory().cast<String>().take(ply)) {
    if (!position.move(san)) break;
  }
  return position;
}

Future<String?> _choosePromotion(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Promote pawn to',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  _promotionButton(context, 'q', 'Queen'),
                  _promotionButton(context, 'r', 'Rook'),
                  _promotionButton(context, 'b', 'Bishop'),
                  _promotionButton(context, 'n', 'Knight'),
                ],
              ),
            ],
          ),
        ),
      ),
    );

Widget _promotionButton(BuildContext context, String piece, String label) =>
    TextButton(
      onPressed: () => Navigator.pop(context, piece),
      child: Text(label),
    );

class _PlayerStrip extends StatelessWidget {
  const _PlayerStrip({
    required this.name,
    required this.rating,
    required this.details,
    required this.active,
    required this.clock,
  });

  final String name;
  final String rating;
  final String details;
  final bool active;
  final Duration clock;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: active
                ? colors.primary
                : colors.surfaceContainerHighest,
            child: Icon(
              Icons.person,
              size: 18,
              color: active ? colors.onPrimary : colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  rating,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9, color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Text(
            '${clock.inMinutes.remainder(60).toString().padLeft(2, '0')}:${clock.inSeconds.remainder(60).toString().padLeft(2, '0')}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (active)
            Padding(
              padding: const EdgeInsets.only(left: 7),
              child: Icon(Icons.circle, size: 9, color: colors.primary),
            ),
        ],
      ),
    );
  }
}

class _ClockedPlayerStrip extends StatelessWidget {
  const _ClockedPlayerStrip({
    required this.clockState,
    required this.white,
    required this.child,
  });

  final ValueListenable<ClockState> clockState;
  final bool white;
  final Widget Function(Duration clock) child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ClockState>(
    valueListenable: clockState,
    builder: (context, clocks, _) => child(white ? clocks.white : clocks.black),
  );
}

class _EvaluationBar extends StatelessWidget {
  const _EvaluationBar({required this.value, required this.height});

  final int value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final whiteShare = (0.5 + value.clamp(-1000, 1000) / 2000)
        .clamp(0.06, 0.94)
        .toDouble();
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Container(
        width: 9,
        height: height,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: Align(
          alignment: Alignment.topCenter,
          child: FractionallySizedBox(
            heightFactor: whiteShare,
            widthFactor: 1,
            child: ColoredBox(color: colors.primary),
          ),
        ),
      ),
    );
  }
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
      minimumSize: const Size(54, 48),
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

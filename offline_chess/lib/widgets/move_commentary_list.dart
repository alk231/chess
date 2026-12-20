import 'package:flutter/material.dart';

import '../models/commentary_entry.dart';

class MoveCommentaryList extends StatefulWidget {
  const MoveCommentaryList({
    required this.entries,
    this.onEntryTap,
    this.scrollController,
    super.key,
  });

  final List<CommentaryEntry> entries;
  final ValueChanged<CommentaryEntry>? onEntryTap;
  final ScrollController? scrollController;

  @override
  State<MoveCommentaryList> createState() => _MoveCommentaryListState();
}

class _MoveCommentaryListState extends State<MoveCommentaryList> {
  final ScrollController _controller = ScrollController();
  ScrollController get _activeController =>
      widget.scrollController ?? _controller;
  bool _followLatest = true;

  @override
  void didUpdateWidget(covariant MoveCommentaryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entries.length != oldWidget.entries.length && _followLatest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_activeController.hasClients) {
          _activeController.animateTo(
            _activeController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) {
      return Center(
        child: Text(
          'Move commentary will appear here',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollUpdateNotification &&
            notification.scrollDelta != null &&
            notification.scrollDelta! < 0) {
          if (mounted) setState(() => _followLatest = false);
        }
        return false;
      },
      child: Stack(
        children: [
          ListView.separated(
            controller: _activeController,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 48),
            itemCount: widget.entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 7),
            itemBuilder: (context, index) {
              final entry = widget.entries[index];
              return TweenAnimationBuilder<double>(
                key: ValueKey(entry.ply),
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 220 + (index % 5) * 35),
                curve: Curves.easeOut,
                child: Card(
                  color: Theme.of(context).colorScheme.tertiaryContainer
                      .withValues(alpha: 0.62),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: widget.onEntryTap == null
                        ? null
                        : () => widget.onEntryTap!(entry),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 15,
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .surface
                                    .withValues(alpha: 0.8),
                                child: Icon(
                                  entry.isBlackMove
                                      ? Icons.smart_toy_outlined
                                      : Icons.face_3,
                                  size: 18,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${entry.isBlackMove ? 'Stockfish' : 'You'} · ${_moveTag(entry)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.25,
                                  ),
                                ),
                              ),
                              _ClassificationChip(
                                label: entry.status == 'analysing'
                                    ? 'Analysing'
                                    : entry.label,
                                analysing: entry.status == 'analysing',
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                entry.moveLabel,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${entry.isBlackMove ? "Opponent's move" : 'Your move'}: ${entry.san}',
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            entry.explanation,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                builder: (context, opacity, child) => Opacity(
                  opacity: opacity,
                  child: Transform.translate(
                    offset: Offset(0, (1 - opacity) * 8),
                    child: child,
                  ),
                ),
              );
            },
          ),
          if (!_followLatest)
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: Center(
                child: ActionChip(
                  avatar: const Icon(Icons.keyboard_arrow_down, size: 16),
                  label: const Text('Jump to latest'),
                  onPressed: () {
                    setState(() => _followLatest = true);
                    if (_activeController.hasClients) {
                      _activeController.animateTo(
                        _activeController.position.maxScrollExtent,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _moveTag(CommentaryEntry entry) {
  if (entry.san.contains('O-O')) return 'CASTLING';
  return switch (entry.label.toLowerCase()) {
    'brilliant' => 'BRILLIANT MOVE',
    'great' => 'GREAT MOVE',
    'best' => 'SOLID MOVE',
    'good' => 'GOOD MOVE',
    'inaccuracy' => 'INACCURACY',
    'mistake' => 'MISTAKE',
    'blunder' => 'BLUNDER',
    'book' => 'BOOK MOVE',
    _ => 'MOVE',
  };
}

class _ClassificationChip extends StatelessWidget {
  const _ClassificationChip({required this.label, this.analysing = false});

  final String label;
  final bool analysing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = switch (label.toLowerCase()) {
      'brilliant' => const (Color(0xFF009688), Colors.white),
      'great' => const (Color(0xFF1976D2), Colors.white),
      'best' => const (Color(0xFF2E7D32), Colors.white),
      'good' => const (Color(0xFF2E7D32), Colors.white),
      'book' => const (Color(0xFF795548), Colors.white),
      'inaccuracy' => const (Color(0xFFE0A800), Colors.black),
      'mistake' => const (Color(0xFFEF6C00), Colors.white),
      'blunder' => const (Color(0xFFC62828), Colors.white),
      _ => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
    };
    return AnimatedOpacity(
      opacity: analysing ? 0.68 : 1,
      duration: const Duration(milliseconds: 700),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: colors.$1,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: colors.$2,
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

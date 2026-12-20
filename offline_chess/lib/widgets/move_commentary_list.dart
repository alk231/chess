import 'package:flutter/material.dart';

import '../models/commentary_entry.dart';

class MoveCommentaryList extends StatefulWidget {
  const MoveCommentaryList({required this.entries, this.onEntryTap, super.key});

  final List<CommentaryEntry> entries;
  final ValueChanged<CommentaryEntry>? onEntryTap;

  @override
  State<MoveCommentaryList> createState() => _MoveCommentaryListState();
}

class _MoveCommentaryListState extends State<MoveCommentaryList> {
  final ScrollController _controller = ScrollController();
  bool _followLatest = true;

  @override
  void didUpdateWidget(covariant MoveCommentaryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entries.length != oldWidget.entries.length && _followLatest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) {
          _controller.animateTo(
            _controller.position.maxScrollExtent,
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
      return const Center(
        child: Text(
          'Move commentary will appear here',
          style: TextStyle(color: Colors.black45),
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
            controller: _controller,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 48),
            itemCount: widget.entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 7),
            itemBuilder: (context, index) {
              final entry = widget.entries[index];
              return Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: widget.onEntryTap == null
                      ? null
                      : () => widget.onEntryTap!(entry),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 42,
                          child: Text(
                            entry.moveLabel,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _ClassificationChip(label: entry.label),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.san,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                entry.explanation,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                    _controller.animateTo(
                      _controller.position.maxScrollExtent,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ClassificationChip extends StatelessWidget {
  const _ClassificationChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = switch (label.toLowerCase()) {
      'brilliant' => const (Color(0xFF009688), Colors.white),
      'great' => const (Color(0xFF1976D2), Colors.white),
      'best' => const (Color(0xFF2E7D32), Colors.white),
      'good' => const (Color(0xFF2E7D32), Colors.white),
      'book' => const (Color(0xFF795548), Colors.white),
      'inaccuracy' => const (Color(0xFFE0A800), Colors.black),
      'mistake' => const (Color(0xFFEF6C00), Colors.white),
      'blunder' => const (Color(0xFFC62828), Colors.white),
      _ => const (Color(0xFF607D8B), Colors.white),
    };
    return Container(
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
    );
  }
}

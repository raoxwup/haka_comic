import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/utils/extension.dart';
import 'package:haka_comic/views/reader/providers/reader_provider.dart';
import 'package:material_ui/material_ui.dart';

class ReaderNextChapter extends StatefulWidget {
  const ReaderNextChapter({super.key});

  @override
  State<ReaderNextChapter> createState() => _ReaderNextChapterState();
}

class _ReaderNextChapterState extends State<ReaderNextChapter> {
  static const _buttonSize = 56.0;
  static const _snapRadius = 24.0;
  static const _home = AppConf.defaultNextChapterButtonPosition;
  FractionalOffset _position = AppConf().nextChapterButtonPosition;
  FractionalOffset? _dragStartPosition;

  static bool _shouldShow(ReaderProvider provider) {
    final state = provider.handler.state;
    final images = provider.images;
    final pageNo = provider.pageNo;
    final total = provider.pageCount;

    return !provider.isLastChapter &&
        !state.loading &&
        images.isNotEmpty &&
        pageNo >= total - 2;
  }

  void _moveButton(Offset offsetFromOrigin, Size area) {
    final width = math.max(0.0, area.width - _buttonSize);
    final height = math.max(0.0, area.height - _buttonSize);
    final start = _dragStartPosition!;
    setState(() {
      final next = FractionalOffset(
        width > 0
            ? (start.dx + offsetFromOrigin.dx / width).clamp(0.0, 1.0)
            : start.dx,
        height > 0
            ? (start.dy + offsetFromOrigin.dy / height).clamp(0.0, 1.0)
            : start.dy,
      );
      final distance = Offset(
        (_home.dx - next.dx) * width,
        (_home.dy - next.dy) * height,
      ).distance;
      _position = distance <= _snapRadius ? _home : next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isShow = context.selector(_shouldShow);
    final button = AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: isShow ? 1.0 : 0.0,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 200),
        scale: isShow ? 1.0 : 0.0,
        child: SizedBox.square(
          dimension: _buttonSize,
          child: FloatingActionButton(
            onPressed: context.reader.goNext,
            child: const Icon(Icons.skip_next),
          ),
        ),
      ),
    );

    return Positioned.fill(
      child: Padding(
        padding: context.padding + const EdgeInsets.all(16),
        child: IgnorePointer(
          ignoring: !isShow,
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              fit: StackFit.expand,
              children: [
                if (isShow && _dragStartPosition != null)
                  IgnorePointer(
                    child: Align(
                      alignment: _home,
                      child: Transform.scale(
                        scale: 1.12,
                        child: CustomPaint(
                          size: const Size.square(_buttonSize),
                          painter: _HomeOutline(
                            Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                Align(
                  alignment: _position,
                  child: GestureDetector(
                    onLongPressStart: (_) {
                      HapticFeedback.lightImpact();
                      setState(() => _dragStartPosition = _position);
                    },
                    onLongPressMoveUpdate: (details) => _moveButton(
                      details.offsetFromOrigin,
                      constraints.biggest,
                    ),
                    onLongPressEnd: (_) {
                      if (_position != _dragStartPosition) {
                        AppConf().nextChapterButtonPosition = _position;
                      }
                      setState(() => _dragStartPosition = null);
                    },
                    onLongPressCancel: () {
                      if (_dragStartPosition == null) return;
                      setState(() {
                        _position = _dragStartPosition!;
                        _dragStartPosition = null;
                      });
                    },
                    child: button,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeOutline extends CustomPainter {
  const _HomeOutline(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(16),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final edge in outline.computeMetrics()) {
      for (var start = 0.0; start < edge.length; start += 10) {
        canvas.drawPath(edge.extractPath(start, start + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_HomeOutline oldDelegate) => oldDelegate.color != color;
}

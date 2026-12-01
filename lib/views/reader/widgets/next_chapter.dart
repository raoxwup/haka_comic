import 'package:flutter/gestures.dart';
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
  FractionalOffset _position = AppConf().nextChapterButtonPosition;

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

  void _moveButton(Offset delta, Size area) {
    final width = area.width - _buttonSize;
    final height = area.height - _buttonSize;
    setState(() {
      _position = FractionalOffset(
        width > 0
            ? (_position.dx + delta.dx / width).clamp(0.0, 1.0)
            : _position.dx,
        height > 0
            ? (_position.dy + delta.dy / height).clamp(0.0, 1.0)
            : _position.dy,
      );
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
            builder: (context, constraints) => Align(
              alignment: _position,
              child: GestureDetector(
                dragStartBehavior: DragStartBehavior.down,
                onPanUpdate: (details) =>
                    _moveButton(details.delta, constraints.biggest),
                onPanEnd: (_) =>
                    AppConf().nextChapterButtonPosition = _position,
                onPanCancel: () {
                  final saved = AppConf().nextChapterButtonPosition;
                  if (saved != _position) setState(() => _position = saved);
                },
                child: button,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/database/read_record_helper.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/views/reader/providers/list_state_provider.dart';
import 'package:haka_comic/views/reader/providers/reader_provider.dart';
import 'package:haka_comic/views/reader/state/comic_state.dart';
import 'package:haka_comic/views/reader/widgets/app_bar.dart';
import 'package:haka_comic/views/reader/widgets/bottom.dart';
import 'package:haka_comic/views/reader/widgets/next_chapter.dart';
import 'package:haka_comic/views/reader/widgets/reader_keyboard_listener.dart';
import 'package:haka_comic/views/reader/widgets/vertical_list/gesture.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final chapter = Chapter(
    uid: 'chapter-uid',
    title: 'Chapter 1',
    order: 1,
    updated_at: '',
    id: 'chapter-id',
  );
  final nextChapter = Chapter(
    uid: 'next-chapter-uid',
    title: 'Chapter 2',
    order: 2,
    updated_at: '',
    id: 'next-chapter-id',
  );

  ReaderProvider createReaderProvider() {
    return ReaderProvider(
        state: ComicState(
          id: 'comic-id',
          title: 'Comic',
          chapters: [chapter, nextChapter],
          chapter: chapter,
          pageNo: 0,
        ),
        fetchImages: (_) => Completer<List<ImageBase>>().future,
        saveReadRecord: (ComicReadRecord record) async {},
      )
      ..handler.mutate([
        LocalImage(uid: 'page-1', id: 'page-1', url: 'page-1.jpg'),
        LocalImage(uid: 'page-2', id: 'page-2', url: 'page-2.jpg'),
        LocalImage(uid: 'page-3', id: 'page-3', url: 'page-3.jpg'),
        LocalImage(uid: 'page-4', id: 'page-4', url: 'page-4.jpg'),
      ]);
  }

  Widget withReaderProviders({
    required ReaderProvider reader,
    required Widget child,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ReaderProvider>.value(value: reader),
        ChangeNotifierProvider<ListStateProvider>.value(
          value: ListStateProvider(),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(body: Stack(children: [child])),
      ),
    );
  }

  testWidgets('does not mount PageSlider while the toolbar is hidden', (
    tester,
  ) async {
    final reader = createReaderProvider();

    await tester.pumpWidget(
      withReaderProviders(reader: reader, child: const ReaderBottom()),
    );

    expect(find.byType(PageSlider), findsNothing);
  });

  testWidgets(
    'reading position fits beside the buttons and follows navigation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      addTearDown(tester.view.reset);
      final reader = createReaderProvider()..showToolbar = true;
      await tester.pumpWidget(
        withReaderProviders(reader: reader, child: const ReaderBottom()),
      );
      expect(find.text('Ep.1 p.1'), findsOneWidget);

      reader.pageNo = 2;
      await tester.pump();
      final label = find.text('Ep.1 p.3');
      final button = find.byIcon(Icons.keyboard_double_arrow_down);
      expect(
        tester.getRect(label).left,
        greaterThan(tester.getRect(button).right),
      );
      expect(tester.getCenter(label).dy, tester.getCenter(button).dy);

      reader.goNext();
      await tester.pump();
      expect(find.text('Ep.2 p.1'), findsOneWidget);
    },
  );

  for (final width in [400.0, 800.0]) {
    testWidgets(
      'toolbar sliders are accessible after the slide at width $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 600));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final reader = createReaderProvider();
        await tester.pumpWidget(
          withReaderProviders(
            reader: reader,
            child: const Positioned.fill(
              child: Stack(children: [ReaderAppBar(), ReaderBottom()]),
            ),
          ),
        );

        Future<void> toggle() async {
          reader.openOrCloseToolbar();
          await tester.pump();
          await tester.pump();
        }

        for (final start in [
          () {},
          reader.startPageTurn,
          () => reader.startSmoothScroll(tester),
        ]) {
          start();
          await toggle();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.byType(Slider), findsNothing);

          await toggle();
          await tester.pump(const Duration(milliseconds: 50));
          await toggle();
          await tester.pump(const Duration(milliseconds: 250));
          expect(find.byType(Slider), findsOneWidget);
          expect(find.semantics.byAction(SemanticsAction.increase), findsOne);

          await toggle();
          expect(find.byType(Slider), findsNothing);
          expect(
            find.semantics.byAction(SemanticsAction.increase),
            findsNothing,
          );
          reader.stopPageTurn();
          await tester.pumpAndSettle();
        }
      },
    );
  }

  testWidgets(
    'does not rebuild ReaderNextChapter when page changes without changing visibility',
    (tester) async {
      final reader = createReaderProvider();

      await tester.pumpWidget(
        withReaderProviders(reader: reader, child: const ReaderNextChapter()),
      );

      var rebuilds = 0;
      final previousCallback = debugOnRebuildDirtyWidget;
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        if (element.widget is ReaderNextChapter) {
          rebuilds++;
        }
        previousCallback?.call(element, builtOnce);
      };
      addTearDown(() => debugOnRebuildDirtyWidget = previousCallback);

      reader.pageNo = 1;
      await tester.pump();

      expect(rebuilds, 0);
    },
  );

  testWidgets('desktop single pointer changes do not rebuild GestureWrapper', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<ListStateProvider>.value(
        value: ListStateProvider(),
        child: MaterialApp(
          home: Scaffold(
            body: GestureWrapper(
              openOrCloseToolbar: () {},
              jumpOffset: (_) {},
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );

    var rebuilds = 0;
    final previousCallback = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      if (element.widget is GestureWrapper) {
        rebuilds++;
      }
      previousCallback?.call(element, builtOnce);
    };
    addTearDown(() => debugOnRebuildDirtyWidget = previousCallback);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(GestureWrapper)),
    );
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(rebuilds, 0);
  });

  test('ReaderKeyboardListener owns one persistent FocusNode', () {
    final source = File(
      'lib/views/reader/widgets/reader_keyboard_listener.dart',
    ).readAsStringSync();

    expect(
      source,
      contains('class ReaderKeyboardListener extends StatefulWidget'),
    );
    expect(source, contains('late final FocusNode _focusNode'));
    expect(source, contains('_focusNode.dispose()'));
    expect(source, isNot(contains('focusNode: FocusNode()..requestFocus()')));
  });

  testWidgets('ReaderKeyboardListener keeps key handling after rebuild', (
    tester,
  ) async {
    var count = 0;

    Widget build() {
      return ChangeNotifierProvider<ListStateProvider>.value(
        value: ListStateProvider(),
        child: MaterialApp(
          home: ReaderKeyboardListener(
            handlers: {LogicalKeyboardKey.keyD: () => count++},
            child: const SizedBox.expand(),
          ),
        ),
      );
    }

    await tester.pumpWidget(build());
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.pumpWidget(build());
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);

    expect(count, 2);
  });
}

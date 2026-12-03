import 'dart:async';

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/views/reader/providers/reader_provider.dart';
import 'package:haka_comic/views/reader/state/comic_state.dart';
import 'package:haka_comic/views/reader/widgets/next_chapter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await AppConf.initialize();
  });

  Future<ReaderProvider> openReader(WidgetTester tester) async {
    final chapters = [
      for (final order in [1, 2])
        Chapter(
          uid: '$order',
          id: '$order',
          order: order,
          title: 'Chapter $order',
          updated_at: '',
        ),
    ];
    final reader = ReaderProvider(
      state: ComicState(
        id: 'comic',
        title: 'Comic',
        chapters: chapters,
        chapter: chapters.first,
        pageNo: 0,
      ),
      fetchImages: (_) => Completer<List<ImageBase>>().future,
    )..handler.mutate([LocalImage(uid: 'page', id: 'page', url: 'page.jpg')]);
    await tester.pumpWidget(
      ChangeNotifierProvider<ReaderProvider>(
        create: (context) => reader..initPreloadController(context),
        child: const MaterialApp(
          home: Scaffold(body: Stack(children: [ReaderNextChapter()])),
        ),
      ),
    );
    return reader;
  }

  final button = find.byType(FloatingActionButton);
  final outline = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.size == const Size.square(56),
  );

  Future<TestGesture> holdButton(WidgetTester tester) async {
    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump(kLongPressTimeout);
    return gesture;
  }

  testWidgets('swiping before the long press leaves the button in place', (
    tester,
  ) async {
    final reader = await openReader(tester);
    final start = tester.getCenter(button);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(-80, -80));
    await tester.pump(kLongPressTimeout);
    expect(outline, findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(button), start);
    expect(AppConf().nextChapterButtonPosition, FractionalOffset.bottomRight);
    expect(reader.chapterIndex, 0);
  });

  testWidgets('holding still gives feedback and releasing stays in chapter', (
    tester,
  ) async {
    final reader = await openReader(tester);
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    final start = tester.getCenter(button);
    final gesture = await holdButton(tester);
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    expect(tester.getCenter(outline), start);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(outline, findsNothing);
    expect(tester.getCenter(button), start);
    expect(reader.chapterIndex, 0);
  });

  testWidgets(
    'dragging saves the relative position and tapping still advances',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);
      final reader = await openReader(tester);
      expect(tester.getBottomRight(button), const Offset(384, 784));

      final drag = await holdButton(tester);
      await drag.moveBy(const Offset(-156, -356));
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.getCenter(button), const Offset(200, 400));
      expect(reader.chapterIndex, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await AppConf.initialize();
      tester.view.physicalSize = const Size(800, 400);
      final reopened = await openReader(tester);
      expect(tester.getCenter(button), const Offset(400, 200));

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(reopened.chapterIndex, 1);
      expect(button.hitTestable(), findsNothing);
    },
  );

  testWidgets('dragging past the edge keeps the button inside the safe area', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(left: 12, top: 32);
    addTearDown(tester.view.reset);
    await openReader(tester);

    final drag = await holdButton(tester);
    await drag.moveBy(const Offset(-3000, -3000));
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(button), const Offset(28, 48));
  });

  testWidgets('dragging near the outline snaps home and saves on release', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.padding = const FakeViewPadding(right: 8, bottom: 20);
    addTearDown(tester.view.reset);
    AppConf().nextChapterButtonPosition = FractionalOffset.center;
    await openReader(tester);

    const home = Offset(348, 736);
    expect(outline, findsNothing);
    final drag = await holdButton(tester);
    await drag.moveBy(const Offset(60, 60));
    await tester.pump();
    expect(tester.getRect(outline).center, home);

    await drag.moveTo(home - const Offset(12, 10));
    await tester.pump();
    expect(tester.getCenter(button), home);

    // Several small moves must accumulate even while the button is snapped.
    for (var i = 0; i < 4; i++) {
      await drag.moveBy(const Offset(-6, 0));
      await tester.pump();
    }
    expect(tester.getCenter(button), home - const Offset(36, 10));
    await drag.moveTo(home - const Offset(6, 8));
    await drag.up();
    await tester.pumpAndSettle();
    expect(outline, findsNothing);
    expect(tester.getCenter(button), home);
    await AppConf.initialize();
    expect(AppConf().nextChapterButtonPosition, FractionalOffset.bottomRight);
  });

  testWidgets('an interrupted drag hides the outline until the next drag', (
    tester,
  ) async {
    AppConf().nextChapterButtonPosition = FractionalOffset.center;
    await openReader(tester);
    final start = tester.getCenter(button);
    final drag = await holdButton(tester);
    await drag.moveBy(const Offset(40, 40));
    await tester.pump();
    final home = tester.getCenter(outline);
    await drag.moveTo(home - const Offset(8, 8));
    await tester.pump();
    expect(tester.getCenter(button), home);
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(outline, findsNothing);
    expect(tester.getCenter(button), start);
    expect(AppConf().nextChapterButtonPosition, FractionalOffset.center);
    final nextDrag = await holdButton(tester);
    await nextDrag.moveBy(const Offset(-60, -60));
    await tester.pump();
    expect(tester.getCenter(outline), home);
    await nextDrag.up();
    await tester.pumpAndSettle();
    expect(outline, findsNothing);
  });
}

import 'dart:async';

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

  testWidgets(
    'dragging saves the relative position and tapping still advances',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);
      final reader = await openReader(tester);
      expect(tester.getBottomRight(button), const Offset(384, 784));

      await tester.drag(button, const Offset(-156, -356));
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

    await tester.drag(button, const Offset(-3000, -3000));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(button), const Offset(28, 48));
  });
}

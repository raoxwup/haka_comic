import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/utils/shared_preferences_util.dart';
import 'package:haka_comic/views/download/background_downloader.dart';
import 'package:haka_comic/views/download/downloads_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  late StreamController<List<ComicDownloadTask>> taskController;
  late StreamController<int> speedController;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    testerViewToPhoneSize();
    BackgroundDownloader.dispose();
    taskController = StreamController<List<ComicDownloadTask>>.broadcast();
    speedController = StreamController<int>.broadcast();
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    await AppConf.initialize();
  });

  tearDown(() async {
    await taskController.close();
    await speedController.close();
    BackgroundDownloader.dispose();
  });

  Future<void> openSearch(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Downloads(
          taskStream: taskController.stream,
          speedStream: speedController.stream,
          onRequestTasks: () {},
        ),
      ),
    );
    taskController.add([
      _task(id: 'a', title: '漫画 Alpha'),
      _task(id: 'b', title: '画集 Beta'),
      _task(id: 'c', title: '漫画 ALPHA 续篇'),
    ]);
    await tester.pump();
    await tester.tap(find.byTooltip('按标题筛选'));
    await tester.pumpAndSettle();
  }

  testWidgets('title filter respects sorting and updates with the queue', (
    tester,
  ) async {
    await openSearch(tester);
    final field = find.byType(TextField);
    await tester.enterText(field, '  aLpH  ');
    await tester.pump();
    expect(find.text('画集 Beta'), findsNothing);
    expect(
      _titleY(tester, '漫画 Alpha'),
      lessThan(_titleY(tester, '漫画 ALPHA 续篇')),
    );
    await _selectNewestFirst(tester);
    expect(
      _titleY(tester, '漫画 ALPHA 续篇'),
      lessThan(_titleY(tester, '漫画 Alpha')),
    );

    taskController.add([
      _task(id: 'd', title: '新刊 Alpha'),
      _task(id: 'b', title: '画集 Beta'),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('新刊 Alpha'), findsOneWidget);
    expect(find.text('画集 Beta'), findsNothing);
    await tester.enterText(field, '不存在');
    await tester.pump();
    expect(find.text('没有匹配的下载任务'), findsOneWidget);
    await tester.tap(find.byTooltip('清空'));
    await tester.pump();
    expect(find.text('没有匹配的下载任务'), findsNothing);
    expect(find.text('画集 Beta'), findsOneWidget);
    expect(find.text('新刊 Alpha'), findsOneWidget);
  });

  testWidgets('bulk selection only affects filtered downloads', (tester) async {
    await openSearch(tester);
    await tester.enterText(find.byType(TextField), '漫画');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.checklist_rtl));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.select_all));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    taskController.add([
      _task(id: 'a', title: '漫画 Alpha'),
      _task(id: 'b', title: '画集 Beta'),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.repeat));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('漫画'), findsOneWidget);
    expect(find.text('画集 Beta'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('我的下载'), findsOneWidget);
    expect(find.text('画集 Beta'), findsOneWidget);
  });

  testWidgets(
    'downloads default to oldest first and can switch to newest first',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Downloads(
            taskStream: taskController.stream,
            speedStream: speedController.stream,
            onRequestTasks: () {},
          ),
        ),
      );

      taskController.add([
        _task(id: 'old', title: '旧任务'),
        _task(id: 'new', title: '新任务'),
      ]);
      await tester.pump();

      expect(_titleY(tester, '旧任务'), lessThan(_titleY(tester, '新任务')));

      await _selectNewestFirst(tester);

      expect(_titleY(tester, '新任务'), lessThan(_titleY(tester, '旧任务')));
      expect(
        SharedPreferencesUtil.prefsWithCache.getString('downloadTaskSortOrder'),
        'newestFirst',
      );
    },
  );

  testWidgets('downloads restore the saved newest-first sort order', (
    tester,
  ) async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({
      'downloadTaskSortOrder': 'newestFirst',
    });
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'downloadTaskSortOrder': 'newestFirst',
        });
    await AppConf.initialize();

    await tester.pumpWidget(
      MaterialApp(
        home: Downloads(
          taskStream: taskController.stream,
          speedStream: speedController.stream,
          onRequestTasks: () {},
        ),
      ),
    );

    taskController.add([
      _task(id: 'old', title: '旧任务'),
      _task(id: 'new', title: '新任务'),
    ]);
    await tester.pump();

    expect(_titleY(tester, '新任务'), lessThan(_titleY(tester, '旧任务')));
  });

  testWidgets('adding a chapter reorders the display but preserves the queue', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Downloads(
          taskStream: taskController.stream,
          speedStream: speedController.stream,
          onRequestTasks: () {},
        ),
      ),
    );
    final old = _task(id: 'old', title: '旧任务', addedAt: DateTime.utc(2026, 1));
    final recent = _task(
      id: 'new',
      title: '新任务',
      addedAt: DateTime.utc(2026, 2),
    );
    final queue = List<ComicDownloadTask>.unmodifiable([old, recent]);
    taskController.add(queue);
    await tester.pump();
    expect(_titleY(tester, '旧任务'), lessThan(_titleY(tester, '新任务')));

    final incoming = _task(
      id: 'old',
      title: '旧任务',
      addedAt: DateTime.utc(2026, 3),
    );
    expect(old.mergeNewChapters(incoming), isFalse);
    expect(old.lastChapterAddedAt, DateTime.utc(2026, 1));
    incoming.chapters.add(
      DownloadChapter(id: 'second', title: '第2话', order: 2),
    );
    expect(old.mergeNewChapters(incoming), isTrue);
    expect(old.chapters, hasLength(2));
    taskController.add(queue);
    await tester.pump();
    expect(_titleY(tester, '新任务'), lessThan(_titleY(tester, '旧任务')));

    await _selectNewestFirst(tester);
    expect(_titleY(tester, '旧任务'), lessThan(_titleY(tester, '新任务')));
    expect(queue, [old, recent]);
  });
}

Future<void> _selectNewestFirst(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.sort));
  await tester.pumpAndSettle();
  await tester.tap(
    find
        .ancestor(
          of: find.text('新到旧'),
          matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
        )
        .last,
  );
  await tester.pumpAndSettle();
}

ComicDownloadTask _task({
  required String id,
  required String title,
  DateTime? addedAt,
}) {
  return ComicDownloadTask(
      comic: DownloadComic(id: id, title: title, cover: 'https://example.com'),
      lastChapterAddedAt: addedAt,
      chapters: [DownloadChapter(id: '${id}_chapter', title: '第1话', order: 1)],
    )
    ..total = 1
    ..completed = 0
    ..status = DownloadTaskStatus.queued;
}

double _titleY(WidgetTester tester, String title) {
  return tester.getTopLeft(find.text(title)).dy;
}

void testerViewToPhoneSize() {
  final binding = TestWidgetsFlutterBinding.instance;
  binding.platformDispatcher.views.single.physicalSize = const Size(400, 800);
  binding.platformDispatcher.views.single.devicePixelRatio = 1.0;
  addTearDown(() {
    binding.platformDispatcher.views.single.resetPhysicalSize();
    binding.platformDispatcher.views.single.resetDevicePixelRatio();
  });
}

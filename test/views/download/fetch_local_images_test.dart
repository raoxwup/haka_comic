import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/database/download_task_helper.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/utils/common.dart' as platform;
import 'package:haka_comic/views/download/background_downloader.dart';
import 'package:haka_comic/views/download/download_storage.dart';
import 'package:haka_comic/views/download/download_storage_migration.dart';
import 'package:haka_comic/views/download/fetch_local_images.dart';
import 'package:path/path.dart' as p;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _DownloadTasks extends Fake implements DownloadTaskHelper {
  @override
  Future<List<ComicDownloadTask>> getAll() async => [
    ComicDownloadTask(comic: await getDownloadComic('comic'), chapters: []),
  ];

  @override
  Future<DownloadComic> getDownloadComic(String id) async =>
      DownloadComic(id: id, title: '漫画', cover: '');

  @override
  Future<List<DownloadChapter>> getDownloadChapters(String id) async => [
    DownloadChapter(id: '1', title: '第一话', order: 1),
    DownloadChapter(id: '2', title: '第二话', order: 2),
  ];
}

class _AndroidPaths extends PathProviderPlatform {
  _AndroidPaths(this.filesPath);

  final String filesPath;

  @override
  Future<List<String>?> getExternalStoragePaths({
    StorageDirectory? type,
  }) async {
    expect(type, isNull);
    return [filesPath];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String version128Root;
  late String defaultRoot;

  setUp(() async {
    final root = await Directory.systemTemp.createTemp('haka_android_reader_');
    addTearDown(() => root.delete(recursive: true));
    final files = p.join(root.path, 'files');
    version128Root = p.join(files, 'Download');
    defaultRoot = p.join(files, 'downloads');

    final originalPlatforms = (
      android: platform.isAndroid,
      ios: platform.isIOS,
      macos: platform.isMacOS,
      windows: platform.isWindows,
      linux: platform.isLinux,
    );
    final originalPathProvider = PathProviderPlatform.instance;
    final originalPrefs = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() {
      platform.isAndroid = originalPlatforms.android;
      platform.isIOS = originalPlatforms.ios;
      platform.isMacOS = originalPlatforms.macos;
      platform.isWindows = originalPlatforms.windows;
      platform.isLinux = originalPlatforms.linux;
      PathProviderPlatform.instance = originalPathProvider;
      SharedPreferencesAsyncPlatform.instance = originalPrefs;
    });
    platform.isAndroid = true;
    platform.isIOS = false;
    platform.isMacOS = false;
    platform.isWindows = false;
    platform.isLinux = false;
    PathProviderPlatform.instance = _AndroidPaths(files);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<String> createFile(
    String root,
    String chapter,
    String name, [
    List<int> bytes = const [1],
  ]) async {
    final file = File(p.join(root, '漫画', chapter, name));
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
    return file.path;
  }

  Future<DownloadStorage> openDownloads() async {
    final storage = await DownloadStorage.load();
    await DownloadStorageMigrator.adoptAndroid128Downloads(storage, ['漫画']);
    return storage;
  }

  Future<List<String>> readChapter(int order) async {
    final images = await fetchLocalImages(
      FetchChapterImagesPayload(id: 'comic', order: order),
      taskHelper: _DownloadTasks(),
    );
    return images.map((image) => image.url).toList();
  }

  test('reads pre-1.2.8 and 1.2.8 chapters and continues downloads in files/downloads', () async {
    final legacyPage = await createFile(defaultRoot, '第一话', '1.jpg');
    await createFile(version128Root, '2_第二话', '10.jpg');
    await createFile(version128Root, '2_第二话', '3.jpg.part');
    final firstPage = await createFile(defaultRoot, '2_第二话', '2.jpg');
    final unrelated = Directory(p.join(version128Root, '自己的文件夹'));
    await unrelated.create(recursive: true);

    final storage = await openDownloads();
    expect(storage.localRootPath, defaultRoot);
    final chapter = p.join(defaultRoot, '漫画', '2_第二话');
    expect(await readChapter(1), [legacyPage]);
    expect(await readChapter(2), [firstPage, p.join(chapter, '10.jpg')]);
    expect(await storage.fileExists('漫画/2_第二话/10.jpg'), isTrue);
    expect(await storage.entryExists('漫画'), isTrue);
    expect(await storage.materializeDirectory('漫画/2_第二话'), chapter);
    expect(
      storage.absoluteFilePath('漫画/2_第二话/10.jpg'),
      p.join(chapter, '10.jpg'),
    );
    await storage.writeFile(
      relativePath: '漫画/2_第二话/11.jpg',
      sourcePath: legacyPage,
    );
    expect(await File(p.join(chapter, '11.jpg')).exists(), isTrue);
    await storage.deleteDirectory('漫画');
    expect(await Directory(p.join(defaultRoot, '漫画')).exists(), isFalse);
    expect(await Directory(p.join(version128Root, '漫画')).exists(), isFalse);
    expect(await unrelated.exists(), isTrue);
  });

  test(
    'keeps both versions of conflicting pages and retries idempotently',
    () async {
      const chapter = '1_第一话';
      final first = await createFile(defaultRoot, chapter, '1.jpg', [1, 2]);
      await createFile(defaultRoot, chapter, '1.jpg.bak', [9]);
      await createFile(version128Root, chapter, '1.jpg', [2, 1]);
      final same = await createFile(defaultRoot, chapter, '2.jpg');
      await createFile(version128Root, chapter, '2.jpg');
      final valid = await createFile(defaultRoot, chapter, '3.jpg');
      await createFile(version128Root, chapter, '3.jpg', []);
      final empty = await createFile(defaultRoot, chapter, '4.jpg', []);
      await createFile(version128Root, chapter, '4.jpg', [4]);

      await openDownloads();
      await openDownloads();
      expect(await readChapter(1), [first, same, valid, empty]);
      expect(await File(first).readAsBytes(), [2, 1]);
      expect(await File('$first.bak').readAsBytes(), [9]);
      expect(await File('$first.1.bak').readAsBytes(), [1, 2]);
      expect(await File('$same.bak').exists(), isFalse);
      expect(await File(valid).readAsBytes(), [1]);
      expect(await File(empty).readAsBytes(), [4]);
      expect(await Directory(p.join(version128Root, '漫画')).exists(), isFalse);
    },
  );

  test(
    'recovers a committed 1.2.8 journal before adopting the default',
    () async {
      final page = await createFile(version128Root, '1_第一话', '1.jpg');
      const key = 'pendingDownloadStorageMigration';
      final prefs = SharedPreferencesAsync();
      await prefs.setString(
        key,
        jsonEncode({
          'destination': DownloadStorage.local(version128Root).toDescriptor(),
          'folderNames': ['漫画'],
        }),
      );
      await openDownloads();
      expect(await File(page).exists(), isTrue);
      await DownloadStorageMigrator.recoverPendingMigration();
      expect(await prefs.getString(key), isNull);
      await openDownloads();
      expect(await readChapter(1), [
        p.join(defaultRoot, '漫画', '1_第一话', '1.jpg'),
      ]);
    },
  );

  test(
    'changing location migrates pages from both Android default directories',
    () async {
      await createFile(defaultRoot, '第一话', '1.jpg');
      await createFile(version128Root, '2_第二话', '2.jpg');
      final source = await DownloadStorage.load();
      final destination = DownloadStorage.local(
        p.join(p.dirname(defaultRoot), 'selected'),
      );
      final migrator = DownloadStorageMigrator(helper: _DownloadTasks());
      final result = await migrator.copyAndVerify(
        source: source,
        destination: destination,
        onProgress: (_) {},
      );
      expect(result.folderNames, ['漫画']);
      expect(await destination.fileExists('漫画/第一话/1.jpg'), isTrue);
      expect(await destination.fileExists('漫画/2_第二话/2.jpg'), isTrue);
      await DownloadStorageMigrator.markPendingMigrationCommitted();
      await migrator.cleanupSource(
        source: source,
        result: result,
        onProgress: (_) {},
      );
      expect(await source.entryExists('漫画'), isFalse);
      expect(await Directory(p.join(version128Root, '漫画')).exists(), isFalse);
    },
  );

  test(
    'rollback after resetting the default preserves comics already there',
    () async {
      await createFile(version128Root, '1_第一话', '1.jpg');
      final destination = await DownloadStorage.load();
      final source = DownloadStorage.local(
        p.join(p.dirname(defaultRoot), 'selected'),
      );
      final migrator = DownloadStorageMigrator(helper: _DownloadTasks());
      final result = await migrator.copyAndVerify(
        source: source,
        destination: destination,
        onProgress: (_) {},
      );
      expect(result.folderNames, isEmpty);
      // Restart before the location preference was committed.
      await SharedPreferencesAsync().setString(
        'androidDownloadTreeUri',
        'content://provider/tree/selected',
      );
      await DownloadStorageMigrator.recoverPendingMigration();
      expect(await destination.fileExists('漫画/1_第一话/1.jpg'), isTrue);
    },
  );

  test(
    'protects a selected directory inside a comic during adoption',
    () async {
      final page = await createFile(version128Root, '1_第一话', '1.jpg');
      final destination = DownloadStorage.local(p.dirname(page));
      final source = await DownloadStorage.load();
      await expectLater(
        DownloadStorageMigrator(helper: _DownloadTasks()).copyAndVerify(
          source: source,
          destination: destination,
          onProgress: (_) {},
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(await File(page).exists(), isTrue);
      expect(await source.entryExists('漫画'), isFalse);
    },
  );

  test('limits Android SAF reading to the selected tree', () async {
    const channel = MethodChannel('haka_comic/folder_picker');
    const tree = 'content://provider/tree/selected';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'directoryExists');
      expect(call.arguments, {'treeUri': tree, 'relativePath': '漫画'});
      return false;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'androidDownloadTreeUri': tree,
        });
    await createFile(defaultRoot, '1_第一话', '1.jpg');
    final page = await createFile(version128Root, '2_第二话', '1.jpg');
    expect((await openDownloads()).androidTreeUri, tree);
    expect(await File(page).exists(), isTrue);

    await expectLater(
      readChapter(1),
      throwsA(
        isA<Exception>().having(
          (error) => error.toString(),
          'message',
          contains('漫画不存在'),
        ),
      ),
    );
  });
}

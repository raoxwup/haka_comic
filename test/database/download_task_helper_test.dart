import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/database/download_task_helper.dart';
import 'package:haka_comic/views/download/background_downloader.dart';
import 'package:sqlite_async/sqlite_async.dart';

void main() {
  test(
    'restores latest chapter times independently of queue order and progress',
    () async {
      final db = SqliteDatabase(
        path: ':memory:',
        options: const SqliteOptions(maxReaders: 0),
      );
      addTearDown(db.close);
      await migrations.migrate(db);
      final helper = DownloadTaskHelper.forTesting(db);

      // 模拟旧版记录：A 比 B 更早创建，B 没有章节。
      await db.execute('''
      INSERT INTO download_task (id, status, created_at) VALUES
        ('a', 'completed', '2026-01-01 00:00:00'),
        ('b', 'queued', '2026-02-01 00:00:00')
    ''');
      await db.execute(
        "INSERT INTO download_comic (id, title, cover) VALUES ('a', 'A', ''), ('b', 'B', '')",
      );
      await db.execute('''
      INSERT INTO download_chapter (id, title, chapter_order, task_id, created_at)
      VALUES ('first', '第一章', 1, 'a', '2026-01-02 00:00:00')
    ''');

      final tasks = await helper.getAll();
      expect(tasks.first.lastChapterAddedAt, DateTime.utc(2026, 1, 2));
      expect(tasks.last.lastChapterAddedAt, DateTime.utc(2026, 2));

      final addedAt = DateTime.utc(2026, 3, 1, 0, 0, 0, 123, 456);
      final task = tasks.first;
      task.mergeNewChapters(
        ComicDownloadTask(
          comic: task.comic,
          chapters: [DownloadChapter(id: 'second', title: '第二章', order: 2)],
          lastChapterAddedAt: addedAt,
        ),
      );
      await helper.insertSingleTask(task);
      task.status = DownloadTaskStatus.paused;
      await helper.updateTaskProgress(task);

      final restored = await helper.getAll();
      expect(restored.map((t) => t.comic.id), ['a', 'b']);
      expect(restored.first.lastChapterAddedAt, addedAt);
      final first = await db.get(
        "SELECT created_at FROM download_chapter WHERE id = 'first'",
      );
      expect(first['created_at'], '2026-01-02 00:00:00');
    },
  );
}

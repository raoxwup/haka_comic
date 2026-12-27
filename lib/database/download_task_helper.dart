import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/views/download/background_downloader.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite_async/sqlite_async.dart';
import 'package:path/path.dart' as p;
import 'package:haka_comic/database/utils.dart';

final migrations = SqliteMigrations()
  ..add(
    SqliteMigration(1, (tx) async {
      await tx.execute('''
          CREATE TABLE IF NOT EXISTS download_task(
            id TEXT PRIMARY KEY,
            total INTEGER DEFAULT 0,
            completed INTEGER DEFAULT 0,
            status TEXT NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
          )
        ''');

      await tx.execute('''
          CREATE TRIGGER IF NOT EXISTS update_download_task_timestamp 
            AFTER UPDATE ON download_task 
            BEGIN
                UPDATE download_task SET updated_at = CURRENT_TIMESTAMP WHERE id = OLD.id;
            END;
        ''');

      await tx.execute('''
          CREATE TABLE IF NOT EXISTS download_comic(
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            cover TEXT NOT NULL,
            FOREIGN KEY (id) REFERENCES download_task (id) ON DELETE CASCADE
          )
        ''');

      await tx.execute('''
          CREATE TABLE IF NOT EXISTS download_chapter(
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            chapter_order INTEGER NOT NULL,
            task_id TEXT NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (task_id) REFERENCES download_task (id) ON DELETE CASCADE
          )
        ''');

      await tx.execute('''
          CREATE TABLE IF NOT EXISTS chapter_image(
            id INTEGER PRIMARY KEY,
            file_server TEXT NOT NULL,
            path TEXT NOT NULL,
            original_name TEXT NOT NULL,
            chapter_id TEXT NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (chapter_id) REFERENCES download_chapter (id) ON DELETE CASCADE,
            CONSTRAINT unique_file_server_path UNIQUE (file_server, path)
          )
        ''');

      await tx.execute('''
          CREATE INDEX IF NOT EXISTS idx_download_chapter_task_id 
          ON download_chapter(task_id)
        ''');

      await tx.execute('''
          CREATE INDEX IF NOT EXISTS idx_chapter_image_chapter_id 
          ON chapter_image(chapter_id)
      ''');
    }),
  )
  ..add(
    SqliteMigration(2, (tx) async {
      await tx.execute('''
          ALTER TABLE download_comic ADD COLUMN image TEXT;
        ''');
    }),
  )
  ..add(
    SqliteMigration(3, (tx) async {
      await tx.execute('''
          ALTER TABLE download_task ADD COLUMN source TEXT NOT NULL DEFAULT 'download';
        ''');
    }),
  );

class DownloadTaskHelper {
  DownloadTaskHelper._create();

  @visibleForTesting
  DownloadTaskHelper.forTesting(this._db) : isInitialized = true;

  static final _instance = DownloadTaskHelper._create();

  factory DownloadTaskHelper() => _instance;

  late SqliteDatabase _db;

  bool isInitialized = false;

  String get dbName => 'download_task.db';

  String? _encodeImage(ImageDetail? image) {
    return image == null ? null : jsonEncode(image.toJson());
  }

  Future<void> initialize() async {
    if (isInitialized) return;
    final dbPath = (await getApplicationSupportDirectory()).path;
    _db = SqliteDatabase.withFactory(
      ForeignKeysOnSqliteOpenFactory(path: p.join(dbPath, dbName)),
    );
    await migrations.migrate(_db);
    isInitialized = true;
  }

  /// 轻量级进度更新：仅更新任务状态和完成进度
  Future<void> updateTaskProgress(ComicDownloadTask task) async {
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
          UPDATE download_task 
          SET completed = ?, status = ?
          WHERE id = ?
        ''',
        [task.completed, task.status.name, task.comic.id],
      );
    });
  }

  /// 插入或者更新单个下载任务
  Future<void> insertSingleTask(ComicDownloadTask task) => insert([task]);

  /// 插入或者更新下载任务列表
  Future<void> insert(List<ComicDownloadTask> tasks) async {
    await _db.writeTransaction((tx) async {
      for (var task in tasks) {
        await tx.execute(
          '''
            INSERT INTO download_task (id, total, completed, status, source)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
              total = excluded.total,
              completed = excluded.completed,
              status = excluded.status,
              source = excluded.source
          ''',
          [
            task.comic.id,
            task.total,
            task.completed,
            task.status.name,
            task.source.name,
          ],
        );

        await tx.execute(
          '''
            INSERT INTO download_comic (id, title, cover, image)
            VALUES (?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
              title = excluded.title,
              cover = excluded.cover,
              image = excluded.image
          ''',
          [
            task.comic.id,
            task.comic.title,
            task.comic.cover,
            _encodeImage(task.comic.image),
          ],
        );

        // 沿用 SQLite CURRENT_TIMESTAMP 的 UTC 格式，保留小数秒以区分批量添加的任务。
        final addedAt = task.lastChapterAddedAt.toString().replaceFirst(
          'Z',
          '',
        );
        await tx.executeBatch(
          '''
            INSERT INTO download_chapter (id, title, chapter_order, task_id, created_at)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
              title = excluded.title,
              chapter_order = excluded.chapter_order,
              task_id = excluded.task_id
          ''',
          task.chapters.map((chapter) {
            return [
              chapter.id,
              chapter.title,
              chapter.order,
              task.comic.id,
              addedAt,
            ];
          }).toList(),
        );

        await tx.executeBatch(
          '''
            INSERT INTO chapter_image (file_server, path, original_name, chapter_id)
            VALUES (?, ?, ?, ?)
            ON CONFLICT(file_server, path) DO UPDATE SET
              original_name = excluded.original_name,
              chapter_id = excluded.chapter_id
          ''',
          task.chapters.expand((chapter) {
            return chapter.images.map((image) {
              return [
                image.fileServer,
                image.path,
                image.originalName,
                chapter.id,
              ];
            });
          }).toList(),
        );
      }
    });
  }

  Future<List<ComicDownloadTask>> getAll() async {
    return await _db.readTransaction((tx) async {
      final taskRows = await tx.getAll('''
        SELECT 
          t.id,
          t.total,
          t.completed,
          t.status,
          t.source,
          COALESCE(
            (SELECT MAX(ch.created_at) FROM download_chapter ch WHERE ch.task_id = t.id),
            t.created_at
          ) AS last_chapter_added_at,
          c.title,
          c.cover,
          c.image
        FROM download_task t
        JOIN download_comic c ON t.id = c.id
        ORDER BY t.created_at ASC
      ''');

      if (taskRows.isEmpty) return [];

      final tasks = <String, ComicDownloadTask>{};

      for (final row in taskRows) {
        final taskId = row['id'];

        tasks[taskId] =
            ComicDownloadTask(
                comic: DownloadComic(
                  id: taskId,
                  title: row['title'],
                  cover: row['cover'],
                  image: ImageDetail.tryParse(row['image']),
                ),
                chapters: [],
                lastChapterAddedAt: DateTime.parse(
                  '${row['last_chapter_added_at']}Z',
                ),
                source: DownloadTaskSource.fromName(row['source']),
              )
              ..total = row['total']
              ..completed = row['completed']
              ..status = DownloadTaskStatus.fromName(row['status']);
      }

      // 2 查询章节
      final chapterRows = await tx.getAll('''
        SELECT id, title, chapter_order, task_id
        FROM download_chapter
        ORDER BY chapter_order ASC
      ''');

      final chapters = <String, DownloadChapter>{};

      for (final row in chapterRows) {
        final chapter = DownloadChapter(
          id: row['id'],
          title: row['title'],
          order: row['chapter_order'],
        );

        chapters[row['id']] = chapter;

        final task = tasks[row['task_id']];
        task?.chapters.add(chapter);
      }

      // 3 查询图片
      final imageRows = await tx.getAll('''
        SELECT file_server, path, original_name, chapter_id
        FROM chapter_image
        ORDER BY id ASC
      ''');

      for (final row in imageRows) {
        final chapter = chapters[row['chapter_id']];
        if (chapter == null) continue;

        chapter.images.add(
          ImageDetail(
            fileServer: row['file_server'],
            path: row['path'],
            originalName: row['original_name'],
          ),
        );
      }

      return tasks.values.toList();
    });
  }

  /// 批量移除下载任务
  Future<void> deleteBatch(List<String> ids) async {
    final params = ids.map((id) => [id]).toList();
    await _db.writeTransaction((tx) async {
      await tx.executeBatch('DELETE FROM download_task WHERE id = ?', params);
    });
  }

  /// 根据comicId查询下载章节
  Future<List<DownloadChapter>> getDownloadChapters(String id) async {
    final result = await _db.readTransaction((tx) async {
      return await tx.getAll(
        'SELECT id, title, chapter_order FROM download_chapter WHERE task_id = ?',
        [id],
      );
    });
    return result.map((row) {
      return DownloadChapter(
        id: row['id'],
        title: row['title'],
        order: row['chapter_order'],
      );
    }).toList();
  }

  Future<DownloadComic> getDownloadComic(String id) async {
    final result = await _db.get(
      'SELECT id, title, cover, image FROM download_comic WHERE id = ?',
      [id],
    );
    return DownloadComic(
      id: result['id'],
      title: result['title'],
      cover: result['cover'],
      image: ImageDetail.tryParse(result['image']),
    );
  }
}

part of 'background_downloader.dart';

enum WorkerMessageType { pause, resume, delete, query, proxy, import, shutdown }

class WorkerInitializationFailure {
  const WorkerInitializationFailure({
    required this.error,
    required this.stackTrace,
  });

  final String error;
  final String stackTrace;
}

class WorkerMessage {
  final WorkerMessageType type;
  final dynamic payload;

  const WorkerMessage({required this.type, this.payload});
}

class IsolateLogMessage {
  final String message;
  final String? error;
  final String? stackTrace;

  const IsolateLogMessage({required this.message, this.error, this.stackTrace});
}

class DownloadSpeed {
  final int bytesPerSecond;
  const DownloadSpeed({required this.bytesPerSecond});
}

enum DownloadTaskSource {
  download('下载'),
  import('导入');

  const DownloadTaskSource(this.displayName);

  final String displayName;

  static DownloadTaskSource fromName(String? name) {
    return values.firstWhere(
      (source) => source.name == name,
      orElse: () => download,
    );
  }
}

/// 下载漫画
class DownloadComic {
  final String id;
  final String title;
  final String cover;

  final ImageDetail? image;

  const DownloadComic({
    required this.id,
    required this.title,
    required this.cover,
    this.image,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'cover': cover,
    'image': image?.toJson(),
  };

  factory DownloadComic.fromJson(Map<String, dynamic> json) => DownloadComic(
    id: json['id'] as String,
    title: json['title'] as String,
    cover: json['cover'] as String,
    image: ImageDetail.tryParse(json['image']),
  );
}

/// 下载章节
class DownloadChapter {
  final List<ImageDetail> images = [];

  final String id;
  final String title;
  final int order;

  DownloadChapter({required this.id, required this.title, required this.order});

  Chapter toChapter() =>
      Chapter(id: id, title: title, order: order, uid: id, updated_at: '');
}

/// 漫画下载任务
class ComicDownloadTask {
  final DownloadComic comic;
  final List<DownloadChapter> chapters;
  final DownloadTaskSource source;
  DateTime lastChapterAddedAt;

  int total = 0;
  int completed = 0;
  DownloadTaskStatus status = DownloadTaskStatus.queued;

  ComicDownloadTask({
    required this.comic,
    required this.chapters,
    this.source = DownloadTaskSource.download,
    DateTime? lastChapterAddedAt,
  }) : lastChapterAddedAt = (lastChapterAddedAt ?? DateTime.now()).toUtc();

  bool mergeNewChapters(ComicDownloadTask incoming) {
    final ids = chapters.map((chapter) => chapter.id).toSet();
    final additions = incoming.chapters
        .where((chapter) => ids.add(chapter.id))
        .toList();
    if (additions.isEmpty) return false;

    chapters.addAll(additions);
    lastChapterAddedAt = incoming.lastChapterAddedAt;
    return true;
  }
}

/// 下载任务状态
enum DownloadTaskStatus {
  queued('等待中'),

  downloading('下载中'),

  paused('已暂停'),

  completed('已完成'),

  error('下载出错');

  const DownloadTaskStatus(this.displayName);
  final String displayName;

  static DownloadTaskStatus fromName(String name) {
    return DownloadTaskStatus.values.firstWhere(
      (e) => e.name == name,
      orElse: () => throw Exception('Unknown status name: $name'),
    );
  }

  bool get isOperable => this == downloading || this == paused || this == error;
}

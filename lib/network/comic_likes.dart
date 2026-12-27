import 'package:haka_comic/network/http.dart';

/// 缓存从漫画详情接口获取的真实点赞数。
///
/// 排行榜接口返回的 totalLikes 经常为 0 或落后于实际值，并且不返回
/// likesCount，只能通过详情接口补全。这里按漫画 id 去重、缓存补拉结果，
/// 避免在切换日/周/月榜时重复请求，并设置过期时间以免长时间不更新。
class ComicLikes {
  static const _ttl = Duration(minutes: 10);

  static final Map<String, ({int likes, DateTime expiresAt})> _cache = {};
  static final Map<String, Future<int>> _inFlight = {};

  static int? get(String id) {
    final entry = _cache[id];
    if (entry == null) return null;
    if (DateTime.now().isAfter(entry.expiresAt)) return null;
    return entry.likes;
  }

  static void set(String id, int totalLikes) {
    _cache[id] = (likes: totalLikes, expiresAt: DateTime.now().add(_ttl));
  }

  static Future<int> fetch(String id) {
    final cached = get(id);
    if (cached != null) return Future.value(cached);

    return _inFlight.putIfAbsent(id, () async {
      try {
        final response = await fetchComicDetails(id)
            .timeout(const Duration(seconds: 15));
        final likes = response.comic.totalLikes;
        set(id, likes);
        return likes;
      } finally {
        _inFlight.remove(id);
      }
    });
  }
}

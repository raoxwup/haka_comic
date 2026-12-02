import 'dart:convert';

import 'package:flutter/painting.dart' show FractionalOffset;
import 'package:haka_comic/network/utils.dart';
import 'package:haka_comic/network/proxy_config.dart';
import 'package:haka_comic/utils/shared_preferences_util.dart';
import 'package:haka_comic/views/download/downloads_ui.dart';
import 'package:haka_comic/views/reader/state/read_mode.dart';
import 'package:haka_comic/views/settings/browse_mode.dart';

class AppConf {
  static const defaultNextChapterButtonPosition = FractionalOffset.bottomRight;
  static final AppConf instance = AppConf._internal();

  AppConf._internal();

  factory AppConf() => instance;

  /// 主题模式
  String _themeMode = 'System';

  /// 主题颜色
  String _primaryColor = 'System';

  /// 账号
  String _email = '';

  /// 密码
  String _password = '';

  /// token
  String _token = '';

  /// 图片质量
  ImageQuality _imageQuality = ImageQuality.original;

  /// 启动时是否检查更新
  bool _checkUpdate = true;

  /// 漫画阅读方向
  ReadMode _readMode = ReadMode.vertical;

  /// 屏蔽
  List<String> _blacklist = [];

  /// 显示的分类
  List<String> _visibleCategories = [];

  /// webdav URL
  String _webdavUrl = '';

  /// webdav 用户名
  String _webdavUser = '';

  /// webdav 密码
  String _webdavPassword = '';

  /// 漫画显示模式
  ComicBlockMode _comicBlockMode = ComicBlockMode.detailed;

  /// 分页
  bool _pagination = true;

  /// Api
  Api _api = Api.go2778;

  /// 代理
  ProxyConfig _proxyConfig = ProxyConfig.direct;

  /// 漫画块大小
  double _scale = 1.0;

  /// 条漫模式下翻页滑动距离 [n] * 屏幕高度
  double _slipFactor = 0.5;

  /// 是否启用音量键翻页
  bool _enableVolume = true;

  /// 竖向阅读菜单呼出占比
  double _verticalCenterFraction = 0.3;

  /// 横向阅读菜单呼出占比
  double _horizontalCenterFraction = 0.4;

  /// 搜索历史
  List<String> _searchHistory = [];

  /// 窗口状态
  bool? _windowFullscreen;
  double? _windowX;
  double? _windowY;
  double? _windowWidth;
  double? _windowHeight;

  /// 翻页间隔
  int _interval = 5;

  /// 平滑滚动速度（每帧像素数）
  double _scrollSpeed = 2.0;

  /// 是否需要身份认证
  bool _needAuth = false;

  /// 条漫模式列表宽度占屏幕宽度的百分比
  double _verticalListWidthRatio = 1.0;

  /// 是否显示阅读器页码
  bool _showPageNumbers = true;

  /// 深色模式下调暗漫画
  bool _dimPagesInDarkMode = true;

  /// 是否启用手势翻页
  bool _enableGesture = true;

  /// 是否启用翻页动画
  bool _enablePageAnimation = true;

  /// 预加载的图片数量
  int _preloadImageCount = 4;

  /// 菜单是否已锁定
  bool _menuLocked = false;

  /// 下一章按钮在阅读器可拖动范围内的相对位置。
  FractionalOffset _nextChapterButtonPosition =
      defaultNextChapterButtonPosition;

  /// 下载页面排序规则
  DownloadTaskSortOrder _downloadTaskSortOrder =
      DownloadTaskSortOrder.oldestFirst;

  /// 桌面端自定义下载目录。为空时使用平台默认目录。
  String? _desktopDownloadDirectory;
  String? _desktopDownloadBookmark;

  /// Android SAF 下载目录。
  String? _androidDownloadTreeUri;
  String? _androidDownloadTreeName;

  bool get isLogged => _token.isNotEmpty;
  bool get hasAccount => _email.isNotEmpty && _password.isNotEmpty;

  static Future<void> initialize() async {
    final prefsWithCache = await SharedPreferencesUtil.init();
    instance._email = prefsWithCache.getString('email') ?? '';
    instance._password = prefsWithCache.getString('password') ?? '';
    instance._token = prefsWithCache.getString('token') ?? '';
    instance._imageQuality = ImageQuality.fromName(
      prefsWithCache.getString('imageQuality'),
    );
    instance._checkUpdate = prefsWithCache.getBool('checkUpdate') ?? true;
    instance._readMode = ReadMode.fromName(
      prefsWithCache.getString('readMode'),
    );
    instance._blacklist = prefsWithCache.getStringList('blacklist') ?? [];
    instance._visibleCategories =
        prefsWithCache.getStringList('visibleCategories') ?? [];
    instance._webdavUrl = prefsWithCache.getString('webdavUrl') ?? '';
    instance._webdavUser = prefsWithCache.getString('webdavUser') ?? '';
    instance._webdavPassword = prefsWithCache.getString('webdavPassword') ?? '';
    instance._comicBlockMode = ComicBlockMode.fromDisplayName(
      prefsWithCache.getString('comicBlockMode'),
    );
    instance._pagination = prefsWithCache.getBool('pagination') ?? true;
    instance._api = Api.fromName(prefsWithCache.getString('api'));
    instance._proxyConfig = ProxyConfig.fromPayload(<String, dynamic>{
      'mode': prefsWithCache.getString('proxyMode'),
      'host': prefsWithCache.getString('proxyHost'),
      'port': prefsWithCache.getInt('proxyPort'),
      'username': prefsWithCache.getString('proxyUsername'),
      'password': prefsWithCache.getString('proxyPassword'),
    });
    instance._scale = prefsWithCache.getDouble('scale') ?? 1.0;
    instance._slipFactor = prefsWithCache.getDouble('slipFactor') ?? 0.5;
    instance._enableVolume = prefsWithCache.getBool('enableVolume') ?? true;
    instance._verticalCenterFraction =
        prefsWithCache.getDouble('verticalCenterFraction') ?? 0.3;
    instance._horizontalCenterFraction =
        prefsWithCache.getDouble('horizontalCenterFraction') ?? 0.4;
    instance._windowFullscreen = prefsWithCache.getBool('windowFullscreen');
    instance._windowX = prefsWithCache.getDouble('windowX');
    instance._windowY = prefsWithCache.getDouble('windowY');
    instance._windowWidth = prefsWithCache.getDouble('windowWidth');
    instance._windowHeight = prefsWithCache.getDouble('windowHeight');
    instance._interval = prefsWithCache.getInt('interval') ?? 5;
    instance._scrollSpeed = prefsWithCache.getDouble('scrollSpeed') ?? 2.0;
    instance._themeMode = prefsWithCache.getString('theme_mode') ?? 'System';
    instance._primaryColor =
        prefsWithCache.getString('primary_color') ?? 'System';
    instance._searchHistory =
        prefsWithCache.getStringList('search_history') ?? [];
    instance._needAuth = prefsWithCache.getBool('needAuth') ?? false;
    instance._verticalListWidthRatio =
        prefsWithCache.getDouble('verticalListWidthRatio') ?? 1.0;
    instance._showPageNumbers =
        prefsWithCache.getBool('showPageNumbers') ?? true;
    instance._dimPagesInDarkMode =
        prefsWithCache.getBool('dimPagesInDarkMode') ?? true;
    instance._enableGesture = prefsWithCache.getBool('enableGesture') ?? true;
    instance._enablePageAnimation =
        prefsWithCache.getBool('enablePageAnimation') ?? true;
    instance._preloadImageCount =
        prefsWithCache.getInt('preloadImageCount') ?? 4;
    instance._menuLocked = prefsWithCache.getBool('menuLocked') ?? false;
    instance._nextChapterButtonPosition = _decodeNextChapterButtonPosition(
      prefsWithCache.getStringList('nextChapterButtonPosition'),
    );
    instance._downloadTaskSortOrder = DownloadTaskSortOrder.fromName(
      prefsWithCache.getString('downloadTaskSortOrder'),
    );
    final desktopLocation = _decodeDesktopDownloadLocation(
      prefsWithCache.getString('desktopDownloadLocation'),
    );
    instance._desktopDownloadDirectory =
        desktopLocation?.path ??
        prefsWithCache.getString('desktopDownloadDirectory');
    instance._desktopDownloadBookmark =
        desktopLocation?.bookmark ??
        prefsWithCache.getString('desktopDownloadBookmark');
    instance._androidDownloadTreeUri = prefsWithCache.getString(
      'androidDownloadTreeUri',
    );
    instance._androidDownloadTreeName = prefsWithCache.getString(
      'androidDownloadTreeName',
    );
  }

  set email(String value) {
    _email = value;
    SharedPreferencesUtil.prefsWithCache.setString('email', value);
  }

  set password(String value) {
    _password = value;
    SharedPreferencesUtil.prefsWithCache.setString('password', value);
  }

  set token(String value) {
    _token = value;
    SharedPreferencesUtil.prefsWithCache.setString('token', value);
  }

  set imageQuality(ImageQuality value) {
    _imageQuality = value;
    SharedPreferencesUtil.prefsWithCache.setString('imageQuality', value.name);
  }

  set checkUpdate(bool value) {
    _checkUpdate = value;
    SharedPreferencesUtil.prefsWithCache.setBool('checkUpdate', value);
  }

  set readMode(ReadMode value) {
    _readMode = value;
    SharedPreferencesUtil.prefsWithCache.setString('readMode', value.name);
  }

  set blacklist(List<String> value) {
    _blacklist = value;
    SharedPreferencesUtil.prefsWithCache.setStringList('blacklist', value);
  }

  set visibleCategories(List<String> value) {
    _visibleCategories = value;
    SharedPreferencesUtil.prefsWithCache.setStringList(
      'visibleCategories',
      value,
    );
  }

  set webdavUrl(String value) {
    _webdavUrl = value;
    SharedPreferencesUtil.prefsWithCache.setString('webdavUrl', value);
  }

  set webdavUser(String value) {
    _webdavUser = value;
    SharedPreferencesUtil.prefsWithCache.setString('webdavUser', value);
  }

  set webdavPassword(String value) {
    _webdavPassword = value;
    SharedPreferencesUtil.prefsWithCache.setString('webdavPassword', value);
  }

  set comicBlockMode(ComicBlockMode value) {
    _comicBlockMode = value;
    SharedPreferencesUtil.prefsWithCache.setString(
      'comicBlockMode',
      value.displayName,
    );
  }

  set pagination(bool value) {
    _pagination = value;
    SharedPreferencesUtil.prefsWithCache.setBool('pagination', value);
  }

  set api(Api value) {
    _api = value;
    SharedPreferencesUtil.prefsWithCache.setString('api', value.name);
  }

  set proxyConfig(ProxyConfig value) {
    _proxyConfig = value;
    SharedPreferencesUtil.prefsWithCache.setString(
      'proxyMode',
      value.mode.name,
    );
    SharedPreferencesUtil.prefsWithCache.setString('proxyHost', value.host);
    SharedPreferencesUtil.prefsWithCache.setInt('proxyPort', value.port);
    SharedPreferencesUtil.prefsWithCache.setString(
      'proxyUsername',
      value.username,
    );
    SharedPreferencesUtil.prefsWithCache.setString(
      'proxyPassword',
      value.password,
    );
  }

  set scale(double value) {
    _scale = value;
    SharedPreferencesUtil.prefsWithCache.setDouble('scale', value);
  }

  set slipFactor(double value) {
    _slipFactor = value;
    SharedPreferencesUtil.prefsWithCache.setDouble('slipFactor', value);
  }

  set enableVolume(bool value) {
    _enableVolume = value;
    SharedPreferencesUtil.prefsWithCache.setBool('enableVolume', value);
  }

  set verticalCenterFraction(double value) {
    _verticalCenterFraction = value;
    SharedPreferencesUtil.prefsWithCache.setDouble(
      'verticalCenterFraction',
      value,
    );
  }

  set horizontalCenterFraction(double value) {
    _horizontalCenterFraction = value;
    SharedPreferencesUtil.prefsWithCache.setDouble(
      'horizontalCenterFraction',
      value,
    );
  }

  set windowFullscreen(bool? value) {
    _windowFullscreen = value;
    if (value == null) return;
    SharedPreferencesUtil.prefsWithCache.setBool('windowFullscreen', value);
  }

  set windowX(double? value) {
    _windowX = value;
    if (value == null) return;
    SharedPreferencesUtil.prefsWithCache.setDouble('windowX', value);
  }

  set windowY(double? value) {
    _windowY = value;
    if (value == null) return;
    SharedPreferencesUtil.prefsWithCache.setDouble('windowY', value);
  }

  set windowWidth(double? value) {
    _windowWidth = value;
    if (value == null) return;
    SharedPreferencesUtil.prefsWithCache.setDouble('windowWidth', value);
  }

  set windowHeight(double? value) {
    _windowHeight = value;
    if (value == null) return;
    SharedPreferencesUtil.prefsWithCache.setDouble('windowHeight', value);
  }

  set interval(int value) {
    _interval = value;
    SharedPreferencesUtil.prefsWithCache.setInt('interval', value);
  }

  set scrollSpeed(double value) {
    _scrollSpeed = value;
    SharedPreferencesUtil.prefsWithCache.setDouble('scrollSpeed', value);
  }

  set themeMode(String value) {
    _themeMode = value;
    SharedPreferencesUtil.prefsWithCache.setString('theme_mode', value);
  }

  set primaryColor(String value) {
    _primaryColor = value;
    SharedPreferencesUtil.prefsWithCache.setString('primary_color', value);
  }

  set searchHistory(List<String> value) {
    _searchHistory = value;
    SharedPreferencesUtil.prefsWithCache.setStringList('search_history', value);
  }

  set needAuth(bool value) {
    _needAuth = value;
    SharedPreferencesUtil.prefsWithCache.setBool('needAuth', value);
  }

  set verticalListWidthRatio(double value) {
    _verticalListWidthRatio = value;
    SharedPreferencesUtil.prefsWithCache.setDouble(
      'verticalListWidthRatio',
      value,
    );
  }

  set showPageNumbers(bool value) {
    _showPageNumbers = value;
    SharedPreferencesUtil.prefsWithCache.setBool('showPageNumbers', value);
  }

  set dimPagesInDarkMode(bool value) {
    _dimPagesInDarkMode = value;
    SharedPreferencesUtil.prefsWithCache.setBool('dimPagesInDarkMode', value);
  }

  set enableGesture(bool value) {
    _enableGesture = value;
    SharedPreferencesUtil.prefsWithCache.setBool('enableGesture', value);
  }

  set enablePageAnimation(bool value) {
    _enablePageAnimation = value;
    SharedPreferencesUtil.prefsWithCache.setBool('enablePageAnimation', value);
  }

  set preloadImageCount(int value) {
    _preloadImageCount = value;
    SharedPreferencesUtil.prefsWithCache.setInt('preloadImageCount', value);
  }

  set menuLocked(bool value) {
    _menuLocked = value;
    SharedPreferencesUtil.prefsWithCache.setBool('menuLocked', value);
  }

  set nextChapterButtonPosition(FractionalOffset value) {
    _nextChapterButtonPosition = value;
    SharedPreferencesUtil.prefsWithCache.setStringList(
      'nextChapterButtonPosition',
      [value.dx.toString(), value.dy.toString()],
    );
  }

  set downloadTaskSortOrder(DownloadTaskSortOrder value) {
    _downloadTaskSortOrder = value;
    SharedPreferencesUtil.prefsWithCache.setString(
      'downloadTaskSortOrder',
      value.name,
    );
  }

  Future<void> setDesktopDownloadDirectory(
    String? value, {
    String? bookmark,
  }) async {
    if (value == null || value.isEmpty) {
      await SharedPreferencesUtil.prefsWithCache.remove(
        'desktopDownloadLocation',
      );
      await SharedPreferencesUtil.prefsWithCache.remove(
        'desktopDownloadDirectory',
      );
      await SharedPreferencesUtil.prefsWithCache.remove(
        'desktopDownloadBookmark',
      );
      _desktopDownloadDirectory = null;
      _desktopDownloadBookmark = null;
      return;
    }
    await SharedPreferencesUtil.prefsWithCache.setString(
      'desktopDownloadLocation',
      jsonEncode({'path': value, 'bookmark': bookmark}),
    );
    await SharedPreferencesUtil.prefsWithCache.remove(
      'desktopDownloadDirectory',
    );
    await SharedPreferencesUtil.prefsWithCache.remove(
      'desktopDownloadBookmark',
    );
    _desktopDownloadDirectory = value;
    _desktopDownloadBookmark = bookmark;
  }

  Future<void> setAndroidDownloadTree({
    required String? uri,
    required String? name,
  }) async {
    if (uri == null || uri.isEmpty) {
      await SharedPreferencesUtil.prefsWithCache.remove(
        'androidDownloadTreeUri',
      );
      await SharedPreferencesUtil.prefsWithCache.remove(
        'androidDownloadTreeName',
      );
      _androidDownloadTreeUri = null;
      _androidDownloadTreeName = null;
      return;
    }

    final storedName = name ?? '已选择的文件夹';
    await SharedPreferencesUtil.prefsWithCache.setString(
      'androidDownloadTreeUri',
      uri,
    );
    await SharedPreferencesUtil.prefsWithCache.setString(
      'androidDownloadTreeName',
      storedName,
    );
    _androidDownloadTreeUri = uri;
    _androidDownloadTreeName = storedName;
  }

  String get email => _email;
  String get password => _password;
  String get token => _token;
  ImageQuality get imageQuality => _imageQuality;
  bool get checkUpdate => _checkUpdate;
  ReadMode get readMode => _readMode;
  List<String> get blacklist => _blacklist;
  List<String> get visibleCategories => _visibleCategories;
  String get webdavUrl => _webdavUrl;
  String get webdavUser => _webdavUser;
  String get webdavPassword => _webdavPassword;
  ComicBlockMode get comicBlockMode => _comicBlockMode;
  bool get pagination => _pagination;
  Api get api => _api;
  ProxyConfig get proxyConfig => _proxyConfig;
  double get scale => _scale;
  double get slipFactor => _slipFactor;
  bool get enableVolume => _enableVolume;
  double get verticalCenterFraction => _verticalCenterFraction;
  double get horizontalCenterFraction => _horizontalCenterFraction;

  bool? get windowFullscreen => _windowFullscreen;
  double? get windowX => _windowX;
  double? get windowY => _windowY;
  double? get windowWidth => _windowWidth;
  double? get windowHeight => _windowHeight;

  int get interval => _interval;
  double get scrollSpeed => _scrollSpeed;
  String get themeMode => _themeMode;
  String get primaryColor => _primaryColor;
  List<String> get searchHistory => _searchHistory;
  bool get needAuth => _needAuth;
  double get verticalListWidthRatio => _verticalListWidthRatio;
  bool get showPageNumbers => _showPageNumbers;
  bool get dimPagesInDarkMode => _dimPagesInDarkMode;
  bool get enableGesture => _enableGesture;
  bool get enablePageAnimation => _enablePageAnimation;
  int get preloadImageCount => _preloadImageCount;
  bool get menuLocked => _menuLocked;
  FractionalOffset get nextChapterButtonPosition => _nextChapterButtonPosition;
  DownloadTaskSortOrder get downloadTaskSortOrder => _downloadTaskSortOrder;
  String? get desktopDownloadDirectory => _desktopDownloadDirectory;
  String? get desktopDownloadBookmark => _desktopDownloadBookmark;
  String? get androidDownloadTreeUri => _androidDownloadTreeUri;
  String? get androidDownloadTreeName => _androidDownloadTreeName;

  /// 清除token
  void clearAuth() {
    _token = '';
    SharedPreferencesUtil.prefsWithCache.remove('token');
  }
}

FractionalOffset _decodeNextChapterButtonPosition(List<String>? value) {
  if (value case [final x, final y]) {
    final dx = double.tryParse(x);
    final dy = double.tryParse(y);
    if (dx != null && dx >= 0 && dx <= 1 && dy != null && dy >= 0 && dy <= 1) {
      return FractionalOffset(dx, dy);
    }
  }
  return AppConf.defaultNextChapterButtonPosition;
}

({String path, String? bookmark})? _decodeDesktopDownloadLocation(
  String? encoded,
) {
  if (encoded == null || encoded.isEmpty) return null;
  try {
    final decoded = jsonDecode(encoded);
    if (decoded is! Map) return null;
    final path = decoded['path'];
    if (path is! String || path.isEmpty) return null;
    final bookmark = decoded['bookmark'];
    return (path: path, bookmark: bookmark is String ? bookmark : null);
  } on FormatException {
    return null;
  }
}

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/network/utils.dart';
import 'package:haka_comic/utils/shared_preferences_util.dart';
import 'package:haka_comic/views/settings/api_settings.dart';
import 'package:haka_comic/views/settings/widgets/block.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({'api': Api.go2778.name});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({'api': Api.go2778.name});
    SharedPreferencesUtil.prefsWithCache =
        await SharedPreferencesWithCache.create(
          cacheOptions: const SharedPreferencesWithCacheOptions(),
        );
    AppConf().api = Api.go2778;
  });

  testWidgets('API settings use settings-style list and show selected API', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ApiSettings()));

    // Flutter 测试环境默认返回 HTTP 400，也应正常显示延迟。
    await tester.pump();
    expect(
      find.textContaining(RegExp(r'^\d+ ms$')),
      findsNWidgets(Api.values.length),
    );
    expect(find.byType(Block), findsNWidgets(2));
    expect(find.text('直连'), findsOneWidget);
    expect(find.text('CDN分流'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byType(RadioListTile<Api>), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    expect(find.widgetWithText(ListTile, Api.go2778.title), findsOneWidget);
    expect(find.widgetWithText(ListTile, Api.picacomic.title), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, Api.picacomic.title));
    await tester.pump();

    final selectedTile = tester.widget<ListTile>(
      find.widgetWithText(ListTile, Api.picacomic.title),
    );
    expect(selectedTile.selected, isTrue);
    expect(AppConf().api, Api.picacomic);
  });

  testWidgets('API groups reflow on resize and preserve selection', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const MaterialApp(home: ApiSettings()));
    await tester.pump();

    final proxies = Api.values.where((api) => api.type == .proxy);
    Finder tile(Api api) => find.widgetWithText(ListTile, api.title);
    void checkColumns(int count) {
      final positions = proxies.map((api) => tester.getTopLeft(tile(api)));
      expect(positions.map((p) => p.dx).toSet(), hasLength(count));
      expect(
        positions.map((p) => p.dy).toSet(),
        hasLength((proxies.length / count).ceil()),
      );
      expect(
        find.textContaining(RegExp(r'^\d+ ms$')),
        findsNWidgets(Api.values.length),
      );
      expect(tester.takeException(), isNull);
    }

    checkColumns(1);
    await tester.tap(tile(proxies.first));
    await tester.pump();

    tester.view.physicalSize = const Size(800, 600);
    await tester.pump();
    checkColumns(2);

    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();
    checkColumns(3);
    final direct = tester.getRect(tile(Api.picacomic));
    expect(direct.center.dx, 960);
    expect(direct.width, 1080);
    expect(tester.widget<ListTile>(tile(proxies.first)).selected, isTrue);

    await tester.tap(tile(proxies.last));
    await tester.pump();
    expect(AppConf().api, proxies.last);
  });

  testWidgets('limits probes to four and reports timeouts', (tester) async {
    final previous = HttpOverrides.current;
    final overrides = _StalledOverrides();
    HttpOverrides.global = overrides;
    addTearDown(() => HttpOverrides.global = previous);

    await tester.pumpWidget(const MaterialApp(home: ApiSettings()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(overrides.urls, hasLength(4));
    await tester.pump();
    final ripples = find.descendant(
      of: find.byType(ListTile),
      matching: find.byType(RepeatingAnimationBuilder<double>),
    );
    expect(ripples, findsNWidgets(4));
    final cloud = find.byIcon(Icons.cloud_queue_outlined).first;
    final center = tester.getCenter(cloud);
    final ring = find.descendant(
      of: ripples.first,
      matching: find.byType(Transform),
    );
    double scale() => tester.widget<Transform>(ring).transform.entry(0, 0);
    final initialScale = scale();
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(), greaterThan(initialScale));
    expect(tester.getCenter(cloud), center);
    await tester.pump(const Duration(milliseconds: 4700));
    expect(ripples, findsNWidgets(Api.values.length - 4));
    expect(find.text('超时'), findsNWidgets(4));
    expect(
      tester.widget<Text>(find.text('超时').first).style?.color,
      Colors.red.shade800,
    );
    expect(overrides.urls, unorderedEquals(Api.values.map((api) => api.host)));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('超时'), findsNWidgets(Api.values.length));
    expect(ripples, findsNothing);
    expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);

    overrides.urls.clear();
    await tester.tap(find.byIcon(Icons.bolt_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.bolt_rounded), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('测速中…'), findsNWidgets(Api.values.length));
    expect(overrides.urls, hasLength(4));
    expect(ripples, findsNWidgets(4));
    await tester.pump(const Duration(seconds: 10));
    expect(ripples, findsNothing);
    expect(overrides.urls, unorderedEquals(Api.values.map((api) => api.host)));
    expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}

class _StalledOverrides extends HttpOverrides {
  final urls = <String>[];

  @override
  HttpClient createHttpClient(SecurityContext? context) => _StalledClient(urls);
}

class _StalledClient extends Fake implements HttpClient {
  _StalledClient(this.urls);

  final List<String> urls;

  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    urls.add(url.toString());
    return Completer<HttpClientRequest>().future;
  }

  @override
  void close({bool force = false}) {}
}

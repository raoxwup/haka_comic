import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/utils/shared_preferences_util.dart';
import 'package:haka_comic/views/login/login.dart';
import 'package:haka_comic/views/login/register.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _setPhoneSize();
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    SharedPreferencesUtil.prefsWithCache =
        await SharedPreferencesWithCache.create(
          cacheOptions: const SharedPreferencesWithCacheOptions(),
        );
    await AppConf.initialize();
  });

  testWidgets('settings entries open from the top-right overflow menu', (
    tester,
  ) async {
    final router = _buildRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    expect(find.text('线路切换'), findsNothing);
    expect(find.text('代理设置'), findsNothing);

    final settingsMenu = find.byTooltip('设置');
    expect(settingsMenu, findsOneWidget);
    expect(tester.getTopRight(settingsMenu).dx, greaterThan(360));
    expect(tester.getTopLeft(settingsMenu).dy, lessThan(80));

    await tester.tap(settingsMenu);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(MenuItemButton, '线路切换'), findsOneWidget);
    expect(find.widgetWithText(MenuItemButton, '代理设置'), findsOneWidget);

    await tester.tap(find.widgetWithText(MenuItemButton, '线路切换'));
    await tester.pumpAndSettle();
    expect(find.text('API settings page'), findsOneWidget);

    router.go('/');
    await tester.pumpAndSettle();
    await tester.tap(settingsMenu);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, '代理设置'));
    await tester.pumpAndSettle();
    expect(find.text('Proxy settings page'), findsOneWidget);
  });

  testWidgets('一键注册成功后可复制凭据并回填登录表单', (tester) async {
    final pending = Completer<void>();
    final requests = <RegisterPayload>[];
    await _openRegister(tester, (payload) {
      requests.add(payload);
      return pending.future;
    });

    await tester.tap(find.text('一键注册'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    final payload = requests.single;
    final today = DateTime.now()
        .toIso8601String()
        .split('T')
        .first
        .replaceAll('-', '');
    expect(payload.name, matches(r'^[a-z0-9]{14}$'));
    expect(payload.password, matches('^[a-z0-9]{7}${today}p\$'));
    expect(payload.email, matches('^[a-z0-9]{7}${today}u\$'));
    expect(payload.gender, 'bot');
    expect(payload.birthday, '${DateTime.now().year - 18}-01-01');

    pending.complete();
    await tester.pumpAndSettle();
    final credentials = '用户名：${payload.email}\n密码：${payload.password}';
    final username = find.text('用户名：${payload.email}');
    final password = find.text('密码：${payload.password}');
    expect(
      tester.getTopLeft(password).dy - tester.getBottomLeft(username).dy,
      8,
    );
    expect(find.textContaining('截图保存'), findsOneWidget);

    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
      return null;
    });
    await tester.tap(find.text('复制'));
    await tester.pump();
    expect(copied, credentials);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);

    await tester.tap(find.text('去登录'));
    await tester.pumpAndSettle();
    final fields = tester.widgetList<EditableText>(find.byType(EditableText));
    expect(fields.first.controller.text, payload.email);
    expect(fields.last.controller.text, payload.password);
    expect(fields.last.obscureText, isTrue);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('一键注册失败后自动重新生成，成功后仅显示最后一次的凭据', (tester) async {
    final requests = <RegisterPayload>[];
    await _openRegister(tester, (payload) async {
      requests.add(payload);
      if (requests.length < 3) throw 'email is already exist';
    });
    await tester.enterText(find.byType(TextField).first, '手动昵称');
    await tester.tap(find.text('一键注册'));
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));
    expect(find.textContaining('自动重试'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('手动昵称'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(requests, hasLength(2));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(requests, hasLength(3));
    expect(requests.map((p) => p.email).toSet(), hasLength(3));
    expect(requests.map((p) => p.name).toSet(), hasLength(3));
    expect(requests.map((p) => p.password).toSet(), hasLength(3));
    expect(find.textContaining(requests.last.email), findsOneWidget);
    expect(find.textContaining(requests.last.password), findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    expect(requests, hasLength(3));
  });

  testWidgets('退出注册页后不再重试', (tester) async {
    var attempts = 0;
    await _openRegister(tester, (_) async {
      attempts++;
      throw '注册失败';
    });
    await tester.tap(find.text('一键注册'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 1));
    expect(attempts, 1);
    expect(find.byType(Login), findsOneWidget);
  });
}

Future<void> _openRegister(
  WidgetTester tester,
  Future<void> Function(RegisterPayload) onRegister,
) async {
  final router = _buildRouter(registerPage: Register(onRegister: onRegister));
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.tap(find.text('注册'));
  await tester.pumpAndSettle();
}

GoRouter _buildRouter({Widget registerPage = const Register()}) {
  return GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Login()),
      GoRoute(
        path: '/api_settings',
        builder: (_, _) => const Scaffold(body: Text('API settings page')),
      ),
      GoRoute(
        path: '/proxy_settings',
        builder: (_, _) => const Scaffold(body: Text('Proxy settings page')),
      ),
      GoRoute(path: '/register', builder: (_, _) => registerPage),
    ],
  );
}

void _setPhoneSize() {
  final binding = TestWidgetsFlutterBinding.instance;
  binding.platformDispatcher.views.single.physicalSize = const Size(400, 800);
  binding.platformDispatcher.views.single.devicePixelRatio = 1.0;
  addTearDown(() {
    binding.platformDispatcher.views.single.resetPhysicalSize();
    binding.platformDispatcher.views.single.resetDevicePixelRatio();
  });
}

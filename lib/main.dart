import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_transitions/go_transitions.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/config/setup_config.dart';
import 'package:haka_comic/database/images_helper.dart';
import 'package:haka_comic/providers/block_provider.dart';
import 'package:haka_comic/providers/search_provider.dart';
import 'package:haka_comic/network/http.dart';
import 'package:haka_comic/providers/theme_color_provider.dart';
import 'package:haka_comic/providers/theme_mode_provider.dart';
import 'package:haka_comic/providers/user_provider.dart';
import 'package:haka_comic/router/app_router.dart';
import 'package:haka_comic/startup_prepare.dart';
import 'package:haka_comic/utils/common.dart' show isDesktop, isMacOS;
import 'package:haka_comic/utils/extension.dart';
import 'package:haka_comic/utils/request/request.dart';
import 'package:haka_comic/views/about/about.dart';
import 'package:haka_comic/widgets/button.dart';
import 'package:haka_comic/widgets/global_mouse_back_listener.dart';
import 'package:nativeapi/nativeapi.dart' as native;
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:local_auth/local_auth.dart';
import 'package:haka_comic/utils/log.dart';

void main(List<String> args) {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      await StartupPrepare.prepare();
      final desktopWindow = prepareDesktopWindow();
      if (desktopWindow != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          desktopWindow.show();
          desktopWindow.focus();
        });
      }
      runApp(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeModeProvider()),
            ChangeNotifierProvider(create: (_) => ThemeColorProvider()),
            ChangeNotifierProvider(create: (_) => SearchProvider()),
            ChangeNotifierProvider(create: (_) => UserProvider()),
            ChangeNotifierProvider(create: (_) => BlockProvider(), lazy: false),
          ],
          child: App(desktopWindow: desktopWindow),
        ),
      );
    },
    (Object error, StackTrace stackTrace) {
      Log.f('runZonedGuarded', error: error, stackTrace: stackTrace);
    },
  );
}

class App extends StatefulWidget {
  const App({super.key, this.desktopWindow});

  final Window? desktopWindow;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with RequestMixin {
  late final _desktopWindow = widget.desktopWindow;
  ListenerId? _windowListenerId;
  native.Brightness? _titleBarBrightness;

  late final _handler = checkIsUpdated.useRequest(
    manual: !AppConf().checkUpdate,
    onSuccess: (v) async {
      if (v && mounted) {
        await Future.delayed(const Duration(milliseconds: 1500));
        showUpdateDialog();
      }
    },
    onError: (error) {
      Log.e('checkIsUpdated', error: error);
    },
  );

  bool isAuthorized = false;
  bool isVerifying = false;

  void auth() async {
    setState(() => isVerifying = true);
    final auth = LocalAuthentication();
    final canCheckBiometrics = await auth.canCheckBiometrics;
    if (!canCheckBiometrics && !await auth.isDeviceSupported()) {
      setState(() => isAuthorized = true);
      return;
    }
    try {
      final didAuthenticate = await auth.authenticate(
        localizedReason: 'Please authenticate to access the app',
      );
      setState(() {
        isAuthorized = didAuthenticate;
        isVerifying = false;
      });
    } catch (e, st) {
      Log.w('LocalAuthentication', error: e, stackTrace: st);
      setState(() {
        isAuthorized = false;
        isVerifying = false;
      });
    }
  }

  @override
  initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    // 清理图片宽高缓存
    ImagesHelper().trim();

    final window = _desktopWindow;
    if (window != null) {
      _windowListenerId = window.addListener(
        (event) => _onWindowEvent(window, event),
      );
    }

    if (AppConf().needAuth) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        auth();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!isDesktop) return;

    final mode = context.watch<ThemeModeProvider>().themeMode;
    final brightness = switch (mode) {
      ThemeModeOption.light => native.Brightness.light,
      ThemeModeOption.dark => native.Brightness.dark,
      // Clear AppKit's appearance override so it follows macOS changes.
      ThemeModeOption.system when isMacOS => native.Brightness.system,
      ThemeModeOption.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark
            ? native.Brightness.dark
            : native.Brightness.light,
    };
    if (_titleBarBrightness != brightness) {
      _titleBarBrightness = brightness;
      native.Application.instance.setBrightness(brightness);
    }
  }

  @override
  void dispose() {
    final listenerId = _windowListenerId;
    if (listenerId != null) {
      _desktopWindow?.removeListener(listenerId);
    }
    super.dispose();
  }

  void _onWindowEvent(Window window, WindowEvent event) {
    switch (event) {
      case WindowFocusedEvent():
        setState(() {});
      case WindowMovedEvent() ||
          WindowResizedEvent() ||
          WindowMaximizedEvent() ||
          WindowRestoredEvent() ||
          WindowEnteredFullScreenEvent() ||
          WindowExitedFullScreenEvent():
        _saveWindowState(window);
      default:
        break;
    }
  }

  void _saveWindowState(Window window) {
    final conf = AppConf();
    final isFullScreen = window.isFullScreen;
    conf.windowFullscreen = isFullScreen;

    if (!isFullScreen) {
      final bounds = window.bounds.toRect();
      conf.windowX = bounds.left;
      conf.windowY = bounds.top;
      conf.windowWidth = bounds.width;
      conf.windowHeight = bounds.height;
    }
  }

  ColorScheme _generateColorScheme(
    Color primaryColor, [
    Brightness? brightness,
  ]) {
    final ColorScheme newScheme = ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: brightness ?? Brightness.light,
    );

    return newScheme.harmonized();
  }

  ThemeData getTheme(ColorScheme colorScheme, [Brightness? brightness]) =>
      ThemeData(
        colorScheme: colorScheme,
        brightness: brightness,
        fontFamily: '霞鹜文楷',
        fontFamilyFallback: [
          'Segoe UI Variable',
          'Segoe UI',
          'PingFang SC',
          'Noto Sans SC',
          'Noto Sans TC',
          'Noto Sans',
          'Microsoft YaHei',
          'Arial',
          'sans-serif',
        ],
        appBarTheme: AppBarTheme(
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          backgroundColor: colorScheme.surface,
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.windows: GoTransitions.fade,
            TargetPlatform.android: PredictiveBackPageTransitionsBuilder(
              allowSnapshotting: false,
            ),
            TargetPlatform.iOS: GoTransitions.cupertino,
            TargetPlatform.macOS: GoTransitions.fade,
            TargetPlatform.linux: GoTransitions.fade,
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final themeMode = context.themeModeSelector((p) => p.themeMode);
    final themeColor = context.themeColorSelector((p) => p.themeColor);
    return DynamicColorBuilder(
      builder: (light, dark) {
        final ColorScheme lightScheme, darkScheme;
        final Color primary;
        if (themeColor.title != 'System' || light == null || dark == null) {
          primary = themeColor.color;
        } else {
          primary = light.primary;
        }
        lightScheme = _generateColorScheme(primary);
        darkScheme = _generateColorScheme(primary, Brightness.dark);
        return MaterialApp.router(
          title: "HaKa Comic",
          routerConfig: appRouter,
          theme: getTheme(lightScheme),
          darkTheme: getTheme(darkScheme, Brightness.dark),
          themeMode: themeMode.mode,
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: scaffoldMessengerKey,
          builder: (context, child) {
            final canUseGlobalBack = !AppConf().needAuth || isAuthorized;

            // ignore: deprecated_member_use
            return MaterialUiCompatibilityBridge(
              child: GlobalMouseBackListener(
                navigatorKey: navigatorKey,
                enabled: canUseGlobalBack,
                child: Stack(
                  children: [
                    Positioned.fill(child: _SystemUiProvider(child!)),
                    if (AppConf().needAuth && !isAuthorized)
                      Positioned.fill(
                        child: Material(
                          child: Container(
                            color: context.colorScheme.surface,
                            child: Column(
                              spacing: 20,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  '需要进行身份验证以访问应用程序',
                                  style: TextStyle(fontSize: 18),
                                ),
                                Button.filled(
                                  isLoading: isVerifying,
                                  onPressed: auth,
                                  child: const Text('验证'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  List<RequestHandler> registerHandler() => [_handler];
}

class _SystemUiProvider extends StatelessWidget {
  const _SystemUiProvider(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    var brightness = Theme.brightnessOf(context);
    SystemUiOverlayStyle systemUiStyle;
    if (brightness == Brightness.light) {
      systemUiStyle = SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      );
    } else {
      systemUiStyle = SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiStyle,
      child: child,
    );
  }
}

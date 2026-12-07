import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:yaml/yaml.dart';

final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
// 全局导航键
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class SetupConf {
  static late String dataPath;
  static late String appVersion;

  static Future<void> initialize() async {
    await initPath();
    final manifest = loadYaml(await rootBundle.loadString('pubspec.yaml'));
    appVersion = manifest['version'] as String;
  }

  static Future<void> initPath() async {
    final dir = await getApplicationSupportDirectory();
    dataPath = dir.path;
  }
}

# HaKa Comic

[![License: GPL-3.0](https://img.shields.io/badge/License-GPL%203.0-blue.svg?logo=gnu)](https://opensource.org/licenses/GPL-3.0)
[![GitHub Stars](https://img.shields.io/github/stars/raoxwup/haka_comic.svg?style=flat&logo=github)](https://github.com/raoxwup/haka_comic/stargazers)
[![Telegram 群](https://img.shields.io/badge/Telegram-26A5E4?style=flat&logo=telegram&logoColor=white)](https://t.me/+lPKntXmOl1g5MGE1)

## 📖 项目简介

第三方哗咔漫画跨平台客户端。**学习 flutter 的练习项目**，支持 Android、iOS、Mac、Windows、Linux平台，目前仍在持续完善中。如果觉得项目有帮助，欢迎给个 star ⭐ 支持一下

---

## 🖼️ 项目截图

| 分类浏览                                          | 漫画列表                                              | 漫画详情                                              | 阅读界面                                          |
| ------------------------------------------------- | ----------------------------------------------------- | ----------------------------------------------------- | ------------------------------------------------- |
| <img src="./fastlane/metadata/android/zh-CN/images/phoneScreenshots/1-分类.png" width="200"> | <img src="./fastlane/metadata/android/zh-CN/images/phoneScreenshots/2-漫画列表.png" width="200"> | <img src="./fastlane/metadata/android/zh-CN/images/phoneScreenshots/3-漫画详情.png" width="200"> | <img src="./fastlane/metadata/android/zh-CN/images/phoneScreenshots/4-阅读.png" width="200"> |
| <img src="./screenshots/pc-分类.png" width="200"> | <img src="./screenshots/pc-漫画列表.png" width="200"> | <img src="./screenshots/pc-漫画详情.png" width="200"> | <img src="./screenshots/pc-阅读.png" width="200"> |

**截图已经过时，以实际项目界面为主**

---

## ⬇️ 下载

所有平台安装包都在 GitHub [Releases](https://github.com/raoxwup/haka_comic/releases)。

| 平台    | 资源类型                                        | 选择建议 / 备注                                                                                                                                                                                                                                                                |
| ------- | ----------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Android | `APK`（`arm64` 推荐 / `universal` 通用 / 可选） | 大多数真机选 `arm64`；不确定就选 `universal`（体积更大）。`x86_64` 通常用于模拟器。                                                                                                                                                                                            |
| iOS     | `IPA`（未签名）                                 | 需要自签/侧载后才能安装。推荐用 SideStore/AltStore：添加源 `alt_store.json`（`https://raw.githubusercontent.com/raoxwup/haka_comic/main/alt_store.json`），并按官方文档完成前置配置（如 [SideStore 安装前置](https://docs.sidestore.io/zh/docs/installation/prerequisites)）。 |
| macOS   | `DMG`                                           | 首次打开可能需要在系统安全设置里手动允许。                                                                                                                                                                                                                                     |
| Windows | `EXE`                                           | Inno Setup 安装器，可能触发 SmartScreen 提示，按需放行。                                                                                                                                                                                                                       |
| Linux   | `DEB`（`amd64` / `arm64`）                      | Debian/Ubuntu 系：`sudo apt install ./xxx.deb`。目前仅提供 `.deb`。                                                                                                                                                                                                            |

> 提示：具体资产文件名会随版本变化，按 Release 页面展示为准。

---

## 🛠️ 开发环境

| 组件           | 版本要求                                             | 官网安装指南                                                       | 验证命令                                  |
| -------------- | ---------------------------------------------------- | ------------------------------------------------------------------ | ----------------------------------------- |
| Flutter SDK    | `3.50.1`（见 `pubspec.yaml`）                        | [Flutter 安装文档](https://docs.flutter.dev/get-started/install)   | `flutter --version` / `flutter doctor -v` |
| Dart SDK       | `>= 3.14.0 < 4.0.0`（见 `pubspec.yaml`）             | [Dart SDK 安装文档](https://dart.dev/get-dart)                     | `dart --version`                          |
| Rust toolchain | 建议使用 stable（本项目 Rust crate 为 edition 2021） | [Rust 安装文档（rustup）](https://www.rust-lang.org/tools/install) | `rustc --version` / `cargo --version`     |
| Android JDK    | `>= 17`（本机 Android Studio JBR 21 可用）         | [Android JDK 配置](https://developer.android.com/build/jdks)       | `flutter doctor -v`                       |
| Gradle         | `9.5.0`（见 Android Gradle Wrapper）              | [Gradle 安装指南](https://docs.gradle.org/current/userguide/installation.html) | `cd android && gradlew --version` |
| AGP / KGP      | `9.3.1` / `2.4.20`（见 `android/settings.gradle.kts`） | [AGP 发布说明](https://developer.android.com/build/releases/gradle-plugin) | 查看 Android 构建配置 |

> 说明：Flutter SDK 自带 Dart SDK；如果你已经安装了 Flutter，一般无需再单独安装 Dart。
> 项目的 Apple 平台最低部署版本为 iOS 15.0 / macOS 12.0。
> Linux 构建需要 `libgtk-3-dev`、`libx11-dev` 和 `libxi-dev`。
> Android 暂时保留 `android.builtInKotlin=false` / `android.newDsl=false`，以兼容尚未迁移至 AGP 9 内建 Kotlin 的插件；未来升级 Flutter 时需重新评估。
